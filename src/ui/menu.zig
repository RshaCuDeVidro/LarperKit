//! Menu de contexto flutuante (botão direito) com abertura animada, posicionamento
//! automático dentro da janela (`bandeja.placeContextMenu`), separadores, atalhos,
//! itens de perigo/desabilitados e fechamento por Esc ou clique fora.
//!
//!     if (hit.right) menu.open(ctx.mouse.x, ctx.mouse.y, ctx.now_ms);
//!     if (menu.draw(ctx, lk.id("ctx", 0), &items)) |idx| { ... }
//!
//! Inspirado em `larperCord/src/ui/popup.zig` e `larperRadmin/src/gui/ui.zig`.
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const ids = @import("ids.zig");
const qa = @import("qa.zig");
const motion = @import("motion.zig");
const bandeja = @import("../core/bandeja.zig");

const Rect = d.Rect;

pub const Item = struct {
    label: []const u8 = "",
    shortcut: []const u8 = "",
    danger: bool = false,
    disabled: bool = false,
    /// `true`: desenha apenas uma linha separadora.
    divider: bool = false,
};

pub const ContextMenu = struct {
    visible: bool = false,
    x: f32 = 0,
    y: f32 = 0,
    opened_ms: i64 = 0,
    min_width: f32 = 188,

    pub fn open(m: *ContextMenu, x: f32, y: f32, now_ms: i64) void {
        m.visible = true;
        m.x = x;
        m.y = y;
        m.opened_ms = now_ms;
    }

    pub fn close(m: *ContextMenu) void {
        m.visible = false;
    }

    /// Desenha o menu se aberto. Devolve o índice do item clicado (e fecha o menu).
    pub fn draw(m: *ContextMenu, ctx: *d.Ctx, id: usize, items: []const Item) ?usize {
        if (!m.visible or items.len == 0) return null;

        const pad: f32 = 6;
        const row_h: f32 = 30;
        const div_h: f32 = 9;
        const font = ctx.ui.get(.medium);
        const mono = ctx.mono.get(.regular);
        const fs: f32 = 13;

        // Mede largura e altura exatas.
        var w = m.min_width;
        var h: f32 = pad * 2;
        for (items) |it| {
            if (it.divider) {
                h += div_h;
                continue;
            }
            h += row_h;
            var need = d.width(font, fs, it.label) + 32;
            if (it.shortcut.len > 0) need += d.width(mono, 11.5, it.shortcut) + 22;
            w = @max(w, need);
        }

        const r = bandeja.placeContextMenu(m.x, m.y, w, h, ctx.win);
        qa.markTop(r, "context-menu", .{});

        // Janela invisível sobre a tela para capturar clique fora e ficar acima de tudo.
        c.ImGui_SetNextWindowPos(d.v(ctx.win.x, ctx.win.y), 0);
        c.ImGui_SetNextWindowSize(d.v(ctx.win.w, ctx.win.h), 0);
        const appearing = ctx.now_ms == m.opened_ms;
        if (appearing) c.ImGui_SetNextWindowFocus();
        _ = c.ImGui_Begin("##ctx-menu", null, c.ImGuiWindowFlags_NoDecoration | c.ImGuiWindowFlags_NoBackground |
            c.ImGuiWindowFlags_NoSavedSettings | c.ImGuiWindowFlags_NoMove | c.ImGuiWindowFlags_NoScrollWithMouse);
        defer c.ImGui_End();

        const dl = c.ImGui_GetWindowDrawList();
        const start = dl.*.VtxBuffer.Size;
        const rad = @max(ctx.th.radius, 8);
        const bg = ctx.col(.overlay);
        d.shadow(dl, r, rad, 18, ctx.col(.shadow));
        d.rect(dl, r, .{ .r = bg.r, .g = bg.g, .b = bg.b, .a = @max(bg.a, 0.96) }, rad);
        d.border(dl, r, ctx.col(.border), rad, 1);

        var chosen: ?usize = null;
        var y = r.y + pad;
        for (items, 0..) |it, i| {
            if (it.divider) {
                d.line(dl, r.x + 10, y + div_h / 2, r.right() - 10, y + div_h / 2, ctx.col(.border).alpha(0.75), 1);
                y += div_h;
                continue;
            }
            const ir: Rect = .{ .x = r.x + pad, .y = y, .w = r.w - pad * 2, .h = row_h };
            const hb = if (!it.disabled) d.hit(ctx, ids.sub(id, i), ir) else d.Hit{ .hovered = false, .clicked = false, .held = false, .middle = false, .right = false, .ctrl = false };
            qa.markTop(ir, "menu:{s}", .{it.label});
            if (hb.hovered) {
                const hcol = if (it.danger) ctx.col(.danger).alpha(0.16) else ctx.col(.hover);
                d.rect(dl, ir, hcol, @max(rad - 3, 4));
            }
            const tcol = if (it.disabled)
                ctx.col(.faint)
            else if (it.danger)
                ctx.col(.danger)
            else
                ctx.col(.text);
            d.text(dl, font, fs, ir.x + 10, d.centerY(ir, fs), tcol, it.label);
            if (it.shortcut.len > 0) {
                const sw = d.width(mono, 11.5, it.shortcut);
                d.text(dl, mono, 11.5, ir.right() - 10 - sw, d.centerY(ir, 11.5), ctx.col(.faint), it.shortcut);
            }
            if (hb.clicked) {
                chosen = i;
                m.visible = false;
            }
            y += row_h;
        }

        _ = motion.enterPopup(dl, start, r, ctx.now_ms, m.opened_ms, .{ .dur_ms = 120, .scale = 0.96, .dy = -6, .corner = true });

        // Fecha ao clicar fora ou apertar Esc (não no quadro exato em que abriu).
        const any_click = c.ImGui_IsMouseClicked(0) or c.ImGui_IsMouseClicked(1) or c.ImGui_IsMouseClicked(2);
        if (!appearing and any_click and !r.contains(ctx.mouse.x, ctx.mouse.y)) m.visible = false;
        if (c.ImGui_IsKeyPressed(c.ImGuiKey_Escape)) m.visible = false;
        return chosen;
    }
};
