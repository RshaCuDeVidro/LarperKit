//! Contexto de desenho passado a todos os componentes, mais as primitivas
//! (retângulos, texto, sombras, áreas clicáveis, propriedades do nó).
//!
//! O `Ctx` tem só o que o desenho precisa (o tema, as fontes, as listas do ImGui, o
//! mouse). O app guarda o estado dele num contexto próprio, com este dentro, e chega nele
//! com `@fieldParentPtr` quando precisa.
const std = @import("std");
const c = @import("c");
const kdl = @import("../theme/kdl.zig");
const theme_mod = @import("../theme/theme.zig");
const layout = @import("../theme/layout.zig");
const family = @import("family.zig");
const bidi = @import("bidi.zig");
const anim = @import("anim.zig");
const fx = @import("fx.zig");
const qa = @import("qa.zig");
const insp = @import("../inspect/captura.zig");
const qr_mod = @import("../core/qr.zig");

pub const Rgba = theme_mod.Rgba;
pub const Rect = layout.Rect;
pub const Token = theme_mod.Token;
pub const Weight = family.Weight;
pub const Family = family.Family;

/// As famílias que o tema pede pelo nome (`font="Liberation Serif"`), carregadas ao aplicar
/// o tema: quem carrega as fontes responde.
pub const Fontes = struct {
    ptr: *anyopaque,
    findFn: *const fn (ptr: *anyopaque, name: []const u8) ?*Family,

    pub fn find(f: Fontes, name: []const u8) ?*Family {
        return f.findFn(f.ptr, name);
    }
};

pub const Ctx = struct {
    th: *const theme_mod.Theme,
    /// null: só `ui` e `mono`.
    fonts: ?Fontes = null,
    ui: *Family,
    mono: *Family,
    dl: *c.ImDrawList,
    fg: *c.ImDrawList,
    io: *c.ImGuiIO,
    /// Onde os efeitos criam texturas (fx.zig). null (os testes, sem janela): os efeitos
    /// com textura ficam de fora.
    renderer: ?*c.SDL_Renderer = null,
    mouse: c.ImVec2,
    now_ms: i64,
    win: Rect,
    /// Algum elemento clicável está sob o mouse neste quadro.
    hot: bool = false,
    /// O quadro é o de uma janela flutuante (outro contexto do ImGui, outra janela): o que
    /// é só da principal fica de fora.
    pip: bool = false,

    pub fn col(ctx: *const Ctx, t: Token) Rgba {
        return ctx.th.c(t);
    }

    /// Família pedida pelo nó (`font="mono"`) ou a da interface.
    /// Família pedida pelo nó: `font=mono`, `font=ui` ou o nome de qualquer
    /// fonte instalada (`font="Liberation Serif"`), carregada ao aplicar o tema.
    pub fn familyFor(ctx: *const Ctx, n: *const kdl.Node) *Family {
        const f = n.str("font") orelse return ctx.ui;
        if (std.mem.eql(u8, f, "mono")) return ctx.mono;
        if (std.mem.eql(u8, f, "ui")) return ctx.ui;
        const fs = ctx.fonts orelse return ctx.ui;
        return fs.find(f) orelse ctx.ui;
    }

    pub fn hovering(ctx: *const Ctx, r: Rect) bool {
        return r.contains(ctx.mouse.x, ctx.mouse.y);
    }

    /// Véu atrás de modais e paletas: cor de sombra do tema com opacidade proporcional a `k`.
    pub fn veil(ctx: *const Ctx, k: f32) Rgba {
        const sh = ctx.th.c(.shadow);
        return .{ .r = sh.r * 0.6, .g = sh.g * 0.6, .b = sh.b * 0.6, .a = 0.5 * std.math.clamp(k, 0, 1) };
    }
};

// --- Propriedades dos nós -------------------------------------------------

pub fn pstr(n: *const kdl.Node, key: []const u8, default: []const u8) []const u8 {
    return n.str(key) orelse default;
}

pub fn pnum(n: *const kdl.Node, key: []const u8, default: f32) f32 {
    return if (n.num(key)) |x| @floatCast(std.math.clamp(x, -20_000, 20_000)) else default;
}

/// Tema do quadro atual, para resolver `$opção` nas propriedades.
pub var opt_theme: ?*const theme_mod.Theme = null;

/// Booleano do nó; aceita `"$opção"` (uma opção do tema nas Configurações).
pub fn pflag(n: *const kdl.Node, key: []const u8, default: bool) bool {
    const val = n.prop(key) orelse return default;
    if (val.asString()) |s| if (s.len > 1 and s[0] == '$') {
        // "$!opção" = o contrário da opção.
        const neg = s[1] == '!';
        const t = opt_theme orelse return default;
        const on = t.option(s[if (neg) 2 else 1..]) orelse return default;
        return if (neg) !on else on;
    };
    return val.asBool() orelse default;
}

