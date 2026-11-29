//! Barrinhas do visualizador de áudio: FFT iterativa (1024 pontos, janela de Hann)
//! e energia em `n` faixas logarítmicas (50 Hz–16 kHz) na escala -60 dB a 0 dB (0–255),
//! mais suavização assimétrica (sobe rápido, desce devagar).
//!
//! Origem: `larperCord/src/core/audio_bandas.zig`.
const std = @import("std");

pub const n = 24;
pub const janela = 1024;
const f_min: f32 = 50;
const f_max: f32 = 16_000;
const db_min: f32 = -60;

/// FFT complexa no lugar (Cooley-Tukey iterativa). `re.len` = `im.len` = potência de 2.
pub fn fft(re: []f32, im: []f32) void {
    const len = re.len;
    std.debug.assert(len == im.len and std.math.isPowerOfTwo(len));
    var j: usize = 0;
    for (1..len) |i| {
        var bit = len >> 1;
        while (j & bit != 0) : (bit >>= 1) j ^= bit;
        j |= bit;
        if (i < j) {
            std.mem.swap(f32, &re[i], &re[j]);
            std.mem.swap(f32, &im[i], &im[j]);
        }
    }
    var size: usize = 2;
    while (size <= len) : (size <<= 1) {
        const ang = -2.0 * std.math.pi / @as(f32, @floatFromInt(size));
        const wr = @cos(ang);
        const wi = @sin(ang);
        var start: usize = 0;
        while (start < len) : (start += size) {
            var cr: f32 = 1;
            var ci: f32 = 0;
            for (0..size / 2) |k| {
                const a = start + k;
                const b = a + size / 2;
                const tr = re[b] * cr - im[b] * ci;
                const ti = re[b] * ci + im[b] * cr;
                re[b] = re[a] - tr;
                im[b] = im[a] - ti;
                re[a] += tr;
                im[a] += ti;
                const nr = cr * wr - ci * wi;
                ci = cr * wi + ci * wr;
                cr = nr;
            }
        }
    }
}

/// Onde cada faixa começa (em bins da FFT); a última posição é o fim da última.
pub fn limites(rate: u32) [n + 1]usize {
    const bin_hz = @as(f32, @floatFromInt(rate)) / janela;
    const top = @min(f_max, @as(f32, @floatFromInt(rate)) / 2 - bin_hz);
    const ratio = std.math.pow(f32, top / f_min, 1.0 / @as(f32, n));
    var out: [n + 1]usize = undefined;
    var f = f_min;
    for (&out, 0..) |*b, i| {
        var bin: usize = @intFromFloat(@round(f / bin_hz));
        if (i > 0) bin = @max(bin, out[i - 1] + 1);
        b.* = @min(bin, janela / 2 - (n - i));
        f *= ratio;
    }
    for (1..n + 1) |i| out[i] = @max(out[i], out[i - 1] + 1);
    return out;
}

/// A faixa onde cai a frequência `hz`.
pub fn daFrequencia(hz: f32, rate: u32) usize {
    const lim = limites(rate);
    const bin: usize = @intFromFloat(@round(hz * janela / @as(f32, @floatFromInt(rate))));
    for (0..n) |i| if (bin < lim[i + 1]) return i;
    return n - 1;
}

/// As faixas das últimas `janela` amostras (mono, -1…1).
pub fn calcular(samples: *const [janela]f32, rate: u32, out: *[n]u8) void {
    var re: [janela]f32 = undefined;
    var im: [janela]f32 = @splat(0);
    for (samples, 0..) |s, i| {
        const w = 0.5 - 0.5 * @cos(2 * std.math.pi * @as(f32, @floatFromInt(i)) / (janela - 1));
        re[i] = s * w;
    }
    fft(&re, &im);
    const lim = limites(rate);
    const full: f32 = janela / 4;
    for (0..n) |b| {
        var peak: f32 = 0;
        for (lim[b]..lim[b + 1]) |k| peak = @max(peak, re[k] * re[k] + im[k] * im[k]);
        const mag = @sqrt(peak) / full;
        const db = if (mag > 1e-9) 20 * std.math.log10(mag) else db_min;
        const k01 = std.math.clamp((db - db_min) / -db_min, 0, 1);
        out[b] = @intFromFloat(@round(k01 * 255));
    }
}

/// Uma barra na tela indo até o valor novo: sobe rápido, desce devagar (`dt` em segundos).
pub fn suavizar(atual: f32, alvo: f32, dt: f32) f32 {
    if (alvo >= atual) return atual + (alvo - atual) * @min(1, dt * 30);
    return @max(alvo, atual - dt * 2.2);
}

test "FFT: uma senoide cai no bin dela" {
    var re: [64]f32 = undefined;
    var im: [64]f32 = @splat(0);
    for (&re, 0..) |*x, i| x.* = @sin(2 * std.math.pi * 5 * @as(f32, @floatFromInt(i)) / 64);
    fft(&re, &im);
    try std.testing.expectApproxEqAbs(@as(f32, 32), @sqrt(re[5] * re[5] + im[5] * im[5]), 1e-3);
    try std.testing.expectApproxEqAbs(@as(f32, 0), @sqrt(re[6] * re[6] + im[6] * im[6]), 1e-3);
}

test "faixas: silêncio é zero e um tom acende só a faixa dele" {
    var buf: [janela]f32 = @splat(0);
    var out: [n]u8 = undefined;
    calcular(&buf, 48000, &out);
    for (out) |v| try std.testing.expectEqual(@as(u8, 0), v);
    for (&buf, 0..) |*x, i| x.* = 0.5 * @sin(2 * std.math.pi * 2000 * @as(f32, @floatFromInt(i)) / 48000);
    calcular(&buf, 48000, &out);
    const at = daFrequencia(2000, 48000);
    try std.testing.expectEqual(at, std.mem.indexOfMax(u8, &out));
    try std.testing.expect(out[at] > 210 and out[at] < 245);
    try std.testing.expect(suavizar(0, 1, 1.0 / 30.0) == 1);
    try std.testing.expect(suavizar(1, 0, 1.0 / 30.0) > 0.9);
}
