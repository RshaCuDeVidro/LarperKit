//! Avisos ("toasts") que deslizam no canto inferior direito com mola, barra de
//! tempo restante e deduplicação automática; mais efeito opcional de confete nas
//! cores do tema. Parado (sem avisos nem partículas ativas), não pede nenhum quadro.
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const anim = @import("anim.zig");
const qa = @import("qa.zig");

pub const Kind = enum { info, success, danger };

const Toast = struct {
    kind: Kind = .info,
    msg: [160]u8 = undefined,
    len: usize = 0,
    born: i64 = 0,
    y: f32 = -1,
    live: bool = false,
};

const Particle = struct {
    x: f32,
    y: f32,
    vx: f32,
    vy: f32,
    rot: f32,
    vr: f32,
    life: f32,
    col: d.Rgba,
    size: f32,
    shape: u8,
};

pub const State = struct {
    items: [6]Toast = @splat(.{}),
    parts: [220]Particle = undefined,
    nparts: usize = 0,
    rng: u32 = 0x9e3779b9,
    /// Tempo (ms) que cada aviso fica visível antes de desbotar.
    duration_ms: i64 = 3200,

    /// Empilha um aviso. Se o mesmo texto já estiver na tela, apenas renova o prazo.
    pub fn push(s: *State, now_ms: i64, kind: Kind, msg: []const u8) void {
        const clamped = msg[0..@min(msg.len, 160)];
        for (&s.items) |*t| if (t.live and std.mem.eql(u8, t.msg[0..t.len], clamped)) {
            t.kind = kind;
            t.born = now_ms;
            return;
        };
        var slot: *Toast = &s.items[0];
        for (&s.items) |*t| {
            if (!t.live) {
                slot = t;
                break;
            }
            if (t.born < slot.born) slot = t;
        }
        slot.* = .{ .kind = kind, .born = now_ms, .live = true };
        slot.len = clamped.len;
        @memcpy(slot.msg[0..slot.len], clamped);
    }

    pub fn clear(s: *State) void {
        for (&s.items) |*t| t.live = false;
        s.nparts = 0;
    }

    pub fn anyActive(s: *const State) bool {
        if (s.nparts > 0) return true;
        for (s.items) |t| if (t.live) return true;
        return false;
    }

    fn rand(s: *State) f32 {
        s.rng ^= s.rng << 13;
        s.rng ^= s.rng >> 17;
        s.rng ^= s.rng << 5;
        return @as(f32, @floatFromInt(s.rng & 0xffff)) / 65535.0;
    }

    /// Explosão de confete em (x, y) usando as cores de `cols`.
    pub fn confetti(s: *State, x: f32, y: f32, cols: []const d.Rgba, n: usize, power: f32) void {
        if (cols.len == 0) return;
        var i: usize = 0;
        while (i < n and s.nparts < s.parts.len) : (i += 1) {
            const ang = s.rand() * std.math.tau;
            const sp = (120 + s.rand() * 380) * power;
            s.parts[s.nparts] = .{
                .x = x,
                .y = y,
                .vx = @cos(ang) * sp,
                .vy = @sin(ang) * sp - 260 * power,
                .rot = s.rand() * std.math.tau,
                .vr = (s.rand() - 0.5) * 18,
                .life = 1.2 + s.rand() * 0.9,
                .col = cols[i % cols.len],
                .size = 3 + s.rand() * 4,
                .shape = @intCast(i % 3),
            };
            s.nparts += 1;
        }
    }
};

fn drawBadge(dl: *c.ImDrawList, kind: Kind, cx: f32, cy: f32, col: d.Rgba) void {
    switch (kind) {
        .info => {
            d.ring(dl, cx, cy, 7, col, 1.6);
            d.circle(dl, cx, cy - 2.6, 1.1, col);
            d.line(dl, cx, cy - 0.3, cx, cy + 3.4, col, 1.6);
        },
        .success => {
            d.ring(dl, cx, cy, 7, col, 1.6);
            d.line(dl, cx - 3.2, cy + 0.2, cx - 0.8, cy + 2.8, col, 1.8);
            d.line(dl, cx - 0.8, cy + 2.8, cx + 3.6, cy - 2.4, col, 1.8);
        },
        .danger => {
            const pts = [3]c.ImVec2{ d.v(cx, cy - 6.5), d.v(cx + 6.5, cy + 5.5), d.v(cx - 6.5, cy + 5.5) };
            c.ImDrawList_AddPolyline(dl, &pts, 3, col.u(), 1.6, c.ImDrawFlags_Closed);
            d.line(dl, cx, cy - 2.2, cx, cy + 1.4, col, 1.6);
            d.circle(dl, cx, cy + 3.4, 1.0, col);
        },
    }
}

