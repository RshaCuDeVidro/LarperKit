//! Onde um painel de ferramentas (como o Inspetor F12) fica encaixado: à direita,
//! embaixo (o app fica com o que sobra) ou solto por cima. Módulo puro.
const std = @import("std");
const layout = @import("../theme/layout.zig");

pub const Rect = layout.Rect;
pub const Side = enum { right, bottom, floating };

pub const Dock = struct {
    open: bool = false,
    side: Side = .right,
    width: f32 = 520,
    height: f32 = 320,
    floating: Rect = .{ .x = 80, .y = 80, .w = 720, .h = 480 },
    /// Retângulo reservado para o painel no último `reserve`.
    area: Rect = .{ .x = 0, .y = 0, .w = 0, .h = 0 },
    min_app_w: f32 = 480,
    min_app_h: f32 = 240,

    /// Devolve o retângulo que sobra para o app e grava `area` com o do painel.
    pub fn reserve(dk: *Dock, win: Rect) Rect {
        if (!dk.open) {
            dk.area = .{ .x = 0, .y = 0, .w = 0, .h = 0 };
            return win;
        }
        switch (dk.side) {
            .right => {
                const w = std.math.clamp(dk.width, 280, @max(280, win.w - dk.min_app_w));
                dk.area = .{ .x = win.right() - w, .y = win.y, .w = w, .h = win.h };
                var r = win;
                r.w = @max(0, win.w - w);
                return r;
            },
            .bottom => {
                const h = std.math.clamp(dk.height, 160, @max(160, win.h - dk.min_app_h));
                dk.area = .{ .x = win.x, .y = win.bottom() - h, .w = win.w, .h = h };
                var r = win;
                r.h = @max(0, win.h - h);
                return r;
            },
            .floating => {
                var s = dk.floating;
                s.w = std.math.clamp(s.w, 320, @max(320, win.w));
                s.h = std.math.clamp(s.h, 200, @max(200, win.h));
                s.x = std.math.clamp(s.x, win.x - s.w + 80, win.right() - 80);
                s.y = std.math.clamp(s.y, win.y, win.bottom() - 40);
                dk.area = s;
                return win;
            },
        }
    }
};

test "encaixado à direita e embaixo respeita o mínimo do app" {
    var dk: Dock = .{ .open = true, .side = .right, .width = 600, .min_app_w = 500 };
    const win: Rect = .{ .x = 0, .y = 0, .w = 1000, .h = 700 };
    const app_r = dk.reserve(win);
    try std.testing.expectEqual(@as(f32, 500), app_r.w);
    try std.testing.expectEqual(@as(f32, 500), dk.area.w);
    try std.testing.expectEqual(@as(f32, 500), dk.area.x);

    dk.side = .floating;
    const f_r = dk.reserve(win);
    try std.testing.expectEqual(win.w, f_r.w);
    try std.testing.expect(dk.area.w >= 320);
}
