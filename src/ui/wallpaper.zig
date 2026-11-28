//! Papel de parede local (PNG, JPEG, GIF, BMP): decodificado via `stb_image` numa
//! thread à parte, com redimensionamento para a janela, desfoque em cache sobre a
//! cópia pequena e modo vidro automático (`wallpaper_fit.glass`) quando o tema não
//! declara um nó `wallpaper`. Parado, não pede nenhum quadro.
const std = @import("std");
const c = @import("c");
const kdl = @import("../theme/kdl.zig");
const d = @import("draw.zig");
const fx = @import("fx.zig");
const qa = @import("qa.zig");
const anim = @import("anim.zig");
const wf = @import("wallpaper_fit.zig");
const window = @import("../platform/window.zig");
const png = @import("../core/png_escrita.zig");

const alloc = std.heap.c_allocator;
const Rect = d.Rect;
const small_side: u32 = 512;

pub const Config = struct {
    /// Caminho da imagem no disco (vazio = sem papel de parede).
    path: []const u8 = "",
    /// Quanto escurecer além do mínimo do tema (0..0.9).
    dim: f32 = 0,
    /// Ajuste escolhido pelo usuário (null = segue o do tema).
    fit: ?wf.Fit = null,
    /// Código enviado para `lk.window.wake(wake_code)` quando o carregamento termina.
    wake_code: i32 = 0,
};

const Job = struct {
    refs: std.atomic.Value(u8) = .init(2),
    done: std.atomic.Value(u8) = .init(0),
    path: [:0]u8,
    cover_w: u32,
    cover_h: u32,
    wake_code: i32,
    px: []u8 = &.{},
    w: u32 = 0,
    h: u32 = 0,
    src_w: u32 = 0,
    src_h: u32 = 0,
    small: []u8 = &.{},
    small_w: u32 = 0,
    small_h: u32 = 0,

    fn release(j: *Job) void {
        if (j.refs.fetchSub(1, .acq_rel) != 1) return;
        if (j.px.len > 0) alloc.free(j.px);
        if (j.small.len > 0) alloc.free(j.small);
        alloc.free(j.path);
        alloc.destroy(j);
    }
};

fn downscale(src: []const u8, sw: u32, sh: u32, dst: []u8, dw: u32, dh: u32) void {
    for (0..dh) |y| {
        const sy: u32 = @intCast((y * sh) / dh);
        for (0..dw) |x| {
            const sx: u32 = @intCast((x * sw) / dw);
            dst[(y * dw + x) * 4 ..][0..4].* = src[(sy * sw + sx) * 4 ..][0..4].*;
        }
    }
}

fn work(arg: ?*anyopaque) callconv(.c) c_int {
    const j: *Job = @ptrCast(@alignCast(arg.?));
    const wake_code = j.wake_code;
    defer j.release();
    var sz: usize = 0;
    const raw = c.SDL_LoadFile(j.path.ptr, &sz) orelse {
        j.done.store(2, .release);
        window.wake(wake_code);
        return 0;
    };
    defer c.SDL_free(raw);
    const bytes: [*]const u8 = @ptrCast(raw);
    const decoded = png.stb.abrir(bytes[0..sz]) orelse {
        j.done.store(2, .release);
        window.wake(wake_code);
        return 0;
    };
    defer decoded.deinit();

    j.src_w = decoded.w;
    j.src_h = decoded.h;
    const scale = @min(1.0, @max(@as(f32, @floatFromInt(j.cover_w)) / @as(f32, @floatFromInt(decoded.w)), @as(f32, @floatFromInt(j.cover_h)) / @as(f32, @floatFromInt(decoded.h))));
    const dw: u32 = @intFromFloat(@max(@round(@as(f32, @floatFromInt(decoded.w)) * scale), 1));
    const dh: u32 = @intFromFloat(@max(@round(@as(f32, @floatFromInt(decoded.h)) * scale), 1));
    const px = alloc.alloc(u8, @as(usize, dw) * dh * 4) catch {
        j.done.store(2, .release);
        window.wake(wake_code);
        return 0;
    };
    if (dw == decoded.w and dh == decoded.h) {
        @memcpy(px, decoded.px);
    } else downscale(decoded.px, decoded.w, decoded.h, px, dw, dh);
    j.px = px;
    j.w = dw;
    j.h = dh;

    const sk = @min(1.0, @as(f32, @floatFromInt(small_side)) / @as(f32, @floatFromInt(@max(dw, dh))));
    const sw: u32 = @intFromFloat(@max(@round(@as(f32, @floatFromInt(dw)) * sk), 1));
    const sh: u32 = @intFromFloat(@max(@round(@as(f32, @floatFromInt(dh)) * sk), 1));
    if (alloc.alloc(u8, @as(usize, sw) * sh * 4)) |small| {
        downscale(px, dw, dh, small, sw, sh);
        j.small = small;
        j.small_w = sw;
        j.small_h = sh;
    } else |_| {}

    j.done.store(1, .release);
    window.wake(wake_code);
    return 0;
}

