//! Sons da interface, opcionais e baixinhos, gerados na hora (sem arquivos de
//! áudio): senos e triângulos com poucos harmônicos, ataque suave e queda
//! exponencial. Cada som entra e sai com rampa de alguns milissegundos para
//! não estalar e nunca passa de 0.22 de pico.
const std = @import("std");

pub const Sound = enum { done, pop, open, close, tick, err, delete };

/// Pico máximo de qualquer som (amostras em -1..1).
pub const max_peak: f32 = 0.22;

/// Rampa de entrada de cada som (e a menor rampa de saída).
const edge_ms: f32 = 4.0;

/// Duração de cada som em milissegundos.
pub fn durationMs(sound: Sound) u32 {
    return switch (sound) {
        .done => 220,
        .pop => 60,
        .open, .close => 90,
        .tick => 25,
        .err => 160,
        .delete => 120,
    };
}

fn peakOf(sound: Sound) f32 {
    return switch (sound) {
        .done => 0.20,
        .pop => 0.17,
        .open, .close => 0.14,
        .tick => 0.11,
        .err => 0.17,
        .delete => 0.13,
    };
}

/// Acrescenta em `out` as amostras mono do som (em -1..1).
pub fn render(gpa: std.mem.Allocator, sound: Sound, sample_rate: u32, out: *std.ArrayList(f32)) !void {
    if (sample_rate < 1000) return error.InvalidSampleRate;
    const sr: f32 = @floatFromInt(sample_rate);
    const ms: f32 = @floatFromInt(durationMs(sound));
    const n: usize = @intFromFloat(@round(sr * ms / 1000.0));
    const start = out.items.len;
    try out.appendNTimes(gpa, 0, n);
    const buf = out.items[start..];
    switch (sound) {
        .done => {
            note(buf, sr, .{ .at = 0.000, .freq = 783.99, .attack = 0.005, .tau = 0.060, .amp = 0.75 });
            note(buf, sr, .{ .at = 0.070, .freq = 1046.50, .attack = 0.005, .tau = 0.075, .amp = 1.0 });
        },
        .pop => glide(buf, sr, .{ .from = 900, .to = 280, .attack = 0.003, .tau = 0.016 }),
        .open => glide(buf, sr, .{ .from = 420, .to = 840, .attack = 0.008, .tau = 0.045 }),
        .close => glide(buf, sr, .{ .from = 840, .to = 420, .attack = 0.008, .tau = 0.045 }),
        .tick => note(buf, sr, .{ .at = 0, .freq = 1800, .attack = 0.002, .tau = 0.005, .amp = 1.0 }),
        .err => {
            note(buf, sr, .{ .at = 0.000, .freq = 293.66, .attack = 0.006, .tau = 0.035, .amp = 1.0, .triangle = true });
            note(buf, sr, .{ .at = 0.080, .freq = 220.00, .attack = 0.006, .tau = 0.045, .amp = 1.0, .triangle = true });
        },
        .delete => swish(buf, sr),
    }
    edges(buf, sr, ms * 0.12);
    normalize(buf, peakOf(sound));
}

const Note = struct {
    at: f32,
    freq: f32,
    attack: f32,
    tau: f32,
    amp: f32,
    triangle: bool = false,
};

fn note(buf: []f32, sr: f32, n: Note) void {
    const first: usize = @intFromFloat(@round(n.at * sr));
    var i = first;
    while (i < buf.len) : (i += 1) {
        const t = @as(f32, @floatFromInt(i - first)) / sr;
        const ph = 2.0 * std.math.pi * n.freq * t;
        const w = if (n.triangle) triangle(ph) + 0.08 * harmonic(ph, n.freq, 2, sr) else voice(ph, n.freq, sr);
        buf[i] += n.amp * envelope(t, n.attack, n.tau) * w;
    }
}

const Glide = struct { from: f32, to: f32, attack: f32, tau: f32 };

fn glide(buf: []f32, sr: f32, g: Glide) void {
    const total: f32 = @floatFromInt(buf.len);
    var phase: f32 = 0;
    for (buf, 0..) |*s, i| {
        const x = @as(f32, @floatFromInt(i)) / total;
        const f = g.from * std.math.pow(f32, g.to / g.from, x);
        const t = @as(f32, @floatFromInt(i)) / sr;
        s.* += envelope(t, g.attack, g.tau) * voice(phase, f, sr);
        phase += 2.0 * std.math.pi * f / sr;
        if (phase > 2.0 * std.math.pi) phase -= 2.0 * std.math.pi;
    }
}

fn swish(buf: []f32, sr: f32) void {
    var rng: u32 = 0x9E3779B9;
    var svf: Svf = .{};
    const total: f32 = @floatFromInt(buf.len);
    for (buf, 0..) |*s, i| {
        const x = @as(f32, @floatFromInt(i)) / total;
        const fc = @min(3200.0 * std.math.pow(f32, 500.0 / 3200.0, x), sr * 0.45);
        const t = @as(f32, @floatFromInt(i)) / sr;
        s.* = envelope(t, 0.012, 0.045) * svf.bandpass(noise(&rng), fc, sr, 1.1);
    }
}

