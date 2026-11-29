//! Câmera 2D infinita (pan, zoom ancorado no cursor, enquadramento e voo suave):
//! usada pelo grafo de forças (`ui/graph.zig`) e por qualquer tela de canvas/nós.
//! Pura (sem SDL nem ImGui), testada em `zig build test`.
//!
//! Inspirada na câmera de `larperNotes/src/ui/graph.zig` e `canvas_view.zig`.
const std = @import("std");
const layout = @import("../theme/layout.zig");
const Rect = layout.Rect;

pub const Camera = struct {
    /// Posição da câmera no mundo (offset aplicado antes do zoom).
    x: f32 = 0,
    y: f32 = 0,
    zoom: f32 = 1,
    zoom_target: f32 = 1,
    min_zoom: f32 = 0.05,
    max_zoom: f32 = 6.0,
    panning: bool = false,
    /// Zoom pela roda: `{ screen_x, screen_y, world_x, world_y }` mantido fixo sob o mouse.
    anchor: ?[4]f32 = null,
    /// Voo suave até um ponto e zoom no mundo.
    fly: ?Fly = null,

    pub const Fly = struct { x: f32, y: f32, zoom: f32 };

    /// Centro da câmera em coordenadas de tela dentro de `r`.
    pub fn origin(cam: *const Camera, r: Rect) [2]f32 {
        return .{ r.x + r.w / 2 + cam.x * cam.zoom, r.y + r.h / 2 + cam.y * cam.zoom };
    }

    /// Converte ponto do mundo `(wx, wy)` para tela em `r`.
    pub fn worldToScreen(cam: *const Camera, r: Rect, wx: f32, wy: f32) [2]f32 {
        const o = cam.origin(r);
        return .{ o[0] + wx * cam.zoom, o[1] + wy * cam.zoom };
    }

    /// Converte ponto da tela `(sx, sy)` para mundo em `r`.
    pub fn screenToWorld(cam: *const Camera, r: Rect, sx: f32, sy: f32) [2]f32 {
        const o = cam.origin(r);
        return .{ (sx - o[0]) / cam.zoom, (sy - o[1]) / cam.zoom };
    }

    /// Aplica zoom com a roda do mouse mantendo o ponto sob `(mx, my)` parado na tela.
    pub fn zoomAt(cam: *Camera, r: Rect, mx: f32, my: f32, wheel: f32) void {
        if (wheel == 0) return;
        const w = cam.screenToWorld(r, mx, my);
        cam.anchor = .{ mx, my, w[0], w[1] };
        cam.fly = null;
        const factor = std.math.pow(f32, 1.18, std.math.clamp(wheel, -3, 3));
        cam.zoom_target = std.math.clamp(cam.zoom_target * factor, cam.min_zoom, cam.max_zoom);
    }

    /// Arrasta a câmera por `(dx, dy)` pixels de tela.
    pub fn pan(cam: *Camera, dx: f32, dy: f32) void {
        cam.anchor = null;
        cam.fly = null;
        cam.x += dx / cam.zoom;
        cam.y += dy / cam.zoom;
    }

    /// Enquadra uma caixa do mundo `(min_x..max_x, min_y..max_y)` em `r` com folga `pad` (0..1).
    pub fn fitBounds(cam: *Camera, r: Rect, min_x: f32, min_y: f32, max_x: f32, max_y: f32, pad: f32) void {
        const w = @max(max_x - min_x, 40);
        const h = @max(max_y - min_y, 40);
        const cx = (min_x + max_x) / 2;
        const cy = (min_y + max_y) / 2;
        const keep = std.math.clamp(pad, 0.2, 0.98);
        const z = std.math.clamp(@min(r.w * keep / w, r.h * keep / h), cam.min_zoom, @min(cam.max_zoom, 3.5));
        cam.x = -cx;
        cam.y = -cy;
        cam.zoom_target = z;
        cam.anchor = null;
        cam.fly = null;
    }

    /// Inicia um voo suave até `(wx, wy)` com zoom `target_zoom` (<=0 mantém o atual).
    pub fn flyTo(cam: *Camera, wx: f32, wy: f32, target_zoom: f32) void {
        cam.anchor = null;
        const z = if (target_zoom > 0) std.math.clamp(target_zoom, cam.min_zoom, cam.max_zoom) else cam.zoom_target;
        cam.fly = .{ .x = -wx, .y = -wy, .zoom = z };
        cam.zoom_target = z;
    }

    /// Avança as animações da câmera (`dt` em segundos). Devolve `true` se ainda está se mexendo.
    pub fn step(cam: *Camera, r: Rect, dt: f32, instant: bool) bool {
        var moving = false;
        if (cam.fly) |f| {
            if (instant) {
                cam.x = f.x;
                cam.y = f.y;
                cam.zoom = f.zoom;
                cam.zoom_target = f.zoom;
                cam.fly = null;
            } else {
                const k = 1.0 - @exp(-12.0 * dt);
                cam.x += (f.x - cam.x) * k;
                cam.y += (f.y - cam.y) * k;
                cam.zoom += (f.zoom - cam.zoom) * k;
                if (@abs(f.x - cam.x) < 0.2 and @abs(f.y - cam.y) < 0.2 and @abs(f.zoom - cam.zoom) < f.zoom * 0.002) {
                    cam.x = f.x;
                    cam.y = f.y;
                    cam.zoom = f.zoom;
                    cam.fly = null;
                } else moving = true;
            }
            return moving;
        }
        if (instant or cam.zoom == cam.zoom_target) {
            cam.zoom = cam.zoom_target;
        } else {
            const k = 1.0 - @exp(-14.0 * dt);
            const nz = cam.zoom + (cam.zoom_target - cam.zoom) * k;
            if (@abs(cam.zoom_target - nz) < cam.zoom_target * 0.002 or nz == cam.zoom) {
                cam.zoom = cam.zoom_target;
            } else {
                cam.zoom = nz;
                moving = true;
            }
        }
        if (cam.anchor) |a| {
            cam.x = (a[0] - (r.x + r.w / 2)) / cam.zoom - a[2];
            cam.y = (a[1] - (r.y + r.h / 2)) / cam.zoom - a[3];
            if (!moving) cam.anchor = null else moving = true;
        }
        return moving;
    }

    /// Espaçamento adaptativo para uma grade pontilhada (dobra até ficar legível).
    pub fn gridSpacing(cam: *const Camera, base: f32, min_px: f32) f32 {
        var g = base * cam.zoom;
        if (g <= 0.001) return min_px;
        while (g < min_px) g *= 2;
        return g;
    }
};

