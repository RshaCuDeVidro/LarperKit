//! Faixa de abas animada: indicador que desliza até a aba ativa, ponto de edição
//! não salva, botão × no hover, clique do meio para fechar, abas que crescem ao
//! abrir e encolhem como fantasma ao fechar, e rolagem horizontal com desbotado
//! nas pontas (`core/tabstrip.zig`). Assentada, não pede nenhum quadro.
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const anim = @import("anim.zig");
const qa = @import("qa.zig");
const ids = @import("ids.zig");
const tabstrip = @import("../core/tabstrip.zig");

const Rect = d.Rect;

pub const Tab = struct {
    /// Identidade estável da aba (usada para animar abertura/fechamento e indicador).
    uid: u64,
    label: []const u8,
    dirty: bool = false,
    closable: bool = true,
};

pub const Indicator = enum { pill, underline };

pub const Opts = struct {
    indicator: Indicator = .pill,
    radius: f32 = 8,
    gap: f32 = 4,
    min_w: f32 = 110,
    max_w: f32 = 190,
};

pub const Result = struct {
    selected: ?usize = null,
    closed: ?usize = null,
    right_clicked: ?usize = null,
};

const Slot = struct {
    uid: u64 = 0,
    w: f32 = 0,
    seen: u32 = 0,
    ghost: bool = false,
    ghost_w: f32 = 1,
    after: u64 = 0,
    name: [96]u8 = undefined,
    name_len: usize = 0,
};

const Entry = struct { s: *Slot, tab: ?usize };

pub const State = struct {
    slots: [128]Slot = @splat(.{}),
    nslots: usize = 0,
    frame_no: u32 = 0,
    started: bool = false,
    ind_x: f32 = -1,
    ind_w: f32 = 0,
    scroll: f32 = 0,
    scroll_target: f32 = 0,
    seen_active: u64 = 0,
    seen_count: usize = 0,
    close_press: ?u64 = null,
    /// Retângulo da aba ativa no último quadro (útil para abrir menus ou renomear embaixo dela).
    active_rect: ?Rect = null,

    fn slotOf(st: *State, uid: u64) ?*Slot {
        for (st.slots[0..st.nslots]) |*s| if (s.uid == uid) return s;
        return null;
    }

    fn newSlot(st: *State, uid: u64, w: f32) *Slot {
        if (st.nslots == st.slots.len) {
            var i: usize = 0;
            while (i < st.nslots and !st.slots[i].ghost) i += 1;
            if (i == st.nslots) i = 0;
            st.slots[i] = st.slots[st.nslots - 1];
            st.nslots -= 1;
        }
        st.slots[st.nslots] = .{ .uid = uid, .w = w };
        st.nslots += 1;
        return &st.slots[st.nslots - 1];
    }

    fn emitAfter(st: *State, uid: u64, out: []Entry, n: *usize, done: []bool, depth: u8) void {
        if (depth > 32) return;
        for (st.slots[0..st.nslots], 0..) |*s, i| {
            if (!s.ghost or done[i] or s.after != uid) continue;
            if (n.* == out.len) return;
            done[i] = true;
            out[n.*] = .{ .s = s, .tab = null };
            n.* += 1;
            st.emitAfter(s.uid, out, n, done, depth + 1);
        }
    }

    fn buildOrder(st: *State, items: []const Tab, order: []Entry) usize {
        var no: usize = 0;
        var done: [128]bool = @splat(false);
        st.emitAfter(0, order, &no, &done, 0);
        for (items, 0..) |t, i| {
            if (no == order.len) break;
            const s = st.slotOf(t.uid) orelse continue;
            order[no] = .{ .s = s, .tab = i };
            no += 1;
            st.emitAfter(t.uid, order, &no, &done, 0);
        }
        for (st.slots[0..st.nslots], 0..) |*s, i| if (s.ghost and !done[i] and no < order.len) {
            order[no] = .{ .s = s, .tab = null };
            no += 1;
        };
        return no;
    }
};

fn drawCloseX(dl: *c.ImDrawList, r: Rect, col: d.Rgba) void {
    const cx = r.x + r.w / 2;
    const cy = r.y + r.h / 2;
    const e: f32 = 3.5;
    d.line(dl, cx - e, cy - e, cx + e, cy + e, col, 1.5);
    d.line(dl, cx + e, cy - e, cx - e, cy + e, col, 1.5);
}