pub fn is(n: *const kdl.Node, key: []const u8, value: []const u8, default: []const u8) bool {
    return std.mem.eql(u8, pstr(n, key, default), value);
}

// --- Primitivas -----------------------------------------------------------

pub fn v(x: f32, y: f32) c.ImVec2 {
    return .{ .x = x, .y = y };
}

pub fn rect(dl: *c.ImDrawList, r: Rect, color: Rgba, rounding: f32) void {
    if (color.a <= 0.001) return;
    if (insp.recording()) insp.fill(dl, r, color.u(), rounding);
    c.ImDrawList_AddRectFilledEx(dl, v(r.x, r.y), v(r.x + r.w, r.y + r.h), color.u(), rounding, 0);
}

pub fn rectFlags(dl: *c.ImDrawList, r: Rect, color: Rgba, rounding: f32, flags: c_int) void {
    if (color.a <= 0.001) return;
    if (insp.recording()) insp.fill(dl, r, color.u(), rounding);
    c.ImDrawList_AddRectFilledEx(dl, v(r.x, r.y), v(r.x + r.w, r.y + r.h), color.u(), rounding, flags);
}

pub fn border(dl: *c.ImDrawList, r: Rect, color: Rgba, rounding: f32, thickness: f32) void {
    if (color.a <= 0.001) return;
    if (insp.recording()) insp.border(dl, r, color.u(), rounding);
    const h = thickness / 2;
    c.ImDrawList_AddRectEx(dl, v(r.x + h, r.y + h), v(r.x + r.w - h, r.y + r.h - h), color.u(), rounding, thickness, 0);
}

pub fn line(dl: *c.ImDrawList, x1: f32, y1: f32, x2: f32, y2: f32, color: Rgba, thickness: f32) void {
    c.ImDrawList_AddLineEx(dl, v(x1, y1), v(x2, y2), color.u(), thickness, 0);
}

pub fn circle(dl: *c.ImDrawList, cx: f32, cy: f32, r: f32, color: Rgba) void {
    if (color.a <= 0.001) return;
    c.ImDrawList_AddCircleFilled(dl, v(cx, cy), r, color.u(), 0);
}

pub fn ring(dl: *c.ImDrawList, cx: f32, cy: f32, r: f32, color: Rgba, thickness: f32) void {
    if (color.a <= 0.001) return;
    c.ImDrawList_AddCircleEx(dl, v(cx, cy), r, color.u(), 0, thickness, 0);
}

/// Rampa horizontal de cor (`left` → `right`), usada em seletores de cor e faixas.
pub fn hramp(dl: *c.ImDrawList, r: Rect, left: Rgba, right: Rgba) void {
    if (r.w <= 0 or r.h <= 0) return;
    c.ImDrawList_AddRectFilledMultiColor(dl, v(r.x, r.y), v(r.right(), r.bottom()), left.u(), right.u(), right.u(), left.u());
}

/// Rampa vertical de cor (`top` → `bottom`).
pub fn vramp(dl: *c.ImDrawList, r: Rect, top: Rgba, bottom: Rgba) void {
    if (r.w <= 0 or r.h <= 0) return;
    c.ImDrawList_AddRectFilledMultiColor(dl, v(r.x, r.y), v(r.right(), r.bottom()), top.u(), top.u(), bottom.u(), bottom.u());
}

/// Sombra suave aproximada por camadas de retângulos arredondados.
pub fn shadow(dl: *c.ImDrawList, r: Rect, rounding: f32, size: f32, color: Rgba) void {
    if (size <= 0) return;
    const steps: usize = 6;
    for (0..steps) |i| {
        const k = @as(f32, @floatFromInt(i + 1)) / @as(f32, @floatFromInt(steps));
        const grow = size * k;
        const a = color.a * (1 - k) * (1 - k) * 0.5;
        const sr: Rect = .{ .x = r.x - grow, .y = r.y - grow + size * 0.35, .w = r.w + grow * 2, .h = r.h + grow * 2 };
        rect(dl, sr, color.alpha(a / @max(color.a, 0.001)), rounding + grow);
    }
}