test "mundo <-> tela e zoom ancorado mantém o ponto sob o mouse" {
    const r: Rect = .{ .x = 100, .y = 50, .w = 800, .h = 600 };
    var cam: Camera = .{};
    const w0 = cam.screenToWorld(r, 620, 410);
    const s0 = cam.worldToScreen(r, w0[0], w0[1]);
    try std.testing.expectApproxEqAbs(@as(f32, 620), s0[0], 0.01);
    try std.testing.expectApproxEqAbs(@as(f32, 410), s0[1], 0.01);

    cam.zoomAt(r, 620, 410, 2);
    var steps: usize = 0;
    while (cam.step(r, 1.0 / 60.0, false) and steps < 120) : (steps += 1) {}
    try std.testing.expect(steps > 1 and steps < 120);
    // O ponto do mundo sob o cursor continua no mesmo pixel da tela.
    const s1 = cam.worldToScreen(r, w0[0], w0[1]);
    try std.testing.expectApproxEqAbs(@as(f32, 620), s1[0], 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 410), s1[1], 0.5);
    // Estabilizado, para de pedir quadros.
    try std.testing.expect(!cam.step(r, 1.0 / 60.0, false));
}

test "flyTo e fitBounds convergem e respeitam instant" {
    const r: Rect = .{ .x = 0, .y = 0, .w = 800, .h = 600 };
    var cam: Camera = .{};
    cam.flyTo(200, -100, 2.0);
    try std.testing.expect(!cam.step(r, 1.0 / 60.0, true));
    const s = cam.worldToScreen(r, 200, -100);
    try std.testing.expectApproxEqAbs(@as(f32, 400), s[0], 0.1);
    try std.testing.expectApproxEqAbs(@as(f32, 300), s[1], 0.1);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0), cam.zoom, 0.01);

    cam.fitBounds(r, -200, -100, 200, 100, 0.8);
    try std.testing.expectApproxEqAbs(@as(f32, 0), cam.x, 0.01);
    try std.testing.expect(cam.zoom_target > 1.0 and cam.zoom_target <= 3.5);
}
