//! Alças arrastáveis entre painéis: cursor muda, a divisa acende com easing no
//! hover/arraste e duplo clique volta ao valor padrão. Parado, não pede quadro.
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const qa = @import("qa.zig");
const anim = @import("anim.zig");

const hit_w: f32 = 8;

pub const Handle = struct {
    /// Nome único da alça (ex.: "##resize:sidebar"). Sem "##" vira a marca do QA.
    name: [:0]const u8,
    x: f32,
    y: f32,
    h: f32,
    value: *i16,
    /// Valor exibido atualmente na tela (o arraste parte daqui).
    shown: i16,
    default: i16 = 0,
    lo: i16 = -80,
    hi: i16 = 240,
    /// Quanto o valor muda por pixel arrastado para a direita (1 ou -1).
    per_px: f32 = 1,
    /// Outro valor opcional que também volta ao padrão no duplo clique.
    peer: ?*i16 = null,
    peer_default: i16 = 0,
    /// Dica após 700 ms parado sobre a alça (vazio = sem dica).
    tip: []const u8 = "Arraste para ajustar. Duplo clique volta ao padrão.",
};

pub const State = struct {
    queue: [8]Handle = undefined,
    queued: usize = 0,
    last_rects: [8]d.Rect = undefined,
    last_n: usize = 0,
    dragging: bool = false,
    start_mouse: f32 = 0,
    start_value: i16 = 0,
    start_stored: i16 = 0,
    hover_on: ?*i16 = null,
    hover_since: i64 = 0,
    tip_y: f32 = 0,

    pub fn add(st: *State, h: Handle) void {
        if (st.queued == st.queue.len) return;
        st.queue[st.queued] = h;
        st.queued += 1;
    }

    /// O mouse está sobre alguma alça ou arrastando uma?
    pub fn over(st: *const State, ctx: *const d.Ctx) bool {
        if (st.dragging) return true;
        for (st.last_rects[0..st.last_n]) |r| if (r.contains(ctx.mouse.x, ctx.mouse.y)) return true;
        return false;
    }

    /// Desenha todas as alças enfileiradas neste quadro. Devolve true no quadro em
    /// que um arraste terminou com valor alterado (bom momento para salvar).
    pub fn submit(st: *State, ctx: *d.Ctx, blocked: bool) bool {
        defer st.queued = 0;
        st.last_n = 0;
        st.dragging = false;
        if (blocked) return false;
        var committed = false;
        for (st.queue[0..st.queued]) |h| {
            if (st.drawOne(ctx, h)) committed = true;
        }
        return committed;
    }

    fn drawOne(st: *State, ctx: *d.Ctx, h: Handle) bool {
        const r: d.Rect = .{ .x = @round(h.x) - 1, .y = h.y, .w = hit_w, .h = h.h };
        st.last_rects[st.last_n] = r;
        st.last_n += 1;
        const mark_name = if (std.mem.startsWith(u8, h.name, "##")) h.name[2..] else h.name;
        if (qa.on()) qa.mark(r, "{s}", .{mark_name});

        c.ImGui_SetCursorScreenPos(d.v(r.x, r.y));
        _ = c.ImGui_BeginChild(h.name.ptr, d.v(r.w, @max(r.h, 1)), 0, c.ImGuiWindowFlags_NoBackground | c.ImGuiWindowFlags_NoScrollbar | c.ImGuiWindowFlags_NoScrollWithMouse | c.ImGuiWindowFlags_NoNav);
        defer c.ImGui_EndChild();

        c.ImGui_SetCursorScreenPos(d.v(r.x, r.y));
        _ = c.ImGui_InvisibleButton("##alca", d.v(r.w, @max(r.h, 1)), c.ImGuiButtonFlags_MouseButtonLeft);
        const hovered = c.ImGui_IsItemHovered(0);
        const active = c.ImGui_IsItemActive();
        if (hovered or active) c.ImGui_SetMouseCursor(c.ImGuiMouseCursor_ResizeEW);
        if (active) st.dragging = true;

        var committed = false;
        if (c.ImGui_IsItemActivated()) {
            st.start_mouse = ctx.mouse.x;
            st.start_value = h.shown;
            st.start_stored = h.value.*;
        }
        if (hovered and c.ImGui_IsMouseDoubleClicked(0)) {
            h.value.* = h.default;
            if (h.peer) |p| p.* = h.peer_default;
            st.start_mouse = ctx.mouse.x;
            st.start_value = h.default;
            st.start_stored = h.default +% 1;
        } else if (active and ctx.mouse.x != st.start_mouse) {
            const moved = @as(f32, @floatFromInt(st.start_value)) + (ctx.mouse.x - st.start_mouse) * h.per_px;
            h.value.* = @intFromFloat(@round(std.math.clamp(moved, @as(f32, @floatFromInt(h.lo)), @as(f32, @floatFromInt(@max(h.lo, h.hi))))));
        }
        if (c.ImGui_IsItemDeactivated()) {
            if (h.value.* != st.start_stored) committed = true;
        }

        const k = anim.to(anim.id("lk-resize", std.hash.Wyhash.hash(0, h.name)), if (active) 1 else if (hovered) 0.75 else 0, 22);
        if (k > 0.02) {
            const dl = c.ImGui_GetWindowDrawList();
            const col = ctx.col(.accent).alpha(k);
            d.rect(dl, .{ .x = r.x, .y = r.y, .w = 2, .h = r.h }, col, 0);
            d.rect(dl, .{ .x = r.x, .y = r.y + r.h / 2 - 16, .w = 6, .h = 32 }, col, 3);
        }

        if (h.tip.len > 0) {
            if (hovered and !active) {
                if (st.hover_on != h.value) {
                    st.hover_on = h.value;
                    st.hover_since = ctx.now_ms;
                    st.tip_y = ctx.mouse.y;
                }
            } else if (st.hover_on == h.value) st.hover_on = null;
            const show_tip = st.hover_on == h.value and ctx.now_ms - st.hover_since >= 700;
            if (st.hover_on == h.value and !show_tip) anim.at(st.hover_since + 700);
            d.tip(ctx, .{ .x = r.x, .y = st.tip_y, .w = r.w, .h = 16 }, h.tip, show_tip);
        }
        return committed;
    }
};
