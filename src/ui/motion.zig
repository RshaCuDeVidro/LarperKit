//! Animações, transições, indicadores animados, sparklines, waveform e overlays:
//! - `Spring`: mola amortecida que dorme ao estabilizar.
//! - `stagger` / `enterItem` / `enterPopup`: entradas escalonadas e abertura de popups.
//! - `FlipCard`: cartão com giro 3D em perspectiva (de `larperNotes/src/ui/flashcards.zig`).
//! - `spinner`, `typingDots`, `skeleton`, `skeletonCard`: indicadores de carregamento ociosos.
//! - `sparkline`, `sparklineRange`, `waveformBars`: gráficos compactos de linha e barras de áudio.
//! - `Sheet`: folha deslizante de baixo (bottom sheet, de `larperRadmin/src/gui/ui.zig`).
//! - `slidingTabs`: seletor em pílula com indicador deslizante (de `larperRadmin/src/gui/ui.zig`).
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const anim = @import("anim.zig");
const ids = @import("ids.zig");
const qa = @import("qa.zig");

const Rect = d.Rect;
const Rgba = d.Rgba;

// --- Mola amortecida -------------------------------------------------------------------

/// Mola física amortecida. Só marca `anim.active = true` enquanto está em movimento;
/// quando assenta no alvo (ou com `anim.instant`), para de pedir quadros.
pub const Spring = struct {
    pos: f32 = 0,
    vel: f32 = 0,
    stiffness: f32 = 260,
    damping: f32 = 22,
    eps: f32 = 0.005,

    pub fn set(s: *Spring, value: f32) void {
        s.pos = value;
        s.vel = 0;
    }

    pub fn step(s: *Spring, target: f32) f32 {
        if (anim.instant) {
            s.pos = target;
            s.vel = 0;
            return target;
        }
        if (@abs(target - s.pos) < s.eps and @abs(s.vel) < s.eps) {
            s.pos = target;
            s.vel = 0;
            return target;
        }
        const dt = @min(anim.dt, 1.0 / 20.0);
        // Sub-passos pequenos mantêm a mola estável mesmo em stiffness alto.
        const sub: usize = 2;
        const h = dt / @as(f32, @floatFromInt(sub));
        for (0..sub) |_| {
            const acc = (target - s.pos) * s.stiffness - s.vel * s.damping;
            s.vel += acc * h;
            s.pos += s.vel * h;
        }
        if (@abs(target - s.pos) < s.eps and @abs(s.vel) < s.eps) {
            s.pos = target;
            s.vel = 0;
            return target;
        }
        anim.active = true;
        return s.pos;
    }
};

// --- Stagger e entradas ----------------------------------------------------------------

/// Progresso `0..1` (com `easeOutCubic`) para o item `index` de uma lista aberta em `t0_ms`.
/// Pede quadro enquanto `< 1`; com `anim.instant` devolve `1` imediatamente.
pub fn stagger(now_ms: i64, t0_ms: i64, index: usize, delay_ms: f32, dur_ms: f32) f32 {
    if (anim.instant or dur_ms <= 0) return 1;
    const elapsed: f32 = @floatFromInt(now_ms - t0_ms);
    const t = (elapsed - @as(f32, @floatFromInt(index)) * delay_ms) / dur_ms;
    if (t >= 1) return 1;
    d.keepAlive(16);
    if (t <= 0) return 0;
    return d.easeOutCubic(t);
}

/// Aplica deslize `(dx, dy)` + fade nos vértices desenhados desde `start`, dado `k` em `0..1`.
pub fn enterItem(dl: *c.ImDrawList, start: c_int, r: Rect, k: f32, dx: f32, dy: f32) void {
    if (k >= 0.999) return;
    d.transformVertsXY(dl, start, d.v(r.x, r.y), 1, dx * (1 - k), dy * (1 - k), k);
}

pub const PopupOpts = struct {
    dur_ms: f32 = 150,
    scale: f32 = 0.96,
    dx: f32 = 0,
    dy: f32 = 8,
    /// `true`: cresce a partir do canto superior esquerdo (menus); `false`: do centro (cartões).
    corner: bool = false,
    /// `true`: usa `easeOutBack` (leve mola); `false`: `easeOut`.
    spring: bool = false,
};

