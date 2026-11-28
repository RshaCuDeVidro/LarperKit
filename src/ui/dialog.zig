//! Diálogos modais genéricos: confirmação (`confirm`), entrada de texto (`prompt`)
//! e escolha em lista com filtro aproximado (`choose`). Usam o véu e as cores do
//! tema, os botões de `components.zig` e não pedem nenhum quadro quando fechados.
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const anim = @import("anim.zig");
const qa = @import("qa.zig");
const ids = @import("ids.zig");
const comp = @import("components.zig");
const fuzzy = @import("../core/fuzzy.zig");

const Rect = d.Rect;

pub const Kind = enum { none, confirm, prompt, choose };

pub const Result = union(enum) {
    pending,
    cancelled,
    confirmed,
    text: []const u8,
    chosen: usize,
};

pub const ConfirmOpts = struct {
    title: []const u8 = "",
    message: []const u8 = "",
    ok_label: []const u8 = "Confirmar",
    cancel_label: []const u8 = "Cancelar",
    danger: bool = false,
};

pub const PromptOpts = struct {
    title: []const u8 = "Digite um valor",
    initial: []const u8 = "",
    placeholder: [:0]const u8 = "",
    ok_label: []const u8 = "OK",
    cancel_label: []const u8 = "Cancelar",
};

pub const ChooseOpts = struct {
    title: []const u8 = "Escolher",
    placeholder: [:0]const u8 = "Filtrar…",
    empty_label: []const u8 = "Nada encontrado",
    items: []const []const u8 = &.{},
};

const Scored = struct { idx: usize, score: i32 };

pub const State = struct {
    kind: Kind = .none,
    opened_ms: i64 = 0,
    confirm: ConfirmOpts = .{},
    prompt: PromptOpts = .{},
    choose: ChooseOpts = .{},
    buf: [1024]u8 = @splat(0),
    query: [256]u8 = @splat(0),
    sel: usize = 0,
    sel_y: f32 = 0,
    scroll: f32 = 0,
    focus: bool = false,
    shown: std.ArrayList(Scored) = .empty,

    pub fn deinit(s: *State, gpa: std.mem.Allocator) void {
        s.shown.deinit(gpa);
    }

    pub fn isOpen(s: *const State) bool {
        return s.kind != .none;
    }

    pub fn close(s: *State) void {
        s.kind = .none;
    }

    pub fn openConfirm(s: *State, now_ms: i64, opts: ConfirmOpts) void {
        s.kind = .confirm;
        s.opened_ms = now_ms;
        s.confirm = opts;
    }

    pub fn openPrompt(s: *State, now_ms: i64, opts: PromptOpts) void {
        s.kind = .prompt;
        s.opened_ms = now_ms;
        s.prompt = opts;
        @memset(&s.buf, 0);
        const n = @min(opts.initial.len, s.buf.len - 1);
        @memcpy(s.buf[0..n], opts.initial[0..n]);
        s.focus = true;
    }

    pub fn openChoose(s: *State, now_ms: i64, opts: ChooseOpts) void {
        s.kind = .choose;
        s.opened_ms = now_ms;
        s.choose = opts;
        @memset(&s.query, 0);
        s.sel = 0;
        s.sel_y = 0;
        s.scroll = 0;
        s.focus = true;
    }
};

fn enterPressed() bool {
    return c.ImGui_IsKeyPressed(c.ImGuiKey_Enter) or c.ImGui_IsKeyPressed(c.ImGuiKey_KeypadEnter);
}

pub fn draw(s: *State, gpa: std.mem.Allocator, ctx: *d.Ctx) Result {
    const open = s.kind != .none;
    const k = anim.to(anim.id("lk-dialog", 0), if (open) 1 else 0, 18);
    if (!open) return .pending;

    const W = ctx.win.w;
    const H = ctx.win.h;
    c.ImGui_SetNextWindowPos(d.v(0, 0), 0);
    c.ImGui_SetNextWindowSize(d.v(W, H), 0);
    _ = c.ImGui_Begin("##lk-dialog", null, c.ImGuiWindowFlags_NoDecoration | c.ImGuiWindowFlags_NoMove | c.ImGuiWindowFlags_NoSavedSettings | c.ImGuiWindowFlags_NoBackground | c.ImGuiWindowFlags_NoNav);
    defer c.ImGui_End();
    c.ImGui_SetWindowFocus();

    const dl = c.ImGui_GetWindowDrawList();
    d.rect(dl, ctx.win, ctx.veil(k), 0);
    const start = dl.*.VtxBuffer.Size;
    const age: f32 = @floatFromInt(@max(ctx.now_ms - s.opened_ms, 0));
    const spring = if (anim.instant) @as(f32, 1) else d.easeOutBack(age / 300);

    var card: Rect = .{ .x = 0, .y = 0, .w = 0, .h = 0 };
    const res: Result = switch (s.kind) {
        .none => .pending,
        .confirm => drawConfirm(s, ctx, dl, spring, &card),
        .prompt => drawPrompt(s, ctx, dl, spring, &card),
        .choose => drawChoose(s, gpa, ctx, dl, spring, &card),
    };
    if (qa.on()) qa.markTop(card, "dialog", .{});
    d.transformVerts(dl, start, d.v(card.x + card.w / 2, card.y + card.h / 2), 0.96 + 0.04 * spring, 0, k);
    if (!anim.instant and age < 340) anim.active = true;
    if (res != .pending) s.kind = .none;
    return res;
}

