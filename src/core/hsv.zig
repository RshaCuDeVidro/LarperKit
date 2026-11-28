//! Conversões HSV/HSL, quantização de 8 bits por canal e formatação/leitura hex
//! para seletores de cor e editores de tema. Módulo puro (sem SDL/ImGui).
const std = @import("std");
const color = @import("../theme/color.zig");

pub const Rgba = color.Rgba;

pub const Hsv = struct { h: f32, s: f32, v: f32 };
pub const Hsl = struct { h: f32, s: f32, l: f32 };

pub fn toHsv(col: Rgba) Hsv {
    const mx = @max(col.r, @max(col.g, col.b));
    const mn = @min(col.r, @min(col.g, col.b));
    const dlt = mx - mn;
    var h: f32 = 0;
    if (dlt > 1e-6) {
        if (mx == col.r) {
            h = (col.g - col.b) / dlt;
        } else if (mx == col.g) {
            h = 2 + (col.b - col.r) / dlt;
        } else h = 4 + (col.r - col.g) / dlt;
        h = @mod(h / 6, 1);
    }
    return .{ .h = h, .s = if (mx > 1e-6) dlt / mx else 0, .v = mx };
}

pub fn fromHsv(x: Hsv) Rgba {
    const h = @mod(x.h, 1) * 6;
    const i: u32 = @intFromFloat(@floor(h));
    const f = h - @floor(h);
    const p = x.v * (1 - x.s);
    const q = x.v * (1 - x.s * f);
    const t = x.v * (1 - x.s * (1 - f));
    return switch (i % 6) {
        0 => .{ .r = x.v, .g = t, .b = p },
        1 => .{ .r = q, .g = x.v, .b = p },
        2 => .{ .r = p, .g = x.v, .b = t },
        3 => .{ .r = p, .g = q, .b = x.v },
        4 => .{ .r = t, .g = p, .b = x.v },
        else => .{ .r = x.v, .g = p, .b = q },
    };
}

pub fn toHsl(col: Rgba) Hsl {
    const mx = @max(col.r, @max(col.g, col.b));
    const mn = @min(col.r, @min(col.g, col.b));
    const l = (mx + mn) / 2;
    const dlt = mx - mn;
    if (dlt < 1e-6) return .{ .h = 0, .s = 0, .l = l };
    const s = if (l > 0.5) dlt / (2 - mx - mn) else dlt / (mx + mn);
    return .{ .h = toHsv(col).h * 360, .s = s, .l = l };
}

/// `h` em graus (qualquer valor, dá a volta), `s` e `l` de 0 a 1.
pub fn fromHsl(h: f32, s_in: f32, l_in: f32) Rgba {
    const s = std.math.clamp(s_in, 0, 1);
    const l = std.math.clamp(l_in, 0, 1);
    const v = l + s * @min(l, 1 - l);
    const sv: f32 = if (v > 1e-6) 2 * (1 - l / v) else 0;
    return fromHsv(.{ .h = @mod(h, 360) / 360, .s = sv, .v = v });
}

pub fn hueColor(h: f32) Rgba {
    return fromHsv(.{ .h = h, .s = 1, .v = 1 });
}

pub fn q8(x: f32) u8 {
    return @intFromFloat(std.math.clamp(x, 0, 1) * 255.0 + 0.5);
}

/// A cor nos 8 bits por canal que o `.kdl` guarda.
pub fn quantize(col: Rgba) Rgba {
    return .{
        .r = @as(f32, @floatFromInt(q8(col.r))) / 255.0,
        .g = @as(f32, @floatFromInt(q8(col.g))) / 255.0,
        .b = @as(f32, @floatFromInt(q8(col.b))) / 255.0,
        .a = @as(f32, @floatFromInt(q8(col.a))) / 255.0,
    };
}

pub fn packed32(col: Rgba) u32 {
    return (@as(u32, q8(col.r)) << 24) | (@as(u32, q8(col.g)) << 16) | (@as(u32, q8(col.b)) << 8) | q8(col.a);
}

/// `9d7bff` ou `9d7bff80` (sem o `#`).
pub fn hexOf(col: Rgba, buf: []u8) []const u8 {
    if (q8(col.a) == 255) return std.fmt.bufPrint(buf, "{x:0>2}{x:0>2}{x:0>2}", .{ q8(col.r), q8(col.g), q8(col.b) }) catch "";
    return std.fmt.bufPrint(buf, "{x:0>2}{x:0>2}{x:0>2}{x:0>2}", .{ q8(col.r), q8(col.g), q8(col.b), q8(col.a) }) catch "";
}

pub fn parseHex(s_in: []const u8) ?Rgba {
    const s = std.mem.trim(u8, s_in, " #\t");
    if (s.len != 3 and s.len != 6 and s.len != 8) return null;
    return color.parseHex(s) catch null;
}

test "hsv e hsl ida e volta e hex" {
    const cols = [_]Rgba{ Rgba.hex(0x9d7bff), Rgba.hex(0xff6b8b), Rgba.hex(0x000000), Rgba.hex(0xffffff), Rgba.hex(0x2ad4ff), Rgba.hex(0x7ee0a8) };
    for (cols) |col| {
        const back = fromHsv(toHsv(col));
        try std.testing.expectApproxEqAbs(col.r, back.r, 0.002);
        try std.testing.expectApproxEqAbs(col.g, back.g, 0.002);
        try std.testing.expectApproxEqAbs(col.b, back.b, 0.002);
        const l = toHsl(col);
        const b2 = fromHsl(l.h, l.s, l.l);
        try std.testing.expectApproxEqAbs(col.r, b2.r, 0.003);
        try std.testing.expectApproxEqAbs(col.b, b2.b, 0.003);
    }
    var buf: [16]u8 = undefined;
    try std.testing.expectEqualStrings("9d7bff", hexOf(Rgba.hex(0x9d7bff), &buf));
    try std.testing.expectEqualStrings("9d7bff80", hexOf(Rgba.hex(0x9d7bff).alpha(128.0 / 255.0), &buf));
    const parsed = parseHex("#9d7bff").?;
    try std.testing.expectEqual(packed32(Rgba.hex(0x9d7bff)), packed32(parsed));
}
