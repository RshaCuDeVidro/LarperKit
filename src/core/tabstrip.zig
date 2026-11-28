//! A conta da faixa de abas (sem desenho): quanto cada aba ganha de largura,
//! quanto rolar para a ativa aparecer inteira e o desbotado das pontas quando
//! a faixa rola. Quem desenha é `ui/tabs.zig`.
const std = @import("std");

/// Largura de cada uma das `n` abas em `avail`: divide o espaço, sem passar de
/// `max_w` e sem ficar menor que `min_w` (aí a faixa rola).
pub fn tabWidth(n: usize, avail: f32, min_w: f32, max_w: f32) f32 {
    if (n == 0) return max_w;
    const share = avail / @as(f32, @floatFromInt(n));
    return std.math.clamp(share, min_w, @max(min_w, max_w));
}

/// Quanto dá para rolar: o que sobra do conteúdo além da vista.
pub fn maxScroll(content: f32, view: f32) f32 {
    return @max(0, content - view);
}

pub fn clampScroll(scroll: f32, content: f32, view: f32) f32 {
    return std.math.clamp(scroll, 0, maxScroll(content, view));
}

/// A rolagem mais perto de `scroll` que mostra [x, x + w) inteira numa vista de
/// largura `view` (a aba maior que a vista encosta pelo começo).
pub fn reveal(scroll: f32, view: f32, x: f32, w: f32, content: f32) f32 {
    var s = scroll;
    if (x + w > s + view) s = x + w - view;
    if (x < s) s = x;
    return clampScroll(s, content, view);
}

/// Alfa de um ponto em `x` da faixa [x0, x1) com desbotado de `fade` pixels nas
/// pontas que têm conteúdo escondido (`left`/`right`).
pub fn edgeFade(x: f32, x0: f32, x1: f32, fade: f32, left: bool, right: bool) f32 {
    var k: f32 = 1;
    if (fade <= 0) return k;
    if (left) k = @min(k, std.math.clamp((x - x0) / fade, 0, 1));
    if (right) k = @min(k, std.math.clamp((x1 - x) / fade, 0, 1));
    return k;
}

test "abas dividem o espaço entre o mínimo e o máximo" {
    try std.testing.expectEqual(@as(f32, 180), tabWidth(2, 1000, 100, 180));
    try std.testing.expectEqual(@as(f32, 125), tabWidth(8, 1000, 100, 180));
    const w = tabWidth(20, 1000, 100, 180);
    try std.testing.expectEqual(@as(f32, 100), w);
    try std.testing.expect(w * 20 > 1000);
    try std.testing.expectEqual(@as(f32, 180), tabWidth(0, 1000, 100, 180));
}

test "rolagem mostra a aba ativa inteira e não passa das pontas" {
    try std.testing.expectEqual(@as(f32, 400), reveal(0, 300, 600, 100, 1000));
    try std.testing.expectEqual(@as(f32, 400), reveal(400, 300, 450, 100, 1000));
    try std.testing.expectEqual(@as(f32, 100), reveal(400, 300, 100, 100, 1000));
    try std.testing.expectEqual(@as(f32, 0), reveal(50, 1200, 600, 100, 1000));
    try std.testing.expectEqual(@as(f32, 700), clampScroll(5000, 1000, 300));
    try std.testing.expectEqual(@as(f32, 0), clampScroll(-20, 1000, 300));
}

test "desbotado só nas pontas com conteúdo escondido" {
    try std.testing.expectEqual(@as(f32, 1), edgeFade(5, 0, 100, 20, false, false));
    try std.testing.expectEqual(@as(f32, 0.25), edgeFade(5, 0, 100, 20, true, false));
    try std.testing.expectEqual(@as(f32, 0.5), edgeFade(90, 0, 100, 20, true, true));
    try std.testing.expectEqual(@as(f32, 1), edgeFade(50, 0, 100, 20, true, true));
}
