//! Paleta de comandos genérica (estilo Ctrl+K / Ctrl+Shift+P): busca aproximada
//! (`core/fuzzy.zig`) com destaque das letras casadas, abertura com mola, seleção
//! que desliza entre os itens e navegação por teclado (↑↓ Enter Esc). Fechada,
//! não custa nada e não pede nenhum quadro.
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const anim = @import("anim.zig");
const qa = @import("qa.zig");
const ids = @import("ids.zig");
const icons = @import("icons.zig");
const fuzzy = @import("../core/fuzzy.zig");

const Rect = d.Rect;

pub const Item = struct {
    label: []const u8,
    /// Detalhe à direita (atalho como "Ctrl+S", caminho, categoria…).
    detail: []const u8 = "",
    /// Se true, o detalhe sai desenhado como tecla/atalho com borda.
    is_shortcut: bool = false,
    /// Rótulo secundário usado também na busca (ex.: sinônimo em outro idioma ou caminho).
    keywords: []const u8 = "",
    /// Cor opcional do indicador da linha (null = `accent` do tema).
    accent: ?d.Rgba = null,
};

pub const Opts = struct {
    placeholder: [:0]const u8 = "Buscar comandos…",
    empty_label: []const u8 = "Nada encontrado",
    footer_hint: []const u8 = "↑↓ navegar   ↵ escolher   Esc fechar",
};

const Scored = struct { idx: usize, score: i32 };

pub const State = struct {
    open: bool = false,
    query: [256]u8 = @splat(0),
    sel: usize = 0,
    sel_y: f32 = 0,
    opened_ms: i64 = 0,
    focus: bool = false,
    scroll: f32 = 0,
    vis: f32 = 0,
    marks: std.ArrayList(u16) = .empty,
    scored: std.ArrayList(Scored) = .empty,

    pub fn deinit(s: *State, gpa: std.mem.Allocator) void {
        s.marks.deinit(gpa);
        s.scored.deinit(gpa);
    }

    pub fn openWith(s: *State, now_ms: i64, query: []const u8) void {
        s.open = true;
        @memset(&s.query, 0);
        const n = @min(query.len, s.query.len - 1);
        @memcpy(s.query[0..n], query[0..n]);
        s.sel = 0;
        s.sel_y = 0;
        s.opened_ms = now_ms;
        s.focus = true;
        s.scroll = 0;
    }

    pub fn toggle(s: *State, now_ms: i64) void {
        if (s.open) s.open = false else s.openWith(now_ms, "");
    }

    pub fn close(s: *State) void {
        s.open = false;
    }
};