fn drawConfirm(s: *State, ctx: *d.Ctx, dl: *c.ImDrawList, spring: f32, out_card: *Rect) Result {
    const fs: f32 = 15;
    const pad: f32 = 20;
    const pw = @min(440, @max(260, ctx.win.w - 40));
    const tw = pw - pad * 2;
    const f = ctx.ui.get(.regular);
    const msg_h = if (s.confirm.message.len > 0) comp.wrapText(null, f, 14, 0, 0, tw, s.confirm.message, 12, d.Rgba.white) else 0;
    const has_title = s.confirm.title.len > 0;
    const ph = pad + (if (has_title) @as(f32, 30) else 0) + msg_h + 22 + 36 + pad;
    const r: Rect = .{ .x = (ctx.win.w - pw) / 2, .y = ctx.win.h * 0.24 + (1 - spring) * 14, .w = pw, .h = ph };
    out_card.* = r;

    d.shadow(dl, r, 14, 26, ctx.col(.shadow));
    d.rect(dl, r, ctx.col(.overlay), 14);
    d.border(dl, r, ctx.col(.accent).alpha(0.35), 14, 1);

    var y = r.y + pad;
    if (has_title) {
        _ = d.textClipped(dl, ctx.ui.get(.bold), fs * 1.15, r.x + pad, y, ctx.col(.text), s.confirm.title, tw);
        y += 30;
    }
    if (s.confirm.message.len > 0) _ = comp.wrapText(dl, f, 14, r.x + pad, y, tw, s.confirm.message, 12, ctx.col(.muted));

    const ok_w = @max(96, comp.buttonWidth(ctx, s.confirm.ok_label, .primary));
    const can_w = @max(96, comp.buttonWidth(ctx, s.confirm.cancel_label, .soft));
    const by = r.bottom() - pad - 36;
    const ok_r: Rect = .{ .x = r.right() - pad - ok_w, .y = by, .w = ok_w, .h = 36 };
    const can_r: Rect = .{ .x = ok_r.x - can_w - 10, .y = by, .w = can_w, .h = 36 };
    const cancel = comp.button(ctx, dl, ids.id("lk-dlg-cancel", 0), can_r, s.confirm.cancel_label, .{ .kind = .soft });
    const ok = comp.button(ctx, dl, ids.id("lk-dlg-ok", 0), ok_r, s.confirm.ok_label, .{ .kind = .primary, .danger = s.confirm.danger });
    if (ok or enterPressed()) return .confirmed;
    if (cancel or c.ImGui_IsKeyPressed(c.ImGuiKey_Escape)) return .cancelled;
    return .pending;
}

