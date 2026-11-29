//! Simulação de grafo de forças (ForceAtlas2-like): repulsão proporcional à massa
//! (`1 + sqrt(grau)`), colisão suave, molas nos links (com comprimento opcional por
//! aresta, ex.: latência), gravidade suave para o centro e anel em espiral de girassol
//! para os nós sem ligações (órfãos). Esfria via `alpha` até parar para o app dormir.
//!
//! Unifica o motor de `larperNotes/src/ui/graph.zig` e `larperRadmin/src/gui/grafo.zig`
//! em um módulo puro (sem SDL nem ImGui), testado em `zig build test`.
const std = @import("std");

pub const Node = struct {
    x: f32 = 0,
    y: f32 = 0,
    vx: f32 = 0,
    vy: f32 = 0,
    /// Chave estável opcional para preservar posições entre reconstruções.
    key: u64 = 0,
    degree: u32 = 0,
    pinned: bool = false,
    /// Fator multiplicador no raio do nó (ex.: 1.6 para nó central/próprio).
    radius_scale: f32 = 1,
    /// Estado de animação de hover/destaque (0..1), usado pelo widget de UI.
    hk: f32 = 0,
};

pub const Edge = struct {
    a: u32,
    b: u32,
    /// Comprimento desejado da mola; 0 usa o `link_len` padrão da simulação.
    rest_len: f32 = 0,
};

pub const StepConfig = struct {
    link_len: f32 = 52,
    repulse: f32 = 2.4,
    gravity: f32 = 0.004,
    damping: f32 = 0.62,
    cool: f32 = 0.982,
    spring_k: f32 = 0.08,
    max_vel: f32 = 60,
    /// Nós órfãos (grau 0 e não fixos) organizados em espiral de girassol fora do miolo.
    orphan_ring: bool = true,
};

pub const SavedPos = struct { key: u64, x: f32, y: f32 };