/// Desenha um estilo nomeado do tema (fundo, sombra, borda, brilho no hover).
pub fn drawStyle(ctx: *Ctx, dl: *c.ImDrawList, st: theme_mod.Style, r: Rect, key: usize) void {
    if (st.box) |b| fx.dropShadow(ctx, dl, b, r, st.radius);
    if (st.shadow > 0) shadow(dl, r, st.radius, st.shadow, ctx.col(.shadow));
    if (st.bg) |bg| rect(dl, r, bg, st.radius);
    if (st.box) |b| fx.fill(ctx, dl, b, r, st.radius, key);
    if (st.sheen) {
        // Reflexo de vidro: luz no topo que some até o meio do cartão.
        const top: Rect = .{ .x = r.x + 1, .y = r.y + 1, .w = r.w - 2, .h = @min(r.h * 0.45, 140) };
        c.ImDrawList_AddRectFilledMultiColor(dl, v(top.x, top.y + st.radius * 0.5), v(top.right(), top.bottom()), Rgba.white.col(0.07), Rgba.white.col(0.07), 0, 0);
        rectFlags(dl, .{ .x = top.x, .y = top.y, .w = top.w, .h = st.radius * 0.5 + 1 }, Rgba.white.alpha(0.07), st.radius, c.ImDrawFlags_RoundTop);
        line(dl, r.x + st.radius, r.y + 1, r.right() - st.radius, r.y + 1, Rgba.white.alpha(0.22), 1);
    }
    const hov = if (st.glow != null) anim.to(anim.id("style-glow", key), if (ctx.hovering(r)) 1 else 0, 14) else 0;
    if (st.border) |b| {
        const bcol = if (st.glow) |g| b.mix(g, hov) else b;
        border(dl, r, bcol, st.radius, st.border_width);
    } else if (st.glow) |g| if (hov > 0.01) border(dl, r, g.alpha(hov), st.radius, st.border_width);
    if (st.box) |b| fx.edges(ctx, dl, b, r, st.radius);
}

// --- Texto ----------------------------------------------------------------

/// Escala global do texto (configuração "Tamanho do texto").
pub var text_scale: f32 = 1.0;

/// O tamanho em que o texto é medido e desenhado. O ImGui gera as letras no tamanho
/// arredondado e encolhe o resultado até o tamanho pedido: em 13,5 ele gera 14 e reduz como
/// uma imagem, e é isso que borrava o texto pequeno. Pedindo inteiro, cada pixel da letra
/// cai num pixel da tela.
pub fn fontPx(size: f32) f32 {
    return @max(1, @round(size * text_scale));
}

/// Árabe e hebraico são medidos e desenhados já moldados e na ordem da tela (ver `bidi`):
/// a largura medida é a do que aparece. O resto passa direto.
pub fn width(font: *c.ImFont, size: f32, s: []const u8) f32 {
    if (s.len == 0) return 0;
    const t = bidi.visual(s) orelse s;
    const b: [*]const u8 = t.ptr;
    return c.ImFont_CalcTextSizeAEx(font, fontPx(size), std.math.floatMax(f32), 0, b, b + t.len, null).x;
}

/// A largura de um trecho numa direção já resolvida (ver `textDir`).
pub fn widthRun(font: *c.ImFont, size: f32, s: []const u8, dir: bidi.Dir) f32 {
    if (s.len == 0) return 0;
    const t = visualDir(s, dir) orelse s;
    const b: [*]const u8 = t.ptr;
    return c.ImFont_CalcTextSizeAEx(font, fontPx(size), std.math.floatMax(f32), 0, b, b + t.len, null).x;
}

fn visualDir(s: []const u8, dir: bidi.Dir) ?[]const u8 {
    return switch (dir) {
        .auto => bidi.visual(s),
        .ltr => bidi.visualRun(s, false),
        .rtl => bidi.visualRun(s, true),
    };
}

pub fn text(dl: *c.ImDrawList, font: *c.ImFont, size: f32, x: f32, y: f32, color: Rgba, s: []const u8) void {
    textDir(dl, font, size, x, y, color, s, .auto);
}

/// Um pedaço de linha cuja direção o algoritmo do parágrafo inteiro já resolveu (ui/rich.zig):
/// `rtl` sai de trás para frente e espelhado mesmo sem letra RTL (o "(" e o "؟" entre o árabe),
/// `ltr` como está. `auto` decide pela primeira letra forte de cada linha.
pub fn textDir(dl: *c.ImDrawList, font: *c.ImFont, size: f32, x: f32, y: f32, color: Rgba, s: []const u8, dir: bidi.Dir) void {
    if (s.len == 0 or color.a <= 0.001) return;
    const t = visualDir(s, dir) orelse s;
    const b: [*]const u8 = t.ptr;
    const sz = fontPx(size);
    // Mantém o texto centrado na linha quando a escala muda.
    const dy = (size - sz) * 0.6;
    c.ImDrawList_AddTextImFontPtrEx(dl, font, sz, v(@round(x), @round(y + dy)), color.u(), b, b + t.len, 0, null);
    // O Inspetor guarda o texto como se lê (não na ordem visual do bidi), com a largura de verdade.
    if (insp.recording()) insp.text(dl, font, sz, @round(x), @round(y + dy), c.ImFont_CalcTextSizeAEx(font, sz, std.math.floatMax(f32), 0, b, b + t.len, null).x, color.u(), s);
}