fn drawPrompt(s: *State, ctx: *d.Ctx, dl: *c.ImDrawList, spring: f32, out_card: *Rect) Result {
    const fs: f32 = 15;
    const pad: f32 = 20;
    const pw = @min(440, @max(260, ctx.win.w - 40));
    const ph: f32 = pad + 32 + 38 + 20 + 36 + pad;
    const r: Rect = .{ .x = (ctx.win.w - pw) / 2, .y = ctx.win.h * 0.22 + (1 - spring) * 14, .w = pw, .h = ph };
    out_card.* = r;

    d.shadow(dl, r, 14, 26, ctx.col(.shadow));
    d.rect(dl, r, ctx.col(.overlay), 14);
    d.border(dl, r, ctx.col(.accent).alpha(0.35), 14, 1);

    var y = r.y + pad;
    _ = d.textClipped(dl, ctx.ui.get(.bold), fs * 1.15, r.x + pad, y, ctx.col(.text), s.prompt.title, pw - pad * 2);
    y += 32;

    const box: Rect = .{ .x = r.x + pad, .y = y, .w = pw - pad * 2, .h = 38 };
    d.rect(dl, box, ctx.col(.bg).alpha(0.75), 8);
    d.border(dl, box, ctx.col(.accent).alpha(0.65), 8, 1.2);
    c.ImGui_SetCursorScreenPos(d.v(box.x + 10, box.y + (box.h - 18) / 2));
    c.ImGui_SetNextItemWidth(@max(40, box.w - 20));
    if (s.focus or !c.ImGui_IsAnyItemActive()) {
        c.ImGui_SetKeyboardFocusHere();
        s.focus = false;
    }
    c.ImGui_PushStyleColorImVec4(c.ImGuiCol_FrameBg, .{ .x = 0, .y = 0, .z = 0, .w = 0 });
    c.ImGui_PushStyleColorImVec4(c.ImGuiCol_Text, .{ .x = ctx.col(.text).r, .y = ctx.col(.text).g, .z = ctx.col(.text).b, .w = ctx.col(.text).a });
    const submitted = c.ImGui_InputTextWithHintEx("##lk-dlg-prompt", s.prompt.placeholder.ptr, &s.buf, s.buf.len, c.ImGuiInputTextFlags_EnterReturnsTrue | c.ImGuiInputTextFlags_AutoSelectAll, null, null);
    c.ImGui_PopStyleColorEx(2);

    const ok_w = @max(88, comp.buttonWidth(ctx, s.prompt.ok_label, .primary));
    const can_w = @max(88, comp.buttonWidth(ctx, s.prompt.cancel_label, .soft));
    const by = r.bottom() - pad - 36;
    const ok_r: Rect = .{ .x = r.right() - pad - ok_w, .y = by, .w = ok_w, .h = 36 };
    const can_r: Rect = .{ .x = ok_r.x - can_w - 10, .y = by, .w = can_w, .h = 36 };
    const cancel = comp.button(ctx, dl, ids.id("lk-dlg-cancel", 0), can_r, s.prompt.cancel_label, .{ .kind = .soft });
    const ok = comp.button(ctx, dl, ids.id("lk-dlg-ok", 0), ok_r, s.prompt.ok_label, .{ .kind = .primary });
    if (submitted or ok or enterPressed()) return .{ .text = std.mem.sliceTo(&s.buf, 0) };
    if (cancel or c.ImGui_IsKeyPressed(c.ImGuiKey_Escape)) return .cancelled;
    return .pending;
}