/// Desenha a paleta se aberta (ou terminando de fechar). Devolve o índice do item
/// escolhido em `items` quando o usuário clica ou aperta Enter, fechando a paleta.
pub fn draw(s: *State, gpa: std.mem.Allocator, ctx: *d.Ctx, items: []const Item, opts: Opts) ?usize {
    s.vis = anim.to(anim.id("lk-palette", 0), if (s.open) 1 else 0, 16);
    if (s.vis < 0.01) return null;

    const fs: f32 = 15;
    const W = ctx.win.w;
    const H = ctx.win.h;
    const k = s.vis;
    const age: f32 = @floatFromInt(@max(ctx.now_ms - s.opened_ms, 0));
    const spring = if (!s.open or anim.instant) k else d.easeOutBack(age / 320);
    const pw = @min(fs * 40, @max(240, W - 40));
    const ph = @min(fs * 28, @max(200, H * 0.7));
    const pr: Rect = .{ .x = (W - pw) / 2, .y = H * 0.14 + (1 - spring) * 18, .w = pw, .h = ph };

    c.ImGui_SetNextWindowPos(d.v(0, 0), 0);
    c.ImGui_SetNextWindowSize(d.v(W, H), 0);
    const pass: c_int = if (s.open) 0 else c.ImGuiWindowFlags_NoInputs;
    _ = c.ImGui_Begin("##lk-palette", null, c.ImGuiWindowFlags_NoDecoration | c.ImGuiWindowFlags_NoMove | c.ImGuiWindowFlags_NoSavedSettings | c.ImGuiWindowFlags_NoBackground | c.ImGuiWindowFlags_NoNav | pass);
    defer c.ImGui_End();
    if (s.open) c.ImGui_SetWindowFocus();

    const dl = c.ImGui_GetWindowDrawList();
    d.rect(dl, ctx.win, ctx.veil(k), 0);
    if (qa.on() and s.open) qa.markTop(pr, "palette", .{});

    const start = dl.*.VtxBuffer.Size;
    d.shadow(dl, pr, 14, 26, ctx.col(.shadow).alpha(k));
    d.rect(dl, pr, ctx.col(.overlay), 14);
    d.border(dl, pr, ctx.col(.accent).alpha(0.35), 14, 1);

    // Campo de busca.
    const ir: Rect = .{ .x = pr.x + fs, .y = pr.y + fs * 0.75, .w = pr.w - fs * 2, .h = fs * 2.6 };
    icons.search(dl, ir.x + fs * 0.85, ir.y + ir.h / 2, ctx.col(.accent).u());
    c.ImGui_SetCursorScreenPos(d.v(ir.x + fs * 2.1, ir.y + (ir.h - fs * 1.15) / 2));
    c.ImGui_SetNextItemWidth(@max(40, ir.w - fs * 2.3));
    if (s.focus or (s.open and !c.ImGui_IsAnyItemActive())) {
        c.ImGui_SetKeyboardFocusHere();
        s.focus = false;
    }
    c.ImGui_PushStyleColorImVec4(c.ImGuiCol_FrameBg, .{ .x = 0, .y = 0, .z = 0, .w = 0 });
    c.ImGui_PushStyleColorImVec4(c.ImGuiCol_Text, .{ .x = ctx.col(.text).r, .y = ctx.col(.text).g, .z = ctx.col(.text).b, .w = ctx.col(.text).a });
    if (c.ImGui_InputTextWithHintEx("##lk-palette-q", opts.placeholder.ptr, &s.query, s.query.len, 0, null, null)) {
        s.sel = 0;
        s.scroll = 0;
    }
    c.ImGui_PopStyleColorEx(2);
    d.line(dl, pr.x + fs, ir.bottom() + fs * 0.35, pr.right() - fs, ir.bottom() + fs * 0.35, ctx.col(.border), 1);

    const q = std.mem.sliceTo(&s.query, 0);
    s.scored.clearRetainingCapacity();
    for (items, 0..) |it, idx| {
        var sc = fuzzy.match(q, it.label);
        if (it.keywords.len > 0) {
            if (fuzzy.match(q, it.keywords)) |alt| {
                if (sc == null or alt - 2 > sc.?) sc = alt - 2;
            }
        }
        if (sc) |v| s.scored.append(gpa, .{ .idx = idx, .score = v }) catch {};
    }
    if (q.len > 0) {
        std.mem.sort(Scored, s.scored.items, {}, struct {
            fn lt(_: void, a: Scored, b: Scored) bool {
                if (a.score != b.score) return a.score > b.score;
                return a.idx < b.idx;
            }
        }.lt);
    }

    const shown = s.scored.items;
    var chosen: ?usize = null;
    if (s.open) {
        if (c.ImGui_IsKeyPressed(c.ImGuiKey_DownArrow) and shown.len > 0) s.sel = (s.sel + 1) % shown.len;
        if (c.ImGui_IsKeyPressed(c.ImGuiKey_UpArrow) and shown.len > 0) s.sel = (s.sel + shown.len - 1) % shown.len;
        if (c.ImGui_IsKeyPressed(c.ImGuiKey_Escape)) s.open = false;
        if ((c.ImGui_IsKeyPressed(c.ImGuiKey_Enter) or c.ImGui_IsKeyPressed(c.ImGuiKey_KeypadEnter)) and shown.len > 0) {
            chosen = shown[@min(s.sel, shown.len - 1)].idx;
            s.open = false;
        }
    }
    s.sel = @min(s.sel, if (shown.len > 0) shown.len - 1 else 0);

    // Lista.
    const list: Rect = .{ .x = pr.x + fs * 0.6, .y = ir.bottom() + fs * 0.75, .w = pr.w - fs * 1.2, .h = @max(40, pr.bottom() - ir.bottom() - fs * 2.7) };
    const row_h = fs * 2.4;
    const visible_rows = @max(1, @as(usize, @intFromFloat(list.h / row_h)));
    const sel_f: f32 = @floatFromInt(s.sel);
    if (sel_f * row_h < s.scroll) s.scroll = sel_f * row_h;
    if ((sel_f + 1) * row_h > s.scroll + list.h) s.scroll = (sel_f + 1) * row_h - list.h;
    const wheel = ctx.io.*.MouseWheel;
    if (wheel != 0 and pr.contains(ctx.mouse.x, ctx.mouse.y)) {
        s.scroll = std.math.clamp(s.scroll - wheel * row_h * 2, 0, @max(0, @as(f32, @floatFromInt(shown.len)) * row_h - list.h));
    }

    c.ImDrawList_PushClipRect(dl, d.v(list.x, list.y), d.v(list.right(), list.bottom()), true);
    const target_y = list.y + sel_f * row_h - s.scroll;
    s.sel_y = if (s.sel_y == 0) target_y else anim.step(s.sel_y, target_y, 24);
    if (shown.len > 0) {
        const sr: Rect = .{ .x = list.x, .y = s.sel_y, .w = list.w, .h = row_h };
        d.rect(dl, sr, ctx.col(.selected), 8);
        d.rect(dl, .{ .x = sr.x, .y = sr.y + row_h * 0.22, .w = 3, .h = row_h * 0.56 }, ctx.col(.accent), 2);
    }

    const first: usize = @intFromFloat(@max(0, s.scroll / row_h));
    var i = first;
    while (i < @min(shown.len, first + visible_rows + 2)) : (i += 1) {
        const it = items[shown[i].idx];
        const y = list.y + @as(f32, @floatFromInt(i)) * row_h - s.scroll;
        const rr: Rect = .{ .x = list.x, .y = y, .w = list.w, .h = row_h };
        const h = d.hit(ctx, ids.id("lk-pal-item", i), rr);
        if (qa.on() and s.open) qa.markTop(rr, "palette-item:{s}", .{it.label});
        if (h.hovered and (ctx.io.*.MouseDelta.x != 0 or ctx.io.*.MouseDelta.y != 0)) s.sel = i;
        if (h.clicked) {
            chosen = shown[i].idx;
            s.open = false;
            break;
        }
        const on = i == s.sel;
        const dot_col = it.accent orelse ctx.col(.accent);
        d.circle(dl, rr.x + fs * 1.1, rr.y + row_h / 2, if (on) 3.5 else 2.5, dot_col.alpha(if (on) 1 else 0.55));

        const f = ctx.ui.get(if (on) .semibold else .medium);
        const bf = ctx.ui.get(.bold);
        var lx = rr.x + fs * 2.1;
        const ly = d.centerY(rr, fs);
        const right_pad = if (it.detail.len > 0) fs * 8 else fs;
        if (q.len > 0) {
            _ = fuzzy.score(q, it.label, &s.marks, gpa);
            var ci: usize = 0;
            while (ci < it.label.len and lx < rr.right() - right_pad) {
                const n = std.unicode.utf8ByteSequenceLength(it.label[ci]) catch 1;
                const g = it.label[ci..@min(ci + n, it.label.len)];
                const matched = for (s.marks.items) |mk| {
                    if (mk == ci) break true;
                } else false;
                const gf = if (matched) bf else f;
                d.text(dl, gf, fs, lx, ly, if (matched) ctx.col(.accent) else ctx.col(.text), g);
                lx += d.width(gf, fs, g);
                ci += n;
            }
        } else {
            _ = d.textClipped(dl, f, fs, lx, ly, ctx.col(.text), it.label, @max(20, rr.right() - right_pad - lx));
        }

        if (it.detail.len > 0) {
            const df = ctx.ui.get(.regular);
            const ds = fs * 0.82;
            const dw = d.width(df, ds, it.detail);
            if (it.is_shortcut) {
                const kr: Rect = .{ .x = rr.right() - dw - fs * 1.4, .y = rr.y + (row_h - fs * 1.4) / 2, .w = dw + fs * 0.9, .h = fs * 1.4 };
                d.rect(dl, kr, ctx.col(.hover), 5);
                d.border(dl, kr, ctx.col(.border), 5, 1);
                d.text(dl, df, ds, kr.x + fs * 0.45, d.centerY(kr, ds), ctx.col(.muted), it.detail);
            } else {
                d.text(dl, df, ds, rr.right() - dw - fs * 0.8, d.centerY(rr, ds), ctx.col(.faint), it.detail);
            }
        }
    }
    c.ImDrawList_PopClipRect(dl);

    if (shown.len == 0) {
        const mf = ctx.ui.get(.medium);
        d.text(dl, mf, fs, pr.x + (pr.w - d.width(mf, fs, opts.empty_label)) / 2, list.y + fs * 1.6, ctx.col(.faint), opts.empty_label);
    }

    // Rodapé.
    const foot_y = pr.bottom() - fs * 1.65;
    d.line(dl, pr.x + fs, foot_y - fs * 0.35, pr.right() - fs, foot_y - fs * 0.35, ctx.col(.border), 1);
    const ff = ctx.ui.get(.regular);
    const fsz = fs * 0.8;
    d.text(dl, ff, fsz, pr.x + fs, foot_y, ctx.col(.faint), opts.footer_hint);
    var cb: [32]u8 = undefined;
    const count = std.fmt.bufPrint(&cb, "{d}", .{shown.len}) catch "";
    d.text(dl, ff, fsz, pr.right() - fs - d.width(ff, fsz, count), foot_y, ctx.col(.faint), count);

    const scale = 0.96 + 0.04 * spring;
    d.transformVerts(dl, start, d.v(pr.x + pr.w / 2, pr.y + pr.h / 2), scale, 0, k);
    if (s.open and c.ImGui_IsMouseClicked(0) and !pr.contains(ctx.mouse.x, ctx.mouse.y)) s.open = false;
    if (s.open and !anim.instant and age < 340) anim.active = true;
    return chosen;
}