/// Quantos bytes de `s` cabem em `max_w`, sem partir um caractere (busca
/// binária: cortar um texto longo mede umas 8 vezes, não uma por caractere).
pub fn fitBytes(font: *c.ImFont, size: f32, s: []const u8, max_w: f32) usize {
    var lo: usize = 0;
    var hi: usize = s.len;
    // Palavra enorme ("kkkk…" de 4000 bytes): sobe dobrando até passar, para
    // o custo ser o do pedaço que cabe e não o do resto todo, a cada linha.
    var probe: usize = 128;
    while (probe < hi) : (probe *= 2) {
        var at = probe;
        while (at > lo and (s[at] & 0xC0) == 0x80) at -= 1;
        if (at == lo) continue;
        if (width(font, size, s[0..at]) > max_w) {
            hi = at - 1;
            break;
        }
        lo = at;
    }
    while (lo < hi) {
        var mid = lo + (hi - lo + 1) / 2;
        while (mid > lo and mid < s.len and (s[mid] & 0xC0) == 0x80) mid -= 1;
        if (mid == lo) {
            // Só resta um caractere entre lo e hi: vê se ele cabe.
            mid = lo + 1;
            while (mid < s.len and (s[mid] & 0xC0) == 0x80) mid += 1;
            if (mid > hi or width(font, size, s[0..mid]) > max_w) break;
            lo = mid;
            continue;
        }
        if (width(font, size, s[0..mid]) <= max_w) lo = mid else hi = mid - 1;
    }
    return lo;
}

/// O começo de `s` com no máximo `n` bytes, sem partir um caractere no meio.
pub fn utf8Prefix(s: []const u8, n: usize) []const u8 {
    if (s.len <= n) return s;
    var k = n;
    while (k > 0 and (s[k] & 0xC0) == 0x80) k -= 1;
    return s[0..k];
}

/// `bufPrint` que, sem espaço, corta o texto (nunca no meio de um caractere)
/// em vez de não mostrar nada.
pub fn printClip(buf: []u8, comptime fmt: []const u8, args: anytype) []const u8 {
    var wr = std.Io.Writer.fixed(buf);
    wr.print(fmt, args) catch {};
    const out = wr.buffered();
    if (out.len < buf.len) return out;
    // Encheu: tira o último caractere se ele ficou pela metade.
    var k = out.len;
    while (k > 0 and (out[k - 1] & 0xC0) == 0x80) k -= 1;
    if (k > 0 and out[k - 1] >= 0xC0) {
        const want = std.unicode.utf8ByteSequenceLength(out[k - 1]) catch 1;
        if (out.len - (k - 1) < want) return out[0 .. k - 1];
    }
    return out;
}

/// Texto que corta com "…" se passar de `max_w`. Retorna a largura usada.
pub fn textClipped(dl: *c.ImDrawList, font: *c.ImFont, size: f32, x: f32, y: f32, color: Rgba, s: []const u8, max_w: f32) f32 {
    const full = width(font, size, s);
    if (full <= max_w) {
        text(dl, font, size, x, y, color, s);
        return full;
    }
    const ell = "…";
    const ell_w = width(font, size, ell);
    const end = fitBytes(font, size, s, max_w - ell_w);
    const w0 = width(font, size, s[0..end]);
    // Texto da direita para a esquerda termina à esquerda: as reticências vão para lá.
    if (bidi.baseRtl(s)) {
        text(dl, font, size, x, y, color, ell);
        text(dl, font, size, x + ell_w, y, color, s[0..end]);
    } else {
        text(dl, font, size, x, y, color, s[0..end]);
        text(dl, font, size, x + w0, y, color, ell);
    }
    return w0 + ell_w;
}

/// Y para centralizar verticalmente uma linha de texto de tamanho `size`.
pub fn centerY(r: Rect, size: f32) f32 {
    return r.y + (r.h - size * 1.2) / 2;
}

/// Copia `s` em maiúsculas (ASCII + acentos latinos comuns).
pub fn upper(buf: []u8, s: []const u8) []const u8 {
    const n = utf8Prefix(s, buf.len).len;
    var i: usize = 0;
    while (i < n) : (i += 1) {
        const ch = s[i];
        if (ch >= 'a' and ch <= 'z') {
            buf[i] = ch - 32;
        } else if (ch == 0xC3 and i + 1 < n and s[i + 1] >= 0xA0 and s[i + 1] <= 0xBE and s[i + 1] != 0xB7) {
            buf[i] = ch;
            buf[i + 1] = s[i + 1] - 0x20;
            i += 1;
        } else buf[i] = ch;
    }
    return buf[0..n];
}

pub fn firstGlyph(s: []const u8) []const u8 {
    if (s.len == 0) return s;
    const len = std.unicode.utf8ByteSequenceLength(s[0]) catch 1;
    return s[0..@min(len, s.len)];
}

