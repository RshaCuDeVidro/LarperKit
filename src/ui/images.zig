//! Cache assíncrono de imagens locais (PNG, JPEG, GIF, BMP): decodificadas numa
//! thread à parte via stb_image e enviadas à GPU no quadro seguinte, então abrir
//! uma tela cheia de imagens não trava a interface. Guardadas por caminho; as que
//! somem da tela por um tempo saem da memória em `trim`.
const std = @import("std");
const c = @import("c");
const window = @import("../platform/window.zig");
const png = @import("../core/png_escrita.zig");

pub const Image = struct {
    tex: ?*c.SDL_Texture = null,
    w: f32 = 0,
    h: f32 = 0,
    failed: bool = false,
    last_used: i64 = 0,
    /// Pixels prontos esperando ir para a GPU (vindos da thread).
    pending: ?[*]u8 = null,
    pw: c_int = 0,
    ph: c_int = 0,
    loading: bool = false,
};

const Job = struct { key: []u8, path: [:0]u8 };

pub const Cache = struct {
    gpa: std.mem.Allocator,
    renderer: *c.SDL_Renderer,
    map: std.StringHashMapUnmanaged(*Image) = .empty,
    lock: *c.SDL_Mutex,
    cond: *c.SDL_Condition,
    jobs: std.ArrayList(Job) = .empty,
    /// Código enviado para `lk.window.wake(wake_code)` quando uma imagem termina de decodificar.
    wake_code: i32 = 0,
    /// Tempo (ms) sem uso até `trim` descartar a textura da memória.
    ttl_ms: i64 = 60_000,
    started: bool = false,
    stopping: bool = false,
    thread: ?*c.SDL_Thread = null,

    pub fn init(gpa: std.mem.Allocator, renderer: *c.SDL_Renderer, wake_code: i32) !Cache {
        const lock = c.SDL_CreateMutex() orelse return error.SdlMutex;
        errdefer c.SDL_DestroyMutex(lock);
        const cond = c.SDL_CreateCondition() orelse return error.SdlCond;
        return .{
            .gpa = gpa,
            .renderer = renderer,
            .lock = lock,
            .cond = cond,
            .wake_code = wake_code,
        };
    }

    pub fn deinit(cache: *Cache) void {
        c.SDL_LockMutex(cache.lock);
        cache.stopping = true;
        c.SDL_SignalCondition(cache.cond);
        c.SDL_UnlockMutex(cache.lock);
        if (cache.thread) |t| {
            var status: c_int = 0;
            c.SDL_WaitThread(t, &status);
            cache.thread = null;
        }
        for (cache.jobs.items) |j| cache.gpa.free(j.path);
        cache.jobs.deinit(cache.gpa);
        var it = cache.map.iterator();
        while (it.next()) |e| {
            const img = e.value_ptr.*;
            if (img.tex) |t| c.SDL_DestroyTexture(t);
            if (img.pending) |px| stbiFree(px);
            cache.gpa.free(e.key_ptr.*);
            cache.gpa.destroy(img);
        }
        cache.map.deinit(cache.gpa);
        c.SDL_DestroyCondition(cache.cond);
        c.SDL_DestroyMutex(cache.lock);
    }

    /// A imagem do caminho (começa a carregar na primeira vez). `tex` nulo = ainda não pronta.
    pub fn get(cache: *Cache, path: []const u8, now_ms: i64) *Image {
        c.SDL_LockMutex(cache.lock);
        if (cache.map.get(path)) |img| {
            img.last_used = now_ms;
            const pending = img.pending;
            if (pending != null) img.pending = null;
            c.SDL_UnlockMutex(cache.lock);
            if (pending) |px| cache.upload(img, px);
            return img;
        }
        c.SDL_UnlockMutex(cache.lock);

        const img = cache.gpa.create(Image) catch @panic("OOM");
        img.* = .{ .last_used = now_ms, .loading = true };
        const key = cache.gpa.dupe(u8, path) catch @panic("OOM");
        c.SDL_LockMutex(cache.lock);
        cache.map.put(cache.gpa, key, img) catch @panic("OOM");
        c.SDL_UnlockMutex(cache.lock);
        cache.enqueue(key, path);
        return img;
    }

    /// Carrega uma imagem já na memória (PNG, JPEG, GIF, BMP) direto para uma textura, sem thread.
    pub fn fromMemory(renderer: *c.SDL_Renderer, data: []const u8) ?Image {
        const decoded = png.stb.abrir(data) orelse return null;
        defer decoded.deinit();
        const tex = c.SDL_CreateTexture(renderer, c.SDL_PIXELFORMAT_RGBA32, c.SDL_TEXTUREACCESS_STATIC, @intCast(decoded.w), @intCast(decoded.h)) orelse return null;
        _ = c.SDL_UpdateTexture(tex, null, decoded.px.ptr, @intCast(decoded.w * 4));
        _ = c.SDL_SetTextureBlendMode(tex, c.SDL_BLENDMODE_BLEND);
        _ = c.SDL_SetTextureScaleMode(tex, c.SDL_SCALEMODE_LINEAR);
        return .{
            .tex = tex,
            .w = @floatFromInt(decoded.w),
            .h = @floatFromInt(decoded.h),
        };
    }

    fn enqueue(cache: *Cache, key: []u8, path: []const u8) void {
        if (!cache.started) {
            cache.started = true;
            cache.thread = c.SDL_CreateThread(worker, "lk-images", cache);
        }
        c.SDL_LockMutex(cache.lock);
        cache.jobs.append(cache.gpa, .{ .key = key, .path = cache.gpa.dupeSentinel(u8, path, 0) catch @panic("OOM") }) catch {};
        c.SDL_SignalCondition(cache.cond);
        c.SDL_UnlockMutex(cache.lock);
    }

    fn worker(data: ?*anyopaque) callconv(.c) c_int {
        const cache: *Cache = @ptrCast(@alignCast(data.?));
        while (true) {
            c.SDL_LockMutex(cache.lock);
            while (cache.jobs.items.len == 0 and !cache.stopping) c.SDL_WaitCondition(cache.cond, cache.lock);
            if (cache.stopping and cache.jobs.items.len == 0) {
                c.SDL_UnlockMutex(cache.lock);
                return 0;
            }
            const job = cache.jobs.orderedRemove(0);
            c.SDL_UnlockMutex(cache.lock);

            var w: c_int = 0;
            var h: c_int = 0;
            var comp: c_int = 0;
            var px: ?[*]u8 = null;
            var sz: usize = 0;
            if (c.SDL_LoadFile(job.path.ptr, &sz)) |raw| {
                defer c.SDL_free(raw);
                const bytes: [*]const u8 = @ptrCast(raw);
                px = stbiLoad(bytes, @intCast(sz), &w, &h, &comp, 4);
            }

            c.SDL_LockMutex(cache.lock);
            if (cache.map.get(job.key)) |img| {
                img.loading = false;
                if (px) |p| {
                    img.pending = p;
                    img.pw = w;
                    img.ph = h;
                    img.w = @floatFromInt(w);
                    img.h = @floatFromInt(h);
                } else img.failed = true;
            } else if (px) |p| {
                stbiFree(p);
            }
            c.SDL_UnlockMutex(cache.lock);
            cache.gpa.free(job.path);
            window.wake(cache.wake_code);
        }
    }

    fn upload(cache: *Cache, img: *Image, px: [*]u8) void {
        defer stbiFree(px);
        const tex = c.SDL_CreateTexture(cache.renderer, c.SDL_PIXELFORMAT_RGBA32, c.SDL_TEXTUREACCESS_STATIC, img.pw, img.ph);
        if (tex) |t| {
            _ = c.SDL_UpdateTexture(t, null, px, img.pw * 4);
            _ = c.SDL_SetTextureBlendMode(t, c.SDL_BLENDMODE_BLEND);
            _ = c.SDL_SetTextureScaleMode(t, c.SDL_SCALEMODE_LINEAR);
            img.tex = t;
        } else img.failed = true;
    }

    /// Solta uma imagem que não aparece há `ttl_ms` (uma por chamada para não prender o quadro).
    pub fn trim(cache: *Cache, now_ms: i64) void {
        c.SDL_LockMutex(cache.lock);
        defer c.SDL_UnlockMutex(cache.lock);
        var it = cache.map.iterator();
        while (it.next()) |e| {
            const img = e.value_ptr.*;
            if (img.loading or img.pending != null or now_ms - img.last_used < cache.ttl_ms) continue;
            if (img.tex) |t| c.SDL_DestroyTexture(t);
            const key = e.key_ptr.*;
            _ = cache.map.remove(key);
            cache.gpa.free(key);
            cache.gpa.destroy(img);
            return;
        }
    }
};

pub fn refOf(tex: *c.SDL_Texture) c.ImTextureRef {
    return .{ ._TexData = null, ._TexID = @intFromPtr(tex) };
}

extern fn stbi_load_from_memory(buffer: [*]const u8, len: c_int, x: *c_int, y: *c_int, comp: *c_int, req_comp: c_int) ?[*]u8;
extern fn stbi_image_free(p: ?*anyopaque) void;

fn stbiLoad(buf: [*]const u8, len: c_int, x: *c_int, y: *c_int, comp: *c_int, req: c_int) ?[*]u8 {
    return stbi_load_from_memory(buf, len, x, y, comp, req);
}

fn stbiFree(p: [*]u8) void {
    stbi_image_free(p);
}