pub const Sim = struct {
    nodes: std.ArrayList(Node) = .empty,
    edges: std.ArrayList(Edge) = .empty,
    alpha: f32 = 1,
    alpha_stop: f32 = 0.003,
    ring: f32 = 0,
    orphans_dirty: bool = true,
    rng: u32 = 12345,

    pub fn deinit(s: *Sim, gpa: std.mem.Allocator) void {
        s.nodes.deinit(gpa);
        s.edges.deinit(gpa);
    }

    pub fn clear(s: *Sim) void {
        s.nodes.clearRetainingCapacity();
        s.edges.clearRetainingCapacity();
        s.alpha = 1;
        s.ring = 0;
        s.orphans_dirty = true;
    }

    /// Próximo pseudo-aleatório determinístico em `[-0.5, 0.5]`.
    pub fn rand(s: *Sim) f32 {
        s.rng ^= s.rng << 13;
        s.rng ^= s.rng >> 17;
        s.rng ^= s.rng << 5;
        return @as(f32, @floatFromInt(s.rng & 0xffff)) / 65535.0 - 0.5;
    }

    pub fn addNode(s: *Sim, gpa: std.mem.Allocator, node: Node) !u32 {
        const idx: u32 = @intCast(s.nodes.items.len);
        try s.nodes.append(gpa, node);
        s.orphans_dirty = true;
        return idx;
    }

    /// Adiciona aresta `(a, b)` e incrementa o grau dos dois nós.
    pub fn addEdge(s: *Sim, gpa: std.mem.Allocator, a: u32, b: u32, rest_len: f32) !void {
        if (a == b or a >= s.nodes.items.len or b >= s.nodes.items.len) return;
        try s.edges.append(gpa, .{ .a = a, .b = b, .rest_len = rest_len });
        s.nodes.items[a].degree += 1;
        s.nodes.items[b].degree += 1;
        s.orphans_dirty = true;
    }

    /// Posiciona nós novos com posições iniciais em espiral dourada para convergir rápido.
    pub fn seedSpiral(s: *Sim, spread: f32) void {
        const golden: f32 = 2.39996323;
        for (s.nodes.items, 0..) |*n, i| {
            if (n.pinned or n.x != 0 or n.y != 0) continue;
            const fi: f32 = @floatFromInt(i + 1);
            const r = @sqrt(fi) * spread;
            const ang = fi * golden;
            n.x = @cos(ang) * r;
            n.y = @sin(ang) * r;
        }
    }

    /// Guarda as posições atuais por `key`, para reaproveitar depois de reconstruir o grafo.
    pub fn snapshotPositions(s: *const Sim, gpa: std.mem.Allocator) ![]SavedPos {
        var out = try gpa.alloc(SavedPos, s.nodes.items.len);
        for (s.nodes.items, 0..) |n, i| out[i] = .{ .key = n.key, .x = n.x, .y = n.y };
        return out;
    }

    pub fn findSaved(saved: []const SavedPos, key: u64) ?[2]f32 {
        if (key == 0) return null;
        for (saved) |p| if (p.key == key) return .{ p.x, p.y };
        return null;
    }

    pub fn reheat(s: *Sim, min_alpha: f32) void {
        s.alpha = @max(s.alpha, min_alpha);
        s.orphans_dirty = true;
    }

    /// Forças calibradas automaticamente para o tamanho do grafo.
    pub fn autoForces(s: *const Sim) StepConfig {
        const k = @sqrt(@as(f32, @floatFromInt(@max(s.nodes.items.len, 1))));
        return .{
            .link_len = 46 + @min(k * 0.8, 24),
            .repulse = 2.2 + @min(k * 0.05, 1.2),
        };
    }

    pub fn moving(s: *const Sim) bool {
        return s.alpha >= s.alpha_stop or s.orphans_dirty;
    }

    pub fn stepDefault(s: *Sim) void {
        s.step(s.autoForces());
    }

    pub fn step(s: *Sim, cfg: StepConfig) void {
        const nodes = s.nodes.items;
        const n = nodes.len;
        if (n == 0) {
            s.alpha = 0;
            s.orphans_dirty = false;
            return;
        }
        if (s.alpha >= s.alpha_stop) {
            const reach = cfg.link_len * 4.5;
            const reach2 = reach * reach;
            var i: usize = 0;
            while (i < n) : (i += 1) {
                if (nodes[i].degree == 0 and !nodes[i].pinned) continue;
                const mi = mass(nodes[i]);
                const ri = radiusOf(nodes[i]);
                const xi = nodes[i].x;
                const yi = nodes[i].y;
                var j: usize = i + 1;
                while (j < n) : (j += 1) {
                    if (nodes[j].degree == 0 and !nodes[j].pinned) continue;
                    const dx = nodes[j].x - xi;
                    const dy = nodes[j].y - yi;
                    if (@abs(dx) > reach or @abs(dy) > reach) continue;
                    const d2 = dx * dx + dy * dy;
                    if (d2 > reach2) continue;
                    const dist = @sqrt(@max(d2, 0.25));
                    var f = cfg.repulse * mi * mass(nodes[j]) / dist * s.alpha;
                    const gap = dist - (ri + radiusOf(nodes[j]) + cfg.link_len * 0.45);
                    if (gap < 0) f += -gap * 0.35;
                    const inv = f / dist;
                    const fx = dx * inv;
                    const fy = dy * inv;
                    nodes[i].vx -= fx;
                    nodes[i].vy -= fy;
                    nodes[j].vx += fx;
                    nodes[j].vy += fy;
                }
            }
            for (s.edges.items) |e| {
                const a = &nodes[e.a];
                const b = &nodes[e.b];
                const dx = b.x - a.x;
                const dy = b.y - a.y;
                const dist = @max(@sqrt(dx * dx + dy * dy), 0.1);
                const want = if (e.rest_len > 0) e.rest_len else cfg.link_len;
                const k = (dist - want) / dist * cfg.spring_k * s.alpha;
                const wa = 1 / @sqrt(@as(f32, @floatFromInt(@max(a.degree, 1))));
                const wb = 1 / @sqrt(@as(f32, @floatFromInt(@max(b.degree, 1))));
                a.vx += dx * k * wa;
                a.vy += dy * k * wa;
                b.vx -= dx * k * wb;
                b.vy -= dy * k * wb;
            }
            for (nodes) |*p| {
                if (p.pinned or p.degree == 0) continue;
                const g = cfg.gravity * mass(p.*);
                p.vx -= p.x * g * s.alpha;
                p.vy -= p.y * g * s.alpha;
                p.vx *= cfg.damping;
                p.vy *= cfg.damping;
                p.x += std.math.clamp(p.vx, -cfg.max_vel, cfg.max_vel);
                p.y += std.math.clamp(p.vy, -cfg.max_vel, cfg.max_vel);
            }
            s.alpha *= cfg.cool;
            if (s.alpha < s.alpha_stop) s.alpha = 0;
        }
        if (cfg.orphan_ring and (s.orphans_dirty or s.alpha >= s.alpha_stop)) {
            placeOrphans(s, cfg.link_len);
        } else if (!cfg.orphan_ring) {
            s.orphans_dirty = false;
        }
    }

    /// Caixa envolvente `{ min_x, min_y, max_x, max_y }` dos nós.
    pub fn bounds(s: *const Sim, include_orphans: bool) ?[4]f32 {
        var min_x: f32 = std.math.floatMax(f32);
        var min_y: f32 = std.math.floatMax(f32);
        var max_x: f32 = -std.math.floatMax(f32);
        var max_y: f32 = -std.math.floatMax(f32);
        var any = false;
        for (s.nodes.items) |n| {
            if (!include_orphans and n.degree == 0 and !n.pinned) continue;
            const r = radiusOf(n) + 18;
            min_x = @min(min_x, n.x - r);
            min_y = @min(min_y, n.y - r);
            max_x = @max(max_x, n.x + r);
            max_y = @max(max_y, n.y + r);
            any = true;
        }
        if (!any) {
            for (s.nodes.items) |n| {
                const r = radiusOf(n) + 18;
                min_x = @min(min_x, n.x - r);
                min_y = @min(min_y, n.y - r);
                max_x = @max(max_x, n.x + r);
                max_y = @max(max_y, n.y + r);
                any = true;
            }
        }
        if (!any) return null;
        return .{ min_x, min_y, max_x, max_y };
    }
};