fn voice(ph: f32, freq: f32, sr: f32) f32 {
    return @sin(ph) + 0.18 * harmonic(ph, freq, 2, sr) + 0.05 * harmonic(ph, freq, 3, sr);
}

fn harmonic(ph: f32, freq: f32, k: f32, sr: f32) f32 {
    if (freq * k >= sr * 0.5) return 0;
    return @sin(ph * k);
}

fn triangle(ph: f32) f32 {
    return (2.0 / std.math.pi) * std.math.asin(@sin(ph));
}

fn envelope(t: f32, attack: f32, tau: f32) f32 {
    if (t < attack) {
        const s = @sin(0.5 * std.math.pi * t / attack);
        return s * s;
    }
    return @exp(-(t - attack) / tau);
}

fn noise(state: *u32) f32 {
    var x = state.*;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    state.* = x;
    return @as(f32, @floatFromInt(x)) / 2147483648.0 - 1.0;
}

const Svf = struct {
    ic1: f32 = 0,
    ic2: f32 = 0,

    fn bandpass(f: *Svf, in: f32, fc: f32, sr: f32, q: f32) f32 {
        const g = @tan(std.math.pi * fc / sr);
        const k = 1.0 / q;
        const a1 = 1.0 / (1.0 + g * (g + k));
        const a2 = g * a1;
        const a3 = g * a2;
        const v3 = in - f.ic2;
        const v1 = a1 * f.ic1 + a2 * v3;
        const v2 = f.ic2 + a2 * f.ic1 + a3 * v3;
        f.ic1 = 2.0 * v1 - f.ic1;
        f.ic2 = 2.0 * v2 - f.ic2;
        return v1;
    }
};

fn edges(buf: []f32, sr: f32, out_ms: f32) void {
    if (buf.len < 2) {
        for (buf) |*s| s.* = 0;
        return;
    }
    ramp(buf, sr, edge_ms, false);
    ramp(buf, sr, @max(edge_ms, out_ms), true);
}

fn ramp(buf: []f32, sr: f32, ms: f32, at_end: bool) void {
    const want: usize = @intFromFloat(@ceil(ms * sr / 1000.0));
    const len = @max(@as(usize, 1), @min(want, buf.len / 2));
    const fl: f32 = @floatFromInt(len);
    for (0..len) |k| {
        const g = 0.5 - 0.5 * @cos(std.math.pi * @as(f32, @floatFromInt(k)) / fl);
        if (at_end) buf[buf.len - 1 - k] *= g else buf[k] *= g;
    }
}

fn normalize(buf: []f32, target: f32) void {
    var peak: f32 = 0;
    for (buf) |s| peak = @max(peak, @abs(s));
    if (peak <= 0 or !std.math.isFinite(peak)) return;
    const k = @min(target, max_peak) / peak;
    for (buf) |*s| s.* *= k;
}

test "duração, pico e bordas de todos os sons" {
    const gpa = std.testing.allocator;
    for ([_]u32{ 8000, 22050, 44100, 48000, 96000 }) |sr| {
        for (std.enums.values(Sound)) |sound| {
            var out: std.ArrayList(f32) = .empty;
            defer out.deinit(gpa);
            try out.append(gpa, 0.5);
            try render(gpa, sound, sr, &out);
            try std.testing.expectEqual(@as(f32, 0.5), out.items[0]);
            const buf = out.items[1..];
            const expected = @as(f64, @floatFromInt(sr)) * @as(f64, @floatFromInt(durationMs(sound))) / 1000.0;
            try std.testing.expect(@abs(@as(f64, @floatFromInt(buf.len)) - expected) <= 1.0);
            var peak: f32 = 0;
            var jump: f32 = 0;
            for (buf, 0..) |s, i| {
                try std.testing.expect(std.math.isFinite(s));
                peak = @max(peak, @abs(s));
                if (i > 0) jump = @max(jump, @abs(s - buf[i - 1]));
            }
            try std.testing.expect(peak <= max_peak + 1e-6);
            try std.testing.expect(peak > 0.05);
            try std.testing.expect(@abs(buf[0]) < 1e-4);
            try std.testing.expect(@abs(buf[buf.len - 1]) < 1e-4);
            if (sr >= 44100) try std.testing.expect(jump < 0.12);
        }
    }
}

test "durações aproximadas e sons repetíveis" {
    const gpa = std.testing.allocator;
    try std.testing.expectEqual(@as(u32, 220), durationMs(.done));
    try std.testing.expectEqual(@as(u32, 25), durationMs(.tick));
    var a: std.ArrayList(f32) = .empty;
    defer a.deinit(gpa);
    var b: std.ArrayList(f32) = .empty;
    defer b.deinit(gpa);
    try render(gpa, .delete, 48000, &a);
    try render(gpa, .delete, 48000, &b);
    try std.testing.expectEqualSlices(f32, a.items, b.items);
    try std.testing.expectError(error.InvalidSampleRate, render(gpa, .pop, 0, &a));
}
