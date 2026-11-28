//! Busca aproximada para paletas e listas (estilo Sublime/VS Code): as letras da
//! consulta aparecem na ordem, ignorando caixa e acentos latinos comuns; ganha
//! ponto quem casa no começo de palavra e em sequência. Devolve também os offsets
//! em bytes casados no texto original, para desenhar em destaque.
const std = @import("std");

/// Dobra um caractere UTF-8 (ASCII e Latin-1 comum: áàâãäéêíóôõúüç…) para
/// minúscula ASCII. Outros caracteres passam como 0 (comparados por bytes).
pub fn foldLatin(cp: u21) u21 {
    if (cp >= 'A' and cp <= 'Z') return cp + 32;
    return switch (cp) {
        0xC0...0xC5, 0xE0...0xE5 => 'a',
        0xC7, 0xE7 => 'c',
        0xC8...0xCB, 0xE8...0xEB => 'e',
        0xCC...0xCF, 0xEC...0xEF => 'i',
        0xD1, 0xF1 => 'n',
        0xD2...0xD6, 0xF2...0xF6 => 'o',
        0xD9...0xDC, 0xF9...0xFC => 'u',
        0xDD, 0xFD, 0xFF => 'y',
        else => cp,
    };
}

/// Dobra `src` para minúsculas sem acento em `buf` (para ordenação, slugs e busca).
pub fn foldInto(buf: []u8, src: []const u8) []const u8 {
    var n: usize = 0;
    var i: usize = 0;
    while (i < src.len) {
        const len = std.unicode.utf8ByteSequenceLength(src[i]) catch 1;
        const end = @min(i + len, src.len);
        const cp = std.unicode.utf8Decode(src[i..end]) catch @as(u21, src[i]);
        const f = foldLatin(cp);
        var enc: [4]u8 = undefined;
        const elen = std.unicode.utf8Encode(f, &enc) catch 1;
        if (n + elen > buf.len) break;
        @memcpy(buf[n..][0..elen], enc[0..elen]);
        n += elen;
        i = end;
    }
    return buf[0..n];
}

/// Pontuação de `query` em `text`, ou `null` se não casa.
/// Se `marks` não for nulo, recebe o offset em bytes de cada caractere casado em `text`.
pub fn score(query: []const u8, text: []const u8, marks: ?*std.ArrayList(u16), gpa: ?std.mem.Allocator) ?i32 {
    if (marks) |m| m.clearRetainingCapacity();
    if (query.len == 0) return 0;

    var q_cps: [128]u21 = undefined;
    var q_len: usize = 0;
    {
        var i: usize = 0;
        while (i < query.len and q_len < q_cps.len) {
            const len = std.unicode.utf8ByteSequenceLength(query[i]) catch 1;
            const end = @min(i + len, query.len);
            const cp = foldLatin(std.unicode.utf8Decode(query[i..end]) catch @as(u21, query[i]));
            i = end;
            if (cp == ' ') continue;
            q_cps[q_len] = cp;
            q_len += 1;
        }
    }
    if (q_len == 0) return 0;

    var qi: usize = 0;
    var s: i32 = 0;
    var last_idx: ?usize = null;
    var first_idx: ?usize = null;
    var ti: usize = 0;
    var char_idx: usize = 0;
    var prev_cp: u21 = 0;
    var prefix_ok = true;
    var exact_len = true;

    while (ti < text.len) : (char_idx += 1) {
        const len = std.unicode.utf8ByteSequenceLength(text[ti]) catch 1;
        const end = @min(ti + len, text.len);
        const raw = std.unicode.utf8Decode(text[ti..end]) catch @as(u21, text[ti]);
        const cp = foldLatin(raw);

        if (qi < q_len and cp == q_cps[qi]) {
            var bonus: i32 = 10;
            const is_upper = raw >= 'A' and raw <= 'Z';
            const prev_lower = prev_cp >= 'a' and prev_cp <= 'z';
            const at_start = char_idx == 0 or isSep(prev_cp) or (is_upper and prev_lower);
            if (at_start) bonus += 8;
            if (last_idx) |l| {
                if (l + 1 == char_idx) bonus += 6 else bonus -= @intCast(@min(char_idx - l, 6));
            }
            if (first_idx == null) first_idx = char_idx;
            if (char_idx != qi) prefix_ok = false;
            s += bonus;
            last_idx = char_idx;
            if (marks) |m| if (gpa) |al| if (ti <= std.math.maxInt(u16)) m.append(al, @intCast(ti)) catch {};
            qi += 1;
        } else {
            if (qi < q_len and char_idx < q_len) prefix_ok = false;
            exact_len = false;
        }
        prev_cp = raw;
        ti = end;
    }

    if (qi < q_len) {
        if (marks) |m| m.clearRetainingCapacity();
        return null;
    }
    s -= @intCast(@min(char_idx / 4, 24));
    s -= @intCast(@min(first_idx orelse 0, 15));
    if (prefix_ok) s += 25;
    if (prefix_ok and exact_len and char_idx == q_len) s += 40;
    return s;
}

/// Versão simples sem coletar marcas.
pub fn match(query: []const u8, text: []const u8) ?i32 {
    return score(query, text, null, null);
}

fn isSep(cp: u21) bool {
    return cp == ' ' or cp == '/' or cp == '-' or cp == '_' or cp == '.' or cp == '(' or cp == '#' or cp == ':';
}

test "casa na ordem, ignora acento e prefere começo de palavra" {
    const gpa = std.testing.allocator;
    try std.testing.expect(match("gr", "# geral") != null);
    try std.testing.expect(match("xyz", "# geral") == null);
    try std.testing.expect(match("bv", "Bem-vindo").? > match("bv", "obvio").?);
    try std.testing.expect(match("zig", "# zig — Zig Brasil").? > match("zig", "Faculdade: zoeira inteligente geral").?);
    try std.testing.expectEqual(@as(?i32, 0), match("", "qualquer"));
    // Acentos dobrados com offsets em bytes preservados no texto original.
    var marks: std.ArrayList(u16) = .empty;
    defer marks.deinit(gpa);
    const s = "Configuração";
    try std.testing.expect(score("racao", s, &marks, gpa) != null);
    try std.testing.expectEqual(@as(usize, 5), marks.items.len);
    try std.testing.expectEqualStrings("ç", s[marks.items[2]..][0..2]);
    try std.testing.expectEqualStrings("ã", s[marks.items[3]..][0..2]);
    try std.testing.expectEqualStrings("o", s[marks.items[4]..][0..1]);
}
