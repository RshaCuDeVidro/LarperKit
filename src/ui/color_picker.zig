//! Seletor de cor HSV desenhado à mão: quadrado saturação/brilho, barra de matiz,
//! barra de transparência opcional com xadrez, entrada hexadecimal e amostras de
//! cores recentes. Parado, não pede nenhum quadro.
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const anim = @import("anim.zig");
const qa = @import("qa.zig");
const ids = @import("ids.zig");
const hsv_mod = @import("../core/hsv.zig");

const Rect = d.Rect;
const Rgba = d.Rgba;

pub const Hsv = hsv_mod.Hsv;

pub const Opts = struct {
    show_alpha: bool = true,
    show_hex: bool = true,
    show_recents: bool = true,
    /// Cor de fundo atrás do quadrado SV para arredondar os cantos suavemente.
    bg: ?Rgba = null,
};

pub const State = struct {
    hsv: Hsv = .{ .h = 0, .s = 1, .v = 1 },
    alpha: f32 = 1,
    synced: bool = false,
    last_packed: u32 = 0,
    dragging: u8 = 0,
    hex_buf: [12]u8 = @splat(0),
    hex_active: bool = false,
    recents: [10]Rgba = undefined,
    n_recent: usize = 0,

    pub fn sync(s: *State, col: Rgba) void {
        const x = hsv_mod.toHsv(col);
        if (x.s > 0.001 and x.v > 0.001) s.hsv.h = x.h;
        if (x.v > 0.001) s.hsv.s = x.s;
        s.hsv.v = x.v;
        s.alpha = col.a;
        s.synced = true;
        s.last_packed = hsv_mod.packed32(col);
    }

    pub fn pushRecent(s: *State, col: Rgba) void {
        const q = hsv_mod.quantize(col);
        var i: usize = 0;
        while (i < s.n_recent) : (i += 1) if (hsv_mod.packed32(s.recents[i]) == hsv_mod.packed32(q)) break;
        if (i == s.n_recent) {
            if (s.n_recent < s.recents.len) s.n_recent += 1;
            i = s.n_recent - 1;
        }
        while (i > 0) : (i -= 1) s.recents[i] = s.recents[i - 1];
        s.recents[0] = q;
    }
};

/// Altura recomendada para desenhar o seletor na largura `w`.
pub fn preferredHeight(w: f32, opts: Opts) f32 {
    const sv_h = @max(80, w * 0.62);
    var h: f32 = sv_h + 12 + 14; // SV + gap + hue
    if (opts.show_alpha) h += 10 + 14;
    if (opts.show_hex) h += 12 + 32;
    if (opts.show_recents) h += 12 + 24;
    return h;
}

/// Xadrez atrás de cores translúcidas.
pub fn checker(dl: *c.ImDrawList, r: Rect, radius: f32) void {
    d.rect(dl, r, Rgba.hex(0xd8d8de), radius);
    const cell: f32 = 5;
    var y = r.y;
    var row: u32 = 0;
    while (y < r.bottom() - 0.5) : ({
        y += cell;
        row += 1;
    }) {
        var x = r.x + (if (row % 2 == 0) @as(f32, 0) else cell);
        while (x < r.right() - 0.5) : (x += cell * 2) {
            const w = @min(cell, r.right() - x);
            const h = @min(cell, r.bottom() - y);
            const cx = x + w / 2;
            const cy = y + h / 2;
            const dx = @max(@max(r.x + radius - cx, cx - (r.right() - radius)), 0);
            const dy = @max(@max(r.y + radius - cy, cy - (r.bottom() - radius)), 0);
            if (dx * dx + dy * dy > radius * radius * 0.7) continue;
            d.rect(dl, .{ .x = x, .y = y, .w = w, .h = h }, Rgba.hex(0x9a9aa6), 0);
        }
    }
}

/// Amostra de cor com xadrez para transparência e borda sutil.
pub fn swatch(ctx: *const d.Ctx, dl: *c.ImDrawList, r: Rect, col: Rgba, radius: f32) void {
    if (col.a < 0.995) {
        checker(dl, r, radius);
        d.rectFlags(dl, .{ .x = r.x, .y = r.y, .w = r.w, .h = r.h * 0.42 }, col.alpha(1 / @max(col.a, 0.001)), radius, c.ImDrawFlags_RoundTop);
        d.rectFlags(dl, .{ .x = r.x, .y = r.y + r.h * 0.42, .w = r.w, .h = r.h * 0.58 }, col, radius, c.ImDrawFlags_RoundBottom);
    } else d.rect(dl, r, col, radius);
    d.border(dl, r, ctx.col(.text).alpha(0.16), radius, 1);
}