pub fn draw(st: *State, ctx: *d.Ctx, dl: *c.ImDrawList, strip: Rect, items: []const Tab, active: usize, opts: Opts) Result {
    var out: Result = .{};
    st.frame_no +%= 1;
    const fs: f32 = 13.5;
    const pad: f32 = 4;
    const n = items.len;
    const tw = tabstrip.tabWidth(n, strip.w, opts.min_w, opts.max_w);

    var prev: u64 = 0;
    for (items) |t| {
        const s = st.slotOf(t.uid) orelse st.newSlot(t.uid, if (st.started) 0 else tw);
        s.seen = st.frame_no;
        s.ghost = false;
        s.after = prev;
        s.name_len = @min(t.label.len, s.name.len);
        @memcpy(s.name[0..s.name_len], t.label[0..s.name_len]);
        prev = t.uid;
    }
    for (st.slots[0..st.nslots]) |*s| if (s.seen != st.frame_no and !s.ghost) {
        s.ghost = true;
        s.ghost_w = @max(s.w, 1);
    };
    st.started = true;

    var order: [160]Entry = undefined;
    var no = st.buildOrder(items, &order);
    for (order[0..no]) |e| e.s.w = anim.step(e.s.w, if (e.tab == null) 0 else tw, 22);
    {
        var i: usize = 0;
        while (i < st.nslots) {
            if (st.slots[i].ghost and st.slots[i].w < 0.5) {
                st.slots[i] = st.slots[st.nslots - 1];
                st.nslots -= 1;
            } else i += 1;
        }
    }
    no = st.buildOrder(items, &order);
    var content: f32 = 0;
    for (order[0..no]) |e| content += e.s.w;

    const target_content = tw * @as(f32, @floatFromInt(n));
    if (ctx.hovering(strip)) {
        const wv = ctx.io.*.MouseWheel + ctx.io.*.MouseWheelH;
        if (wv != 0) st.scroll_target -= wv * fs * 4;
    }
    const act_uid: u64 = if (n > 0) items[@min(active, n - 1)].uid else 0;
    if (act_uid != st.seen_active or n != st.seen_count) {
        st.seen_active = act_uid;
        st.seen_count = n;
        const ai: f32 = @floatFromInt(@min(active, n -| 1));
        st.scroll_target = tabstrip.reveal(st.scroll_target, strip.w, tw * ai, tw, target_content);
    }
    st.scroll_target = tabstrip.clampScroll(st.scroll_target, target_content, strip.w);
    st.scroll = anim.step(st.scroll, st.scroll_target, 18);
    const max_now = tabstrip.maxScroll(@max(content, target_content), strip.w);
    st.scroll = std.math.clamp(st.scroll, 0, max_now);

    var xs: [160]f32 = undefined;
    var acc: f32 = 0;
    var act_x: ?f32 = null;
    var act_w: f32 = 0;
    for (order[0..no], 0..) |e, k| {
        xs[k] = acc;
        if (e.tab) |i| if (i == active) {
            act_x = acc;
            act_w = e.s.w;
        };
        acc += e.s.w;
    }

    c.ImDrawList_PushClipRect(dl, d.v(strip.x, strip.y), d.v(strip.right(), strip.bottom()), true);
    const vstart = dl.*.VtxBuffer.Size;
    st.active_rect = null;
    if (act_x) |ax| {
        if (st.ind_x < 0) {
            st.ind_x = ax;
            st.ind_w = act_w;
        }
        st.ind_x = anim.step(st.ind_x, ax, 18);
        st.ind_w = anim.step(st.ind_w, act_w, 18);
        st.active_rect = .{ .x = strip.x - st.scroll + ax, .y = strip.y + pad, .w = @max(0, act_w - opts.gap), .h = @max(0, strip.h - pad * 2) };
        if (opts.indicator == .pill) {
            const ir: Rect = .{ .x = strip.x - st.scroll + st.ind_x, .y = strip.y + pad, .w = @max(0, st.ind_w - opts.gap), .h = @max(0, strip.h - pad * 2) };
            d.rect(dl, ir, ctx.col(.selected), opts.radius);
            d.rect(dl, .{ .x = ir.x + ir.w * 0.3, .y = ir.bottom() - 2, .w = ir.w * 0.4, .h = 2 }, ctx.col(.accent), 1);
        }
    }

    const in_strip = ctx.hovering(strip);
    for (order[0..no], 0..) |e, k| {
        const w = e.s.w;
        if (w < 0.5) continue;
        const tr: Rect = .{ .x = strip.x - st.scroll + xs[k], .y = strip.y + pad, .w = @max(0, w - opts.gap), .h = @max(0, strip.h - pad * 2) };
        if (tr.right() < strip.x or tr.x > strip.right()) continue;
        const tv = dl.*.VtxBuffer.Size;
        if (e.tab) |i| {
            const t = items[i];
            const is_active = i == active;
            const close_w: f32 = if (t.closable) 20 else 0;
            const cr: Rect = .{ .x = tr.right() - close_w - 4, .y = tr.y + (tr.h - close_w) / 2, .w = close_w, .h = close_w };
            const show_close = t.closable and ((in_strip and ctx.hovering(tr)) or is_active);
            const over_close = show_close and in_strip and ctx.hovering(cr);
            if (over_close and c.ImGui_IsMouseClicked(0)) st.close_press = t.uid;
            const close_clicked = over_close and c.ImGui_IsMouseReleased(0) and st.close_press != null and st.close_press.? == t.uid;
            if (over_close) ctx.hot = true;

            const h = d.hit(ctx, ids.id("lk-tab", @truncate(t.uid)), tr);
            if (qa.on()) {
                qa.mark(tr, "tab:{s}", .{t.label});
                if (show_close) qa.mark(cr, "tab-close:{s}", .{t.label});
            }
            const hk = anim.to(anim.id("lk-tab", t.uid), if (h.hovered) 1 else 0, 16);
            if (!is_active and hk > 0.01) d.rect(dl, tr, ctx.col(.hover).alpha(hk), opts.radius);
            if (h.clicked and !close_clicked and st.close_press == null) out.selected = i;
            if (close_clicked or (t.closable and h.middle)) out.closed = i;
            if (h.right) out.right_clicked = i;

            const col = if (is_active) ctx.col(.text) else ctx.col(.muted).mix(ctx.col(.text), hk);
            const font = ctx.ui.get(if (is_active) .semibold else .medium);
            const text_w = @max(0, tr.w - 16 - (if (t.closable or t.dirty) close_w + 4 else 0));
            _ = d.textClipped(dl, font, fs, tr.x + 10, d.centerY(tr, fs), col, t.label, text_w);
            if (show_close) {
                if (over_close) d.rect(dl, cr, ctx.col(.danger).alpha(0.18), 5);
                drawCloseX(dl, cr, if (over_close) ctx.col(.danger) else ctx.col(.faint).alpha(if (is_active and !h.hovered) 0.65 else 1));
            } else if (t.dirty) {
                d.circle(dl, tr.right() - 12, tr.y + tr.h / 2, 3.5, ctx.col(.accent));
            }
            const k_in = std.math.clamp(w / @max(tw, 1), 0, 1);
            if (k_in < 0.999) d.transformVerts(dl, tv, d.v(tr.x, tr.y), 1, 0, k_in * k_in);
        } else {
            const k_out = std.math.clamp(w / e.s.ghost_w, 0, 1);
            const fade = k_out * k_out;
            if (tr.w > 24) _ = d.textClipped(dl, ctx.ui.get(.medium), fs, tr.x + 10, d.centerY(tr, fs), ctx.col(.muted).alpha(fade), e.s.name[0..e.s.name_len], tr.w - 16);
        }
    }

    if (act_x != null and opts.indicator == .underline) {
        const ir: Rect = .{ .x = strip.x - st.scroll + st.ind_x, .y = strip.y + pad, .w = @max(0, st.ind_w - opts.gap), .h = @max(0, strip.h - pad * 2) };
        d.rect(dl, .{ .x = ir.x + 8, .y = ir.bottom() - 2.5, .w = @max(0, ir.w - 16), .h = 2.5 }, ctx.col(.accent), 2);
    }

    const fade_l = st.scroll > 0.5;
    const fade_r = st.scroll < max_now - 0.5;
    if (fade_l or fade_r) {
        const vb = &dl.*.VtxBuffer;
        if (vstart < vb.Size) for (vb.Data[@intCast(vstart)..@intCast(vb.Size)]) |*p| {
            const f = tabstrip.edgeFade(p.pos.x, strip.x, strip.right(), fs * 2.2, fade_l, fade_r);
            if (f >= 1) continue;
            const a: f32 = @floatFromInt((p.col >> 24) & 0xff);
            p.col = (p.col & 0x00ff_ffff) | (@as(u32, @intFromFloat(a * f)) << 24);
        };
    }
    c.ImDrawList_PopClipRect(dl);

    if (c.ImGui_IsMouseReleased(0)) st.close_press = null;
    return out;
}