/// Aplica a animação de abertura de popup nos vértices desenhados em `dl` desde `start`.
/// Devolve o progresso `0..1` (quando `>= 1`, não pede mais quadros).
pub fn enterPopup(dl: *c.ImDrawList, start: c_int, r: Rect, now_ms: i64, t0_ms: i64, opts: PopupOpts) f32 {
    if (anim.instant or opts.dur_ms <= 0) return 1;
    const raw = @as(f32, @floatFromInt(now_ms - t0_ms)) / opts.dur_ms;
    if (raw >= 1) return 1;
    const k = if (opts.spring) d.easeOutBack(raw) else d.easeOut(raw);
    const alpha = d.easeOut(raw);
    d.keepAlive(16);
    const origin = if (opts.corner) d.v(r.x, r.y) else d.v(r.x + r.w / 2, r.y + r.h / 2);
    const scale = opts.scale + (1 - opts.scale) * k;
    d.transformVertsXY(dl, start, origin, scale, opts.dx * (1 - k), opts.dy * (1 - k), alpha);
    return alpha;
}

// --- Cartão que vira em 3D -------------------------------------------------------------

/// Estado de um cartão com giro 3D em perspectiva (frente <-> verso).
///
///     if (clicked) card.flip(ctx.now_ms);
///     const start = dl.*.VtxBuffer.Size;
///     if (card.showingBack(ctx.now_ms)) drawBack(...) else drawFront(...);
///     card.apply(dl, start, card_rect, ctx.now_ms);
pub const FlipCard = struct {
    flipped: bool = false,
    flip_ms: i64 = -100_000,
    dur_ms: f32 = 380,

    pub fn flip(f: *FlipCard, now_ms: i64) void {
        f.flipped = !f.flipped;
        f.flip_ms = now_ms;
    }

    pub fn progress(f: *const FlipCard, now_ms: i64) f32 {
        if (anim.instant or f.dur_ms <= 0) return 1;
        const elapsed: f32 = @floatFromInt(now_ms - f.flip_ms);
        return std.math.clamp(elapsed / f.dur_ms, 0, 1);
    }

    /// Qual face desenhar neste quadro: troca exatamente na metade do giro (90°).
    pub fn showingBack(f: *const FlipCard, now_ms: i64) bool {
        const p = f.progress(now_ms);
        return if (p < 0.5) !f.flipped else f.flipped;
    }

    /// Ângulo atual em radianos (`[-pi/2, pi/2]`, 0 = parado de frente).
    pub fn angle(f: *const FlipCard, now_ms: i64) f32 {
        const p = f.progress(now_ms);
        if (p >= 1) return 0;
        const e = d.easeInOut(p);
        const dir: f32 = if (f.flipped) 1 else -1;
        return if (e < 0.5) e * std.math.pi * dir else (e - 1) * std.math.pi * dir;
    }

    /// Aplica a perspectiva 3D nos vértices desenhados desde `start` e pede quadro enquanto gira.
    pub fn apply(f: *const FlipCard, dl: *c.ImDrawList, start: c_int, r: Rect, now_ms: i64) void {
        const p = f.progress(now_ms);
        if (p >= 1) return;
        d.keepAlive(16);
        const theta = f.angle(now_ms);
        d.flip3d(dl, start, r.x + r.w / 2, r.y + r.h / 2, @max(r.w / 2, 1), theta);
    }
};

// --- Indicadores animados (ocioso-amigáveis) -------------------------------------------

/// Arco giratório compacto em `(cx, cy)`.
pub fn spinner(dl: *c.ImDrawList, cx: f32, cy: f32, rad: f32, col: Rgba, now_ms: i64) void {
    const t: f32 = if (anim.instant) 0 else @as(f32, @floatFromInt(@mod(now_ms, 100_000))) / 1000.0 * 5.8;
    c.ImDrawList_PathArcTo(dl, d.v(cx, cy), rad, t, t + 4.1, 20);
    c.ImDrawList_PathStroke(dl, col.u(), 2.0, 0);
    if (!anim.instant) anim.at(now_ms + 16);
}

/// Três pontinhos animados ("digitando…" / "carregando…"), acordando a ~12 fps.
pub fn typingDots(dl: *c.ImDrawList, x: f32, cy: f32, color: Rgba, now_ms: i64) void {
    if (!anim.instant) anim.every(80);
    for (0..3) |i| {
        const fi: f32 = @floatFromInt(i);
        const phase = if (anim.instant)
            fi * 0.9
        else
            @as(f32, @floatFromInt(@mod(now_ms, 1200))) / 1200.0 * std.math.tau - fi * 0.9;
        const k = (@sin(phase) + 1) / 2;
        d.circle(dl, x + fi * 7, cy - k * 2.5, 2.4, color.alpha(0.45 + 0.55 * k));
    }
}