/// Dica que aparece ao passar o mouse num botão de ícone. Nunca passa da janela: o texto
/// longo quebra em linhas pelos espaços, e uma palavra que sozinha não cabe corta com "…".
/// Deixa a marca do QA `tip`.
pub fn tip(ctx: *Ctx, r: Rect, label: []const u8, hovered: bool) void {
    const key = @as(usize, @intFromFloat(@abs(r.x) * 7 + @abs(r.y) * 13));
    const k = anim.to(anim.id("tip-btn", key), if (hovered) 1 else 0, 18);
    if (k < 0.05 or label.len == 0) return;
    const font = ctx.ui.get(.semibold);
    const fs: f32 = 13;
    const pad: f32 = 10;
    const line_h = fontPx(fs) * 1.38;
    // Umas 28 letras de largura por linha (acompanha o tamanho do texto), e menos se a
    // janela for mais estreita que isso.
    const max_w = @max(1, @min(fontPx(fs) * 28, ctx.win.w - 8 - 2 * pad));
    var lines: [8][]const u8 = undefined;
    const n = breakLines(font, fs, label, max_w, &lines);
    var tw: f32 = 0;
    for (lines[0..n]) |l| tw = @max(tw, width(font, fs, l));
    tw = @min(tw, max_w);
    // Com uma linha, o mesmo retângulo de sempre (26 de altura, 8 acima do botão).
    const h = 26 + line_h * @as(f32, @floatFromInt(n - 1));
    var tr: Rect = .{ .x = r.x + r.w / 2 - tw / 2 - pad, .y = r.y - h - 8 + (1 - k) * 4, .w = tw + 2 * pad, .h = h };
    if (tr.y < ctx.win.y + 4) tr.y = r.bottom() + 8;
    // Sem `std.math.clamp`: com a dica maior que a janela, os limites se cruzam e ele quebra.
    // Aí ganham a borda da esquerda e a de cima.
    tr.x = @max(ctx.win.x + 4, @min(tr.x, ctx.win.right() - tr.w - 4));
    tr.y = @max(ctx.win.y + 4, @min(tr.y, ctx.win.bottom() - tr.h - 4));
    if (qa.on()) qa.markTop(tr, "tip", .{});
    shadow(ctx.fg, tr, 6, 6, ctx.col(.shadow).alpha(k));
    rect(ctx.fg, tr, ctx.col(.overlay).alpha(k), 6);
    border(ctx.fg, tr, ctx.col(.border).alpha(k), 6, 1);
    // Texto da direita para a esquerda encosta na direita.
    const rtl = bidi.baseRtl(label);
    const y0 = centerY(.{ .x = tr.x, .y = tr.y, .w = tr.w, .h = 26 }, fs);
    for (lines[0..n], 0..) |l, i| {
        const x = if (rtl) tr.right() - pad - @min(width(font, fs, l), tw) else tr.x + pad;
        _ = textClipped(ctx.fg, font, fs, x, y0 + line_h * @as(f32, @floatFromInt(i)), ctx.col(.text).alpha(k), l, tw);
    }
}

/// Quebra `s` em linhas de até `max_w` (pelos espaços; um "\n" sempre quebra) e põe os
/// pedaços em `out`. Uma palavra maior que a linha fica sozinha nela, para quem desenha
/// cortar; o que passar de `out.len` linhas vai todo na última. Devolve quantas linhas usou,
/// pelo menos uma.
pub fn breakLines(font: *c.ImFont, size: f32, s: []const u8, max_w: f32, out: [][]const u8) usize {
    var n: usize = 0;
    var start: ?usize = null; // onde começa a linha atual
    var end: usize = 0; // o fim da última palavra que coube nela
    var it = std.mem.tokenizeAny(u8, s, " \n");
    while (it.next()) |word| {
        const off = @intFromPtr(word.ptr) - @intFromPtr(s.ptr);
        if (start) |st| {
            // Mede a linha como vai ser desenhada, com os espaços do meio.
            if (n + 1 < out.len and (std.mem.indexOfScalar(u8, s[end..off], '\n') != null or width(font, size, s[st .. off + word.len]) > max_w)) {
                out[n] = s[st..end];
                n += 1;
                start = off;
            }
        } else start = off;
        end = off + word.len;
    }
    out[n] = if (start) |st| s[st..end] else s[0..0];
    return n + 1;
}

// --- Interação --------------------------------------------------------------

pub const Hit = struct { hovered: bool, clicked: bool, held: bool, middle: bool, right: bool, ctrl: bool };

/// Área clicável invisível. `id` precisa ser único dentro do componente.
pub fn hit(ctx: *Ctx, id: usize, r: Rect) Hit {
    return hitEx(ctx, id, r, false);
}

/// Como `hit`, para algo que fica *embaixo* de outro elemento clicável (a
/// linha de citação, sob a barra de ações): o de cima ganha o clique.
/// (Não usamos isso em todo botão porque quebra o Ctrl+clique do ImGui.)
pub fn hitUnder(ctx: *Ctx, id: usize, r: Rect) Hit {
    return hitEx(ctx, id, r, true);
}