fn fillet(dl: *c.ImDrawList, corner: c.ImVec2, center: c.ImVec2, radius: f32, a0: f32, col: Rgba) void {
    var pts: [11]c.ImVec2 = undefined;
    pts[0] = corner;
    for (0..10) |i| {
        const t = a0 + (std.math.pi / 2.0) * @as(f32, @floatFromInt(i)) / 9.0;
        pts[i + 1] = d.v(center.x + @cos(t) * radius, center.y + @sin(t) * radius);
    }
    c.ImDrawList_AddConvexPolyFilled(dl, &pts, 11, col.u(), 0);
}

fn knob(ctx: *const d.Ctx, dl: *c.ImDrawList, x: f32, y: f32, rad: f32, col: Rgba, k: f32) void {
    const rr = rad * (1 + 0.18 * k);
    d.circle(dl, x, y + 1.5, rr + 2.5, ctx.col(.shadow).alpha(0.5));
    d.circle(dl, x, y, rr + 2, Rgba.white);
    d.circle(dl, x, y, rr - 0.5, col.alpha(1));
    d.ring(dl, x, y, rr + 2, Rgba.black.alpha(0.25), 1);
}

fn animated(id_val: u32, target: f32, jump: bool) f32 {
    if (jump) {
        anim.set(id_val, target);
        return target;
    }
    return anim.to(id_val, target, 26);
}