/// Barra de esqueleto pulsante para estados de carregamento (~15 fps).
pub fn skeleton(dl: *c.ImDrawList, r: Rect, rounding: f32, base_col: Rgba, now_ms: i64, phase_offset: f32) void {
    if (!anim.instant) anim.every(66);
    const phase: f32 = if (anim.instant)
        0.5
    else
        @as(f32, @floatFromInt(@mod(now_ms, 1400))) / 1400.0 * std.math.tau + phase_offset;
    const pulse = 0.55 + 0.35 * @sin(phase);
    d.rect(dl, r, base_col.alpha(pulse), rounding);
}

/// Cartão de esqueleto (avatar + duas linhas + pílula à direita), estilo lista carregando.
pub fn skeletonCard(ctx: *const d.Ctx, dl: *c.ImDrawList, r: Rect, row_index: usize) void {
    const off = @as(f32, @floatFromInt(row_index)) * 0.45;
    const nw_frac: f32 = 0.28 + @as(f32, @floatFromInt((row_index * 19) % 24)) * 0.01;
    skeleton(dl, r, ctx.th.radius, ctx.col(.elevated).alpha(0.6), ctx.now_ms, off);
    const pulse: f32 = if (anim.instant)
        0.7
    else
        0.55 + 0.35 * @sin(@as(f32, @floatFromInt(@mod(ctx.now_ms, 1400))) / 1400.0 * std.math.tau + off);
    const fnt = ctx.col(.faint);
    d.circle(dl, r.x + 26, r.y + r.h / 2, 14, fnt.alpha(0.2 * pulse));
    d.rect(dl, .{ .x = r.x + 52, .y = r.y + r.h * 0.26, .w = r.w * nw_frac, .h = 10 }, fnt.alpha(0.24 * pulse), 5);
    d.rect(dl, .{ .x = r.x + 52, .y = r.y + r.h * 0.58, .w = r.w * 0.18, .h = 8 }, fnt.alpha(0.14 * pulse), 4);
    d.rect(dl, .{ .x = r.right() - 62, .y = r.y + (r.h - 20) / 2, .w = 48, .h = 20 }, fnt.alpha(0.16 * pulse), 10);
}

// --- Sparkline e barras de forma de onda -----------------------------------------------

/// Limites `{ lo, hi }` com folga para um sparkline não colar nas bordas.
pub fn sparklineRange(vals: []const f32) [2]f32 {
    if (vals.len == 0) return .{ 0, 1 };
    var lo: f32 = std.math.floatMax(f32);
    var hi: f32 = -std.math.floatMax(f32);
    for (vals) |x| {
        lo = @min(lo, x);
        hi = @max(hi, x);
    }
    const folga = @max((hi - lo) * 0.25, @abs(hi) * 0.05 + 0.5);
    return .{ lo - folga, hi + folga };
}

pub const SparklineOpts = struct {
    lo: ?f32 = null,
    hi: ?f32 = null,
    thickness: f32 = 1.8,
    fill_alpha: f32 = 0.14,
    end_dot: bool = true,
};

/// Minigráfico de linha com área sombreada embaixo (de `larperRadmin/src/gui/pecas.zig`).
pub fn sparkline(dl: *c.ImDrawList, r: Rect, vals: []const f32, col: Rgba, opts: SparklineOpts) void {
    var pts: [130]c.ImVec2 = undefined;
    const n = @min(vals.len, pts.len - 2);
    if (n < 2 or r.w <= 0 or r.h <= 0) return;
    const auto = sparklineRange(vals[0..n]);
    const lo = opts.lo orelse auto[0];
    const hi = @max(opts.hi orelse auto[1], lo + 0.0001);
    for (vals[0..n], 0..) |v, i| {
        const k = std.math.clamp((v - lo) / (hi - lo), 0, 1);
        pts[i] = d.v(r.x + r.w * @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(n - 1)), r.bottom() - r.h * k);
    }
    if (opts.fill_alpha > 0.001) {
        pts[n] = d.v(r.right(), r.bottom());
        pts[n + 1] = d.v(r.x, r.bottom());
        c.ImDrawList_AddConcavePolyFilled(dl, &pts, @intCast(n + 2), col.alpha(opts.fill_alpha).u());
    }
    c.ImDrawList_AddPolyline(dl, &pts, @intCast(n), col.u(), opts.thickness, 0);
    if (opts.end_dot) {
        const last = pts[n - 1];
        d.circle(dl, last.x, last.y, 4.5, col.alpha(0.24));
        d.circle(dl, last.x, last.y, 2.6, col);
    }
}