pub fn draw(s: *State, ctx: *d.Ctx) void {
    const dl = ctx.fg;
    const dt = anim.dt;

    if (s.nparts > 0) {
        var i: usize = 0;
        while (i < s.nparts) {
            const p = &s.parts[i];
            p.vy += 900 * dt;
            p.vx *= 1 - 1.2 * dt;
            p.x += p.vx * dt;
            p.y += p.vy * dt;
            p.rot += p.vr * dt;
            p.life -= dt;
            if (p.life <= 0 or p.y > ctx.win.bottom() + 40) {
                s.parts[i] = s.parts[s.nparts - 1];
                s.nparts -= 1;
                continue;
            }
            const a = std.math.clamp(p.life * 1.5, 0, 1);
            const col = p.col.alpha(a);
            const cs = @cos(p.rot);
            const sn = @sin(p.rot);
            switch (p.shape) {
                0 => {
                    const hw = p.size * @abs(cs) + 0.6;
                    const hh = p.size * 0.55;
                    const pts = [4]c.ImVec2{
                        d.v(p.x - hw * cs + hh * sn, p.y - hw * sn - hh * cs),
                        d.v(p.x + hw * cs + hh * sn, p.y + hw * sn - hh * cs),
                        d.v(p.x + hw * cs - hh * sn, p.y + hw * sn + hh * cs),
                        d.v(p.x - hw * cs - hh * sn, p.y - hw * sn + hh * cs),
                    };
                    c.ImDrawList_AddConvexPolyFilled(dl, &pts, 4, col.u(), 0);
                },
                1 => d.circle(dl, p.x, p.y, p.size * 0.55, col),
                else => {
                    const r = p.size * 0.8;
                    const pts = [3]c.ImVec2{
                        d.v(p.x + r * cs, p.y + r * sn),
                        d.v(p.x + r * @cos(p.rot + 2.1), p.y + r * @sin(p.rot + 2.1)),
                        d.v(p.x + r * @cos(p.rot + 4.2), p.y + r * @sin(p.rot + 4.2)),
                    };
                    c.ImDrawList_AddConvexPolyFilled(dl, &pts, 3, col.u(), 0);
                },
            }
            i += 1;
        }
        if (s.nparts > 0) anim.active = true;
    }

    const now = ctx.now_ms;
    const life = s.duration_ms;
    var order: [6]usize = .{ 0, 1, 2, 3, 4, 5 };
    std.mem.sort(usize, &order, s, struct {
        fn lt(st: *State, a: usize, b: usize) bool {
            return st.items[a].born > st.items[b].born;
        }
    }.lt);

    const fs: f32 = 14;
    const font = ctx.ui.get(.medium);
    var y = ctx.win.bottom() - 24;
    for (order) |idx| {
        const t = &s.items[idx];
        if (!t.live) continue;
        const age = now - t.born;
        if (age > life + 400) {
            t.live = false;
            continue;
        }
        const msg = t.msg[0..t.len];
        const max_w = @max(120, ctx.win.w - 40);
        const tw = @min(d.width(font, fs, msg), max_w - fs * 4.2);
        const h = fs * 2.6;
        const w = tw + fs * 4.2;
        if (t.y < 0) t.y = y + 30;
        t.y = anim.step(t.y, y - h, 14);

        const enter = if (anim.instant) @as(f32, 1) else d.easeOutBack(@as(f32, @floatFromInt(@max(age, 0))) / 380);
        const leave = if (age <= life) @as(f32, 1) else 1 - std.math.clamp(@as(f32, @floatFromInt(age - life)) / 400, 0, 1);
        const x = ctx.win.right() - w - 20 + (1 - enter) * (w + 40);
        const r: d.Rect = .{ .x = x, .y = t.y, .w = w, .h = h };
        const accent = switch (t.kind) {
            .info => ctx.col(.accent),
            .success => ctx.col(.online),
            .danger => ctx.col(.danger),
        };
        if (qa.on()) qa.markTop(r, "toast:{s}", .{msg});
        d.shadow(dl, r, 10, 14, ctx.col(.shadow).alpha(leave));
        d.rect(dl, r, ctx.col(.overlay).alpha(leave), 10);
        d.rect(dl, r, accent.alpha(0.08 * leave), 10);
        d.border(dl, r, accent.alpha(0.35 * leave), 10, 1);
        drawBadge(dl, t.kind, r.x + fs * 1.4, r.y + r.h / 2, accent.alpha(leave));
        _ = d.textClipped(dl, font, fs, r.x + fs * 2.6, d.centerY(r, fs), ctx.col(.text).alpha(leave), msg, tw);
        const left = 1 - std.math.clamp(@as(f32, @floatFromInt(@max(age, 0))) / @as(f32, @floatFromInt(@max(life, 1))), 0, 1);
        d.rect(dl, .{ .x = r.x + 10, .y = r.bottom() - 3, .w = (r.w - 20) * left, .h = 2 }, accent.alpha(0.5 * leave), 1);
        y = t.y - 8;
        anim.active = true;
    }
}
