//! A parte pura do editor visual de temas: gera paletas harmoniosas (escuro e
//! claro) a partir de uma cor de destaque com contraste garantido, gera o código
//! `.kdl` editado sobrescrevendo só os tokens alterados e formata nomes de arquivo.
const std = @import("std");
const kdl = @import("kdl.zig");
const theme_mod = @import("theme.zig");
const hsv = @import("../core/hsv.zig");
const fuzzy = @import("../core/fuzzy.zig");

pub const Token = theme_mod.Token;
pub const Rgba = theme_mod.Rgba;
pub const Edits = std.EnumArray(Token, ?Rgba);
pub const no_edits = Edits.initFill(null);

/// Nome do token como no `.kdl` (`code_bg` → `code-bg`).
pub fn kdlName(tok: Token, buf: []u8) []const u8 {
    const n = @tagName(tok);
    for (n, 0..) |ch, i| buf[i] = if (ch == '_') '-' else ch;
    return buf[0..n.len];
}

fn writeName(out: *std.ArrayList(u8), al: std.mem.Allocator, name: []const u8) !void {
    try out.append(al, '"');
    for (name) |ch| {
        if (ch == '"' or ch == '\\') try out.append(al, '\\');
        try out.append(al, ch);
    }
    try out.append(al, '"');
}

/// O texto do tema `base` com `rename` no lugar do nome (se vier) e, no fim, um
/// bloco `colors mode=dark|light { … }` por modo com os tokens editados.
pub fn buildSource(al: std.mem.Allocator, base: []const u8, rename: ?[]const u8, from: []const u8, eds: *const [2]Edits) ![]u8 {
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(al);
    if (rename) |name| {
        try out.print(al, "// {s}: feito no editor de tema a partir de \"{s}\".\n", .{ name, from });
        var arena = std.heap.ArenaAllocator.init(al);
        defer arena.deinit();
        const nodes = kdl.parse(arena.allocator(), base, null) catch &[_]kdl.Node{};
        const line_no: ?u32 = for (nodes) |n| {
            if (std.mem.eql(u8, n.name, "theme")) break n.line;
        } else null;
        var done = false;
        if (line_no) |ln| {
            var start: usize = 0;
            var k: u32 = 1;
            while (k < ln) : (k += 1) start = (std.mem.indexOfScalarPos(u8, base, start, '\n') orelse base.len - 1) + 1;
            const end = std.mem.indexOfScalarPos(u8, base, start, '\n') orelse base.len;
            const line = base[start..end];
            if (std.mem.indexOf(u8, line, "theme")) |tpos| {
                const after = tpos + "theme".len;
                var a = after;
                while (a < line.len and (line[a] == ' ' or line[a] == '\t')) a += 1;
                var z = a;
                if (a < line.len and line[a] == '"') {
                    z = a + 1;
                    while (z < line.len and line[z] != '"') : (z += 1) {
                        if (line[z] == '\\') z += 1;
                    }
                    z = @min(z + 1, line.len);
                } else {
                    while (z < line.len and line[z] != ' ' and line[z] != '\t' and line[z] != '{') z += 1;
                    if (std.mem.indexOfScalar(u8, line[a..z], '=') != null) z = a;
                }
                if (z == a) {
                    try out.appendSlice(al, base[0 .. start + after]);
                    try out.append(al, ' ');
                    try writeName(&out, al, name);
                    try out.appendSlice(al, base[start + after ..]);
                } else {
                    try out.appendSlice(al, base[0 .. start + a]);
                    try writeName(&out, al, name);
                    try out.appendSlice(al, base[start + z ..]);
                }
                done = true;
            }
        }
        if (!done) {
            try out.appendSlice(al, "theme ");
            try writeName(&out, al, name);
            try out.append(al, '\n');
            try out.appendSlice(al, base);
        }
    } else try out.appendSlice(al, base);

    for (eds, 0..) |*e, mi| {
        var any = false;
        for (e.values) |v| if (v != null) {
            any = true;
        };
        if (!any) continue;
        if (out.items.len > 0 and out.items[out.items.len - 1] != '\n') try out.append(al, '\n');
        try out.print(al, "\n// editor de tema: tokens trocados no modo {s}\ncolors mode={s} {{\n", .{
            if (mi == 0) "escuro" else "claro",
            if (mi == 0) "dark" else "light",
        });
        for (std.enums.values(Token)) |tok| {
            const col = e.get(tok) orelse continue;
            var nb: [32]u8 = undefined;
            var hb: [16]u8 = undefined;
            try out.print(al, "    {s} \"#{s}\"\n", .{ kdlName(tok, &nb), hsv.hexOf(col, &hb) });
        }
        try out.appendSlice(al, "}\n");
    }
    return out.toOwnedSlice(al);
}