/// Desenha barras verticais de forma de onda ou espectro (`bars`: 0..255), pintando
/// até `progress` (0..1) em `played` e o resto em `rest`.
pub fn waveformBars(dl: *c.ImDrawList, r: Rect, bars: []const u8, progress: f32, played: Rgba, rest: Rgba, gap: f32) void {
    if (bars.len == 0 or r.w <= 0 or r.h <= 0) return;
    const n: f32 = @floatFromInt(bars.len);
    const bw = @max(1.5, (r.w - gap * (n - 1)) / n);
    const cy = r.y + r.h / 2;
    const p = std.math.clamp(progress, 0, 1);
    for (bars, 0..) |v, i| {
        const fi: f32 = @floatFromInt(i);
        const frac = (fi + 0.5) / n;
        const h = @max(3, (@as(f32, @floatFromInt(v)) / 255.0) * r.h);
        const br: Rect = .{ .x = r.x + fi * (bw + gap), .y = cy - h / 2, .w = bw, .h = h };
        d.rect(dl, br, if (frac <= p) played else rest, bw / 2);
    }
}

// --- Folha deslizante (Bottom Sheet) ---------------------------------------------------

/// Folha que sobe de baixo com véu escuro e puxador no topo (de `larperRadmin/src/gui/ui.zig`).
/// Dorme completamente quando fechada ou quando já terminou de abrir.
pub const Sheet = struct {
    open: bool = false,
    k: f32 = 0,

    pub const Handle = struct {
        /// Área útil interna da folha, abaixo do puxador.
        body: Rect,
        /// Retângulo total da folha na tela.
        rect: Rect,
        /// Progresso `0..1` da abertura.
        k: f32,
        dl: *c.ImDrawList,
    };

    pub fn show(s: *Sheet) void {
        s.open = true;
    }

    pub fn close(s: *Sheet) void {
        s.open = false;
    }

    /// Inicia a folha se visível (`k > 0.01`). Desenha no `ctx.fg` sobre toda a janela.
    pub fn begin(s: *Sheet, ctx: *d.Ctx, id: usize, max_height: f32) ?Handle {
        s.k = anim.step(s.k, if (s.open) 1 else 0, 16);
        if (s.k < 0.01) {
            if (!s.open) s.k = 0;
            return null;
        }
        const dl = ctx.fg;
        const w = ctx.win.w;
        const h = ctx.win.h;
        const sheet_h = @min(h - 48, @max(max_height, 120));
        const top = ctx.win.y + h - sheet_h * s.k;
        const r: Rect = .{ .x = ctx.win.x, .y = top, .w = w, .h = sheet_h + 24 };

        d.rect(dl, ctx.win, ctx.veil(s.k), 0);
        const rad = @max(ctx.th.radius * 2, 16);
        d.shadow(dl, r, rad, 28, ctx.col(.shadow).alpha(s.k));
        d.rectFlags(dl, r, ctx.col(.overlay), rad, c.ImDrawFlags_RoundTop);
        d.border(dl, .{ .x = r.x, .y = r.y, .w = r.w, .h = sheet_h }, ctx.col(.border).alpha(s.k), rad, 1);
        // Puxador centralizado no topo.
        d.rect(dl, .{ .x = ctx.win.x + w / 2 - 20, .y = top + 10, .w = 40, .h = 4 }, ctx.col(.faint).alpha(0.5 * s.k), 2);
        qa.mark(.{ .x = r.x, .y = r.y, .w = r.w, .h = sheet_h }, "sheet", .{});

        // Clique fora (acima da folha) ou Esc fecha.
        if (s.open) {
            const above: Rect = .{ .x = ctx.win.x, .y = ctx.win.y, .w = w, .h = @max(top - ctx.win.y, 1) };
            if (d.hit(ctx, ids.sub(id, 0), above).clicked or c.ImGui_IsKeyPressed(c.ImGuiKey_Escape)) {
                s.open = false;
            }
        }
        return .{
            .body = .{ .x = r.x + 20, .y = top + 24, .w = w - 40, .h = sheet_h - 32 },
            .rect = .{ .x = r.x, .y = r.y, .w = r.w, .h = sheet_h },
            .k = s.k,
            .dl = dl,
        };
    }
};