fn hitEx(ctx: *Ctx, id: usize, r: Rect, under: bool) Hit {
    c.ImGui_SetCursorScreenPos(v(r.x, r.y));
    c.ImGui_PushIDInt(@truncate(@as(isize, @bitCast(id))));
    if (under) c.ImGui_SetNextItemAllowOverlap();
    const clicked = c.ImGui_InvisibleButton("##h", v(@max(r.w, 1), @max(r.h, 1)), c.ImGuiButtonFlags_MouseButtonLeft | c.ImGuiButtonFlags_MouseButtonMiddle | c.ImGuiButtonFlags_MouseButtonRight);
    const hovered = c.ImGui_IsItemHovered(0);
    const held = c.ImGui_IsItemActive() and c.ImGui_IsMouseDown(0);
    const middle = c.ImGui_IsItemClickedEx(c.ImGuiMouseButton_Middle);
    const right = c.ImGui_IsItemClickedEx(c.ImGuiMouseButton_Right);
    // O botão do ImGui dispara ao soltar, com qualquer botão do mouse; o direito e o
    // do meio já tiveram a ação deles ao apertar.
    const other_up = c.ImGui_IsMouseReleased(c.ImGuiMouseButton_Right) or c.ImGui_IsMouseReleased(c.ImGuiMouseButton_Middle);
    const real_click = clicked and !middle and !right and !other_up;
    if (insp.recording()) insp.hit(id, hovered, held, real_click);
    c.ImGui_PopID();
    if (hovered) c.ImGui_SetMouseCursor(c.ImGuiMouseCursor_Hand);
    if (hovered) ctx.hot = true;
    return .{ .hovered = hovered, .clicked = real_click, .held = held, .middle = middle, .right = right, .ctrl = ctx.io.*.KeyCtrl };
}

/// Clique direto pelo mouse, para o que fica por cima de uma região com
/// rolagem (a janela filha do ImGui pegaria o clique de um `hit`).
pub fn hitRaw(ctx: *Ctx, r: Rect) Hit {
    // Só se a janela onde se desenha (ou uma filha dela) é a que está sob o
    // mouse: nada de clicar através das configurações ou de um menu.
    const over = r.contains(ctx.mouse.x, ctx.mouse.y) and c.ImGui_IsWindowHovered(c.ImGuiHoveredFlags_RootAndChildWindows);
    if (over) {
        c.ImGui_SetMouseCursor(c.ImGuiMouseCursor_Hand);
        ctx.hot = true;
    }
    return .{ .hovered = over, .clicked = over and c.ImGui_IsMouseClicked(0), .held = over and c.ImGui_IsMouseDown(0), .middle = over and c.ImGui_IsMouseClicked(2), .right = over and c.ImGui_IsMouseClicked(1), .ctrl = ctx.io.*.KeyCtrl };
}

/// Região com rolagem própria (lista de canais, membros, mensagens).
pub fn beginRegion(ctx: *Ctx, id: [*:0]const u8, r: Rect, flags: c_int) *c.ImDrawList {
    _ = ctx;
    c.ImGui_SetCursorScreenPos(v(r.x, r.y));
    _ = c.ImGui_BeginChild(id, v(@max(r.w, 1), @max(r.h, 1)), 0, c.ImGuiWindowFlags_NoBackground | flags);
    return c.ImGui_GetWindowDrawList();
}

pub fn endRegion(ctx: *Ctx, content_bottom: f32, x: f32) void {
    _ = ctx;
    c.ImGui_SetCursorScreenPos(v(x, content_bottom));
    c.ImGui_Dummy(v(1, 1));
    c.ImGui_EndChild();
}

extern fn larper_window_to_front() void;

/// Põe a janela atual (entre Begin e End) por cima das outras sem tirar o foco do
/// teclado de quem tem (o SetNextWindowFocus solta a caixa de texto que está ativa).
pub fn windowToFront() void {
    larper_window_to_front();
}

/// Anima o que já foi desenhado em `dl` desde o vértice `start`: escala a
/// partir de `origin`, desloca `dy` na vertical e multiplica a opacidade.
/// Barato (só mexe nos vértices do quadro) e vale para qualquer coisa
/// desenhada ali, inclusive os campos de texto do ImGui.
pub fn transformVerts(dl: *c.ImDrawList, start: c_int, origin: c.ImVec2, scale: f32, dy: f32, alpha: f32) void {
    const vb = &dl.*.VtxBuffer;
    if (start >= vb.Size) return;
    const a_mul = std.math.clamp(alpha, 0, 1);
    for (vb.Data[@intCast(start)..@intCast(vb.Size)]) |*p| {
        p.pos.x = origin.x + (p.pos.x - origin.x) * scale;
        p.pos.y = origin.y + (p.pos.y - origin.y) * scale + dy;
        const a: f32 = @floatFromInt((p.col >> 24) & 0xff);
        p.col = (p.col & 0x00ff_ffff) | (@as(u32, @intFromFloat(a * a_mul)) << 24);
    }
}