pub const State = struct {
    path: [512]u8 = undefined,
    path_len: usize = 0,
    tex: ?*c.SDL_Texture = null,
    tex_w: u32 = 0,
    tex_h: u32 = 0,
    src_w: u32 = 0,
    src_h: u32 = 0,
    cover_w: u32 = 0,
    cover_h: u32 = 0,
    small: []u8 = &.{},
    small_w: u32 = 0,
    small_h: u32 = 0,
    lum: [2]f32 = .{ 0, 1 },
    blur_tex: ?*c.SDL_Texture = null,
    blur_r: u32 = 0,
    job: ?*Job = null,
    failed: bool = false,
    grew_ms: i64 = 0,
    glass_key: u64 = 0,
    glass: wf.Glass = .{ .alpha = 1, .dim = 0 },

    fn pathNow(s: *const State) []const u8 {
        return s.path[0..s.path_len];
    }

    pub fn ready(s: *const State) bool {
        return s.tex != null;
    }

    pub fn deinit(s: *State) void {
        s.dropTextures();
        if (s.job) |j| j.release();
        s.job = null;
        s.path_len = 0;
        s.failed = false;
        s.grew_ms = 0;
        s.glass_key = 0;
    }

    fn dropTextures(s: *State) void {
        if (s.tex) |t| c.SDL_DestroyTexture(t);
        if (s.blur_tex) |t| c.SDL_DestroyTexture(t);
        s.tex = null;
        s.blur_tex = null;
        s.blur_r = 0;
        if (s.small.len > 0) alloc.free(s.small);
        s.small = &.{};
    }

    fn windowPx(ctx: *const d.Ctx) [2]u32 {
        const sc = ctx.io.*.DisplayFramebufferScale;
        return .{ @intFromFloat(@max(ctx.win.w * sc.x, 1)), @intFromFloat(@max(ctx.win.h * sc.y, 1)) };
    }

    fn startLoad(s: *State, ctx: *const d.Ctx, path: []const u8, wake_code: i32) void {
        if (path.len > s.path.len) {
            s.failed = true;
            return;
        }
        const win = windowPx(ctx);
        const j = alloc.create(Job) catch return;
        j.* = .{
            .path = alloc.dupeSentinel(u8, path, 0) catch {
                alloc.destroy(j);
                return;
            },
            .cover_w = wf.bound(win[0]),
            .cover_h = wf.bound(win[1]),
            .wake_code = wake_code,
        };
        const t = c.SDL_CreateThread(work, "lk-wallpaper", j) orelse {
            j.refs.store(1, .monotonic);
            j.release();
            s.failed = true;
            return;
        };
        c.SDL_DetachThread(t);
        if (s.job) |old| old.release();
        s.job = j;
        @memcpy(s.path[0..path.len], path);
        s.path_len = path.len;
    }

    fn collect(s: *State, ctx: *d.Ctx) void {
        const j = s.job orelse return;
        const st = j.done.load(.acquire);
        if (st == 0) return;
        s.job = null;
        defer j.release();
        if (st == 2) {
            if (s.tex == null) s.failed = true;
            s.cover_w = j.cover_w;
            s.cover_h = j.cover_h;
            return;
        }
        const ren = ctx.renderer orelse return;
        const tex = c.SDL_CreateTexture(ren, c.SDL_PIXELFORMAT_RGBA32, c.SDL_TEXTUREACCESS_STATIC, @intCast(j.w), @intCast(j.h)) orelse {
            if (s.tex == null) s.failed = true;
            return;
        };
        _ = c.SDL_SetTextureBlendMode(tex, c.SDL_BLENDMODE_BLEND);
        _ = c.SDL_UpdateTexture(tex, null, j.px.ptr, @intCast(j.w * 4));
        s.dropTextures();
        s.tex = tex;
        s.tex_w = j.w;
        s.tex_h = j.h;
        s.src_w = j.src_w;
        s.src_h = j.src_h;
        s.cover_w = j.cover_w;
        s.cover_h = j.cover_h;
        s.small = j.small;
        s.small_w = j.small_w;
        s.small_h = j.small_h;
        j.small = &.{};
        s.lum = if (s.small.len > 0) wf.lumRange(s.small) else .{ 0, 1 };
        s.failed = false;
        s.glass_key = 0;
    }

    /// Atualiza o carregamento do papel de parede conforme `cfg` e o tamanho da janela.
    pub fn frame(s: *State, ctx: *d.Ctx, cfg: Config) void {
        s.collect(ctx);
        if (cfg.path.len == 0) {
            if (s.path_len > 0 or s.tex != null or s.job != null) s.deinit();
            return;
        }
        if (!std.mem.eql(u8, cfg.path, s.pathNow())) {
            s.deinit();
            s.startLoad(ctx, cfg.path, cfg.wake_code);
            return;
        }
        if (s.failed or s.job != null or s.tex == null) return;
        const win = windowPx(ctx);
        if (wf.needsReload(.{ s.cover_w, s.cover_h }, win, .{ s.src_w, s.src_h }, .{ s.tex_w, s.tex_h })) {
            if (s.grew_ms == 0) s.grew_ms = ctx.now_ms;
            if (ctx.now_ms - s.grew_ms >= 300) {
                s.grew_ms = 0;
                s.startLoad(ctx, cfg.path, cfg.wake_code);
            } else anim.at(s.grew_ms + 300);
        } else s.grew_ms = 0;
    }

    fn blurred(s: *State, ctx: *const d.Ctx, blur: f32, shown_w: f32) ?*c.SDL_Texture {
        if (s.small.len == 0) return s.tex;
        const ren = ctx.renderer orelse return s.tex;
        const r: u32 = @intFromFloat(std.math.clamp(@round(blur * @as(f32, @floatFromInt(s.small_w)) / @max(shown_w, 1)), 1, 64));
        if (s.blur_tex != null and s.blur_r == r) return s.blur_tex;
        const px = alloc.dupe(u8, s.small) catch return s.tex;
        defer alloc.free(px);
        const tmp = alloc.alloc(u8, px.len) catch return s.tex;
        defer alloc.free(tmp);
        wf.blur(px, s.small_w, s.small_h, r, tmp);
        const tex = c.SDL_CreateTexture(ren, c.SDL_PIXELFORMAT_RGBA32, c.SDL_TEXTUREACCESS_STATIC, @intCast(s.small_w), @intCast(s.small_h)) orelse return s.tex;
        _ = c.SDL_SetTextureBlendMode(tex, c.SDL_BLENDMODE_BLEND);
        _ = c.SDL_UpdateTexture(tex, null, px.ptr, @intCast(s.small_w * 4));
        if (s.blur_tex) |old| c.SDL_DestroyTexture(old);
        s.blur_tex = tex;
        s.blur_r = r;
        return tex;
    }

    fn paint(s: *State, ctx: *d.Ctx, r: Rect, fit: wf.Fit, dim: f32, blur: f32, opacity: f32, radius: f32) void {
        const sc = ctx.io.*.DisplayFramebufferScale;
        const nat_w = @as(f32, @floatFromInt(s.src_w)) / @max(sc.x, 1);
        const nat_h = @as(f32, @floatFromInt(s.src_h)) / @max(sc.y, 1);
        const q = wf.place(fit, nat_w, nat_h, r.x, r.y, r.w, r.h);
        if (q.x1 <= q.x0 or q.y1 <= q.y0) return;
        const tex = (if (blur >= 0.5) s.blurred(ctx, blur, q.x1 - q.x0) else s.tex) orelse return;
        const ref = fx.refOf(tex);
        const col = d.Rgba.white.alpha(opacity).u();
        c.ImDrawList_AddImageRounded(ctx.dl, ref, d.v(q.x0, q.y0), d.v(q.x1, q.y1), d.v(q.u0, q.v0), d.v(q.u1, q.v1), col, radius, 0);
        const bg = ctx.col(.bg);
        if (dim > 0.001) d.rect(ctx.dl, .{ .x = q.x0, .y = q.y0, .w = q.x1 - q.x0, .h = q.y1 - q.y0 }, .{ .r = bg.r, .g = bg.g, .b = bg.b, .a = dim * opacity }, radius);
    }

    /// Desenha um nó `wallpaper` do tema KDL em `r`.
    pub fn drawNode(s: *State, ctx: *d.Ctx, n: *const kdl.Node, r: Rect, cfg: Config) void {
        if (s.tex == null) {
            if (qa.on()) qa.mark(r, "wallpaper:vazio", .{});
            return;
        }
        if (qa.on()) qa.mark(r, "wallpaper:imagem", .{});
        const theme_fit = std.meta.stringToEnum(wf.Fit, d.pstr(n, "fit", "cover")) orelse .cover;
        const fit = cfg.fit orelse theme_fit;
        const dim = @max(std.math.clamp(d.pnum(n, "dim", 0), 0, 1), std.math.clamp(cfg.dim, 0, 0.9));
        const blur = std.math.clamp(d.pnum(n, "blur", 0), 0, 64);
        const opacity = std.math.clamp(d.pnum(n, "opacity", 1), 0, 1);
        s.paint(ctx, r, fit, dim, blur, opacity, d.pnum(n, "radius", 0));
    }

    /// Tema sem nó `wallpaper`: desenha atrás do layout e devolve o alfa de vidro dos painéis.
    pub fn behind(s: *State, ctx: *d.Ctx, r: Rect, cfg: Config) ?f32 {
        if (s.tex == null or themeDeclares(ctx)) return null;
        const dim_u = std.math.clamp(cfg.dim, 0, 0.9);
        const g = s.glassFor(ctx, dim_u);
        if (qa.on()) qa.mark(r, "wallpaper:atras", .{});
        const bg = ctx.col(.bg);
        d.rect(ctx.dl, r, .{ .r = bg.r, .g = bg.g, .b = bg.b }, 0);
        s.paint(ctx, r, cfg.fit orelse .cover, g.dim, 0, 1, 0);
        return g.alpha;
    }

    fn glassFor(s: *State, ctx: *const d.Ctx, user_dim: f32) wf.Glass {
        const toks = [_]d.Rgba{ ctx.col(.bg), ctx.col(.sidebar), ctx.col(.surface), ctx.col(.text), ctx.col(.muted) };
        var h = std.hash.Wyhash.init(0x6a55);
        h.update(std.mem.sliceAsBytes(&toks));
        h.update(std.mem.asBytes(&user_dim));
        h.update(std.mem.sliceAsBytes(&s.lum));
        const key = h.final() | 1;
        if (key != s.glass_key) {
            s.glass_key = key;
            s.glass = wf.glass(toks[0..3], toks[0], toks[3], toks[4], user_dim, s.lum);
        }
        return s.glass;
    }
};

fn declares(n: *const kdl.Node) bool {
    if (std.mem.eql(u8, n.name, "wallpaper")) return true;
    for (n.children) |*ch| if (declares(ch)) return true;
    return false;
}

pub fn themeDeclares(ctx: *const d.Ctx) bool {
    const root = ctx.th.layout orelse return false;
    return declares(root);
}

/// Multiplica o alfa dos vértices de `start` em diante por `k` (efeito vidro sobre o fundo).
pub fn glassVerts(dl: *c.ImDrawList, start: c_int, k: f32) void {
    const vb = &dl.*.VtxBuffer;
    if (start >= vb.Size or k >= 0.999) return;
    for (vb.Data[@intCast(start)..@intCast(vb.Size)]) |*p| {
        const a: f32 = @floatFromInt((p.col >> 24) & 0xff);
        p.col = (p.col & 0x00ff_ffff) | (@as(u32, @intFromFloat(a * k + 0.5)) << 24);
    }
}