fn drawChoose(s: *State, gpa: std.mem.Allocator, ctx: *d.Ctx, dl: *c.ImDrawList, spring: f32, out_card: *Rect) Result {
    const fs: f32 = 15;
    const pad: f32 = 18;
    const pw = @min(460, @max(260, ctx.win.w - 40));
    const ph = @min(380, @max(220, ctx.win.h * 0.65));
    const r: Rect = .{ .x = (ctx.win.w - pw) / 2, .y = ctx.win.h * 0.16 + (1 - spring) * 14, .w = pw, .h = ph };
    out_card.* = r;

    d.shadow(dl, r, 14, 26, ctx.col(.shadow));
    d.rect(dl, r, ctx.col(.overlay), 14);
    d.border(dl, r, ctx.col(.accent).alpha(0.35), 14, 1);

    var y = r.y + pad;
    _ = d.textClipped(dl, ctx.ui.get(.bold), fs * 1.1, r.x + pad, y, ctx.col(.text), s.choose.title, pw - pad * 2);
    y += 28;

    const box: Rect = .{ .x = r.x + pad, .y = y, .w = pw - pad * 2, .h = 34 };
    d.rect(dl, box, ctx.col(.bg).alpha(0.75), 8);
    d.border(dl, box, ctx.col(.border), 8, 1);
    c.ImGui_SetCursorScreenPos(d.v(box.x + 10, box.y + (box.h - 18) / 2));
    c.ImGui_SetNextItemWidth(@max(40, box.w - 20));
    if (s.focus or !c.ImGui_IsAnyItemActive()) {
        c.ImGui_SetKeyboardFocusHere();
        s.focus = false;
    }
    c.ImGui_PushStyleColorImVec4(c.ImGuiCol_FrameBg, .{ .x = 0, .y = 0, .z = 0, .w = 0 });
    c.ImGui_PushStyleColorImVec4(c.ImGuiCol_Text, .{ .x = ctx.col(.text).r, .y = ctx.col(.text).g, .z = ctx.col(.text).b, .w = ctx.col(.text).a });
    if (c.ImGui_InputTextWithHintEx("##lk-dlg-choose", s.choose.placeholder.ptr, &s.query, s.query.len, 0, null, null)) {
        s.sel = 0;
        s.scroll = 0;
    }
    c.ImGui_PopStyleColorEx(2);

    const q = std.mem.sliceTo(&s.query, 0);
    s.shown.clearRetainingCapacity();
    for (s.choose.items, 0..) |it, idx| {
        if (fuzzy.match(q, it)) |sc| s.shown.append(gpa, .{ .idx = idx, .score = sc }) catch {};
    }
    if (q.len > 0) {
        std.mem.sort(Scored, s.shown.items, {}, struct {
            fn lt(_: void, a: Scored, b: Scored) bool {
                if (a.score != b.score) return a.score > b.score;
                return a.idx < b.idx;
            }
        }.lt);
    }

    const list: Rect = .{ .x = r.x + pad, .y = box.bottom() + 10, .w = pw - pad * 2, .h = @max(40, r.bottom() - box.bottom() - pad - 10) };
    const row_h: f32 = 34;
    const shown = s.shown.items;
    if (c.ImGui_IsKeyPressed(c.ImGuiKey_DownArrow) and shown.len > 0) s.sel = (s.sel + 1) % shown.len;
    if (c.ImGui_IsKeyPressed(c.ImGuiKey_UpArrow) and shown.len > 0) s.sel = (s.sel + shown.len - 1) % shown.len;
    if (c.ImGui_IsKeyPressed(c.ImGuiKey_Escape)) return .cancelled;
    if (enterPressed() and shown.len > 0) return .{ .chosen = shown[@min(s.sel, shown.len - 1)].idx };
    s.sel = @min(s.sel, if (shown.len > 0) shown.len - 1 else 0);

    const sel_f: f32 = @floatFromInt(s.sel);
    if (sel_f * row_h < s.scroll) s.scroll = sel_f * row_h;
    if ((sel_f + 1) * row_h > s.scroll + list.h) s.scroll = (sel_f + 1) * row_h - list.h;
    const wheel = ctx.io.*.MouseWheel;
    if (wheel != 0 and list.contains(ctx.mouse.x, ctx.mouse.y)) {
        s.scroll = std.math.clamp(s.scroll - wheel * row_h * 2, 0, @max(0, @as(f32, @floatFromInt(shown.len)) * row_h - list.h));
    }

    c.ImDrawList_PushClipRect(dl, d.v(list.x, list.y), d.v(list.right(), list.bottom()), true);
    defer c.ImDrawList_PopClipRect(dl);

    const target_y = list.y + sel_f * row_h - s.scroll;
    s.sel_y = if (s.sel_y == 0) target_y else anim.step(s.sel_y, target_y, 24);
    if (shown.len > 0) d.rect(dl, .{ .x = list.x, .y = s.sel_y, .w = list.w, .h = row_h }, ctx.col(.selected), 8);

    const visible = @max(1, @as(usize, @intFromFloat(list.h / row_h)));
    const first: usize = @intFromFloat(@max(0, s.scroll / row_h));
    var i = first;
    while (i < @min(shown.len, first + visible + 2)) : (i += 1) {
        const label = s.choose.items[shown[i].idx];
        const rr: Rect = .{ .x = list.x, .y = list.y + @as(f32, @floatFromInt(i)) * row_h - s.scroll, .w = list.w, .h = row_h };
        const h = d.hit(ctx, ids.id("lk-dlg-opt", i), rr);
        if (qa.on()) qa.markTop(rr, "dialog-item:{s}", .{label});
        if (h.hovered and (ctx.io.*.MouseDelta.x != 0 or ctx.io.*.MouseDelta.y != 0)) s.sel = i;
        if (h.clicked) return .{ .chosen = shown[i].idx };
        _ = d.textClipped(dl, ctx.ui.get(if (i == s.sel) .semibold else .medium), 14, rr.x + 12, d.centerY(rr, 14), ctx.col(.text), label, rr.w - 24);
    }

    if (shown.len == 0) {
        const mf = ctx.ui.get(.medium);
        d.text(dl, mf, 14, list.x + (list.w - d.width(mf, 14, s.choose.empty_label)) / 2, list.y + 24, ctx.col(.faint), s.choose.empty_label);
    }
    if (c.ImGui_IsMouseClicked(0) and !r.contains(ctx.mouse.x, ctx.mouse.y)) return .cancelled;
    return .pending;
}
