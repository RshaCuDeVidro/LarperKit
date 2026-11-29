//! Widget interativo de grafo de forças: une a simulação pura (`core/graph_sim.zig`) e
//! a câmera 2D (`core/camera.zig`) com grade adaptativa, pan/zoom ancorado no cursor,
//! arrasto de nós com reaquecimento, hover que acende os vizinhos e esmaece o resto,
//! arestas retas/curvas/tracejadas/com pulso de pacote, rótulos por prioridade sem
//! encavalar e botão de centralizar. Dorme completamente quando estabilizado.
//!
//! Unifica os grafos de `larperNotes/src/ui/graph.zig` e `larperRadmin/src/gui/grafo.zig`.
const std = @import("std");
const c = @import("c");
const d = @import("draw.zig");
const anim = @import("anim.zig");
const ids = @import("ids.zig");
const qa = @import("qa.zig");
const i18n = @import("i18n.zig");
const sim_mod = @import("../core/graph_sim.zig");
const cam_mod = @import("../core/camera.zig");

const Rect = d.Rect;
const Rgba = d.Rgba;

pub const Node = sim_mod.Node;
pub const Edge = sim_mod.Edge;
pub const Sim = sim_mod.Sim;
pub const Camera = cam_mod.Camera;

pub const NodeStyle = struct {
    label: []const u8 = "",
    subtitle: []const u8 = "",
    color: ?Rgba = null,
    /// Anel externo em destaque (ex.: nó "eu" no larperRadmin ou nota aberta no larperNotes).
    accent_ring: bool = false,
    accent_ring_color: ?Rgba = null,
    /// Pulsa suavemente o anel externo (só quando o mouse está na região do grafo).
    pulse: bool = false,
    clickable: bool = true,
};

pub const EdgeStyle = struct {
    color: ?Rgba = null,
    thickness: f32 = 0,
    dashed: bool = false,
    /// Bolinha animada percorrendo a aresta (útil para mapas de rede/fluxo).
    pulse: bool = false,
};

pub const Opts = struct {
    show_grid: bool = true,
    show_orphans: bool = true,
    show_labels: bool = true,
    show_center_btn: bool = true,
    interactive: bool = true,
    dim_on_hover: bool = true,
    curved_edges: bool = false,
    max_labels: usize = 48,
    center_label: ?[]const u8 = null,
    /// Máscara opcional de filtro (mesmo tamanho que `sim.nodes`): quem casa fica aceso.
    filter_match: ?[]const bool = null,
    node_style: ?*const fn (user: ?*anyopaque, ctx: *const d.Ctx, index: usize, node: Node) NodeStyle = null,
    edge_style: ?*const fn (user: ?*anyopaque, ctx: *const d.Ctx, index: usize, edge: Edge) EdgeStyle = null,
    user: ?*anyopaque = null,
};

pub const State = struct {
    sim: Sim = .{},
    cam: Camera = .{},
    drag_node: ?usize = null,
    drag_ini: [2]f32 = .{ 0, 0 },
    fit: bool = true,
    opened_ms: i64 = -10_000,
    dim: f32 = 0,
    hover: ?usize = null,

    pub fn deinit(s: *State, gpa: std.mem.Allocator) void {
        s.sim.deinit(gpa);
    }

    pub fn center(s: *State) void {
        s.fit = true;
        s.sim.reheat(0.22);
    }
};

pub const Result = struct {
    hovered: ?usize = null,
    clicked: ?usize = null,
    right_clicked: ?usize = null,
};