/// Anima o que já foi desenhado em `dl` desde o vértice `start`: escala a
/// partir de `origin`, desloca `(dx, dy)` e multiplica a opacidade.
pub fn transformVertsXY(dl: *c.ImDrawList, start: c_int, origin: c.ImVec2, scale: f32, dx: f32, dy: f32, alpha: f32) void {
    const vb = &dl.*.VtxBuffer;
    if (start >= vb.Size) return;
    const a_mul = std.math.clamp(alpha, 0, 1);
    for (vb.Data[@intCast(start)..@intCast(vb.Size)]) |*p| {
        p.pos.x = origin.x + (p.pos.x - origin.x) * scale + dx;
        p.pos.y = origin.y + (p.pos.y - origin.y) * scale + dy;
        const a: f32 = @floatFromInt((p.col >> 24) & 0xff);
        p.col = (p.col & 0x00ff_ffff) | (@as(u32, @intFromFloat(a * a_mul)) << 24);
    }
}

/// Curva de saída suave (rápido no começo, assenta no fim).
pub fn easeOut(t: f32) f32 {
    const u = 1 - std.math.clamp(t, 0, 1);
    return 1 - u * u * u;
}

/// Alias explícito para `easeOut` (cúbica de saída).
pub fn easeOutCubic(t: f32) f32 {
    return easeOut(t);
}

/// Curva cúbica suave na entrada e na saída (ótima para giros e transições).
pub fn easeInOut(t: f32) f32 {
    const k = std.math.clamp(t, 0, 1);
    return if (k < 0.5) 4 * k * k * k else 1 - std.math.pow(f32, -2 * k + 2, 3) / 2;
}

/// Curva de entrada com leve mola além do alvo.
pub fn easeOutBack(t: f32) f32 {
    const k = std.math.clamp(t, 0, 1);
    const c1: f32 = 1.4;
    const c3 = c1 + 1;
    return 1 + c3 * std.math.pow(f32, k - 1, 3) + c1 * std.math.pow(f32, k - 1, 2);
}

pub fn lerp(a: f32, b: f32, t: f32) f32 {
    return a + (b - a) * t;
}

/// Mantém o laço desenhando por mais `ms` (animações por tempo, não por alvo).
/// Respeita `anim.instant` ("reduzir movimento").
pub fn keepAlive(ms: i64) void {
    if (anim.instant) return;
    anim.at(anim.now_ms + @min(ms, 16));
    anim.active = true;
}

/// Pinta os vértices desenhados desde `start` com um degradê de `a` para `b` na direção
/// `(dx, dy)` dentro de `r`, preservando o alfa original de cada vértice.
pub fn shade(dl: *c.ImDrawList, start: c_int, r: Rect, a: Rgba, b: Rgba, dx: f32, dy: f32) void {
    const vb = &dl.*.VtxBuffer;
    if (start >= vb.Size) return;
    const len = @max(@abs(dx) + @abs(dy), 0.0001);
    for (vb.Data[@intCast(start)..@intCast(vb.Size)]) |*q| {
        const fx_ = (q.pos.x - r.x) / @max(r.w, 1);
        const fy = (q.pos.y - r.y) / @max(r.h, 1);
        const t = std.math.clamp((fx_ * dx + fy * dy) / len, 0, 1);
        const alpha: f32 = @as(f32, @floatFromInt((q.col >> 24) & 0xff)) / 255;
        q.col = a.mix(b, t).col(alpha);
    }
}

/// Brilho externo em camadas ao redor de um retângulo (foco e hover neon).
pub fn glow(dl: *c.ImDrawList, r: Rect, radius: f32, color: Rgba, size: f32) void {
    if (color.a <= 0.001 or size <= 0) return;
    const steps: usize = 6;
    for (0..steps) |i| {
        const k = @as(f32, @floatFromInt(i + 1)) / @as(f32, @floatFromInt(steps));
        const grow = size * k;
        const sr: Rect = .{ .x = r.x - grow, .y = r.y - grow, .w = r.w + grow * 2, .h = r.h + grow * 2 };
        border(dl, sr, color.alpha((1 - k) * 0.5), radius + grow, size / @as(f32, @floatFromInt(steps)) + 0.5);
    }
}

/// Brilho redondo macio (holofote em anéis concêntricos).
pub fn softGlow(dl: *c.ImDrawList, cx: f32, cy: f32, rad: f32, color: Rgba) void {
    if (color.a <= 0.001 or rad <= 0) return;
    const n: usize = 10;
    const step_a = 1.0 / @as(f32, @floatFromInt(n));
    for (0..n) |i| {
        const k = 1 - @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(n));
        circle(dl, cx, cy, rad * k, color.alpha(step_a));
    }
}

/// Gira em perspectiva 3D o que foi desenhado desde `start` em volta do eixo vertical em `cx`
/// (ângulo `theta` em radianos): encolhe na horizontal e aplica profundidade no lado distante.
pub fn flip3d(dl: *c.ImDrawList, start: c_int, cx: f32, cy: f32, half_w: f32, theta: f32) void {
    const vb = &dl.*.VtxBuffer;
    if (start >= vb.Size or half_w <= 0.001) return;
    const cs = @cos(theta);
    const sn = @sin(theta);
    for (vb.Data[@intCast(start)..@intCast(vb.Size)]) |*p| {
        const nx = (p.pos.x - cx) / half_w;
        const z = nx * sn;
        const k = 1 / (1 - 0.22 * z);
        p.pos.x = cx + nx * cs * half_w * k;
        p.pos.y = cy + (p.pos.y - cy) * k;
    }
}

