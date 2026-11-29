//! Protocolo e decisões puras da bandeja do sistema e de posicionamento de painéis
//! flutuantes (sem SDL nem D-Bus, testadas em `zig build test`).
//!
//! Origem: `larperCord/src/core/bandeja.zig` e `larperCord/src/core/janela.zig`.
const std = @import("std");
const layout = @import("../theme/layout.zig");
const Rect = layout.Rect;

// --- Protocolo do processo de bandeja (StatusNotifierItem / pipe) ----------------------

pub const msg_ready = 'r';
pub const msg_failed = 'x';
pub const msg_open = 'o';
pub const msg_quit = 'q';
pub const msg_toggle = 't';
pub const msg_token = 'a';

pub const token_max = 255;

pub const Recado = union(enum) {
    ready,
    failed,
    open,
    quit,
    toggle,
    token: []const u8,
};

pub fn tokenMsg(buf: *[2 + token_max]u8, token: []const u8) ?[]const u8 {
    if (token.len == 0 or token.len > token_max) return null;
    buf[0] = msg_token;
    buf[1] = @intCast(token.len);
    @memcpy(buf[2..][0..token.len], token);
    return buf[0 .. 2 + token.len];
}

pub const Leitor = struct {
    estado: enum { recado, tamanho, ficha } = .recado,
    falta: u8 = 0,
    len: u8 = 0,
    buf: [token_max]u8 = undefined,

    pub fn feed(l: *Leitor, b: u8) ?Recado {
        switch (l.estado) {
            .recado => return switch (b) {
                msg_ready => .ready,
                msg_failed => .failed,
                msg_open => .open,
                msg_quit => .quit,
                msg_toggle => .toggle,
                msg_token => {
                    l.estado = .tamanho;
                    return null;
                },
                else => null,
            },
            .tamanho => {
                if (b == 0) {
                    l.estado = .recado;
                    return null;
                }
                l.falta = b;
                l.len = 0;
                l.estado = .ficha;
                return null;
            },
            .ficha => {
                l.buf[l.len] = b;
                l.len += 1;
                l.falta -= 1;
                if (l.falta > 0) return null;
                l.estado = .recado;
                return .{ .token = l.buf[0..l.len] };
            },
        }
    }
};

/// RGBA para ARGB32 em ordem de rede (IconPixmap do StatusNotifierItem). Aceita `out == rgba`.
pub fn argb(rgba: []const u8, out: []u8) void {
    std.debug.assert(rgba.len == out.len and rgba.len % 4 == 0);
    var i: usize = 0;
    while (i < rgba.len) : (i += 4) {
        const r = rgba[i];
        const g = rgba[i + 1];
        const b = rgba[i + 2];
        const a = rgba[i + 3];
        out[i] = a;
        out[i + 1] = r;
        out[i + 2] = g;
        out[i + 3] = b;
    }
}

pub const menu_open: i32 = 1;
pub const menu_quit: i32 = 2;

pub fn menuClick(id: i32) ?u8 {
    return switch (id) {
        menu_open => msg_open,
        menu_quit => msg_quit,
        else => null,
    };
}

pub fn wanted(names: []const []const u8, name: []const u8) bool {
    if (names.len == 0) return true;
    for (names) |n| if (std.mem.eql(u8, n, name)) return true;
    return false;
}

// --- Decisões puras da bandeja e posicionamento de painéis flutuantes ------------------

pub const Vista = enum { aberta, minimizada, na_bandeja };
pub const Clique = enum { mostrar, para_bandeja, minimizar };

pub fn trayVista(escondida: bool, minimizada: bool, focada: bool, conta_foco: bool) Vista {
    if (escondida) return .na_bandeja;
    if (minimizada or (conta_foco and !focada)) return .minimizada;
    return .aberta;
}

pub fn trayClick(vista: Vista, close_to_tray: bool) Clique {
    return switch (vista) {
        .minimizada, .na_bandeja => .mostrar,
        .aberta => if (close_to_tray) .para_bandeja else .minimizar,
    };
}

pub fn trayRetryMs(tries: u8) i64 {
    return @min(@as(i64, 5_000) << @intCast(@min(tries, 6)), 300_000);
}

/// Posiciona uma lista flutuante (`dropdown`) ancorada em `anchor` dentro de `win`:
/// abre embaixo se couber; senão vira para cima e limita a altura ao espaço livre.
pub fn placePopup(anchor: Rect, want_w: f32, want_h: f32, win: Rect) Rect {
    const margin: f32 = 8;
    const gap: f32 = 4;
    const below = win.bottom() - anchor.bottom() - gap - margin;
    const above = anchor.y - win.y - gap - margin;
    const up = want_h > below and above > below;
    const room = @max(if (up) above else below, 0);
    const h = @min(want_h, room);
    const w = @min(want_w, @max(win.w - margin * 2, 0));
    const x = std.math.clamp(anchor.x, win.x + margin, @max(win.x + margin, win.right() - margin - w));
    return .{ .x = x, .y = if (up) anchor.y - gap - h else anchor.bottom() + gap, .w = w, .h = h };
}

/// Posiciona um menu de contexto aberto em `(px, py)` sem vazar das bordas de `win`.
pub fn placeContextMenu(px: f32, py: f32, w: f32, h: f32, win: Rect) Rect {
    const margin: f32 = 8;
    const x = if (px + w > win.right() - margin) @max(win.x + margin, px - w) else @max(win.x + margin, px);
    const y = if (py + h > win.bottom() - margin) @max(win.y + margin, py - h) else @max(win.y + margin, py);
    return .{ .x = x, .y = y, .w = @min(w, @max(win.w - margin * 2, 0)), .h = @min(h, @max(win.h - margin * 2, 0)) };
}

test "recados de um byte, ficha e ARGB" {
    var l: Leitor = .{};
    try std.testing.expectEqual(Recado.ready, l.feed('r').?);
    try std.testing.expectEqual(Recado.toggle, l.feed('t').?);
    try std.testing.expect(l.feed('?') == null);

    var buf: [2 + token_max]u8 = undefined;
    const msg = tokenMsg(&buf, "kwin-42_TIME1234").?;
    var got: ?Recado = null;
    for (msg) |b| got = l.feed(b);
    try std.testing.expectEqualStrings("kwin-42_TIME1234", got.?.token);

    var px = [_]u8{ 10, 20, 30, 255 };
    argb(&px, &px);
    try std.testing.expectEqualSlices(u8, &.{ 255, 10, 20, 30 }, &px);
}

test "placePopup vira para cima perto da borda inferior e placeContextMenu não vaza" {
    const win: Rect = .{ .x = 0, .y = 0, .w = 800, .h = 600 };
    const top_anchor: Rect = .{ .x = 50, .y = 40, .w = 160, .h = 32 };
    const r1 = placePopup(top_anchor, 200, 180, win);
    try std.testing.expect(r1.y > top_anchor.bottom());

    const bot_anchor: Rect = .{ .x = 700, .y = 540, .w = 80, .h = 32 };
    const r2 = placePopup(bot_anchor, 200, 180, win);
    try std.testing.expect(r2.bottom() < bot_anchor.y);
    try std.testing.expect(r2.right() <= win.right() - 8);

    const cm = placeContextMenu(760, 560, 180, 140, win);
    try std.testing.expect(cm.right() <= win.right() - 8);
    try std.testing.expect(cm.bottom() <= win.bottom() - 8);
}