/// Desenha e atualiza o grafo em `r`.
pub fn draw(s: *State, ctx: *d.Ctx, id: usize, r: Rect, opts: Opts) Result {
    var res: Result = .{};
    if (r.w < 4 or r.h < 4) return res;
    if (s.opened_ms < 0) s.opened_ms = ctx.now_ms;

    // Simulação: aquece mais forte no começo e dorme quando esfria.
    const cfg = s.sim.autoForces();
    if (s.sim.moving() or s.drag_node != null) {
        const steps: usize = if (s.sim.alpha > 0.5) 2 else 1;
        for (0..steps) |_| s.sim.step(cfg);
    }

    // Enquadramento automático inicial (ou após clicar em Centralizar).
    if (s.fit) {
        if (s.sim.bounds(opts.show_orphans)) |b| {
            s.cam.fitBounds(r, b[0], b[1], b[2], b[3], 0.86);
            if (s.sim.alpha < 0.06) s.fit = false;
        } else s.fit = false;
    }

    const cam_moving = s.cam.step(r, anim.dt, anim.instant);
    const intro: f32 = if (anim.instant) 1 else d.easeOutCubic(@as(f32, @floatFromInt(ctx.now_ms - s.opened_ms)) / 650.0);
    const z = s.cam.zoom * (0.35 + 0.65 * intro);
    if (s.sim.moving() or s.drag_node != null or cam_moving or intro < 1) {
        d.keepAlive(16);
    }

    const dl = ctx.dl;
    c.ImDrawList_PushClipRect(dl, d.v(r.x, r.y), d.v(r.right(), r.bottom()), true);
    defer c.ImDrawList_PopClipRect(dl);

    const cx = r.x + r.w / 2 + s.cam.x * z;
    const cy = r.y + r.h / 2 + s.cam.y * z;

    // Grade adaptativa de quadrados 2×2 (leve mesmo com tela grande).
    if (opts.show_grid) {
        const grid = s.cam.gridSpacing(34, 24);
        const dot_col = ctx.col(.faint).alpha(0.18);
        var gx = r.x + @mod(cx - r.x, grid);
        while (gx < r.right()) : (gx += grid) {
            var gy = r.y + @mod(cy - r.y, grid);
            while (gy < r.bottom()) : (gy += grid) {
                d.rect(dl, .{ .x = gx - 1, .y = gy - 1, .w = 2, .h = 2 }, dot_col, 0);
            }
        }
    }

    // Área do botão de centralizar (não captura pan/clique do grafo).
    const center_lbl = opts.center_label orelse i18n.tr("Centralizar", "Center");
    const cw = d.width(ctx.ui.get(.medium), 11.5, center_lbl) + 24;
    const cr: Rect = .{ .x = r.right() - cw - 12, .y = r.bottom() - 34, .w = cw, .h = 24 };

    const over_btn = opts.show_center_btn and cr.contains(ctx.mouse.x, ctx.mouse.y);
    const hovered_region = opts.interactive and r.contains(ctx.mouse.x, ctx.mouse.y) and !over_btn and
        c.ImGui_IsWindowHovered(c.ImGuiHoveredFlags_RootAndChildWindows);

    const nodes = s.sim.nodes.items;
    const edges = s.sim.edges.items;

    // Nó sob o cursor.
    var hover: ?usize = null;
    if (hovered_region) {
        var best: f32 = 1e9;
        for (nodes, 0..) |n, i| {
            if (n.degree == 0 and !n.pinned and !opts.show_orphans) continue;
            const sx = cx + n.x * z;
            const sy = cy + n.y * z;
            const rad = sim_mod.screenRadius(n, z) + 8;
            const dx = ctx.mouse.x - sx;
            const dy = ctx.mouse.y - sy;
            const dd = dx * dx + dy * dy;
            if (dd < rad * rad and dd < best) {
                best = dd;
                hover = i;
            }
        }
    }
    if (s.drag_node) |dn| {
        if (dn < nodes.len) hover = dn else s.drag_node = null;
    }
    s.hover = hover;
    res.hovered = hover;

    // Zoom pela roda (ancorado no cursor).
    const wheel = ctx.io.*.MouseWheel;
    if (hovered_region and wheel != 0) {
        s.fit = false;
        s.cam.zoomAt(r, ctx.mouse.x, ctx.mouse.y, wheel);
        d.keepAlive(16);
    }

    // Clique, arrasto de nó e pan da câmera.
    if (hovered_region and c.ImGui_IsMouseClicked(0)) {
        s.fit = false;
        if (hover) |hn| {
            s.drag_node = hn;
            s.drag_ini = .{ ctx.mouse.x, ctx.mouse.y };
            nodes[hn].pinned = true;
        } else {
            s.cam.panning = true;
        }
    }
    if (hovered_region and c.ImGui_IsMouseClicked(1)) {
        if (hover) |hn| res.right_clicked = hn;
    }
    if (opts.interactive and c.ImGui_IsMouseDown(0)) {
        const md = ctx.io.*.MouseDelta;
        if (s.drag_node) |dn| {
            if (dn < nodes.len) {
                nodes[dn].x += md.x / z;
                nodes[dn].y += md.y / z;
                s.sim.reheat(0.2);
            }
        } else if (s.cam.panning) {
            s.cam.pan(md.x, md.y);
        }
    }
    if (c.ImGui_IsMouseReleased(0)) {
        if (s.drag_node) |dn| {
            if (dn < nodes.len) {
                const st_n = nodeStyle(opts, ctx, dn, nodes[dn]);
                nodes[dn].pinned = false;
                const dx = ctx.mouse.x - s.drag_ini[0];
                const dy = ctx.mouse.y - s.drag_ini[1];
                if (opts.interactive and st_n.clickable and dx * dx + dy * dy < 25) {
                    res.clicked = dn;
                }
            }
        }
        s.drag_node = null;
        s.cam.panning = false;
    }

    // Vizinhos do nó sob hover (suporta até 512 nós sem alocar; acima disso faz busca linear).
    var nb_bits: [512]bool = @splat(false);
    if (hover) |h| {
        for (edges) |e| {
            if (e.a == h and e.b < nb_bits.len) nb_bits[e.b] = true;
            if (e.b == h and e.a < nb_bits.len) nb_bits[e.a] = true;
        }
    }

    const filtering = opts.filter_match != null;
    const want_dim: f32 = if ((opts.dim_on_hover and hover != null) or filtering) 1 else 0;
    s.dim = anim.step(s.dim, want_dim, 10);

    // Arestas.
    const many = edges.len > 300;
    const pulse_t: f32 = if (anim.instant) 0.5 else @as(f32, @floatFromInt(@mod(ctx.now_ms, 1800))) / 1800.0;
    var any_edge_pulse = false;
    for (edges, 0..) |e, ei| {
        const a = nodes[e.a];
        const b = nodes[e.b];
        const es = edgeStyle(opts, ctx, ei, e);
        const lit = hover != null and (e.a == hover.? or e.b == hover.?);
        const in_f = matchAt(opts.filter_match, e.a) and matchAt(opts.filter_match, e.b);
        const base_col = es.color orelse ctx.col(.faint);
        const base_a: f32 = if (many) 0.2 else 0.38;
        const col = if (lit)
            es.color orelse ctx.col(.accent)
        else if (in_f)
            (es.color orelse ctx.col(.accent)).alpha(0.55)
        else
            base_col.alpha(base_a * (1 - 0.72 * s.dim));
        const th: f32 = if (lit) @max(es.thickness, 1.9) else if (es.thickness > 0) es.thickness else 1.15;
        const ax = cx + a.x * z;
        const ay = cy + a.y * z;
        const bx = cx + b.x * z;
        const by = cy + b.y * z;

        if (opts.curved_edges) {
            const mx = (ax + bx) / 2;
            const my = (ay + by) / 2;
            const nx = -(by - ay) * 0.12;
            const ny = (bx - ax) * 0.12;
            d.bezier(dl, d.v(ax, ay), d.v(mx + nx, my + ny), d.v(mx + nx, my + ny), d.v(bx, by), col, th);
        } else if (es.dashed) {
            d.dashedLine(dl, ax, ay, bx, by, col, th, 6, 4);
        } else {
            d.line(dl, ax, ay, bx, by, col, th);
        }
        if (es.pulse and (!opts.dim_on_hover or hover == null or lit)) {
            any_edge_pulse = true;
            const phase = @mod(pulse_t + @as(f32, @floatFromInt(ei % 7)) * 0.14, 1.0);
            const px = d.lerp(ax, bx, phase);
            const py = d.lerp(ay, by, phase);
            const pcol = es.color orelse ctx.col(.accent);
            d.circle(dl, px, py, 3.6, pcol.alpha(0.3));
            d.circle(dl, px, py, 2.0, pcol);
        }
    }
    if (any_edge_pulse and !anim.instant) anim.every(33);

    // Nós.
    const t_pulse = @as(f32, @floatFromInt(@mod(ctx.now_ms, 2000))) / 2000.0 * std.math.tau;
    var any_node_pulse = false;
    for (nodes, 0..) |*n, i| {
        if (n.degree == 0 and !n.pinned and !opts.show_orphans) continue;
        const sx = cx + n.x * z;
        const sy = cy + n.y * z;
        if (sx < r.x - 44 or sx > r.right() + 44 or sy < r.y - 44 or sy > r.bottom() + 44) continue;
        const st_n = nodeStyle(opts, ctx, i, n.*);
        const is_hover = hover != null and hover.? == i;
        const is_nb = isNeighbor(edges, &nb_bits, hover, i);
        const is_match = matchAt(opts.filter_match, i);
        n.hk = anim.step(n.hk, if (is_hover) 1 else if (is_nb or is_match) 0.55 else 0, 14);

        const rad = sim_mod.screenRadius(n.*, z) * (1 + 0.25 * n.hk);
        var col = st_n.color orelse if (n.degree == 0 and !n.pinned) ctx.col(.faint) else ctx.col(.accent);
        if (((opts.dim_on_hover and hover != null) or filtering) and !is_hover and !is_nb and !is_match) {
            col = col.alpha(1 - 0.76 * s.dim);
        }
        if (n.hk > 0.01) d.ring(dl, sx, sy, rad + 3 + 2 * n.hk, col.alpha(0.45 * n.hk), 1.5);
        d.circle(dl, sx, sy, rad + 1.3, ctx.col(.bg).alpha(col.a * 0.92));
        d.circle(dl, sx, sy, rad, col);
        if (st_n.accent_ring) {
            const extra = if (st_n.pulse and hovered_region and !anim.instant) blk: {
                any_node_pulse = true;
                break :blk 2.0 * @sin(t_pulse);
            } else 0;
            d.ring(dl, sx, sy, rad + 4.2 + extra, (st_n.accent_ring_color orelse ctx.col(.online)).alpha(0.88), 1.8);
        }
    }
    if (any_node_pulse) anim.every(50);

    // Rótulos por prioridade sem encavalar.
    if (opts.show_labels or hover != null or filtering) {
        drawLabels(ctx, dl, nodes, edges, &nb_bits, opts, cx, cy, z, r, hover, filtering);
    }

    // Cursor de mão sobre nó clicável.
    if (hover) |h| {
        const st_h = nodeStyle(opts, ctx, h, nodes[h]);
        if (st_h.clickable and hovered_region) {
            c.ImGui_SetMouseCursor(c.ImGuiMouseCursor_Hand);
            ctx.hot = true;
        }
        if (st_h.label.len > 0) {
            var buf: [128]u8 = undefined;
            const info = if (st_h.subtitle.len > 0)
                std.fmt.bufPrint(&buf, "{s}  ·  {s}", .{ st_h.label, st_h.subtitle }) catch st_h.label
            else
                st_h.label;
            d.text(dl, ctx.ui.get(.medium), 11.5, r.x + 12, r.bottom() - 26, ctx.col(.text), info);
        }
    }

    // Botão de centralizar no canto inferior direito.
    if (opts.show_center_btn) {
        const hc = d.hit(ctx, ids.sub(id, 1), cr);
        qa.mark(cr, "graph-center", .{});
        d.rect(dl, cr, ctx.col(.overlay).mix(ctx.col(.hover), if (hc.hovered) 1 else 0.35), @max(ctx.th.radius - 2, 6));
        d.border(dl, cr, ctx.col(.border), @max(ctx.th.radius - 2, 6), 1);
        d.text(dl, ctx.ui.get(.medium), 11.5, cr.x + 12, d.centerY(cr, 11.5), if (hc.hovered) ctx.col(.text) else ctx.col(.muted), center_lbl);
        if (hc.clicked) s.center();
    }

    return res;
}