/// Desenha o seletor dentro de `r`, editando `value` ao vivo. Devolve true quando `value` mudou.
pub fn draw(s: *State, ctx: *d.Ctx, dl: *c.ImDrawList, scope: usize, r: Rect, value: *Rgba, opts: Opts) bool {
    const cur_packed = hsv_mod.packed32(value.*);
    if (!s.synced or (s.dragging == 0 and !s.hex_active and cur_packed != s.last_packed)) {
        s.sync(value.*);
    }

    const bg = opts.bg orelse ctx.col(.overlay);
    const bar_h: f32 = 14;
    const sv_h = @max(80, r.w * 0.62);
    var y = r.y;
    var changed = false;

    // 1. Quadrado Saturação/Brilho.
    const sv: Rect = .{ .x = r.x, .y = y, .w = r.w, .h = sv_h };
    const hue = hsv_mod.hueColor(s.hsv.h);
    d.hramp(dl, sv, Rgba.white, hue);
    d.vramp(dl, sv, Rgba.black.alpha(0), Rgba.black);
    const rad: f32 = 8;
    fillet(dl, d.v(sv.x, sv.y), d.v(sv.x + rad, sv.y + rad), rad, std.math.pi, bg);
    fillet(dl, d.v(sv.right(), sv.y), d.v(sv.right() - rad, sv.y + rad), rad, std.math.pi * 1.5, bg);
    fillet(dl, d.v(sv.right(), sv.bottom()), d.v(sv.right() - rad, sv.bottom() - rad), rad, 0, bg);
    fillet(dl, d.v(sv.x, sv.bottom()), d.v(sv.x + rad, sv.bottom() - rad), rad, std.math.pi * 0.5, bg);
    d.border(dl, sv, ctx.col(.text).alpha(0.14), rad, 1);
    const svh = d.hit(ctx, ids.sub(scope, 1), sv);
    if (qa.on()) qa.mark(sv, "color-picker:sv", .{});
    if (svh.held) {
        s.hsv.s = std.math.clamp((ctx.mouse.x - sv.x) / @max(sv.w, 1), 0, 1);
        s.hsv.v = 1 - std.math.clamp((ctx.mouse.y - sv.y) / @max(sv.h, 1), 0, 1);
        changed = true;
        s.dragging = 1;
    }
    const kx = animated(anim.id("cp-kx", scope), sv.x + s.hsv.s * sv.w, s.dragging == 1);
    const ky = animated(anim.id("cp-ky", scope), sv.y + (1 - s.hsv.v) * sv.h, s.dragging == 1);
    const sk = anim.to(anim.id("cp-sk", scope), if (svh.hovered or svh.held) 1 else 0, 18);
    knob(ctx, dl, kx, ky, 7, hsv_mod.fromHsv(s.hsv), sk);
    y += sv_h + 12;

    // 2. Barra de matiz (Hue).
    const hb: Rect = .{ .x = r.x, .y = y, .w = r.w, .h = bar_h };
    {
        const cap = hb.h / 2;
        const inner: Rect = .{ .x = hb.x + cap, .y = hb.y, .w = @max(1, hb.w - cap * 2), .h = hb.h };
        for (0..6) |i| {
            const f0 = @as(f32, @floatFromInt(i)) / 6;
            const f1 = @as(f32, @floatFromInt(i + 1)) / 6;
            d.hramp(dl, .{ .x = inner.x + inner.w * f0, .y = inner.y, .w = inner.w / 6 + 0.5, .h = inner.h }, hsv_mod.hueColor(f0), hsv_mod.hueColor(f1));
        }
        d.circle(dl, hb.x + cap, hb.y + cap, cap, hsv_mod.hueColor(0));
        d.circle(dl, hb.right() - cap, hb.y + cap, cap, hsv_mod.hueColor(0));
        const hh = d.hit(ctx, ids.sub(scope, 2), hb.inset(0, -4));
        if (qa.on()) qa.mark(hb, "color-picker:hue", .{});
        if (hh.held) {
            s.hsv.h = std.math.clamp((ctx.mouse.x - inner.x) / inner.w, 0, 0.9999);
            if (s.hsv.s < 0.02) s.hsv.s = 1;
            if (s.hsv.v < 0.02) s.hsv.v = 1;
            changed = true;
            s.dragging = 2;
        }
        const hx = animated(anim.id("cp-hx", scope), inner.x + s.hsv.h * inner.w, s.dragging == 2);
        const hk = anim.to(anim.id("cp-hk", scope), if (hh.hovered or hh.held) 1 else 0, 18);
        knob(ctx, dl, hx, hb.y + cap, cap * 0.95, hsv_mod.hueColor(s.hsv.h), hk);
    }
    y += bar_h + 10;

    // 3. Barra de transparência (opcional).
    if (opts.show_alpha) {
        const ab: Rect = .{ .x = r.x, .y = y, .w = r.w, .h = bar_h };
        const cap = ab.h / 2;
        const inner: Rect = .{ .x = ab.x + cap, .y = ab.y, .w = @max(1, ab.w - cap * 2), .h = ab.h };
        checker(dl, ab, cap);
        const opaque_col = hsv_mod.fromHsv(s.hsv);
        d.hramp(dl, inner, opaque_col.alpha(0), opaque_col);
        d.circle(dl, ab.right() - cap, ab.y + cap, cap, opaque_col);
        d.border(dl, ab, ctx.col(.text).alpha(0.14), cap, 1);
        const ah = d.hit(ctx, ids.sub(scope, 3), ab.inset(0, -4));
        if (qa.on()) qa.mark(ab, "color-picker:alpha", .{});
        if (ah.held) {
            s.alpha = std.math.clamp((ctx.mouse.x - inner.x) / inner.w, 0, 1);
            changed = true;
            s.dragging = 3;
        }
        const ax = animated(anim.id("cp-ax", scope), inner.x + s.alpha * inner.w, s.dragging == 3);
        const ak = anim.to(anim.id("cp-ak", scope), if (ah.hovered or ah.held) 1 else 0, 18);
        knob(ctx, dl, ax, ab.y + cap, cap * 0.95, opaque_col.alpha(@max(s.alpha, 0.15)), ak);
        y += bar_h + 12;
    }

    const cur = hsv_mod.quantize(hsv_mod.fromHsv(s.hsv).alpha(if (opts.show_alpha) s.alpha else 1));

    // 4. Entrada Hex + porcentagem de opacidade.
    if (opts.show_hex) {
        const pct_w: f32 = if (opts.show_alpha) 56 else 0;
        const box: Rect = .{ .x = r.x, .y = y, .w = @max(60, r.w - (if (opts.show_alpha) pct_w + 8 else 0)), .h = 32 };
        d.rect(dl, box, ctx.col(.bg).alpha(0.75), 8);
        d.border(dl, box, if (s.hex_active) ctx.col(.accent).alpha(0.8) else ctx.col(.border), 8, if (s.hex_active) 1.5 else 1);
        d.text(dl, ctx.mono.get(.bold), 14, box.x + 10, d.centerY(box, 14), ctx.col(.accent), "#");
        if (!s.hex_active) {
            @memset(&s.hex_buf, 0);
            var tb: [16]u8 = undefined;
            const hs = hsv_mod.hexOf(cur, &tb);
            @memcpy(s.hex_buf[0..hs.len], hs);
        }
        c.ImGui_SetCursorScreenPos(d.v(box.x + 22, box.y + (box.h - 16) / 2));
        c.ImGui_SetNextItemWidth(@max(30, box.w - 30));
        c.ImGui_PushIDInt(@truncate(@as(isize, @bitCast(ids.sub(scope, 4)))));
        c.ImGui_PushStyleColorImVec4(c.ImGuiCol_FrameBg, .{ .x = 0, .y = 0, .z = 0, .w = 0 });
        c.ImGui_PushStyleColorImVec4(c.ImGuiCol_Text, .{ .x = ctx.col(.text).r, .y = ctx.col(.text).g, .z = ctx.col(.text).b, .w = ctx.col(.text).a });
        _ = c.ImGui_InputTextEx("##hex", &s.hex_buf, if (opts.show_alpha) 9 else 7, c.ImGuiInputTextFlags_CharsHexadecimal | c.ImGuiInputTextFlags_AutoSelectAll, null, null);
        const edited = c.ImGui_IsItemEdited();
        s.hex_active = c.ImGui_IsItemActive();
        const done = c.ImGui_IsItemDeactivatedAfterEdit();
        c.ImGui_PopStyleColorEx(2);
        c.ImGui_PopID();
        if (edited) if (hsv_mod.parseHex(std.mem.sliceTo(&s.hex_buf, 0))) |col| {
            s.sync(col);
            changed = true;
        };
        if (done) s.pushRecent(hsv_mod.quantize(hsv_mod.fromHsv(s.hsv).alpha(s.alpha)));
        if (opts.show_alpha) {
            const pct: Rect = .{ .x = box.right() + 8, .y = y, .w = pct_w, .h = box.h };
            d.rect(dl, pct, ctx.col(.hover), 8);
            var pb: [16]u8 = undefined;
            const ps = std.fmt.bufPrint(&pb, "{d}%", .{@as(u32, @intFromFloat(@round(s.alpha * 100)))}) catch "";
            const pf = ctx.mono.get(.regular);
            d.text(dl, pf, 12.5, pct.x + (pct.w - d.width(pf, 12.5, ps)) / 2, d.centerY(pct, 12.5), ctx.col(.muted), ps);
        }
        y += 32 + 12;
    }

    // 5. Cores recentes.
    if (opts.show_recents and s.n_recent > 0) {
        const dot_r: f32 = 9;
        const step_x: f32 = 24;
        for (s.recents[0..s.n_recent], 0..) |rc, i| {
            const cx = r.x + dot_r + @as(f32, @floatFromInt(i)) * step_x;
            const cy = y + dot_r + 2;
            if (cx + dot_r > r.right()) break;
            const rr_box: Rect = .{ .x = cx - dot_r, .y = cy - dot_r, .w = dot_r * 2, .h = dot_r * 2 };
            const hh = d.hit(ctx, ids.sub(scope, 10 + i), rr_box);
            const hk = anim.to(anim.id("cp-rec", scope +% i), if (hh.hovered) 1 else 0, 18);
            const rr = dot_r * (1 + 0.14 * hk);
            if (rc.a < 0.995) checker(dl, .{ .x = cx - rr, .y = cy - rr, .w = rr * 2, .h = rr * 2 }, rr);
            d.circle(dl, cx, cy, rr, rc);
            d.ring(dl, cx, cy, rr, ctx.col(.text).alpha(0.2 + 0.3 * hk), 1);
            if (hh.clicked) {
                s.sync(rc);
                s.pushRecent(rc);
                changed = true;
            }
        }
    }

    if (changed) {
        value.* = hsv_mod.quantize(hsv_mod.fromHsv(s.hsv).alpha(if (opts.show_alpha) s.alpha else 1));
        s.last_packed = hsv_mod.packed32(value.*);
    }
    if (s.dragging != 0 and !c.ImGui_IsMouseDown(0)) {
        s.dragging = 0;
        s.pushRecent(value.*);
    }
    return changed;
}