/// Nome de arquivo do tema: minúsculas, espaços viram `-`, só o que vale em nome de arquivo.
pub fn slugify(name: []const u8, buf: []u8) []const u8 {
    var fb: [128]u8 = undefined;
    const folded = fuzzy.foldInto(&fb, name);
    var n: usize = 0;
    var dash = false;
    for (folded) |ch| {
        if (n + 1 >= @min(buf.len, 60)) break;
        if (std.ascii.isAlphanumeric(ch) or ch == '_') {
            if (dash and n > 0) {
                buf[n] = '-';
                n += 1;
            }
            dash = false;
            buf[n] = ch;
            n += 1;
        } else dash = true;
    }
    return buf[0..n];
}

/// Paleta inteira e harmoniosa a partir de uma cor de destaque (escuro ou claro),
/// garantindo contraste mínimo de leitura em texto e destaques.
pub fn generate(acc_in: Rgba, light: bool) std.EnumArray(Token, Rgba) {
    const a = hsv.toHsl(acc_in);
    const h = a.h;
    const sat = std.math.clamp(a.s, 0.35, 0.95);
    const ts = @min(sat * 0.45, 0.32);
    var e = std.EnumArray(Token, Rgba).initUndefined();
    const acc = if (light) hsv.fromHsl(h, sat, std.math.clamp(a.l, 0.38, 0.5)) else hsv.fromHsl(h, sat, std.math.clamp(a.l, 0.62, 0.74));
    e.set(.accent, acc);
    if (!light) {
        e.set(.bg, hsv.fromHsl(h, ts, 0.075));
        e.set(.rail, hsv.fromHsl(h, ts, 0.055));
        e.set(.sidebar, hsv.fromHsl(h, ts, 0.095));
        e.set(.surface, hsv.fromHsl(h, ts, 0.11));
        e.set(.elevated, hsv.fromHsl(h, ts, 0.17));
        e.set(.overlay, hsv.fromHsl(h, ts, 0.135));
        e.set(.text, hsv.fromHsl(h, 0.22, 0.90));
        e.set(.muted, hsv.fromHsl(h, 0.14, 0.68));
        e.set(.faint, hsv.fromHsl(h, 0.10, 0.50));
        e.set(.border, hsv.fromHsl(h, 0.60, 0.85).alpha(0.11));
        e.set(.hover, hsv.fromHsl(h, 0.60, 0.85).alpha(0.07));
        e.set(.link, hsv.fromHsl(h - 32, sat * 0.85, 0.74));
        e.set(.mention, hsv.fromHsl(h + 48, sat, 0.72));
        e.set(.code_bg, hsv.fromHsl(h, ts, 0.045));
        e.set(.online, hsv.fromHsl(150, std.math.clamp(sat, 0.45, 0.75), 0.66));
        e.set(.idle, hsv.fromHsl(40, 0.90, 0.66));
        e.set(.dnd, hsv.fromHsl(352, std.math.clamp(sat, 0.6, 0.9), 0.68));
        e.set(.danger, hsv.fromHsl(352, std.math.clamp(sat, 0.6, 0.9), 0.68));
        e.set(.bubble_other, hsv.fromHsl(h, ts, 0.15));
        e.set(.shadow, hsv.fromHsl(h, 0.50, 0.02).alpha(0.6));
    } else {
        e.set(.bg, hsv.fromHsl(h, ts, 0.975));
        e.set(.rail, hsv.fromHsl(h, ts, 0.93));
        e.set(.sidebar, hsv.fromHsl(h, ts, 0.955));
        e.set(.surface, hsv.fromHsl(h, ts * 0.6, 0.99));
        e.set(.elevated, Rgba.white);
        e.set(.overlay, Rgba.white);
        e.set(.text, hsv.fromHsl(h, 0.25, 0.18));
        e.set(.muted, hsv.fromHsl(h, 0.12, 0.42));
        e.set(.faint, hsv.fromHsl(h, 0.08, 0.58));
        e.set(.border, hsv.fromHsl(h, 0.40, 0.25).alpha(0.12));
        e.set(.hover, hsv.fromHsl(h, 0.40, 0.25).alpha(0.05));
        e.set(.link, hsv.fromHsl(h - 32, sat * 0.85, 0.40));
        e.set(.mention, hsv.fromHsl(h + 48, sat, 0.44));
        e.set(.code_bg, hsv.fromHsl(h, ts, 0.94));
        e.set(.online, hsv.fromHsl(150, 0.60, 0.34));
        e.set(.idle, hsv.fromHsl(36, 0.85, 0.40));
        e.set(.dnd, hsv.fromHsl(352, 0.70, 0.46));
        e.set(.danger, hsv.fromHsl(352, 0.70, 0.46));
        e.set(.bubble_other, hsv.fromHsl(h, ts, 0.92));
        e.set(.shadow, hsv.fromHsl(h, 0.50, 0.20).alpha(0.14));
    }
    const bg = e.get(.bg);
    inline for (.{ .accent, .link, .mention, .online, .idle, .dnd, .danger }) |t| {
        e.set(t, readable(e.get(t), bg, if (t == .accent) 3.4 else 3.0, light));
    }
    const accf = e.get(.accent);
    e.set(.selected, accf.alpha(if (light) 0.12 else 0.2));
    const ink = hsv.fromHsl(h, 0.4, 0.08);
    const acc_txt = if (ink.contrast(accf) > Rgba.white.contrast(accf)) ink else Rgba.white;
    e.set(.accent_text, acc_txt);
    e.set(.bubble_self, accf);
    e.set(.bubble_self_text, acc_txt);
    return e;
}