/// Linha tracejada de `(x1, y1)` até `(x2, y2)`.
pub fn dashedLine(dl: *c.ImDrawList, x1: f32, y1: f32, x2: f32, y2: f32, color: Rgba, thickness: f32, dash: f32, gap: f32) void {
    if (color.a <= 0.001 or dash <= 0) return;
    const dx = x2 - x1;
    const dy = y2 - y1;
    const len = std.math.hypot(dx, dy);
    if (len <= 0.001) return;
    const ux = dx / len;
    const uy = dy / len;
    const step = dash + @max(gap, 1);
    var t: f32 = 0;
    while (t < len) : (t += step) {
        const t1 = @min(t + dash, len);
        line(dl, x1 + ux * t, y1 + uy * t, x1 + ux * t1, y1 + uy * t1, color, thickness);
    }
}

/// Curva Bézier cúbica entre `p0` e `p3` com pontos de controle `p1` e `p2`.
pub fn bezier(dl: *c.ImDrawList, p0: c.ImVec2, p1: c.ImVec2, p2: c.ImVec2, p3: c.ImVec2, color: Rgba, thickness: f32) void {
    if (color.a <= 0.001) return;
    c.ImDrawList_AddBezierCubic(dl, p0, p1, p2, p3, color.u(), thickness, 0, 0);
}

/// Desenha uma seta triangular na ponta `(tip_x, tip_y)` apontando na direção `(dir_x, dir_y)`.
pub fn arrowHead(dl: *c.ImDrawList, tip_x: f32, tip_y: f32, dir_x: f32, dir_y: f32, size: f32, color: Rgba) void {
    if (color.a <= 0.001 or size <= 0) return;
    const len = std.math.hypot(dir_x, dir_y);
    if (len <= 0.001) return;
    const ux = dir_x / len;
    const uy = dir_y / len;
    const px = -uy;
    const py = ux;
    const pts = [3]c.ImVec2{
        v(tip_x, tip_y),
        v(tip_x - ux * size + px * size * 0.45, tip_y - uy * size + py * size * 0.45),
        v(tip_x - ux * size - px * size * 0.45, tip_y - uy * size - py * size * 0.45),
    };
    c.ImDrawList_AddConvexPolyFilled(dl, &pts, 3, color.u(), 0);
}

/// Desenha um `lk.qr.Qr` nítido dentro de `r`, com zona quieta (moldura) em `bg` e módulos em `fg`.
pub fn qr(dl: *c.ImDrawList, q: *const qr_mod.Qr, r: Rect, fg: Rgba, bg: Rgba, rounding: f32) void {
    if (q.size == 0 or r.w <= 0 or r.h <= 0) return;
    rect(dl, r, bg, rounding);
    const side = @min(r.w, r.h);
    const cells: f32 = @floatFromInt(@as(usize, q.size) + 4); // 2 módulos de zona quieta de cada lado
    const cell = @floor(side / cells);
    if (cell < 1) return;
    const total = cell * @as(f32, @floatFromInt(q.size));
    const ox = @round(r.x + (r.w - total) / 2);
    const oy = @round(r.y + (r.h - total) / 2);
    const col = fg.u();
    for (0..q.size) |y| {
        const py = oy + @as(f32, @floatFromInt(y)) * cell;
        var x: usize = 0;
        while (x < q.size) {
            if (!q.get(x, y)) {
                x += 1;
                continue;
            }
            // Junta módulos escuros seguidos na mesma linha num único retângulo (muito menos vértices).
            const x0 = x;
            while (x < q.size and q.get(x, y)) : (x += 1) {}
            const px0 = ox + @as(f32, @floatFromInt(x0)) * cell;
            const px1 = ox + @as(f32, @floatFromInt(x)) * cell;
            c.ImDrawList_AddRectFilledEx(dl, v(px0, py), v(px1, py + cell), col, 0, 0);
        }
    }
}

/// Rolagem suave: a roda mexe no alvo e a posição chega nele com easing.
pub const Scroll = struct {
    y: f32 = 0,
    target: f32 = 0,

    /// Atualiza o deslocamento com a roda do mouse. `max` = conteúdo - altura.
    pub fn update(s: *Scroll, ctx: *const Ctx, hovered: bool, max: f32, step: f32) void {
        if (hovered) {
            const wheel = ctx.io.*.MouseWheel;
            if (wheel != 0) s.target -= wheel * step;
        }
        s.target = std.math.clamp(s.target, 0, @max(max, 0));
        s.y = anim.step(s.y, s.target, 16);
        if (s.y > @max(max, 0)) s.y = @max(max, 0);
    }

    pub fn jump(s: *Scroll, y: f32) void {
        s.target = @max(0, y);
    }
};