fn nodeStyle(opts: Opts, ctx: *const d.Ctx, index: usize, node: Node) NodeStyle {
    if (opts.node_style) |f| return f(opts.user, ctx, index, node);
    return .{};
}

fn edgeStyle(opts: Opts, ctx: *const d.Ctx, index: usize, edge: Edge) EdgeStyle {
    if (opts.edge_style) |f| return f(opts.user, ctx, index, edge);
    return .{};
}

fn matchAt(mask: ?[]const bool, i: usize) bool {
    const m = mask orelse return false;
    return i < m.len and m[i];
}

fn isNeighbor(edges: []const Edge, nb_bits: *const [512]bool, hover: ?usize, i: usize) bool {
    const h = hover orelse return false;
    if (i < nb_bits.len) return nb_bits[i];
    for (edges) |e| {
        if ((e.a == h and e.b == i) or (e.b == h and e.a == i)) return true;
    }
    return false;
}

fn drawLabels(
    ctx: *const d.Ctx,
    dl: *c.ImDrawList,
    nodes: []const Node,
    edges: []const Edge,
    nb_bits: *const [512]bool,
    opts: Opts,
    cx: f32,
    cy: f32,
    z: f32,
    r: Rect,
    hover: ?usize,
    filtering: bool,
) void {
    const Cand = struct { i: usize, prio: f32 };
    var cands: [256]Cand = undefined;
    var nc: usize = 0;
    const min_degree: u32 = if (z < 0.35) 5 else if (z < 0.65) 2 else 0;
    for (nodes, 0..) |n, i| {
        if (nc == cands.len) break;
        if (n.degree == 0 and !n.pinned and !opts.show_orphans) continue;
        const sx = cx + n.x * z;
        const sy = cy + n.y * z;
        if (!r.contains(sx, sy)) continue;
        const st_n = nodeStyle(opts, ctx, i, n);
        if (st_n.label.len == 0) continue;
        const is_hover = hover != null and hover.? == i;
        const is_nb = isNeighbor(edges, nb_bits, hover, i);
        const is_match = matchAt(opts.filter_match, i);
        var prio: f32 = @floatFromInt(n.degree);
        if (is_hover) {
            prio = 1e9;
        } else if (st_n.accent_ring) {
            prio = 1e8 + prio;
        } else if (is_nb) {
            prio = 1e7 + prio;
        } else if (is_match) {
            prio = 1e6 + prio;
        } else {
            if (!opts.show_labels) continue;
            if (n.degree == 0 and z < 1.15) continue;
            if (n.degree < min_degree) continue;
            if (hover != null or filtering) continue;
        }
        cands[nc] = .{ .i = i, .prio = prio };
        nc += 1;
    }
    std.mem.sort(Cand, cands[0..nc], {}, struct {
        fn lt(_: void, a: Cand, b: Cand) bool {
            return a.prio > b.prio;
        }
    }.lt);

    var placed: [96]Rect = undefined;
    const limit = @min(opts.max_labels, placed.len);
    var np: usize = 0;
    for (cands[0..nc]) |cand| {
        if (np == limit) break;
        const n = nodes[cand.i];
        const st_n = nodeStyle(opts, ctx, cand.i, n);
        const strong = cand.prio >= 1e6;
        const font = ctx.ui.get(if (cand.prio >= 1e9) .bold else .medium);
        const fs: f32 = if (st_n.accent_ring) 12 else 10.8;
        const tw = d.width(font, fs, st_n.label);
        const sx = cx + n.x * z;
        const sy = cy + n.y * z;
        const rad = sim_mod.screenRadius(n, z);
        const lr: Rect = .{ .x = sx - tw / 2 - 5, .y = sy + rad + 3, .w = tw + 10, .h = fs * 1.4 };
        const overlaps = for (placed[0..np]) |p| {
            if (lr.x < p.right() and lr.right() > p.x and lr.y < p.bottom() and lr.bottom() > p.y) break true;
        } else false;
        if (overlaps and !strong) continue;
        placed[np] = lr;
        np += 1;
        if (strong) {
            d.rect(dl, lr, ctx.col(.overlay).alpha(0.94), 6);
            d.border(dl, lr, ctx.col(.border).alpha(0.9), 6, 1);
        } else {
            d.rect(dl, lr, ctx.col(.bg).alpha(0.76), 5);
        }
        d.text(dl, font, fs, sx - tw / 2, d.centerY(lr, fs), ctx.col(.text).alpha(if (strong) 1 else 0.88), st_n.label);
    }
}