fn placeOrphans(s: *Sim, link_len: f32) void {
    var far: f32 = 0;
    var orphans: usize = 0;
    for (s.nodes.items) |p| {
        if (p.degree == 0 and !p.pinned) {
            orphans += 1;
            continue;
        }
        far = @max(far, @sqrt(p.x * p.x + p.y * p.y) + radiusOf(p));
    }
    if (orphans == 0) {
        s.orphans_dirty = false;
        return;
    }
    const r0 = if (far > 0) far + link_len * 1.4 else link_len * 1.1;
    s.ring = if (s.ring == 0) r0 else s.ring + (r0 - s.ring) * 0.22;
    const spacing = link_len * 0.55;
    const area = @as(f32, @floatFromInt(orphans)) * spacing * spacing;
    const r1 = @sqrt(s.ring * s.ring + area / std.math.pi);
    var k: usize = 0;
    var max_move: f32 = 0;
    for (s.nodes.items) |*p| {
        if (p.degree != 0 or p.pinned) continue;
        const t = (@as(f32, @floatFromInt(k)) + 0.5) / @as(f32, @floatFromInt(orphans));
        const rr = @sqrt(s.ring * s.ring + (r1 * r1 - s.ring * s.ring) * t);
        const ang = @as(f32, @floatFromInt(k)) * 2.39996323;
        const dx = (rr * @cos(ang) - p.x) * 0.22;
        const dy = (rr * @sin(ang) - p.y) * 0.22;
        p.x += dx;
        p.y += dy;
        max_move = @max(max_move, @abs(dx) + @abs(dy));
        k += 1;
    }
    if (max_move < 0.2 and s.alpha < s.alpha_stop) s.orphans_dirty = false;
}

pub fn mass(n: Node) f32 {
    return 1 + @sqrt(@as(f32, @floatFromInt(n.degree)));
}

pub fn radiusOf(n: Node) f32 {
    const base: f32 = if (n.degree == 0)
        2.5
    else
        @min(3.0 + @sqrt(@as(f32, @floatFromInt(n.degree))) * 1.25, 9.5);
    return base * n.radius_scale;
}

/// Raio na tela: cresce pouco com o zoom (de perto o nó não vira bolha gigante).
pub fn screenRadius(n: Node, zoom: f32) f32 {
    return radiusOf(n) * std.math.clamp(0.55 + 0.45 * zoom, 0.5, 1.6);
}

test "simulação de forças separa nós, fixa pinned, organiza órfãos e dorme ao esfriar" {
    const gpa = std.testing.allocator;
    var sim: Sim = .{};
    defer sim.deinit(gpa);

    const hub = try sim.addNode(gpa, .{ .key = 1, .pinned = true, .radius_scale = 1.5 });
    const a = try sim.addNode(gpa, .{ .key = 2, .x = 2, .y = 0 });
    const b = try sim.addNode(gpa, .{ .key = 3, .x = 0, .y = 2 });
    const orphan = try sim.addNode(gpa, .{ .key = 4 });
    try sim.addEdge(gpa, hub, a, 50);
    try sim.addEdge(gpa, hub, b, 110);

    var steps: usize = 0;
    while (sim.moving() and steps < 600) : (steps += 1) sim.stepDefault();
    try std.testing.expect(!sim.moving());
    // Hub fixo ficou em (0, 0).
    try std.testing.expectEqual(@as(f32, 0), sim.nodes.items[hub].x);
    try std.testing.expectEqual(@as(f32, 0), sim.nodes.items[hub].y);
    // Aresta mais longa (b) afastou-se mais do hub que a mais curta (a).
    const da = std.math.hypot(sim.nodes.items[a].x, sim.nodes.items[a].y);
    const db = std.math.hypot(sim.nodes.items[b].x, sim.nodes.items[b].y);
    try std.testing.expect(db > da);
    // Órfão foi para o anel externo, além dos conectados.
    const dor = std.math.hypot(sim.nodes.items[orphan].x, sim.nodes.items[orphan].y);
    try std.testing.expect(dor > db);
    // Snapshot preserva a posição por chave.
    const snap = try sim.snapshotPositions(gpa);
    defer gpa.free(snap);
    const pa = Sim.findSaved(snap, 2).?;
    try std.testing.expectEqual(sim.nodes.items[a].x, pa[0]);
    try std.testing.expect(sim.bounds(true) != null);
}