// --- Seletor segmentado com pílula deslizante ------------------------------------------

pub const SlidingTabsState = struct {
    x: f32 = -1,
    w: f32 = 0,
};

/// Seletor segmentado em pílula com indicador que desliza suavemente entre as opções
/// (de `larperRadmin/src/gui/ui.zig`). Devolve o índice clicado, se houve.
pub fn slidingTabs(
    ctx: *d.Ctx,
    dl: *c.ImDrawList,
    id: usize,
    r: Rect,
    options: []const []const u8,
    selected: usize,
    state: *SlidingTabsState,
) ?usize {
    if (options.len == 0) return null;
    const rad = @max(ctx.th.radius, 8);
    d.rect(dl, r, ctx.col(.elevated).alpha(0.88), rad);
    d.border(dl, r, ctx.col(.border), rad, 1);

    const pad: f32 = 4;
    const slot_w = (r.w - pad * 2) / @as(f32, @floatFromInt(options.len));
    const sel_i = @min(selected, options.len - 1);
    const target_x = r.x + pad + @as(f32, @floatFromInt(sel_i)) * slot_w;
    if (state.x < 0) {
        state.x = target_x;
        state.w = slot_w;
    } else {
        state.x = anim.step(state.x, target_x, 18);
        state.w = anim.step(state.w, slot_w, 18);
    }

    const ind: Rect = .{ .x = state.x, .y = r.y + pad, .w = state.w, .h = r.h - pad * 2 };
    const ir = @max(rad - 2, 4);
    d.rect(dl, ind, ctx.col(.accent).alpha(0.18), ir);
    d.border(dl, ind, ctx.col(.accent).alpha(0.45), ir, 1);

    var clicked: ?usize = null;
    for (options, 0..) |opt, i| {
        const sr: Rect = .{ .x = r.x + pad + @as(f32, @floatFromInt(i)) * slot_w, .y = r.y + pad, .w = slot_w, .h = r.h - pad * 2 };
        const hb = d.hit(ctx, ids.sub(id, i), sr);
        qa.mark(sr, "stab:{s}", .{opt});
        if (hb.clicked) clicked = i;
        const is_sel = i == sel_i;
        const font = ctx.ui.get(if (is_sel) .semibold else .medium);
        const fs: f32 = 13;
        const tw = d.width(font, fs, opt);
        const col = if (is_sel) ctx.col(.text) else if (hb.hovered) ctx.col(.text).alpha(0.85) else ctx.col(.muted);
        d.text(dl, font, fs, sr.x + (sr.w - tw) / 2, d.centerY(sr, fs), col, opt);
    }
    return clicked;
}

test "Spring estabiliza no alvo e para de pedir quadro" {
    anim.instant = false;
    anim.dt = 1.0 / 60.0;
    var sp: Spring = .{};
    var settled = false;
    for (0..180) |_| {
        anim.active = false;
        _ = sp.step(1.0);
        if (!anim.active) {
            settled = true;
            break;
        }
    }
    try std.testing.expect(settled);
    try std.testing.expectEqual(@as(f32, 1.0), sp.pos);
    // Com instant ligado, chega no alvo em 1 passo.
    anim.instant = true;
    anim.active = false;
    try std.testing.expectEqual(@as(f32, 5.0), sp.step(5.0));
    try std.testing.expect(!anim.active);
    anim.instant = false;
}

test "FlipCard troca de face exatamente na metade do giro" {
    anim.instant = false;
    var card: FlipCard = .{ .dur_ms = 400 };
    try std.testing.expect(!card.showingBack(1000));
    card.flip(1000);
    try std.testing.expect(!card.showingBack(1100)); // 25%: ainda frente girando
    try std.testing.expect(card.showingBack(1250)); // 62%: já mostra verso
    try std.testing.expectEqual(@as(f32, 0), card.angle(1500)); // terminou
}

test "sparklineRange dá folga mesmo em série constante" {
    const r = sparklineRange(&.{ 10, 10, 10 });
    try std.testing.expect(r[0] < 10 and r[1] > 10);
}