fn readable(col: Rgba, bg: Rgba, min: f32, light: bool) Rgba {
    var x = hsv.toHsl(col);
    var out = col;
    var i: usize = 0;
    while (out.contrast(bg) < min and i < 40) : (i += 1) {
        x.l = std.math.clamp(x.l + (if (light) @as(f32, -0.02) else 0.02), 0, 1);
        out = hsv.fromHsl(x.h, x.s, x.l).alpha(col.a);
    }
    return out;
}

test "paleta gerada pelo destaque tem contraste nos dois modos" {
    for ([_]u32{ 0x9d7bff, 0xff6b8b, 0x39ff88, 0x2ad4ff, 0xffd166, 0x808080 }) |hx| {
        for ([_]bool{ false, true }) |light| {
            const p = generate(Rgba.hex(hx), light);
            try std.testing.expect(p.get(.text).contrast(p.get(.bg)) >= 7);
            try std.testing.expect(p.get(.accent).contrast(p.get(.bg)) >= 3);
            try std.testing.expect(p.get(.accent_text).contrast(p.get(.accent)) >= 3);
        }
    }
}

test "buildSource renomeia e aplica tokens editados nos dois modos" {
    const gpa = std.testing.allocator;
    const base = "theme \"base\"\nlayout { spacer }\n";
    var ed: [2]Edits = .{ no_edits, no_edits };
    ed[0].set(.accent, hsv.quantize(Rgba.hex(0x123456)));
    ed[1].set(.link, hsv.quantize(Rgba.hex(0xabcdef)));
    const src = try buildSource(gpa, base, "meu tema", "base", &ed);
    defer gpa.free(src);
    var t_dark = try theme_mod.loadWith(gpa, src, .{ .mode = .dark }, null);
    defer t_dark.deinit();
    try std.testing.expectEqualStrings("meu tema", t_dark.name);
    try std.testing.expectEqual(hsv.packed32(Rgba.hex(0x123456)), hsv.packed32(t_dark.c(.accent)));
    var t_light = try theme_mod.loadWith(gpa, src, .{ .mode = .light }, null);
    defer t_light.deinit();
    try std.testing.expectEqual(hsv.packed32(Rgba.hex(0xabcdef)), hsv.packed32(t_light.c(.link)));
}

test "slugify dobra acentos e gera nome seguro" {
    var b: [64]u8 = undefined;
    try std.testing.expectEqualStrings("nebulosa-meu", slugify("Nebulosa meu", &b));
    try std.testing.expectEqualStrings("ceu-de-verao", slugify("  Céu de Verão!! ", &b));
    try std.testing.expectEqualStrings("", slugify("///", &b));
}
