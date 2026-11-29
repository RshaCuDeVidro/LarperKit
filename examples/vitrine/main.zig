//! A vitrine do LarperKit: cenas ricas dos componentes e temas do kit, desenhadas
//! sem janela (driver offscreen da SDL) e gravadas em PNG para a documentação.
//!
//!   vitrine --out <pasta> [--fonts <pasta>] [--frames <pasta>] [--lang en|pt]
const std = @import("std");
const lk = @import("larperkit");
const c = lk.c;
const d = lk.draw;
const comp = lk.components;
const tr = lk.i18n.tr;

const W: f32 = 1280;
const H: f32 = 800;
const dt: f32 = 1.0 / 30.0;

const Tema = struct { src: []const u8, mode: lk.theme.Mode };
const temas = [_]Tema{
    .{ .src = @embedFile("temas/noite.kdl"), .mode = .dark },
    .{ .src = @embedFile("temas/papel.kdl"), .mode = .light },
    .{ .src = @embedFile("temas/terminal.kdl"), .mode = .dark },
    .{ .src = @embedFile("temas/neon.kdl"), .mode = .dark },
};
const noite = 0;
const papel = 1;
const terminal = 2;
const neon = 3;

const App = struct {
    gpa: std.mem.Allocator,
    renderer: *c.SDL_Renderer,
    io: *c.ImGuiIO,
    ui: d.Family,
    mono: d.Family,
    themes: [temas.len]lk.theme.Theme,
    now_ms: i64 = 0,
    mouse: [2]f32 = .{ -1000, -1000 },
    down: bool = false,
    was_down: bool = false,
    cursor: bool = false,
};

const Cena = *const fn (app: *App, ctx: *d.Ctx) void;

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    var out: ?[]const u8 = null;
    var fonts: ?[]const u8 = null;
    var frames: ?[]const u8 = null;
    var lang: []const u8 = "en";
    var i: usize = 1;
    while (i + 1 < args.len) : (i += 2) {
        const k = args[i];
        if (std.mem.eql(u8, k, "--out")) out = args[i + 1] else if (std.mem.eql(u8, k, "--fonts")) fonts = args[i + 1] else if (std.mem.eql(u8, k, "--frames")) frames = args[i + 1] else if (std.mem.eql(u8, k, "--lang")) lang = args[i + 1] else return error.Uso;
    }
    const dir = out orelse return error.Uso;

    _ = c.SDL_SetHint(c.SDL_HINT_VIDEO_DRIVER, "offscreen");
    if (!c.SDL_Init(c.SDL_INIT_VIDEO)) return error.SemSdl;
    defer c.SDL_Quit();
    const window = c.SDL_CreateWindow("LarperKit", @intFromFloat(W), @intFromFloat(H), 0) orelse return error.SemJanela;
    defer c.SDL_DestroyWindow(window);
    const renderer = c.SDL_CreateRenderer(window, null) orelse return error.SemRenderer;
    defer c.SDL_DestroyRenderer(renderer);

    _ = c.ImGui_CreateContext(null);
    defer c.ImGui_DestroyContext(null);
    const io = c.ImGui_GetIO();
    io.*.IniFilename = null;
    io.*.DisplaySize = .{ .x = W, .y = H };
    if (!c.cImGui_ImplSDLRenderer3_Init(renderer)) return error.SemImgui;
    defer c.cImGui_ImplSDLRenderer3_Shutdown();

    lk.app.name = "LarperKit";
    comp.register();
    lk.qa.enable();
    lk.i18n.set(lang);
    lk.anim.dt = dt;

    var app: App = .{
        .gpa = gpa,
        .renderer = renderer,
        .io = io,
        .ui = family(io, fonts, .{ "Inter-Regular.ttf", "Inter-Medium.ttf", "Inter-SemiBold.ttf", "Inter-Bold.ttf", "Inter-Italic.ttf" }),
        .mono = family(io, fonts, .{ "JetBrainsMono-Regular.ttf", "JetBrainsMono-Regular.ttf", "JetBrainsMono-Regular.ttf", "JetBrainsMono-Regular.ttf", "JetBrainsMono-Regular.ttf" }),
        .themes = undefined,
    };
    for (temas, &app.themes) |t, *th| {
        th.* = try lk.theme.loadWith(gpa, t.src, .{ .mode = t.mode }, null);
        for (th.warnings) |w| std.log.warn("tema {s}:{d}:{d}: {s}", .{ th.name, w.line, w.col, w.message });
    }
    defer for (&app.themes) |*th| th.deinit();
    defer Estado.deinit(gpa);

    var pb: [1024]u8 = undefined;
    const fotos = [_]struct { nome: []const u8, tema: usize, cena: Cena, mouse: [2]f32, setup: ?*const fn (*App) void = null }{
        .{ .nome = "workspace", .tema = noite, .cena = workspace, .mouse = .{ -1000, -1000 }, .setup = setupWorkspace },
        .{ .nome = "graph", .tema = noite, .cena = cenaGrafo, .mouse = .{ 410, 385 }, .setup = setupGrafo },
        .{ .nome = "motion", .tema = neon, .cena = cenaMotion, .mouse = .{ -1000, -1000 }, .setup = setupMotion },
        .{ .nome = "studio", .tema = noite, .cena = studio, .mouse = .{ -1000, -1000 }, .setup = setupStudio },
        .{ .nome = "dashboard", .tema = noite, .cena = dashboard, .mouse = .{ -1000, -1000 }, .setup = setupDashboard },
        .{ .nome = "dashboard-terminal", .tema = terminal, .cena = dashboard, .mouse = .{ -1000, -1000 }, .setup = setupDashboard },
        .{ .nome = "settings", .tema = noite, .cena = configuracoes, .mouse = .{ 368, 436 } },
        .{ .nome = "settings-paper", .tema = papel, .cena = configuracoes, .mouse = .{ -1000, -1000 } },
        .{ .nome = "themes", .tema = noite, .cena = grade, .mouse = .{ -1000, -1000 } },
        .{ .nome = "parts", .tema = neon, .cena = partes, .mouse = .{ 782, 172 } },
    };
    for (fotos) |f| {
        Estado.reset();
        Estado.tema = f.tema;
        app.now_ms = 0;
        app.mouse = f.mouse;
        app.down = false;
        if (f.setup) |sfn| sfn(&app);
        const warm: usize = if (std.mem.eql(u8, f.nome, "graph")) 90 else 36;
        for (0..warm) |_| frame(&app, f.cena, null);
        const path = try std.fmt.bufPrintSentinel(&pb, "{s}/{s}-{s}.png", .{ dir, f.nome, lang }, 0);
        frame(&app, f.cena, path);
        std.log.info("{s}", .{path});
    }
    if (frames) |fdir| try animacao(&app, fdir);
}

fn setupWorkspace(app: *App) void {
    Estado.pal.openWith(app.now_ms, tr("tem", "the"));
    Estado.pal.sel = 0;
    Estado.toasts.push(app.now_ms, .success, tr("Tema validado · 0 avisos", "Theme valid · 0 warnings"));
}

fn setupStudio(app: *App) void {
    Estado.studio_color = d.Rgba.hex(0x8b7bff);
    Estado.cp.sync(Estado.studio_color);
    Estado.cp.pushRecent(d.Rgba.hex(0x3ddc97));
    Estado.cp.pushRecent(d.Rgba.hex(0xff5d73));
    Estado.cp.pushRecent(d.Rgba.hex(0xffb547));
    Estado.cp.pushRecent(d.Rgba.hex(0x38bdf8));
    Estado.cp.pushRecent(d.Rgba.hex(0xff3ea5));
    Estado.cp.pushRecent(d.Rgba.hex(0x8b7bff));
    Estado.studio_toasts.push(app.now_ms, .info, tr("Paleta harmoniosa atualizada", "Harmonious palette updated"));
}

fn setupDashboard(app: *App) void {
    Estado.dash_toasts.push(app.now_ms, .success, tr("Relatório exportado (PNG + JSON)", "Report exported (PNG + JSON)"));
}

const GraphMeta = struct {
    name: []const u8,
    sub: []const u8,
    group: u8, // 0=hub, 1=core/direct, 2=mesh/relay, 3=peer/note, 4=orphan
};

const graph_nodes = [_]GraphMeta{
    .{ .name = "gateway-sp", .sub = "10.42.0.1 · 0 ms", .group = 0 },
    .{ .name = "alpha-node", .sub = "10.42.0.11 · 14 ms", .group = 1 },
    .{ .name = "bravo-edge", .sub = "10.42.0.14 · 19 ms", .group = 1 },
    .{ .name = "core-db", .sub = "10.42.0.20 · 11 ms", .group = 1 },
    .{ .name = "media-sfo", .sub = "10.42.1.4 · 48 ms", .group = 2 },
    .{ .name = "relay-eu", .sub = "10.42.2.8 · 72 ms", .group = 2 },
    .{ .name = "worker-01", .sub = "10.42.0.31 · 18 ms", .group = 3 },
    .{ .name = "worker-02", .sub = "10.42.0.32 · 22 ms", .group = 3 },
    .{ .name = "worker-03", .sub = "10.42.0.33 · 25 ms", .group = 3 },
    .{ .name = "cache-rio", .sub = "10.42.0.41 · 16 ms", .group = 1 },
    .{ .name = "sync-vault", .sub = "10.42.1.9 · 34 ms", .group = 3 },
    .{ .name = "voice-mux", .sub = "10.42.1.12 · 29 ms", .group = 2 },
    .{ .name = "cdn-west", .sub = "10.42.2.15 · 64 ms", .group = 2 },
    .{ .name = "metrics", .sub = "10.42.0.50 · 12 ms", .group = 3 },
    .{ .name = "auth-kms", .sub = "10.42.0.60 · 15 ms", .group = 1 },
    .{ .name = "backup-s3", .sub = "10.42.3.1 · 55 ms", .group = 3 },
    .{ .name = "standby-a", .sub = "10.42.9.1 · idle", .group = 4 },
    .{ .name = "standby-b", .sub = "10.42.9.2 · idle", .group = 4 },
    .{ .name = "staging-01", .sub = "10.42.9.3 · idle", .group = 4 },
    .{ .name = "sandbox-02", .sub = "10.42.9.4 · idle", .group = 4 },
};

const graph_edges = [_][3]u32{
    .{ 0, 1, 56 },  .{ 0, 2, 62 },  .{ 0, 3, 52 },  .{ 0, 9, 58 },  .{ 0, 14, 54 },
    .{ 1, 6, 48 },  .{ 1, 7, 52 },  .{ 1, 13, 55 }, .{ 2, 4, 78 },  .{ 2, 8, 52 },
    .{ 2, 11, 66 }, .{ 3, 6, 54 },  .{ 3, 10, 60 }, .{ 3, 14, 50 }, .{ 4, 5, 86 },
    .{ 4, 12, 74 }, .{ 5, 12, 70 }, .{ 5, 15, 80 }, .{ 7, 8, 50 },  .{ 9, 10, 56 },
    .{ 9, 11, 60 }, .{ 10, 15, 68 }, .{ 13, 14, 52 },
};

fn buildGraph(app: *App, pre_steps: usize) void {
    Estado.gr.sim.clear();
    Estado.gr.cam = .{};
    Estado.gr.fit = true;
    Estado.gr.opened_ms = app.now_ms;
    Estado.gr.drag_node = null;
    Estado.gr.dim = 0;
    for (graph_nodes, 0..) |gn, i| {
        const is_hub = gn.group == 0;
        _ = Estado.gr.sim.addNode(app.gpa, .{
            .key = i + 1,
            .pinned = is_hub,
            .radius_scale = if (is_hub) 1.55 else if (gn.group == 1) 1.15 else 1.0,
        }) catch {};
    }
    Estado.gr.sim.seedSpiral(28);
    for (graph_edges) |e| {
        Estado.gr.sim.addEdge(app.gpa, e[0], e[1], @floatFromInt(e[2])) catch {};
    }
    const cfg = Estado.gr.sim.autoForces();
    for (0..pre_steps) |_| Estado.gr.sim.step(cfg);
    if (!Estado.gr_qr_ok) {
        Estado.gr_qr = lk.qr.encode("https://github.com/RshaCuDeVidro/LarperKit") catch return;
        Estado.gr_qr_ok = true;
    }
}

fn setupGrafo(app: *App) void {
    buildGraph(app, 60);
}

fn setupMotion(app: *App) void {
    if (!Estado.gr_qr_ok) {
        Estado.gr_qr = lk.qr.encode("larperkit://v0.3.0/demo") catch return;
        Estado.gr_qr_ok = true;
    }
    Estado.mot_flip = .{ .flipped = false, .flip_ms = -10_000, .dur_ms = 520 };
    Estado.mot_flip.flip(app.now_ms + 900); // na foto estática (frame 36 = 1200ms) aparece no meio do giro 3D!
    Estado.mot_toasts.push(app.now_ms, .success, tr("Giro 3D + FFT + Confete ativos", "3D Flip + FFT + Confetti live"));
    const cols = [_]d.Rgba{ d.Rgba.hex(0x00f5a0), d.Rgba.hex(0x00d2ff), d.Rgba.hex(0xff3ea5), d.Rgba.hex(0xffb547) };
    Estado.mot_toasts.confetti(310, 265, &cols, 36, 1.0);
    Estado.mot_menu_open(app.now_ms);
}

fn family(io: *c.ImGuiIO, dir: ?[]const u8, files: [5][]const u8) d.Family {
    var faces: [5]*c.ImFont = undefined;
    var pb: [1024]u8 = undefined;
    for (files, &faces) |f, *face| {
        face.* = blk: {
            const base = dir orelse break :blk c.ImFontAtlas_AddFontDefault(io.*.Fonts, null);
            const path = std.fmt.bufPrintSentinel(&pb, "{s}/{s}", .{ base, f }, 0) catch break :blk c.ImFontAtlas_AddFontDefault(io.*.Fonts, null);
            var info: c.SDL_PathInfo = undefined;
            if (!c.SDL_GetPathInfo(path.ptr, &info)) break :blk c.ImFontAtlas_AddFontDefault(io.*.Fonts, null);
            break :blk c.ImFontAtlas_AddFontFromFileTTF(io.*.Fonts, path.ptr, 16, null, null) orelse c.ImFontAtlas_AddFontDefault(io.*.Fonts, null);
        };
    }
    return .{ .name = files[0], .faces = faces };
}

fn frame(app: *App, cena: Cena, capture: ?[:0]const u8) void {
    lk.anim.active = false;
    lk.anim.now_ms = app.now_ms;
    lk.qa.beginFrame();
    lk.ui_fx.beginFrame();
    app.io.*.DeltaTime = dt;
    c.ImGuiIO_AddMousePosEvent(app.io, app.mouse[0], app.mouse[1]);
    if (app.down != app.was_down) c.ImGuiIO_AddMouseButtonEvent(app.io, 0, app.down);
    app.was_down = app.down;
    c.cImGui_ImplSDLRenderer3_NewFrame();
    c.ImGui_NewFrame();
    c.ImGui_SetNextWindowPos(.{ .x = 0, .y = 0 }, 0);
    c.ImGui_SetNextWindowSize(.{ .x = W, .y = H }, 0);
    c.ImGui_PushStyleVarImVec2(c.ImGuiStyleVar_WindowPadding, .{ .x = 0, .y = 0 });
    _ = c.ImGui_Begin("##vitrine", null, c.ImGuiWindowFlags_NoDecoration | c.ImGuiWindowFlags_NoBackground | c.ImGuiWindowFlags_NoMove | c.ImGuiWindowFlags_NoScrollWithMouse);
    var ctx: d.Ctx = .{
        .th = &app.themes[Estado.tema],
        .ui = &app.ui,
        .mono = &app.mono,
        .dl = c.ImGui_GetWindowDrawList(),
        .fg = c.ImGui_GetForegroundDrawList(),
        .io = app.io,
        .renderer = app.renderer,
        .mouse = app.io.*.MousePos,
        .now_ms = app.now_ms,
        .win = .{ .x = 0, .y = 0, .w = W, .h = H },
    };
    d.opt_theme = ctx.th;
    cena(app, &ctx);
    if (app.cursor) seta(ctx.fg, app.mouse[0], app.mouse[1], app.down);
    c.ImGui_End();
    c.ImGui_PopStyleVar();
    c.ImGui_Render();
    _ = c.SDL_SetRenderDrawColor(app.renderer, 0, 0, 0, 255);
    _ = c.SDL_RenderClear(app.renderer);
    c.cImGui_ImplSDLRenderer3_RenderDrawData(c.ImGui_GetDrawData(), app.renderer);
    if (capture) |path| if (c.SDL_RenderReadPixels(app.renderer, null)) |surf| {
        defer c.SDL_DestroySurface(surf);
        if (!c.SDL_SavePNG(surf, path.ptr)) std.log.err("não gravei {s}: {s}", .{ path, c.SDL_GetError() });
    };
    _ = c.SDL_RenderPresent(app.renderer);
    app.now_ms += @intFromFloat(dt * 1000);
}

fn seta(dl: *c.ImDrawList, x: f32, y: f32, down: bool) void {
    const pts = [_][2]f32{ .{ 0, 0 }, .{ 0, 18 }, .{ 4.6, 13.8 }, .{ 7.8, 20.6 }, .{ 10.6, 19.4 }, .{ 7.4, 12.8 }, .{ 13, 12.8 } };
    var v: [pts.len]c.ImVec2 = undefined;
    for (pts, &v) |p, *o| o.* = .{ .x = x + p[0], .y = y + p[1] };
    if (down) c.ImDrawList_AddCircleEx(dl, d.v(x, y), 14, d.Rgba.white.alpha(0.8).u(), 0, 2.5, 0);
    c.ImDrawList_AddConcavePolyFilled(dl, &v, v.len, d.Rgba.white.u());
    c.ImDrawList_AddPolyline(dl, &v, v.len, d.Rgba.black.u(), 1.4, c.ImDrawFlags_Closed);
}

// --- Estado -----------------------------------------------------------------------------

const Estado = struct {
    var tema: usize = noite;
    var previas = true;
    var compacto = false;
    var sons = true;
    var emoji = false;
    var texto: f32 = 1.0;
    var densidade: u8 = 0;
    var aviso: u8 = 1;
    var secao: usize = 1;
    var intervalo: usize = 1;
    var dash_tab: usize = 0;
    var servicos = [_]bool{ true, true, false, true };
    var grade_toggle = [_]bool{ true, false, true, true };
    var grade_slider = [_]f32{ 0.62, 0.35, 0.80, 0.54 };
    var grade_seg = [_]u8{ 0, 1, 2, 1 };
    var grade_tabs: [4]lk.tabs.State = @splat(.{});
    var neon_on = true;
    var neon_off = false;
    var neon_dis = false;
    var neon_slider: f32 = 0.68;
    var neon_seg: usize = 1;
    var neon_tabs: lk.tabs.State = .{};
    var ws_tabs: lk.tabs.State = .{};
    var dash_tabs: lk.tabs.State = .{};
    var studio_tabs: lk.tabs.State = .{};
    var pal: lk.palette.State = .{};
    var toasts: lk.toast.State = .{};
    var dash_toasts: lk.toast.State = .{};
    var studio_toasts: lk.toast.State = .{};
    var settings_toasts: lk.toast.State = .{};
    var cp: lk.color_picker.State = .{};
    var studio_color: d.Rgba = d.Rgba.hex(0x8b7bff);
    var studio_toggle: bool = true;
    var studio_slider: f32 = 0.72;
    var studio_seg: usize = 0;
    var studio_light: bool = false;
    var syn_toks: std.ArrayList(lk.syntax.Token) = .empty;
    // Estado das cenas novas (grafo + motion).
    var gr: lk.graph.State = .{};
    var gr_mode: usize = 0;
    var gr_tabs: lk.motion.SlidingTabsState = .{};
    var gr_search: [64]u8 = @splat(0);
    var gr_qr: lk.qr.Qr = undefined;
    var gr_qr_ok: bool = false;
    var gr_menu: lk.menu.ContextMenu = .{};
    var mot_flip: lk.motion.FlipCard = .{};
    var mot_toasts: lk.toast.State = .{};
    var mot_tabs: lk.motion.SlidingTabsState = .{};
    var mot_tab: usize = 0;
    var mot_field: [64]u8 = @splat(0);
    var mot_sheet: lk.motion.Sheet = .{};
    var mot_bands: [lk.audio_bands.n]f32 = @splat(0);
    var mot_spring: lk.motion.Spring = .{};
    var mot_menu: lk.menu.ContextMenu = .{};

    fn mot_menu_open(now_ms: i64) void {
        mot_menu.open(962, 488, now_ms);
    }

    fn reset() void {
        previas = true;
        compacto = false;
        sons = true;
        emoji = false;
        texto = 1.0;
        densidade = 0;
        aviso = 1;
        secao = 1;
        intervalo = 1;
        dash_tab = 0;
        pal.open = false;
        pal.vis = 0;
        toasts.clear();
        dash_toasts.clear();
        studio_toasts.clear();
        settings_toasts.clear();
        mot_toasts.clear();
        ws_tabs = .{};
        dash_tabs = .{};
        studio_tabs = .{};
        neon_tabs = .{};
        grade_tabs = @splat(.{});
        gr_tabs = .{};
        gr_mode = 0;
        gr_search = @splat(0);
        gr_menu = .{};
        mot_flip = .{};
        mot_tabs = .{};
        mot_tab = 0;
        mot_field = @splat(0);
        mot_sheet = .{};
        mot_bands = @splat(0);
        mot_spring = .{};
        mot_menu = .{};
        lk.dropdown.close();
    }

    fn deinit(gpa: std.mem.Allocator) void {
        pal.deinit(gpa);
        syn_toks.deinit(gpa);
        gr.deinit(gpa);
    }
};

// --- Peças visuais comuns ---------------------------------------------------------------

fn fundo(ctx: *d.Ctx, r: d.Rect) void {
    d.rect(ctx.dl, r, ctx.col(.bg), 0);
    const root = ctx.th.layout orelse return;
    for (root.children, 0..) |*n, i| no(ctx, n, r, i);
}

fn no(ctx: *d.Ctx, n: *const lk.kdl.Node, r: d.Rect, key: usize) void {
    if (ctx.th.nodeFx(n)) |x| lk.ui_fx.node(ctx, x, n, r, key);
    if (lk.backdrop.isBackdrop(n.name)) lk.backdrop.draw(ctx, n, r);
    for (n.children, 0..) |*ch, i| no(ctx, ch, r, key * 31 + i + 1);
}

fn isLight(ctx: *const d.Ctx) bool {
    return ctx.col(.bg).luminance() > 0.4;
}

/// Cartão polido: sombra suave, superfície translúcida, borda e reflexo superior de 1 px.
fn cartao(ctx: *d.Ctx, r: d.Rect) void {
    const dl = ctx.dl;
    const radius = ctx.th.radius + 4;
    d.shadow(dl, r, radius, if (isLight(ctx)) 14 else 22, ctx.col(.shadow));
    d.rect(dl, r, ctx.col(.surface).alpha(if (isLight(ctx)) 0.94 else 0.88), radius);
    d.border(dl, r, ctx.col(.border), radius, 1);
    const sheen = if (isLight(ctx)) d.Rgba.white.alpha(0.75) else d.Rgba.white.alpha(0.07);
    d.line(dl, r.x + radius, r.y + 1, r.right() - radius, r.y + 1, sheen, 1);
}

fn font(ctx: *d.Ctx, w: d.Weight) *c.ImFont {
    return ctx.ui.get(w);
}

fn windowDots(dl: *c.ImDrawList, x: f32, cy: f32) void {
    d.circle(dl, x, cy, 5.2, d.Rgba.hex(0xff5f57));
    d.circle(dl, x + 16, cy, 5.2, d.Rgba.hex(0xfebc2e));
    d.circle(dl, x + 32, cy, 5.2, d.Rgba.hex(0x28c840));
}

fn pillBadge(ctx: *const d.Ctx, dl: *c.ImDrawList, x: f32, y: f32, label: []const u8, col: d.Rgba) f32 {
    const f = ctx.ui.get(.semibold);
    const tw = d.width(f, 11.5, label);
    const r: d.Rect = .{ .x = x, .y = y, .w = tw + 16, .h = 22 };
    d.rect(dl, r, col.alpha(0.16), 11);
    d.border(dl, r, col.alpha(0.32), 11, 1);
    d.text(dl, f, 11.5, r.x + 8, d.centerY(r, 11.5), col, label);
    return r.w;
}

fn keyCap(ctx: *const d.Ctx, dl: *c.ImDrawList, x: f32, y: f32, label: []const u8) f32 {
    const f = ctx.mono.get(.regular);
    const tw = d.width(f, 11.5, label);
    const r: d.Rect = .{ .x = x, .y = y, .w = tw + 14, .h = 22 };
    d.rect(dl, r, ctx.col(.elevated), 5);
    d.border(dl, r, ctx.col(.border), 5, 1);
    d.text(dl, f, 11.5, r.x + 7, d.centerY(r, 11.5), ctx.col(.muted), label);
    return r.w;
}

/// Cor de um token de sintaxe harmonizada com o tema atual (claro ou escuro).
fn syntaxColor(ctx: *const d.Ctx, k: lk.syntax.Kind) d.Rgba {
    const light = isLight(ctx);
    return switch (k) {
        .keyword => ctx.col(.accent),
        .builtin => if (light) d.Rgba.hex(0xa83279) else d.Rgba.hex(0xf472b6),
        .string => ctx.col(.online),
        .number => ctx.col(.idle),
        .comment => ctx.col(.faint),
        .func => if (light) d.Rgba.hex(0x2563eb) else d.Rgba.hex(0x60a5fa),
        .typ => if (light) d.Rgba.hex(0x0d9488) else d.Rgba.hex(0x38bdf8),
        .key => if (light) d.Rgba.hex(0x9333ea) else d.Rgba.hex(0xc4b5fd),
        .variable, .template => if (light) d.Rgba.hex(0xc2410c) else d.Rgba.hex(0xfb923c),
        .flag, .attr => ctx.col(.idle),
        .operator => ctx.col(.muted),
        .add => ctx.col(.online),
        .del => ctx.col(.danger),
        else => ctx.col(.text),
    };
}

/// Desenha um bloco de código realçado com `lk.syntax` + números de linha opcionais.
fn drawCode(app: *App, ctx: *d.Ctx, dl: *c.ImDrawList, r: d.Rect, lang: lk.syntax.Lang, src: []const u8, font_size: f32, line_h: f32, line_nums: bool, highlight_line: ?usize) void {
    var st: lk.syntax.State = .{};
    var it = std.mem.splitScalar(u8, src, '\n');
    const mf = ctx.mono.get(.regular);
    const gutter: f32 = if (line_nums) 40 else 0;
    var y = r.y;
    var ln: usize = 1;
    while (it.next()) |raw| : ({
        y += line_h;
        ln += 1;
    }) {
        if (y + line_h > r.bottom()) break;
        if (highlight_line) |hl| if (hl == ln) {
            d.rect(dl, .{ .x = r.x - 10, .y = y - 2, .w = r.w + 20, .h = line_h }, ctx.col(.accent).alpha(0.10), 4);
            d.rect(dl, .{ .x = r.x - 10, .y = y - 2, .w = 2.5, .h = line_h }, ctx.col(.accent), 1);
        };
        if (line_nums) {
            var nb: [8]u8 = undefined;
            const ns = std.fmt.bufPrint(&nb, "{d:>2}", .{ln}) catch "";
            d.text(dl, mf, font_size * 0.92, r.x, y, ctx.col(.faint).alpha(0.75), ns);
        }
        lk.syntax.line(lang, raw, &st, &Estado.syn_toks, app.gpa);
        var x = r.x + gutter;
        for (Estado.syn_toks.items) |tok| {
            const slice = tok.slice(raw);
            if (x >= r.right()) break;
            const col = syntaxColor(ctx, tok.kind);
            const max_w = r.right() - x;
            const w = d.width(mf, font_size, slice);
            if (w <= max_w) {
                d.text(dl, mf, font_size, x, y, col, slice);
                x += w;
            } else {
                _ = d.textClipped(dl, mf, font_size, x, y, col, slice, max_w);
                break;
            }
        }
    }
}

// --- Cena 1: Workspace (Abas + Syntax + Paleta Ctrl+K + Toast + StatusBar) --------------

const sample_zig =
    \\//! LarperKit: janela parada por padrão, tema KDL e componentes.
    \\const std = @import("std");
    \\const lk = @import("larperkit");
    \\
    \\const State = struct {
    \\    compact: bool = false,
    \\    scale: f32 = 1.0,
    \\    toasts: lk.toast.State = .{},
    \\    palette: lk.palette.State = .{},
    \\};
    \\
    \\pub fn main(init: std.process.Init) !void {
    \\    lk.app.name = "Meu Studio";
    \\    lk.components.register();
    \\
    \\    var theme = try lk.theme.load(init.gpa, @embedFile("noite.kdl"), null, null);
    \\    defer theme.deinit();
    \\
    \\    var state: State = .{};
    \\    try lk.window.run(.{ .title = "Meu Studio", .theme = &theme }, &state, draw);
    \\}
    \\
    \\fn draw(s: *State, ctx: *lk.draw.Ctx) void {
    \\    var p: lk.components.Page = .{
    \\        .ctx = ctx, .dl = ctx.dl, .x = 40, .y = 40, .w = 480,
    \\        .scope = lk.id("settings", 0),
    \\    };
    \\    p.title("Aparência");
    \\    p.toggle("Modo compacto", "Reduz espaçamento", &s.compact);
    \\    p.slider("Escala", &s.scale, 0.8, 1.4, "{d:.0}%", 100);
    \\    if (p.button("Aplicar", false)) s.toasts.push(ctx.now_ms, .success, "Salvo!");
    \\    lk.toast.draw(&s.toasts, ctx);
    \\}
;

fn workspace(app: *App, ctx: *d.Ctx) void {
    const dl = ctx.dl;
    fundo(ctx, ctx.win);

    const frame_r: d.Rect = .{ .x = 24, .y = 20, .w = W - 48, .h = H - 40 };
    cartao(ctx, frame_r);

    // Barra superior com botões de janela + faixa de abas animada + gatilho Ctrl+K.
    const top_h: f32 = 44;
    const top: d.Rect = .{ .x = frame_r.x, .y = frame_r.y, .w = frame_r.w, .h = top_h };
    d.rectFlags(dl, top, ctx.col(.rail).alpha(0.75), ctx.th.radius + 4, c.ImDrawFlags_RoundTop);
    d.line(dl, top.x, top.bottom(), top.right(), top.bottom(), ctx.col(.border), 1);
    windowDots(dl, top.x + 20, top.y + top_h / 2);

    const ws_tab_items = [_]lk.tabs.Tab{
        .{ .uid = 1, .label = "main.zig", .dirty = true },
        .{ .uid = 2, .label = "noite.kdl" },
        .{ .uid = 3, .label = "components.zig" },
        .{ .uid = 4, .label = "README.md" },
    };
    _ = lk.tabs.draw(&Estado.ws_tabs, ctx, dl, .{ .x = top.x + 76, .y = top.y + 4, .w = 640, .h = top_h - 8 }, &ws_tab_items, 0, .{ .indicator = .pill, .radius = 7 });

    // Pílula Ctrl+K + badge idle à direita.
    const idle_lbl = tr("0% CPU parado", "0% idle CPU");
    const idle_w = d.width(font(ctx, .semibold), 11.5, idle_lbl) + 26;
    const idle_r: d.Rect = .{ .x = top.right() - 16 - idle_w, .y = top.y + 11, .w = idle_w, .h = 22 };
    d.rect(dl, idle_r, ctx.col(.online).alpha(0.14), 11);
    d.circle(dl, idle_r.x + 10, idle_r.y + 11, 3.5, ctx.col(.online));
    d.text(dl, font(ctx, .semibold), 11.5, idle_r.x + 18, d.centerY(idle_r, 11.5), ctx.col(.online), idle_lbl);

    const k_r: d.Rect = .{ .x = idle_r.x - 196, .y = top.y + 9, .w = 184, .h = 26 };
    d.rect(dl, k_r, ctx.col(.elevated).alpha(0.8), 7);
    d.border(dl, k_r, ctx.col(.border), 7, 1);
    lk.icons.search(dl, k_r.x + 14, k_r.y + 13, ctx.col(.faint).u());
    d.text(dl, font(ctx, .regular), 12, k_r.x + 28, d.centerY(k_r, 12), ctx.col(.faint), tr("Comandos…", "Commands…"));
    _ = keyCap(ctx, dl, k_r.right() - 56, k_r.y + 2, "Ctrl+K");

    // Área principal: barra lateral de arquivos + editor realçado.
    const status_h: f32 = 30;
    const body_y = top.bottom();
    const body_h = frame_r.bottom() - status_h - body_y;
    const side_w: f32 = 228;
    const side: d.Rect = .{ .x = frame_r.x, .y = body_y, .w = side_w, .h = body_h };
    d.rect(dl, side, ctx.col(.sidebar).alpha(0.7), 0);
    d.line(dl, side.right(), side.y, side.right(), side.bottom(), ctx.col(.border), 1);

    // Explorador de arquivos.
    d.text(dl, font(ctx, .semibold), 11, side.x + 18, side.y + 16, ctx.col(.faint), tr("EXPLORADOR", "EXPLORER"));
    const FileRow = struct { name: []const u8, depth: u8, folder: bool = false, active: bool = false, dot: ?d.Rgba = null };
    const files = [_]FileRow{
        .{ .name = "src", .depth = 0, .folder = true },
        .{ .name = "main.zig", .depth = 1, .active = true, .dot = d.Rgba.hex(0xf7a41d) },
        .{ .name = "components.zig", .depth = 1, .dot = d.Rgba.hex(0xf7a41d) },
        .{ .name = "palette.zig", .depth = 1, .dot = d.Rgba.hex(0xf7a41d) },
        .{ .name = "color_picker.zig", .depth = 1, .dot = d.Rgba.hex(0xf7a41d) },
        .{ .name = "themes", .depth = 0, .folder = true },
        .{ .name = "noite.kdl", .depth = 1, .dot = d.Rgba.hex(0x8b7bff) },
        .{ .name = "papel.kdl", .depth = 1, .dot = d.Rgba.hex(0xd9622b) },
        .{ .name = "terminal.kdl", .depth = 1, .dot = d.Rgba.hex(0x39ff88) },
        .{ .name = "neon.kdl", .depth = 1, .dot = d.Rgba.hex(0xff3ea5) },
        .{ .name = "i18n", .depth = 0, .folder = true },
        .{ .name = "pt-BR.kdl", .depth = 1, .dot = d.Rgba.hex(0x3ddc97) },
        .{ .name = "ja.kdl", .depth = 1, .dot = d.Rgba.hex(0x3ddc97) },
        .{ .name = "build.zig", .depth = 0, .dot = d.Rgba.hex(0xf7a41d) },
        .{ .name = "README.md", .depth = 0, .dot = d.Rgba.hex(0x60a5fa) },
    };
    var fy = side.y + 42;
    for (files) |fl| {
        const rr: d.Rect = .{ .x = side.x + 10, .y = fy, .w = side.w - 20, .h = 29 };
        if (fl.active) {
            d.rect(dl, rr, ctx.col(.selected), 6);
            d.rect(dl, .{ .x = rr.x, .y = rr.y + 6, .w = 2.5, .h = rr.h - 12 }, ctx.col(.accent), 2);
        }
        const ix = rr.x + 12 + @as(f32, @floatFromInt(fl.depth)) * 16;
        if (fl.folder) {
            lk.icons.chevron(dl, ix + 3, rr.y + rr.h / 2, ctx.col(.faint).u(), 1);
            d.text(dl, font(ctx, .semibold), 13, ix + 14, d.centerY(rr, 13), ctx.col(.muted), fl.name);
        } else {
            if (fl.dot) |dc| d.circle(dl, ix + 3, rr.y + rr.h / 2, 3.2, dc);
            d.text(dl, font(ctx, if (fl.active) .semibold else .regular), 13, ix + 14, d.centerY(rr, 13), if (fl.active) ctx.col(.text) else ctx.col(.muted), fl.name);
        }
        fy += 30;
    }

    // Card resumo do tema no rodapé da barra lateral.
    const foot_card: d.Rect = .{ .x = side.x + 12, .y = side.bottom() - 88, .w = side.w - 24, .h = 74 };
    d.rect(dl, foot_card, ctx.col(.elevated).alpha(0.7), 8);
    d.border(dl, foot_card, ctx.col(.border), 8, 1);
    d.text(dl, font(ctx, .semibold), 11.5, foot_card.x + 12, foot_card.y + 10, ctx.col(.muted), tr("TEMA ATIVO", "ACTIVE THEME"));
    d.text(dl, font(ctx, .bold), 14, foot_card.x + 12, foot_card.y + 28, ctx.col(.text), "noite.kdl");
    const dots = [_]d.Token{ .bg, .surface, .accent, .online, .idle, .danger };
    for (dots, 0..) |tk, di| {
        const cx = foot_card.x + 18 + @as(f32, @floatFromInt(di)) * 16;
        d.circle(dl, cx, foot_card.bottom() - 14, 5, ctx.col(tk));
        d.ring(dl, cx, foot_card.bottom() - 14, 5, ctx.col(.border), 1);
    }

    // Editor de código Zig com `lk.syntax`.
    const ed: d.Rect = .{ .x = side.right() + 26, .y = body_y + 20, .w = frame_r.right() - side.right() - 46, .h = body_h - 32 };
    drawCode(app, ctx, dl, ed, .zig, sample_zig, 13.5, 21.5, true, 16);

    // Barra de status.
    const sb: d.Rect = .{ .x = frame_r.x, .y = frame_r.bottom() - status_h, .w = frame_r.w, .h = status_h };
    d.rectFlags(dl, sb, ctx.col(.rail).alpha(0.85), ctx.th.radius + 4, c.ImDrawFlags_RoundBottom);
    d.line(dl, sb.x, sb.y, sb.right(), sb.y, ctx.col(.border), 1);
    d.circle(dl, sb.x + 18, sb.y + status_h / 2, 4, ctx.col(.online));
    d.text(dl, ctx.mono.get(.regular), 11.5, sb.x + 30, d.centerY(sb, 11.5), ctx.col(.muted), "main  ·  Zig 0.17  ·  SDL3 + Dear ImGui  ·  KDL LSP");
    const rstat = tr("Ln 16, Col 19  ·  UTF-8  ·  0 avisos", "Ln 16, Col 19  ·  UTF-8  ·  0 warnings");
    d.text(dl, ctx.mono.get(.regular), 11.5, sb.right() - 18 - d.width(ctx.mono.get(.regular), 11.5, rstat), d.centerY(sb, 11.5), ctx.col(.faint), rstat);

    // Paleta de comandos aberta por cima (Ctrl+K) com busca aproximada ativa!
    const pal_items = [_]lk.palette.Item{
        .{ .label = tr("Trocar tema: Noite", "Switch theme: Night"), .detail = "Ctrl+T", .is_shortcut = true, .accent = d.Rgba.hex(0x8b7bff) },
        .{ .label = tr("Trocar tema: Papel (Claro)", "Switch theme: Paper (Light)"), .detail = tr("Tema", "Theme"), .accent = d.Rgba.hex(0xd9622b) },
        .{ .label = tr("Abrir editor visual de temas", "Open visual theme editor"), .detail = "Ctrl+Shift+T", .is_shortcut = true, .accent = d.Rgba.hex(0xff3ea5) },
        .{ .label = tr("Validar tema atual (--theme-check)", "Validate current theme (--theme-check)"), .detail = "KDL", .accent = d.Rgba.hex(0x3ddc97) },
        .{ .label = tr("Abrir Inspetor de elementos", "Open Element Inspector"), .detail = "F12", .is_shortcut = true, .accent = d.Rgba.hex(0x60a5fa) },
        .{ .label = tr("Configurações de aparência", "Appearance settings"), .detail = "Ctrl+,", .is_shortcut = true },
    };
    _ = lk.palette.draw(&Estado.pal, app.gpa, ctx, &pal_items, .{
        .placeholder = if (lk.i18n.en()) "Search commands and themes…" else "Buscar comandos e temas…",
        .empty_label = tr("Nada encontrado", "No results"),
        .footer_hint = tr("↑↓ navegar   ↵ executar   Esc fechar", "↑↓ navigate   ↵ run   Esc close"),
    });

    lk.toast.draw(&Estado.toasts, ctx);
}

// --- Cena 2: Theme Studio + Color Picker HSV --------------------------------------------

const studio_kdl =
    \\theme "noite-studio"
    \\colors {
    \\    bg       "#0f1117"
    \\    surface  "#161a24"
    \\    accent   "#8b7bff"
    \\    online   "#3ddc97"
    \\}
    \\parts {
    \\    part "button:hover" bg="@accent"
    \\}
;

fn studio(app: *App, ctx: *d.Ctx) void {
    const dl = ctx.dl;
    fundo(ctx, ctx.win);

    // Cabeçalho.
    d.text(dl, font(ctx, .bold), 26, 36, 26, ctx.col(.text), tr("Estúdio de Temas", "Theme Studio"));
    d.text(dl, font(ctx, .regular), 14, 36, 60, ctx.col(.muted), tr("Seletor HSV desenhado à mão (`lk.color_picker`) + geração automática de paleta acessível (`lk.theme_editor`).", "Hand-drawn HSV picker (`lk.color_picker`) + automatic accessible palette generation (`lk.theme_editor`)."));

    const mode_lbl = tr("Modo escuro", "Dark mode");
    _ = pillBadge(ctx, dl, W - 36 - d.width(font(ctx, .semibold), 11.5, mode_lbl) - 16, 34, mode_lbl, ctx.col(.accent));

    // Lado esquerdo: prévia ao vivo de um app usando a paleta gerada.
    const left: d.Rect = .{ .x = 36, .y = 98, .w = 770, .h = H - 134 };
    cartao(ctx, left);

    // Mini janela dentro da prévia.
    const hdr: d.Rect = .{ .x = left.x, .y = left.y, .w = left.w, .h = 44 };
    d.rectFlags(dl, hdr, ctx.col(.rail).alpha(0.75), ctx.th.radius + 4, c.ImDrawFlags_RoundTop);
    d.line(dl, hdr.x, hdr.bottom(), hdr.right(), hdr.bottom(), ctx.col(.border), 1);
    windowDots(dl, hdr.x + 20, hdr.y + 22);
    const stabs = [_]lk.tabs.Tab{
        .{ .uid = 10, .label = tr("Prévia ao vivo", "Live preview") },
        .{ .uid = 11, .label = "noite-studio.kdl", .dirty = true },
        .{ .uid = 12, .label = tr("Contraste", "Contrast") },
    };
    _ = lk.tabs.draw(&Estado.studio_tabs, ctx, dl, .{ .x = hdr.x + 74, .y = hdr.y + 4, .w = 460, .h = 36 }, &stabs, 0, .{ .indicator = .underline });

    // Banner degradê com a cor de destaque.
    const hero: d.Rect = .{ .x = left.x + 28, .y = hdr.bottom() + 24, .w = left.w - 56, .h = 118 };
    d.hramp(dl, hero, ctx.col(.accent).alpha(0.24), d.Rgba.hex(0x3ddbd9).alpha(0.14));
    d.border(dl, hero, ctx.col(.accent).alpha(0.38), 12, 1);
    d.text(dl, font(ctx, .bold), 20, hero.x + 24, hero.y + 22, ctx.col(.text), tr("Uma cor de destaque → um tema inteiro", "One accent color → a complete theme"));
    d.text(dl, font(ctx, .regular), 13.5, hero.x + 24, hero.y + 52, ctx.col(.muted), tr("O gerador ajusta luminância e contraste WCAG (≥ 7:1 no texto, ≥ 3.4:1 nos destaques) automaticamente.", "The generator tunes luminance and WCAG contrast (≥ 7:1 for text, ≥ 3.4:1 for accents) automatically."));
    const c_ratio = ctx.col(.text).contrast(ctx.col(.bg));
    var cb: [32]u8 = undefined;
    const ctxt = std.fmt.bufPrint(&cb, "WCAG AAA · {d:.1}:1", .{c_ratio}) catch "";
    const bw1 = pillBadge(ctx, dl, hero.x + 24, hero.y + 82, ctxt, ctx.col(.online));
    _ = pillBadge(ctx, dl, hero.x + 34 + bw1, hero.y + 82, tr("Recarga instantânea", "Instant live reload"), ctx.col(.accent));

    // Duas colunas dentro da prévia: controles à esquerda + código KDL realçado à direita.
    const col_y = hero.bottom() + 24;
    const col_w = (left.w - 80) / 2;
    const ctrl_r: d.Rect = .{ .x = left.x + 28, .y = col_y, .w = col_w, .h = 276 };
    d.rect(dl, ctrl_r, ctx.col(.bg).alpha(0.45), 10);
    d.border(dl, ctrl_r, ctx.col(.border), 10, 1);
    var p: comp.Page = .{ .ctx = ctx, .dl = dl, .x = ctrl_r.x + 20, .y = ctrl_r.y + 18, .w = ctrl_r.w - 40, .scope = lk.id("studio-prev", 0) };
    p.heading(tr("COMPONENTES AO VIVO", "LIVE COMPONENTS"));
    p.toggle(tr("Vidro translúcido", "Frosted glass"), "", &Estado.studio_toggle);
    p.slider(tr("Intensidade da aurora", "Aurora intensity"), &Estado.studio_slider, 0, 1, "{d:.0}%", 100);
    if (comp.segmented(ctx, dl, lk.id("studio-seg", 0), .{ .x = p.x, .y = p.y, .w = p.w, .h = 36 }, &.{ tr("Escuro", "Dark"), tr("Claro", "Light"), "Auto" }, Estado.studio_seg, .{})) |k| Estado.studio_seg = k;
    p.y += 52;
    _ = p.button(tr("Salvar .kdl", "Save .kdl"), false);
    p.sameLine();
    _ = p.buttonSoft(tr("Desfazer", "Undo"));

    const code_box: d.Rect = .{ .x = ctrl_r.right() + 24, .y = col_y, .w = col_w, .h = 276 };
    d.rect(dl, code_box, ctx.col(.rail).alpha(0.85), 10);
    d.border(dl, code_box, ctx.col(.border), 10, 1);
    d.text(dl, ctx.mono.get(.regular), 11.5, code_box.x + 16, code_box.y + 12, ctx.col(.faint), "noite-studio.kdl");
    d.line(dl, code_box.x, code_box.y + 34, code_box.right(), code_box.y + 34, ctx.col(.border), 1);
    drawCode(app, ctx, dl, .{ .x = code_box.x + 14, .y = code_box.y + 44, .w = code_box.w - 28, .h = code_box.h - 54 }, .kdl, studio_kdl, 12.5, 20, true, 5);

    // Faixa de paleta harmoniosa gerada (`lk.theme_editor.generate`) no rodapé da prévia.
    const pal_y = ctrl_r.bottom() + 22;
    d.text(dl, font(ctx, .semibold), 11.5, left.x + 28, pal_y, ctx.col(.faint), tr("PALETA HARMONIOSA GERADA (lk.theme_editor.generate)", "GENERATED HARMONIOUS PALETTE (lk.theme_editor.generate)"));
    const gen = lk.theme_editor.generate(Estado.studio_color, Estado.studio_light);
    const show_toks = [_]struct { t: lk.theme.Token, n: []const u8 }{
        .{ .t = .bg, .n = "bg" },
        .{ .t = .surface, .n = "surface" },
        .{ .t = .elevated, .n = "elevated" },
        .{ .t = .accent, .n = "accent" },
        .{ .t = .link, .n = "link" },
        .{ .t = .online, .n = "online" },
        .{ .t = .idle, .n = "idle" },
        .{ .t = .danger, .n = "danger" },
    };
    const sw_gap: f32 = 10;
    const sw_w = (left.w - 56 - sw_gap * (show_toks.len - 1)) / @as(f32, @floatFromInt(show_toks.len));
    for (show_toks, 0..) |st, si| {
        const sr: d.Rect = .{ .x = left.x + 28 + @as(f32, @floatFromInt(si)) * (sw_w + sw_gap), .y = pal_y + 24, .w = sw_w, .h = 56 };
        const col = gen.get(st.t);
        lk.color_picker.swatch(ctx, dl, .{ .x = sr.x, .y = sr.y, .w = sr.w, .h = 34 }, col, 8);
        d.text(dl, ctx.mono.get(.regular), 11, sr.x + 2, sr.y + 40, ctx.col(.muted), st.n);
    }

    // Lado direito: Painel do Seletor de Cor HSV (`lk.color_picker`).
    const right: d.Rect = .{ .x = left.right() + 24, .y = 98, .w = W - left.right() - 60, .h = H - 134 };
    cartao(ctx, right);

    d.text(dl, font(ctx, .bold), 18, right.x + 24, right.y + 22, ctx.col(.text), "accent");
    d.text(dl, font(ctx, .regular), 12.5, right.x + 24, right.y + 46, ctx.col(.faint), tr("Cor principal de botões, foco e abas", "Primary color for buttons, focus and tabs"));
    lk.color_picker.swatch(ctx, dl, .{ .x = right.right() - 68, .y = right.y + 22, .w = 44, .h = 32 }, Estado.studio_color, 8);

    const cp_r: d.Rect = .{ .x = right.x + 24, .y = right.y + 82, .w = right.w - 48, .h = right.h - 170 };
    _ = lk.color_picker.draw(&Estado.cp, ctx, dl, lk.id("studio-cp", 0), cp_r, &Estado.studio_color, .{
        .bg = ctx.col(.surface),
        .show_alpha = true,
        .show_hex = true,
        .show_recents = true,
    });

    // Informações HSV/Contraste + botões no rodapé do painel direito (com respiro para o toast).
    const info_y = right.bottom() - 154;
    d.line(dl, right.x + 24, info_y, right.right() - 24, info_y, ctx.col(.border), 1);
    const hv = lk.hsv.toHsv(Estado.studio_color);
    var ib: [64]u8 = undefined;
    const htxt = std.fmt.bufPrint(&ib, "H {d:.0}°   S {d:.0}%   V {d:.0}%", .{ hv.h * 360, hv.s * 100, hv.v * 100 }) catch "";
    d.text(dl, ctx.mono.get(.regular), 12.5, right.x + 24, info_y + 14, ctx.col(.muted), htxt);
    const ac_ratio = Estado.studio_color.contrast(ctx.col(.bg));
    var ab: [32]u8 = undefined;
    const atxt = std.fmt.bufPrint(&ab, "{d:.1}:1 AA", .{ac_ratio}) catch "";
    _ = pillBadge(ctx, dl, right.right() - 24 - d.width(font(ctx, .semibold), 11.5, atxt) - 16, info_y + 11, atxt, ctx.col(.online));

    const b_y = right.bottom() - 100;
    const exp_lbl = tr("Exportar .kdl", "Export .kdl");
    const exp_w = comp.buttonWidth(ctx, exp_lbl, .primary);
    _ = comp.button(ctx, dl, lk.id("studio-exp", 0), .{ .x = right.right() - 24 - exp_w, .y = b_y, .w = exp_w, .h = 38 }, exp_lbl, .{});
    const gen_lbl = tr("Gerar harmonia", "Generate harmony");
    const gen_w = comp.buttonWidth(ctx, gen_lbl, .soft);
    _ = comp.button(ctx, dl, lk.id("studio-gen", 0), .{ .x = right.x + 24, .y = b_y, .w = gen_w, .h = 38 }, gen_lbl, .{ .kind = .soft });

    lk.toast.draw(&Estado.studio_toasts, ctx);
}

// --- Cena 3: Dashboard (Curvas suaves + Degradê + Tooltip de pico + Atividade) ----------

fn serie(seed: f32, t: f32) f32 {
    return 0.52 + 0.24 * @sin(t * 5.2 + seed) + 0.11 * @sin(t * 13.0 + seed * 2.1) + 0.04 * @sin(t * 27.0 + seed * 0.7);
}

/// Curva suave com preenchimento em degradê vertical (accent → transparente).
fn curvaSuave(ctx: *d.Ctx, r: d.Rect, seed: f32, n: usize, cor: d.Rgba, area: bool, grossura: f32, peak_idx: ?usize) c.ImVec2 {
    var pts: [96]c.ImVec2 = undefined;
    const count = @min(n, pts.len);
    for (0..count) |i| {
        const k = @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(count - 1));
        pts[i] = .{ .x = r.x + k * r.w, .y = r.y + r.h - serie(seed, k) * r.h };
    }
    if (area) {
        const top_col = cor.alpha(0.24).u();
        const bot_col = cor.alpha(0.0).u();
        for (0..count - 1) |i| {
            const a = pts[i];
            const b = pts[i + 1];
            const bl: c.ImVec2 = .{ .x = a.x, .y = r.bottom() };
            const br: c.ImVec2 = .{ .x = b.x, .y = r.bottom() };
            // Dois triângulos com cor por vértice: degradê vertical real sem emendas.
            c.ImDrawList_PrimReserve(ctx.dl, 6, 4);
            const uv = ctx.io.*.Fonts.*.TexUvWhitePixel;
            const vtx_idx: c.ImDrawIdx = @intCast(ctx.dl.*._VtxCurrentIdx);
            c.ImDrawList_PrimWriteVtx(ctx.dl, a, uv, top_col);
            c.ImDrawList_PrimWriteVtx(ctx.dl, b, uv, top_col);
            c.ImDrawList_PrimWriteVtx(ctx.dl, br, uv, bot_col);
            c.ImDrawList_PrimWriteVtx(ctx.dl, bl, uv, bot_col);
            c.ImDrawList_PrimWriteIdx(ctx.dl, vtx_idx);
            c.ImDrawList_PrimWriteIdx(ctx.dl, vtx_idx + 1);
            c.ImDrawList_PrimWriteIdx(ctx.dl, vtx_idx + 2);
            c.ImDrawList_PrimWriteIdx(ctx.dl, vtx_idx);
            c.ImDrawList_PrimWriteIdx(ctx.dl, vtx_idx + 2);
            c.ImDrawList_PrimWriteIdx(ctx.dl, vtx_idx + 3);
        }
    }
    c.ImDrawList_AddPolyline(ctx.dl, &pts, @intCast(count), cor.u(), grossura, 0);
    if (peak_idx) |want| {
        if (want < count) {
            // Encontra o ponto mais alto (menor y) na faixa central da curva.
            var best: usize = @min(10, count - 1);
            const end = if (count > 12) count - 10 else count;
            for (best..end) |j| if (pts[j].y < pts[best].y) {
                best = j;
            };
            return pts[best];
        }
    }
    return pts[0];
}

fn dashboard(app: *App, ctx: *d.Ctx) void {
    _ = app;
    const dl = ctx.dl;
    fundo(ctx, ctx.win);

    // Cabeçalho com título + abas + intervalo + CTA.
    d.text(dl, font(ctx, .bold), 26, 36, 26, ctx.col(.text), tr("Telemetria em tempo real", "Real-time telemetry"));
    d.text(dl, font(ctx, .regular), 13.5, 36, 58, ctx.col(.muted), tr("Cluster sa-east-1 · 4 nós saudáveis · atualizado agora", "Cluster sa-east-1 · 4 healthy nodes · updated just now"));

    const dtabs = [_]lk.tabs.Tab{
        .{ .uid = 20, .label = tr("Visão geral", "Overview"), .closable = false },
        .{ .uid = 21, .label = tr("Latência", "Latency"), .closable = false },
        .{ .uid = 22, .label = tr("Eventos", "Events"), .closable = false },
    };
    _ = lk.tabs.draw(&Estado.dash_tabs, ctx, dl, .{ .x = 420, .y = 26, .w = 340, .h = 38 }, &dtabs, Estado.dash_tab, .{ .indicator = .pill, .min_w = 90, .max_w = 120 });

    const intervalos = [_][]const u8{ "24h", "7d", "30d" };
    if (comp.segmented(ctx, dl, lk.id("intervalo", 0), .{ .x = W - 430, .y = 27, .w = 216, .h = 36 }, &intervalos, Estado.intervalo, .{ .tag = "intervalo" })) |i| Estado.intervalo = i;
    const novo = tr("Novo relatório", "New report");
    const nw = comp.buttonWidth(ctx, novo, .primary);
    _ = comp.button(ctx, dl, lk.id("relatorio", 0), .{ .x = W - 36 - nw, .y = 27, .w = nw, .h = 36 }, novo, .{});

    // 4 cartões KPI com sparkline em degradê.
    const stats = [_]struct { rotulo: []const u8, valor: []const u8, delta: []const u8, bom: bool, cor: d.Token }{
        .{ .rotulo = tr("MENSAGENS / H", "MESSAGES / H"), .valor = "48.2k", .delta = "+12.4%", .bom = true, .cor = .accent },
        .{ .rotulo = tr("PESSOAS ATIVAS", "ACTIVE USERS"), .valor = "1,284", .delta = "+3.1%", .bom = true, .cor = .online },
        .{ .rotulo = tr("LATÊNCIA P95", "P95 LATENCY"), .valor = "38 ms", .delta = "-6 ms", .bom = true, .cor = .accent },
        .{ .rotulo = tr("TAXA DE ERRO", "ERROR RATE"), .valor = "0.14%", .delta = "-0.08%", .bom = true, .cor = .idle },
    };
    const cw = (W - 72 - 3 * 18) / 4;
    for (stats, 0..) |s, i| {
        const r: d.Rect = .{ .x = 36 + @as(f32, @floatFromInt(i)) * (cw + 18), .y = 94, .w = cw, .h = 134 };
        cartao(ctx, r);
        d.text(dl, font(ctx, .semibold), 11.5, r.x + 20, r.y + 18, ctx.col(.muted), s.rotulo);
        d.text(dl, font(ctx, .bold), 28, r.x + 20, r.y + 38, ctx.col(.text), s.valor);
        const dc = if (s.bom) ctx.col(.online) else ctx.col(.danger);
        const dw = d.width(font(ctx, .semibold), 12, s.delta);
        d.rect(dl, .{ .x = r.right() - dw - 34, .y = r.y + 15, .w = dw + 16, .h = 22 }, dc.alpha(0.15), 11);
        d.text(dl, font(ctx, .semibold), 12, r.right() - dw - 26, r.y + 19, dc, s.delta);
        _ = curvaSuave(ctx, .{ .x = r.x + 18, .y = r.y + 84, .w = r.w - 36, .h = 36 }, @as(f32, @floatFromInt(i)) * 1.9 + 0.5, 42, ctx.col(s.cor), true, 2.0, null);
    }

    // Gráfico principal com curva suave + degradê + callout no ponto de pico.
    const g: d.Rect = .{ .x = 36, .y = 248, .w = 794, .h = H - 284 };
    cartao(ctx, g);
    d.text(dl, font(ctx, .semibold), 17, g.x + 24, g.y + 20, ctx.col(.text), tr("Volume de eventos por hora", "Hourly event volume"));
    d.text(dl, font(ctx, .regular), 13, g.x + 24, g.y + 44, ctx.col(.muted), tr("Comparação entre hoje e a média dos últimos 7 dias", "Comparison between today and the 7-day rolling baseline"));

    // Legenda à direita do cabeçalho do gráfico.
    d.circle(dl, g.right() - 180, g.y + 30, 4.5, ctx.col(.accent));
    d.text(dl, font(ctx, .medium), 12.5, g.right() - 170, g.y + 22, ctx.col(.text), tr("Hoje", "Today"));
    d.circle(dl, g.right() - 106, g.y + 30, 4.5, ctx.col(.muted).alpha(0.6));
    d.text(dl, font(ctx, .medium), 12.5, g.right() - 96, g.y + 22, ctx.col(.muted), tr("Média 7d", "7d avg"));

    const area: d.Rect = .{ .x = g.x + 56, .y = g.y + 86, .w = g.w - 84, .h = g.h - 134 };
    for (0..5) |k| {
        const y = area.y + @as(f32, @floatFromInt(k)) * area.h / 4;
        d.line(dl, area.x, y, area.right(), y, ctx.col(.border), 1);
        var nb: [8]u8 = undefined;
        const lab = std.fmt.bufPrint(&nb, "{d}k", .{(4 - k) * 2}) catch "";
        d.text(dl, ctx.mono.get(.regular), 11.5, g.x + 22, y - 7, ctx.col(.faint), lab);
    }
    for (0..7) |k| {
        var nb: [8]u8 = undefined;
        const lab = std.fmt.bufPrint(&nb, "{d:0>2}h", .{k * 4}) catch "";
        const x = area.x + @as(f32, @floatFromInt(k)) * area.w / 6;
        d.text(dl, ctx.mono.get(.regular), 11.5, x - 10, area.bottom() + 14, ctx.col(.faint), lab);
    }
    _ = curvaSuave(ctx, area, 4.8, 72, ctx.col(.muted).alpha(0.45), false, 1.5, null);
    const peak = curvaSuave(ctx, area, 1.15, 72, ctx.col(.accent), true, 2.8, 46);

    // Callout flutuante no ponto destacado.
    d.line(dl, peak.x, area.y, peak.x, area.bottom(), ctx.col(.accent).alpha(0.35), 1);
    d.circle(dl, peak.x, peak.y, 10, ctx.col(.accent).alpha(0.22));
    d.circle(dl, peak.x, peak.y, 5, ctx.col(.accent));
    d.ring(dl, peak.x, peak.y, 5, d.Rgba.white, 1.8);
    const tip_r: d.Rect = .{ .x = peak.x - 92, .y = peak.y - 62, .w = 184, .h = 46 };
    d.shadow(dl, tip_r, 9, 14, ctx.col(.shadow));
    d.rect(dl, tip_r, ctx.col(.overlay), 9);
    d.border(dl, tip_r, ctx.col(.accent).alpha(0.45), 9, 1);
    d.text(dl, ctx.mono.get(.regular), 11, tip_r.x + 12, tip_r.y + 8, ctx.col(.faint), tr("15:20 · Pico do dia", "15:20 · Daily peak"));
    d.text(dl, font(ctx, .bold), 13.5, tip_r.x + 12, tip_r.y + 24, ctx.col(.text), "6,840 msg");
    d.text(dl, font(ctx, .semibold), 12, tip_r.right() - 52, tip_r.y + 25, ctx.col(.online), "+18.4%");

    // Coluna direita: Serviços + Recursos + Atividade recente (sem buraco vazio!).
    const sv: d.Rect = .{ .x = g.right() + 18, .y = 248, .w = W - g.right() - 54, .h = H - 284 };
    cartao(ctx, sv);
    d.text(dl, font(ctx, .semibold), 16, sv.x + 22, sv.y + 20, ctx.col(.text), tr("Serviços", "Services"));
    const nomes = [_][]const u8{ "Gateway", tr("Mídia", "Media"), tr("Busca", "Search"), "Plugins Lua" };
    const estados = [_]d.Token{ .online, .online, .idle, .online };
    for (nomes, 0..) |nome, i| {
        const y = sv.y + 56 + @as(f32, @floatFromInt(i)) * 40;
        const on = Estado.servicos[i];
        const dc = if (on) ctx.col(estados[i]) else ctx.col(.faint);
        if (on) d.circle(dl, sv.x + 28, y + 12, 8, dc.alpha(0.18));
        d.circle(dl, sv.x + 28, y + 12, 4, dc);
        d.text(dl, font(ctx, .medium), 14, sv.x + 44, y + 4, ctx.col(.text), nome);
        _ = comp.toggle(ctx, dl, lk.id("servico", i), .{ .x = sv.right() - 62, .y = y, .w = 40, .h = 24 }, &Estado.servicos[i], .{ .label = nome });
    }

    d.line(dl, sv.x + 22, sv.y + 226, sv.right() - 22, sv.y + 226, ctx.col(.border), 1);
    const usos = [_]struct { nome: []const u8, k: f32, col: d.Token }{
        .{ .nome = "CPU", .k = 0.42, .col = .accent },
        .{ .nome = tr("Memória", "Memory"), .k = 0.67, .col = .online },
        .{ .nome = tr("Disco", "Disk"), .k = 0.23, .col = .idle },
    };
    for (usos, 0..) |u, i| {
        const y = sv.y + 240 + @as(f32, @floatFromInt(i)) * 38;
        d.text(dl, font(ctx, .medium), 12.5, sv.x + 22, y, ctx.col(.muted), u.nome);
        var nb: [8]u8 = undefined;
        const pct = std.fmt.bufPrint(&nb, "{d}%", .{@as(u32, @intFromFloat(u.k * 100))}) catch "";
        d.text(dl, ctx.mono.get(.regular), 12.5, sv.right() - 22 - d.width(ctx.mono.get(.regular), 12.5, pct), y, ctx.col(.text), pct);
        const tr_r: d.Rect = .{ .x = sv.x + 22, .y = y + 20, .w = sv.w - 44, .h = 6 };
        d.rect(dl, tr_r, ctx.col(.elevated).mix(ctx.col(.text), 0.08), 3);
        d.rect(dl, .{ .x = tr_r.x, .y = tr_r.y, .w = tr_r.w * u.k, .h = tr_r.h }, ctx.col(u.col), 3);
    }

    // Feed de atividade recente preenchendo a parte inferior.
    d.line(dl, sv.x + 22, sv.y + 364, sv.right() - 22, sv.y + 364, ctx.col(.border), 1);
    d.text(dl, font(ctx, .semibold), 11.5, sv.x + 22, sv.y + 378, ctx.col(.faint), tr("ATIVIDADE RECENTE", "RECENT ACTIVITY"));
    const evs = [_]struct { t: []const u8, m: []const u8, c: d.Token }{
        .{ .t = "15:21", .m = tr("Tema noite.kdl recarregado", "Theme noite.kdl reloaded"), .c = .accent },
        .{ .t = "15:18", .m = tr("Snapshot QA: 211 testes OK", "QA snapshot: 211 tests OK"), .c = .online },
        .{ .t = "15:12", .m = tr("Cache de imagens limpo (14 MB)", "Image cache trimmed (14 MB)"), .c = .idle },
    };
    for (evs, 0..) |ev, ei| {
        const ey = sv.y + 404 + @as(f32, @floatFromInt(ei)) * 30;
        d.circle(dl, sv.x + 26, ey + 7, 3, ctx.col(ev.c));
        d.text(dl, ctx.mono.get(.regular), 11.5, sv.x + 38, ey, ctx.col(.faint), ev.t);
        _ = d.textClipped(dl, font(ctx, .regular), 12.5, sv.x + 84, ey - 1, ctx.col(.muted), ev.m, sv.w - 106);
    }

    lk.toast.draw(&Estado.dash_toasts, ctx);
}

// --- Cena 4: Configurações (Equilibrada, com ícones, atalhos e swatches de tema) --------

fn configuracoes(app: *App, ctx: *d.Ctx) void {
    const dl = ctx.dl;
    fundo(ctx, ctx.win);

    // Barra lateral rica: marca + busca Ctrl+K + seções com ícones + rodapé de versão.
    const side: d.Rect = .{ .x = 24, .y = 24, .w = 264, .h = H - 48 };
    cartao(ctx, side);
    d.rect(dl, .{ .x = side.x + 20, .y = side.y + 22, .w = 34, .h = 34 }, ctx.col(.accent).alpha(0.18), 9);
    d.border(dl, .{ .x = side.x + 20, .y = side.y + 22, .w = 34, .h = 34 }, ctx.col(.accent).alpha(0.4), 9, 1);
    lk.icons.star(dl, side.x + 37, side.y + 39, 8.5, ctx.col(.accent).u(), true);
    d.text(dl, font(ctx, .bold), 18, side.x + 64, side.y + 22, ctx.col(.text), "LarperKit");
    d.text(dl, font(ctx, .regular), 12.5, side.x + 64, side.y + 44, ctx.col(.muted), tr("Configurações", "Settings"));

    // Barra de busca simulada.
    const sb: d.Rect = .{ .x = side.x + 16, .y = side.y + 72, .w = side.w - 32, .h = 34 };
    d.rect(dl, sb, ctx.col(.bg).alpha(0.55), 8);
    d.border(dl, sb, ctx.col(.border), 8, 1);
    lk.icons.search(dl, sb.x + 15, sb.y + 17, ctx.col(.faint).u());
    d.text(dl, font(ctx, .regular), 13, sb.x + 30, d.centerY(sb, 13), ctx.col(.faint), tr("Buscar…", "Search…"));
    _ = keyCap(ctx, dl, sb.right() - 58, sb.y + 6, "Ctrl+K");

    const secoes = [_][]const u8{
        tr("Minha conta", "My account"),
        tr("Aparência e Chat", "Appearance & Chat"),
        tr("Voz e áudio", "Voice & audio"),
        tr("Notificações", "Notifications"),
        tr("Plugins Lua", "Lua plugins"),
        tr("Idioma e RTL", "Language & RTL"),
        tr("Atalhos", "Shortcuts"),
    };
    for (secoes, 0..) |s, i| {
        const r: d.Rect = .{ .x = side.x + 14, .y = side.y + 122 + @as(f32, @floatFromInt(i)) * 42, .w = side.w - 28, .h = 36 };
        const hb = d.hit(ctx, lk.id("secao", i), r);
        lk.qa.mark(r, "secao:{d}", .{i});
        if (hb.clicked) Estado.secao = i;
        const sel = Estado.secao == i;
        if (sel or hb.hovered) d.rect(dl, r, if (sel) ctx.col(.selected) else ctx.col(.hover), ctx.th.radius);
        if (sel) d.rect(dl, .{ .x = r.x, .y = r.y + 7, .w = 3, .h = r.h - 14 }, ctx.col(.accent), 2);
        const ic = if (sel) ctx.col(.accent).u() else ctx.col(.faint).u();
        const cx = r.x + 18;
        const cy = r.y + r.h / 2;
        switch (i) {
            0 => lk.icons.star(dl, cx, cy, 6.5, ic, sel),
            1 => lk.icons.gear(dl, cx, cy, ic),
            2 => lk.icons.mic(dl, cx, cy, ic),
            3 => lk.icons.speaker(dl, cx, cy, ic),
            4 => lk.icons.plus(dl, cx, cy, 6.5, ic),
            5 => lk.icons.pin(dl, cx, cy, ic),
            else => lk.icons.search(dl, cx, cy, ic),
        }
        d.text(dl, font(ctx, if (sel) .semibold else .medium), 14, r.x + 36, d.centerY(r, 14), if (sel) ctx.col(.text) else ctx.col(.muted), s);
    }

    // Rodapé informativo da barra lateral.
    const sf: d.Rect = .{ .x = side.x + 16, .y = side.bottom() - 82, .w = side.w - 32, .h = 66 };
    d.rect(dl, sf, ctx.col(.elevated).alpha(0.65), 10);
    d.border(dl, sf, ctx.col(.border), 10, 1);
    d.circle(dl, sf.x + 16, sf.y + 22, 4.5, ctx.col(.online));
    d.text(dl, font(ctx, .semibold), 13, sf.x + 28, sf.y + 13, ctx.col(.text), "LarperKit 0.2");
    d.text(dl, ctx.mono.get(.regular), 11.5, sf.x + 14, sf.y + 38, ctx.col(.faint), tr("Parado · 0 quadros/s", "Idle · 0 frames/s"));

    // Cartão principal (2 colunas equilibradas até o rodapé).
    const main_r: d.Rect = .{ .x = 308, .y = 24, .w = W - 332, .h = H - 48 };
    cartao(ctx, main_r);

    var p: comp.Page = .{ .ctx = ctx, .dl = dl, .x = main_r.x + 36, .y = main_r.y + 30, .w = 450, .scope = lk.id("pagina-chat", 0) };
    p.title(tr("Aparência e Chat", "Appearance & Chat"));
    p.heading(tr("Mensagens", "Messages"));
    p.toggle(tr("Prévias de links", "Link previews"), tr("Mostra o título e a imagem dos links enviados.", "Shows the title and picture of links people send."), &Estado.previas);
    p.toggle(tr("Modo compacto", "Compact mode"), tr("Agrupa mensagens seguidas com menos margem.", "Groups consecutive messages with tighter spacing."), &Estado.compacto);
    p.toggle(tr("Sons sutis de interface", "Subtle UI sounds"), tr("Sintetizados em tempo real via lk.synth.", "Synthesized on the fly via lk.synth."), &Estado.sons);
    p.toggleIf(tr("Emoji animado", "Animated emoji"), tr("Desligado enquanto \"Reduzir movimento\" estiver ligado.", "Off while \"Reduce motion\" is on."), &Estado.emoji, false);
    p.slider(tr("Tamanho do texto", "Text size"), &Estado.texto, 0.8, 1.4, "{d:.0}%", 100);

    // Cartão de atalhos rápidos (`lk.keybind`) preenchendo a base esquerda.
    const kb_r: d.Rect = .{ .x = p.x, .y = p.y + 4, .w = p.w, .h = 130 };
    d.rect(dl, kb_r, ctx.col(.bg).alpha(0.42), 10);
    d.border(dl, kb_r, ctx.col(.border), 10, 1);
    d.text(dl, font(ctx, .semibold), 11.5, kb_r.x + 16, kb_r.y + 12, ctx.col(.faint), tr("ATALHOS ATIVOS (lk.keybind)", "ACTIVE SHORTCUTS (lk.keybind)"));
    const kbs = [_]struct { lbl: []const u8, combo: []const u8 }{
        .{ .lbl = tr("Paleta de comandos", "Command palette"), .combo = "Ctrl+K" },
        .{ .lbl = tr("Editor visual de tema", "Visual theme editor"), .combo = "Ctrl+Shift+T" },
        .{ .lbl = tr("Inspetor de elementos", "Element inspector"), .combo = "F12" },
    };
    for (kbs, 0..) |kb, ki| {
        const ky = kb_r.y + 38 + @as(f32, @floatFromInt(ki)) * 28;
        d.text(dl, font(ctx, .medium), 13, kb_r.x + 16, ky + 3, ctx.col(.muted), kb.lbl);
        var buf: [32]u8 = undefined;
        const formatted = if (lk.keybind.Combo.parse(kb.combo)) |cb| cb.format(&buf) else kb.combo;
        const kw = d.width(ctx.mono.get(.regular), 11.5, formatted) + 14;
        _ = keyCap(ctx, dl, kb_r.right() - 16 - kw, ky, formatted);
    }

    p.y = kb_r.bottom() + 18;
    _ = p.button(tr("Salvar", "Save"), false);
    p.sameLine();
    _ = p.buttonSoft(tr("Restaurar", "Reset"));

    // Coluna direita: seletor de tema + cartões de prévia de cores + densidade + notificações.
    var q: comp.Page = .{ .ctx = ctx, .dl = dl, .x = main_r.x + 520, .y = main_r.y + 80, .w = main_r.w - 556, .scope = lk.id("pagina-tema", 0) };
    q.heading(tr("Tema ao vivo", "Live theme"));
    var tema_idx: u8 = @intCast(Estado.tema);
    q.segmented(&.{ "Noite", "Papel", "Terminal", "Neon" }, &tema_idx);
    Estado.tema = tema_idx;

    // 4 mini cartões de amostra dos 4 temas.
    const sw_y = q.y - 4;
    const sw_w = (q.w - 24) / 4;
    for (0..4) |ti| {
        const th = &app.themes[ti];
        const sr: d.Rect = .{ .x = q.x + @as(f32, @floatFromInt(ti)) * (sw_w + 8), .y = sw_y, .w = sw_w, .h = 54 };
        const on = ti == Estado.tema;
        d.rect(dl, sr, th.c(.bg), 8);
        d.rect(dl, .{ .x = sr.x + 6, .y = sr.y + 6, .w = sr.w - 12, .h = 20 }, th.c(.surface), 4);
        d.circle(dl, sr.x + 14, sr.y + 16, 4.5, th.c(.accent));
        d.rect(dl, .{ .x = sr.x + 24, .y = sr.y + 13, .w = sr.w - 36, .h = 5 }, th.c(.text).alpha(0.65), 2);
        d.text(dl, font(ctx, if (on) .semibold else .regular), 11, sr.x + 8, sr.y + 33, th.c(.muted), th.name);
        d.border(dl, sr, if (on) ctx.col(.accent) else th.c(.border), 8, if (on) 2 else 1);
    }
    q.y = sw_y + 70;

    q.select(tr("Densidade", "Density"), &.{ tr("Confortável", "Comfortable"), tr("Compacta", "Compact") }, &Estado.densidade);
    q.radio(&.{ tr("Avisar sempre", "Always notify"), tr("Só menções", "Mentions only") }, &.{ tr("Um aviso para cada mensagem recebida.", "A notice for every incoming message."), tr("Só quando alguém chama você.", "Only when someone pings you.") }, &Estado.aviso);

    // Cartão de validação do tema preenchendo a coluna direita.
    const val_r: d.Rect = .{ .x = q.x, .y = q.y + 6, .w = q.w, .h = 98 };
    d.rect(dl, val_r, ctx.col(.bg).alpha(0.42), 10);
    d.border(dl, val_r, ctx.col(.border), 10, 1);
    d.text(dl, font(ctx, .semibold), 11.5, val_r.x + 16, val_r.y + 12, ctx.col(.faint), tr("ESQUEMA DO TEMA (--theme-check)", "THEME SCHEMA (--theme-check)"));
    const ok_w = pillBadge(ctx, dl, val_r.x + 16, val_r.y + 38, tr("0 erros · 0 avisos", "0 errors · 0 warnings"), ctx.col(.online));
    _ = pillBadge(ctx, dl, val_r.x + 24 + ok_w, val_r.y + 38, "KDL LSP", ctx.col(.accent));
    d.text(dl, font(ctx, .regular), 12.5, val_r.x + 16, val_r.y + 68, ctx.col(.muted), tr("Recarrega ao salvar o arquivo .kdl sem reiniciar.", "Reloads on .kdl file save with zero restart."));

    const bx = q.x;
    const by = main_r.bottom() - 68;
    const w1 = comp.buttonWidth(ctx, tr("Exportar .kdl", "Export .kdl"), .pill);
    _ = comp.button(ctx, dl, lk.id("exportar", 0), .{ .x = bx, .y = by, .w = w1, .h = 32 }, tr("Exportar .kdl", "Export .kdl"), .{ .kind = .pill });
    _ = comp.button(ctx, dl, lk.id("apagar", 0), .{ .x = bx + w1 + 10, .y = by, .w = comp.buttonWidth(ctx, tr("Apagar dados", "Delete data"), .pill), .h = 32 }, tr("Apagar dados", "Delete data"), .{ .kind = .pill, .danger = true });

    lk.toast.draw(&Estado.settings_toasts, ctx);
}

// --- Cena 5: 4 Temas, 1 Código (Mini app completo em cada quadrante!) -------------------

const mini_kdl =
    \\theme "app"
    \\parts {
    \\    part "button:hover" bg="@accent"
    \\}
;

fn grade(app: *App, ctx: *d.Ctx) void {
    const dl = ctx.dl;
    for (0..4) |i| {
        const q: d.Rect = .{ .x = @as(f32, @floatFromInt(i % 2)) * W / 2, .y = @as(f32, @floatFromInt(i / 2)) * H / 2, .w = W / 2, .h = H / 2 };
        ctx.th = &app.themes[i];
        d.opt_theme = ctx.th;
        c.ImDrawList_PushClipRect(dl, d.v(q.x, q.y), d.v(q.right(), q.bottom()), false);
        defer c.ImDrawList_PopClipRect(dl);
        fundo(ctx, q);

        const card: d.Rect = .{ .x = q.x + 28, .y = q.y + 24, .w = q.w - 56, .h = q.h - 48 };
        cartao(ctx, card);

        // Barra superior do mini app com bolinhas + abas + badge do nome do tema.
        const hdr: d.Rect = .{ .x = card.x, .y = card.y, .w = card.w, .h = 38 };
        d.rectFlags(dl, hdr, ctx.col(.rail).alpha(0.75), ctx.th.radius + 4, c.ImDrawFlags_RoundTop);
        d.line(dl, hdr.x, hdr.bottom(), hdr.right(), hdr.bottom(), ctx.col(.border), 1);
        windowDots(dl, hdr.x + 16, hdr.y + 19);

        const gtabs = [_]lk.tabs.Tab{
            .{ .uid = 100 + i * 2, .label = tr("Controles", "Controls"), .closable = false },
            .{ .uid = 101 + i * 2, .label = "tema.kdl", .closable = false },
        };
        _ = lk.tabs.draw(&Estado.grade_tabs[i], ctx, dl, .{ .x = hdr.x + 62, .y = hdr.y + 3, .w = 240, .h = 32 }, &gtabs, 0, .{ .indicator = .pill, .min_w = 96, .max_w = 115 });
        const tw = d.width(ctx.mono.get(.regular), 11.5, ctx.th.name) + 16;
        _ = pillBadge(ctx, dl, hdr.right() - 12 - tw, hdr.y + 8, ctx.th.name, ctx.col(.accent));

        var p: comp.Page = .{ .ctx = ctx, .dl = dl, .x = card.x + 24, .y = hdr.bottom() + 16, .w = card.w - 48, .scope = lk.id("grade", i) };
        p.line(.bold, 16, ctx.col(.text), if (lk.i18n.en()) ctx.th.description_en else ctx.th.description, 28);
        p.toggle(tr("Notificações", "Notifications"), "", &Estado.grade_toggle[i]);
        p.slider(tr("Volume", "Volume"), &Estado.grade_slider[i], 0, 1, "{d:.0}%", 100);

        const seg_r: d.Rect = .{ .x = p.x, .y = p.y, .w = p.w * 0.54, .h = 34 };
        if (comp.segmented(ctx, dl, lk.id("grade-seg", i), seg_r, &.{ "A", "B", "C" }, Estado.grade_seg[i], .{ .tag = "grade-seg" })) |k| Estado.grade_seg[i] = @intCast(k);

        // Mini preview KDL realçado à direita do segmented.
        const code_r: d.Rect = .{ .x = seg_r.right() + 14, .y = p.y - 2, .w = p.w - seg_r.w - 14, .h = 74 };
        d.rect(dl, code_r, ctx.col(.rail).alpha(0.8), 7);
        d.border(dl, code_r, ctx.col(.border), 7, 1);
        drawCode(app, ctx, dl, .{ .x = code_r.x + 10, .y = code_r.y + 8, .w = code_r.w - 20, .h = code_r.h - 14 }, .kdl, mini_kdl, 11, 16, false, null);

        // Amostras da paleta + botão Aplicar no rodapé do quadrante.
        const foot_y = card.bottom() - 48;
        const toks = [_]d.Token{ .bg, .surface, .accent, .online, .idle, .danger };
        for (toks, 0..) |tk, ti| {
            const cx = p.x + 8 + @as(f32, @floatFromInt(ti)) * 20;
            d.circle(dl, cx, foot_y + 18, 6.5, ctx.col(tk));
            d.ring(dl, cx, foot_y + 18, 6.5, ctx.col(.border), 1);
        }
        const ok = tr("Aplicar", "Apply");
        const okw = comp.buttonWidth(ctx, ok, .primary);
        _ = comp.button(ctx, dl, lk.id("grade-ok", i), .{ .x = card.right() - 24 - okw, .y = foot_y, .w = okw, .h = 34 }, ok, .{});
    }
    ctx.th = &app.themes[noite];
    d.line(dl, W / 2, 0, W / 2, H, d.Rgba.black.alpha(0.5), 2);
    d.line(dl, 0, H / 2, W, H / 2, d.Rgba.black.alpha(0.5), 2);
}

// --- Cena 6: Partes com estados (KDL com syntax highlighting real + vitrine cheia) ------

fn partes(app: *App, ctx: *d.Ctx) void {
    const dl = ctx.dl;
    fundo(ctx, ctx.win);
    d.text(dl, font(ctx, .bold), 26, 36, 26, ctx.col(.text), tr("Os mesmos componentes, outro visual", "The same components, another look"));
    d.text(dl, font(ctx, .regular), 14, 36, 60, ctx.col(.muted), tr("Só o bloco `parts` do tema KDL mudou: cada pedaço define cor, borda e raio por estado.", "Only the theme's KDL `parts` block changed: each piece defines color, border and radius per state."));

    // Esquerda: bloco `parts` com syntax highlighting real (`lk.syntax`).
    const code: d.Rect = .{ .x = 36, .y = 100, .w = 650, .h = H - 136 };
    cartao(ctx, code);

    const chdr: d.Rect = .{ .x = code.x, .y = code.y, .w = code.w, .h = 42 };
    d.rectFlags(dl, chdr, ctx.col(.rail).alpha(0.75), ctx.th.radius + 4, c.ImDrawFlags_RoundTop);
    d.line(dl, chdr.x, chdr.bottom(), chdr.right(), chdr.bottom(), ctx.col(.border), 1);
    windowDots(dl, chdr.x + 18, chdr.y + 21);
    d.text(dl, ctx.mono.get(.regular), 12.5, chdr.x + 70, d.centerY(chdr, 12.5), ctx.col(.text), "examples/vitrine/temas/neon.kdl");
    _ = pillBadge(ctx, dl, chdr.right() - 62, chdr.y + 10, "KDL", ctx.col(.online));

    const src = temas[neon].src;
    const ini = std.mem.indexOf(u8, src, "parts {") orelse 0;
    const fim = (std.mem.indexOfPos(u8, src, ini, "\n}") orelse src.len) + 2;
    drawCode(app, ctx, dl, .{ .x = code.x + 20, .y = chdr.bottom() + 20, .w = code.w - 40, .h = 340 }, .kdl, src[ini..@min(fim, src.len)], 11.8, 24, true, 3);

    // Cartão explicativo de precedência de estados no rodapé esquerdo (elimina o vazio).
    const note_r: d.Rect = .{ .x = code.x + 20, .y = code.bottom() - 148, .w = code.w - 40, .h = 128 };
    d.rect(dl, note_r, ctx.col(.bg).alpha(0.55), 10);
    d.border(dl, note_r, ctx.col(.online).alpha(0.28), 10, 1);
    d.text(dl, font(ctx, .semibold), 12, note_r.x + 18, note_r.y + 16, ctx.col(.online), tr("PRECEDÊNCIA DE ESTADOS & VALIDAÇÃO", "STATE PRECEDENCE & SCHEMA VALIDATION"));
    d.text(dl, font(ctx, .regular), 13.5, note_r.x + 18, note_r.y + 42, ctx.col(.text), tr("Cada parte é validada ao carregar e pelo servidor LSP (--theme-lsp).", "Every part is checked on load and by the built-in LSP (--theme-lsp)."));
    d.text(dl, font(ctx, .regular), 13, note_r.x + 18, note_r.y + 66, ctx.col(.muted), tr("Erros de digitação em nomes ou estados mostram linha, coluna e sugestão.", "Typos in part names or states report line, column and a suggestion."));
    var px = note_r.x + 18;
    const states_lbl = [_][]const u8{ ":on", ":selected", ":danger", ":hover", ":pressed", ":disabled" };
    for (states_lbl) |st_l| {
        px += pillBadge(ctx, dl, px, note_r.y + 94, st_l, ctx.col(.accent)) + 8;
    }

    // Direita: componentes estilizados em múltiplos estados.
    const demo: d.Rect = .{ .x = code.right() + 22, .y = 100, .w = W - code.right() - 58, .h = H - 136 };
    cartao(ctx, demo);
    const x = demo.x + 32;
    const iw = demo.w - 64;

    d.text(dl, font(ctx, .semibold), 12, x, demo.y + 24, ctx.col(.muted), tr("BOTÕES (primeiro em :hover)", "BUTTONS (first in :hover)"));
    const b1 = tr("Continuar", "Continue");
    const b1w = comp.buttonWidth(ctx, b1, .primary);
    _ = comp.button(ctx, dl, lk.id("neon-b1", 0), .{ .x = x, .y = demo.y + 52, .w = b1w, .h = 40 }, b1, .{});
    const b2 = tr("Publicar", "Publish");
    const b2w = comp.buttonWidth(ctx, b2, .primary);
    _ = comp.button(ctx, dl, lk.id("neon-b2", 0), .{ .x = x + b1w + 12, .y = demo.y + 52, .w = b2w, .h = 40 }, b2, .{});
    const b3 = tr("Cancelar", "Cancel");
    const b3w = comp.buttonWidth(ctx, b3, .soft);
    _ = comp.button(ctx, dl, lk.id("neon-b3", 0), .{ .x = x + b1w + b2w + 24, .y = demo.y + 52, .w = b3w, .h = 40 }, b3, .{ .kind = .soft });
    const b4 = tr("Remover", "Delete");
    _ = comp.button(ctx, dl, lk.id("neon-b4", 0), .{ .x = x, .y = demo.y + 104, .w = comp.buttonWidth(ctx, b4, .pill), .h = 30 }, b4, .{ .kind = .pill, .danger = true });

    d.line(dl, x, demo.y + 150, x + iw, demo.y + 150, ctx.col(.border), 1);
    d.text(dl, font(ctx, .semibold), 12, x, demo.y + 166, ctx.col(.muted), tr("INTERRUPTORES (:on, padrão, :disabled)", "SWITCHES (:on, default, :disabled)"));
    _ = comp.toggle(ctx, dl, lk.id("neon-t1", 0), .{ .x = x, .y = demo.y + 196, .w = 40, .h = 24 }, &Estado.neon_on, .{ .label = "on" });
    d.text(dl, font(ctx, .medium), 13, x + 50, demo.y + 199, ctx.col(.text), tr("Ligado", "On"));
    _ = comp.toggle(ctx, dl, lk.id("neon-t2", 0), .{ .x = x + 134, .y = demo.y + 196, .w = 40, .h = 24 }, &Estado.neon_off, .{ .label = "off" });
    d.text(dl, font(ctx, .medium), 13, x + 184, demo.y + 199, ctx.col(.muted), tr("Desligado", "Off"));
    _ = comp.toggle(ctx, dl, lk.id("neon-t3", 0), .{ .x = x + 286, .y = demo.y + 196, .w = 40, .h = 24 }, &Estado.neon_dis, .{ .label = "dis", .enabled = false });
    d.text(dl, font(ctx, .medium), 13, x + 336, demo.y + 199, ctx.col(.faint), tr("Desativado", "Disabled"));

    d.line(dl, x, demo.y + 240, x + iw, demo.y + 240, ctx.col(.border), 1);
    d.text(dl, font(ctx, .semibold), 12, x, demo.y + 256, ctx.col(.muted), "SLIDER");
    _ = comp.slider(ctx, dl, lk.id("neon-s", 0), .{ .x = x + 4, .y = demo.y + 292, .w = iw - 60, .h = 8 }, &Estado.neon_slider, 0, 1, .{ .label = "neon" });
    var sb: [16]u8 = undefined;
    const spct = std.fmt.bufPrint(&sb, "{d:.0}%", .{Estado.neon_slider * 100}) catch "";
    d.text(dl, ctx.mono.get(.regular), 13, x + iw - 42, demo.y + 287, ctx.col(.online), spct);

    d.line(dl, x, demo.y + 324, x + iw, demo.y + 324, ctx.col(.border), 1);
    d.text(dl, font(ctx, .semibold), 12, x, demo.y + 340, ctx.col(.muted), tr("SELETOR SEGMENTADO", "SEGMENTED CONTROL"));
    if (comp.segmented(ctx, dl, lk.id("neon-seg", 0), .{ .x = x, .y = demo.y + 368, .w = iw, .h = 42 }, &.{ tr("Dia", "Day"), tr("Semana", "Week"), tr("Mês", "Month") }, Estado.neon_seg, .{})) |k| Estado.neon_seg = k;

    d.line(dl, x, demo.y + 430, x + iw, demo.y + 430, ctx.col(.border), 1);
    d.text(dl, font(ctx, .semibold), 12, x, demo.y + 446, ctx.col(.muted), tr("ABAS ANIMADAS & AVISO", "ANIMATED TABS & TOAST"));
    const ntabs = [_]lk.tabs.Tab{
        .{ .uid = 30, .label = "neon.kdl", .dirty = true },
        .{ .uid = 31, .label = "parts.zig" },
        .{ .uid = 32, .label = tr("Prévia", "Preview") },
    };
    _ = lk.tabs.draw(&Estado.neon_tabs, ctx, dl, .{ .x = x, .y = demo.y + 474, .w = iw, .h = 36 }, &ntabs, 0, .{ .indicator = .pill, .radius = 18, .min_w = 110, .max_w = 160 });

    // Cartão estilo toast embutido mostrando feedback visual no tema neon.
    const tr_r: d.Rect = .{ .x = x, .y = demo.y + 530, .w = iw, .h = 46 };
    d.rect(dl, tr_r, ctx.col(.overlay), 12);
    d.rect(dl, tr_r, ctx.col(.online).alpha(0.08), 12);
    d.border(dl, tr_r, ctx.col(.online).alpha(0.42), 12, 1);
    d.circle(dl, tr_r.x + 22, tr_r.y + 23, 5, ctx.col(.online));
    d.text(dl, font(ctx, .medium), 13.5, tr_r.x + 38, d.centerY(tr_r, 13.5), ctx.col(.text), tr("Tema neon.kdl aplicado sem reiniciar", "Theme neon.kdl applied with zero restart"));
    d.rect(dl, .{ .x = tr_r.x + 12, .y = tr_r.bottom() - 3, .w = (tr_r.w - 24) * 0.72, .h = 2 }, ctx.col(.online).alpha(0.6), 1);
}

// --- Cena 7: Grafo de Forças & Mapa de Rede (lk.graph + lk.camera + lk.qr + sparkline) --

fn graphNodeStyle(_: ?*anyopaque, ctx: *const d.Ctx, index: usize, _: lk.graph.Node) lk.graph.NodeStyle {
    const gn = graph_nodes[index % graph_nodes.len];
    const col: d.Rgba = switch (gn.group) {
        0 => ctx.col(.accent),
        1 => ctx.col(.online),
        2 => ctx.col(.idle),
        3 => ctx.th.role(@intCast(index % ctx.th.roles.len)),
        else => ctx.col(.faint),
    };
    return .{
        .label = gn.name,
        .subtitle = gn.sub,
        .color = col,
        .accent_ring = gn.group == 0,
        .accent_ring_color = ctx.col(.online),
        .pulse = gn.group == 0,
    };
}

fn graphEdgeStyle(_: ?*anyopaque, ctx: *const d.Ctx, index: usize, e: lk.graph.Edge) lk.graph.EdgeStyle {
    const b_grp = graph_nodes[e.b % graph_nodes.len].group;
    const is_relay = b_grp == 2;
    return .{
        .color = if (e.a == 0) ctx.col(.online) else if (is_relay) ctx.col(.idle) else ctx.col(.accent),
        .thickness = if (e.a == 0) 1.6 else 1.15,
        .dashed = is_relay and (index % 2 == 0),
        .pulse = e.a == 0 or (index % 4 == 0),
    };
}

fn cenaGrafo(_: *App, ctx: *d.Ctx) void {
    const dl = ctx.dl;
    fundo(ctx, ctx.win);

    // Moldura de app moderna.
    const win: d.Rect = .{ .x = 24, .y = 20, .w = W - 48, .h = H - 40 };
    cartao(ctx, win);

    // Barra superior com título, slidingTabs e status pills.
    const bar: d.Rect = .{ .x = win.x, .y = win.y, .w = win.w, .h = 54 };
    d.rectFlags(dl, bar, ctx.col(.rail).alpha(0.78), ctx.th.radius + 4, c.ImDrawFlags_RoundTop);
    d.line(dl, bar.x, bar.bottom(), bar.right(), bar.bottom(), ctx.col(.border), 1);
    windowDots(dl, bar.x + 20, bar.y + 27);
    d.text(dl, font(ctx, .bold), 15.5, bar.x + 74, d.centerY(bar, 15.5), ctx.col(.text), tr("Mapa de Topologia & Grafo", "Topology & Force Graph"));

    const mode_r: d.Rect = .{ .x = bar.x + 310, .y = bar.y + 10, .w = 246, .h = 34 };
    if (lk.motion.slidingTabs(ctx, dl, lk.id("gmode", 0), mode_r, &.{ tr("Rede Mesh", "Mesh Net"), tr("Curvas Bézier", "Curved") }, Estado.gr_mode, &Estado.gr_tabs)) |i| {
        Estado.gr_mode = i;
    }

    var rx = bar.right() - 18;
    const p2_txt = tr("20 nós · 23 links", "20 nodes · 23 links");
    rx -= comp.pillWidth(ctx, p2_txt, false);
    _ = comp.pill(ctx, dl, rx, bar.y + 16, ctx.col(.accent), p2_txt, false);
    rx -= 10;
    const p1_txt = tr("Malha ativa", "Mesh live");
    rx -= comp.pillWidth(ctx, p1_txt, true);
    _ = comp.pill(ctx, dl, rx, bar.y + 16, ctx.col(.online), p1_txt, true);

    // Painel principal do grafo (esquerda) + inspetor do nó selecionado (direita).
    const side_w: f32 = 340;
    const g_area: d.Rect = .{ .x = win.x + 16, .y = bar.bottom() + 16, .w = win.w - side_w - 44, .h = win.h - bar.h - 32 };
    d.rect(dl, g_area, ctx.col(.bg).alpha(0.62), 12);
    d.border(dl, g_area, ctx.col(.border), 12, 1);

    // Barra flutuante de busca dentro do grafo.
    const search_r: d.Rect = .{ .x = g_area.x + 14, .y = g_area.y + 14, .w = 260, .h = 34 };
    _ = comp.textField(ctx, dl, lk.id("gsearch", 0), search_r, &Estado.gr_search, .{
        .hint = tr("Filtrar nós ou IPs…", "Filter nodes or IPs…"),
        .prefix = "/",
    });

    const gr_res = lk.graph.draw(&Estado.gr, ctx, lk.id("vitrine-graph", 0), g_area, .{
        .curved_edges = Estado.gr_mode == 1,
        .node_style = graphNodeStyle,
        .edge_style = graphEdgeStyle,
    });

    // Inspetor lateral (direita).
    const side: d.Rect = .{ .x = g_area.right() + 14, .y = g_area.y, .w = side_w, .h = g_area.h };
    d.rect(dl, side, ctx.col(.elevated).alpha(0.65), 12);
    d.border(dl, side, ctx.col(.border), 12, 1);

    const sel_idx = gr_res.hovered orelse 0;
    const sel = graph_nodes[sel_idx % graph_nodes.len];
    const sx = side.x + 18;
    const sw = side.w - 36;
    var y = side.y + 18;

    // Cabeçalho com avatar + statusDot + pílula de rota.
    comp.avatar(ctx, dl, sx + 20, y + 20, 20, sel.name, false);
    comp.statusDot(dl, sx + 34, y + 34, 5, ctx.col(.online), ctx.col(.elevated));
    d.text(dl, font(ctx, .bold), 15.5, sx + 52, y + 3, ctx.col(.text), sel.name);
    d.text(dl, ctx.mono.get(.regular), 11.5, sx + 52, y + 24, ctx.col(.muted), sel.sub);
    y += 54;
    var px = sx;
    px += comp.pill(ctx, dl, px, y, ctx.col(.online), tr("Túnel direto", "Direct tunnel"), true) + 8;
    _ = comp.pill(ctx, dl, px, y, ctx.col(.accent), "ForceAtlas2", false);
    y += 38;
    d.line(dl, sx, y, sx + sw, y, ctx.col(.border), 1);
    y += 14;

    // Sparkline de latência.
    d.text(dl, font(ctx, .semibold), 11.5, sx, y, ctx.col(.muted), tr("LATÊNCIA (MS) · SPARKLINE", "LATENCY (MS) · SPARKLINE"));
    d.text(dl, ctx.mono.get(.regular), 12, sx + sw - 46, y, ctx.col(.online), "14 ms");
    y += 22;
    const lat_box: d.Rect = .{ .x = sx, .y = y, .w = sw, .h = 68 };
    d.rect(dl, lat_box, ctx.col(.bg).alpha(0.55), 8);
    d.border(dl, lat_box, ctx.col(.border).alpha(0.7), 8, 1);
    const lat_vals = [_]f32{ 21, 19, 24, 18, 16, 22, 17, 15, 19, 14, 15, 13, 16, 14 };
    lk.motion.sparkline(dl, .{ .x = lat_box.x + 10, .y = lat_box.y + 10, .w = lat_box.w - 20, .h = lat_box.h - 20 }, &lat_vals, ctx.col(.online), .{});
    y += 84;

    // Waveform de tráfego/áudio.
    d.text(dl, font(ctx, .semibold), 11.5, sx, y, ctx.col(.muted), tr("FLUXO DE PACOTES · WAVEFORM", "PACKET FLOW · WAVEFORM"));
    y += 22;
    const wf_box: d.Rect = .{ .x = sx, .y = y, .w = sw, .h = 50 };
    d.rect(dl, wf_box, ctx.col(.bg).alpha(0.55), 8);
    d.border(dl, wf_box, ctx.col(.border).alpha(0.7), 8, 1);
    const wf_bars = [_]u8{ 65, 110, 185, 140, 95, 220, 250, 195, 130, 160, 235, 210, 150, 115, 190, 240, 175, 120, 90, 145, 200, 165, 105, 80 };
    lk.motion.waveformBars(dl, .{ .x = wf_box.x + 12, .y = wf_box.y + 10, .w = wf_box.w - 24, .h = wf_box.h - 20 }, &wf_bars, 0.68, ctx.col(.accent), ctx.col(.faint).alpha(0.45), 4);
    y += 66;
    d.line(dl, sx, y, sx + sw, y, ctx.col(.border), 1);
    y += 14;

    // Convite via QR Code puro (`lk.qr` + `d.qr`).
    d.text(dl, font(ctx, .semibold), 11.5, sx, y, ctx.col(.muted), tr("CONVITE RÁPIDO · QR CODE (ISO 18004)", "QUICK INVITE · QR CODE (ISO 18004)"));
    y += 22;
    const qr_card: d.Rect = .{ .x = sx, .y = y, .w = sw, .h = 152 };
    d.rect(dl, qr_card, ctx.col(.bg).alpha(0.55), 10);
    d.border(dl, qr_card, ctx.col(.border).alpha(0.75), 10, 1);
    if (Estado.gr_qr_ok) {
        d.qr(dl, &Estado.gr_qr, .{ .x = qr_card.x + 14, .y = qr_card.y + 14, .w = 124, .h = 124 }, d.Rgba.hex(0x0d1117), d.Rgba.white, 8);
    }
    const qtx = qr_card.x + 150;
    d.text(dl, font(ctx, .semibold), 13.5, qtx, qr_card.y + 20, ctx.col(.text), tr("Zero alocador", "Zero allocator"));
    _ = comp.wrapText(dl, font(ctx, .regular), 12, qtx, qr_card.y + 44, qr_card.right() - qtx - 12, tr("Reed-Solomon em Zig puro (versões 1–10), desenhado direto no ImDrawList.", "Pure Zig Reed-Solomon (v1–10), rendered directly on ImDrawList."), 4, ctx.col(.muted));
    _ = comp.pill(ctx, dl, qtx, qr_card.bottom() - 34, ctx.col(.accent), "lk.qr.encode", false);
}

// --- Cena 8: Animações, Giro 3D, FFT de Áudio, Skeletons & Overlays ---------------------

fn cenaMotion(_: *App, ctx: *d.Ctx) void {
    const dl = ctx.dl;
    fundo(ctx, ctx.win);

    d.text(dl, font(ctx, .bold), 24, 34, 22, ctx.col(.text), tr("Animações, Giro 3D, Áudio & Overlays", "Motion, 3D Flip, Audio & Overlays"));
    d.text(dl, font(ctx, .regular), 13.5, 34, 52, ctx.col(.muted), tr("Todas as animações dormem a 0% de CPU quando assentam — e respeitam lk.anim.instant.", "Every animation sleeps at 0% CPU once settled — and respects lk.anim.instant."));

    // Grade 2×2 limpa.
    const pad: f32 = 34;
    const gap: f32 = 18;
    const top_y: f32 = 88;
    const col_w = (W - pad * 2 - gap) / 2;
    const row_h = (H - top_y - pad - gap) / 2;

    // 1) Top-Left: Cartão 3D (`FlipCard`) + `softGlow` + `shade` + confete.
    const c1: d.Rect = .{ .x = pad, .y = top_y, .w = col_w, .h = row_h };
    cartao(ctx, c1);
    d.text(dl, font(ctx, .semibold), 12, c1.x + 20, c1.y + 16, ctx.col(.muted), tr("GIRO 3D EM PERSPECTIVA · lk.motion.FlipCard", "3D PERSPECTIVE FLIP · lk.motion.FlipCard"));
    const card_r: d.Rect = .{ .x = c1.x + 58, .y = c1.y + 52, .w = c1.w - 116, .h = c1.h - 102 };
    // Holofotes suaves no fundo.
    d.softGlow(dl, card_r.x + 40, card_r.y + 50, 72, ctx.col(.accent).alpha(0.14));
    d.softGlow(dl, card_r.right() - 40, card_r.bottom() - 40, 80, ctx.col(.online).alpha(0.12));

    const vtx_card = dl.*.VtxBuffer.Size;
    const back = Estado.mot_flip.showingBack(ctx.now_ms);
    const face_col = if (back) ctx.col(.online) else ctx.col(.accent);
    d.shadow(dl, card_r, 18, 22, ctx.col(.shadow));
    d.rect(dl, card_r, ctx.col(.overlay), 18);
    const hdr_s0 = dl.*.VtxBuffer.Size;
    d.rectFlags(dl, .{ .x = card_r.x, .y = card_r.y, .w = card_r.w, .h = 54 }, d.Rgba.white, 18, c.ImDrawFlags_RoundTop);
    d.shade(dl, hdr_s0, .{ .x = card_r.x, .y = card_r.y, .w = card_r.w, .h = 54 }, face_col.alpha(0.28), ctx.col(.accent).alpha(0.06), 1, 0);
    d.border(dl, card_r, face_col.alpha(0.7), 18, 1.5);
    d.glow(dl, card_r, 18, face_col.alpha(0.28), 6);
    _ = comp.pill(ctx, dl, card_r.x + 18, card_r.y + 16, face_col, if (back) tr("VERSO · RESPOSTA", "BACK · ANSWER") else tr("FRENTE · PERGUNTA", "FRONT · QUESTION"), true);
    const main_t = if (back) tr("d.flip3d(dl, start, cx, cy, hw, θ)", "d.flip3d(dl, start, cx, cy, hw, θ)") else tr("Como girar qualquer widget em 3D?", "How to flip any widget in 3D?");
    const mf = if (back) ctx.mono.get(.regular) else font(ctx, .bold);
    const mfs: f32 = if (back) 15 else 18;
    const mtw = d.width(mf, mfs, main_t);
    d.text(dl, mf, mfs, card_r.x + (card_r.w - mtw) / 2, card_r.y + card_r.h * 0.48, ctx.col(.text), main_t);
    const sub_t = tr("Transformação de vértices em perspectiva — sem shader extra", "Perspective vertex transform — zero extra shaders");
    const stw = d.width(font(ctx, .regular), 12.5, sub_t);
    d.text(dl, font(ctx, .regular), 12.5, card_r.x + (card_r.w - stw) / 2, card_r.bottom() - 38, ctx.col(.muted), sub_t);
    Estado.mot_flip.apply(dl, vtx_card, card_r, ctx.now_ms);
    d.text(dl, ctx.mono.get(.regular), 11.5, c1.x + 20, c1.bottom() - 28, ctx.col(.faint), "lk.draw.flip3d + lk.draw.shade + lk.draw.softGlow + lk.toast.confetti");

    // 2) Top-Right: FFT Real de Áudio (`lk.audio_bands`) + Waveform (`lk.waveform`) + indicadores.
    const c2: d.Rect = .{ .x = c1.right() + gap, .y = top_y, .w = col_w, .h = row_h };
    cartao(ctx, c2);
    d.text(dl, font(ctx, .semibold), 12, c2.x + 20, c2.y + 16, ctx.col(.muted), tr("ESPECTRO FFT & FORMA DE ONDA · lk.audio_bands", "FFT SPECTRUM & WAVEFORM · lk.audio_bands"));

    // Gera sinal sintético multi-harmônico ao vivo e roda a FFT real de 1024 pontos!
    var samples: [lk.audio_bands.janela]f32 = undefined;
    const tsec: f32 = @as(f32, @floatFromInt(ctx.now_ms)) / 1000.0;
    const f1: f32 = 180 + 90 * @sin(tsec * 2.4);
    const f2: f32 = 720 + 260 * @cos(tsec * 1.7);
    const f3: f32 = 2400 + 800 * @sin(tsec * 3.1);
    for (&samples, 0..) |*s, i| {
        const x: f32 = @as(f32, @floatFromInt(i)) / 48000.0;
        s.* = 0.35 * @sin(std.math.tau * f1 * x) + 0.32 * @sin(std.math.tau * f2 * x) + 0.22 * @sin(std.math.tau * f3 * x);
    }
    var raw_bands: [lk.audio_bands.n]u8 = undefined;
    lk.audio_bands.calcular(&samples, 48000, &raw_bands);
    var disp_bands: [lk.audio_bands.n]u8 = undefined;
    for (raw_bands, 0..) |b, i| {
        const target = @as(f32, @floatFromInt(b)) / 255.0;
        Estado.mot_bands[i] = lk.audio_bands.suavizar(Estado.mot_bands[i], target, dt);
        disp_bands[i] = @intFromFloat(@round(std.math.clamp(Estado.mot_bands[i], 0, 1) * 255));
    }

    const eq_box: d.Rect = .{ .x = c2.x + 20, .y = c2.y + 46, .w = c2.w - 40, .h = 128 };
    d.rect(dl, eq_box, ctx.col(.bg).alpha(0.58), 10);
    d.border(dl, eq_box, ctx.col(.border), 10, 1);
    // Barras do espectro com cor variando da esquerda (graves) para a direita (agudos).
    const bn: f32 = @floatFromInt(lk.audio_bands.n);
    const bw = (eq_box.w - 28 - 5 * (bn - 1)) / bn;
    for (disp_bands, 0..) |v, i| {
        const fi: f32 = @floatFromInt(i);
        const frac = fi / (bn - 1);
        const h = @max(6, (@as(f32, @floatFromInt(v)) / 255.0) * (eq_box.h - 26));
        const bcol = ctx.col(.accent).mix(ctx.col(.online), frac);
        const br: d.Rect = .{ .x = eq_box.x + 14 + fi * (bw + 5), .y = eq_box.bottom() - 12 - h, .w = bw, .h = h };
        d.rect(dl, br, bcol, bw / 2);
    }

    // Player de waveform + tempo formatado por `lk.waveform.tempo`.
    const pl_r: d.Rect = .{ .x = c2.x + 20, .y = eq_box.bottom() + 14, .w = c2.w - 40, .h = 62 };
    d.rect(dl, pl_r, ctx.col(.elevated).alpha(0.7), 10);
    d.border(dl, pl_r, ctx.col(.border), 10, 1);
    d.circle(dl, pl_r.x + 28, pl_r.y + 31, 16, ctx.col(.accent));
    d.arrowHead(dl, pl_r.x + 34, pl_r.y + 31, 1, 0, 10, ctx.col(.accent_text));
    const wf_demo = [_]u8{ 40, 95, 160, 210, 180, 120, 240, 255, 190, 145, 220, 175, 110, 200, 230, 165, 130, 190, 215, 150, 100, 170, 135, 85, 60, 115, 185, 140, 90, 55 };
    const prog = @mod(@as(f32, @floatFromInt(ctx.now_ms)) / 6000.0, 1.0);
    lk.motion.waveformBars(dl, .{ .x = pl_r.x + 56, .y = pl_r.y + 14, .w = pl_r.w - 134, .h = 34 }, &wf_demo, prog, ctx.col(.accent), ctx.col(.faint).alpha(0.4), 3);
    var tb: [16]u8 = undefined;
    const tstr = lk.waveform.tempo(&tb, @intFromFloat(prog * 185_000));
    d.text(dl, ctx.mono.get(.regular), 12, pl_r.right() - 64, d.centerY(pl_r, 12), ctx.col(.muted), tstr);

    // Rodapé de c2: spinner + typingDots.
    const fy2 = c2.bottom() - 34;
    lk.motion.spinner(dl, c2.x + 32, fy2 + 8, 8, ctx.col(.accent), ctx.now_ms);
    d.text(dl, font(ctx, .medium), 12.5, c2.x + 48, fy2, ctx.col(.text), tr("Sincronizando", "Syncing"));
    lk.motion.typingDots(dl, c2.x + 190, fy2 + 8, ctx.col(.online), ctx.now_ms);
    d.text(dl, font(ctx, .medium), 12.5, c2.x + 216, fy2, ctx.col(.muted), tr("alguém está digitando", "someone is typing"));

    // 3) Bottom-Left: Skeletons pulsantes + Sparklines + TextField + SlidingTabs.
    const c3: d.Rect = .{ .x = pad, .y = c1.bottom() + gap, .w = col_w, .h = row_h };
    cartao(ctx, c3);
    d.text(dl, font(ctx, .semibold), 12, c3.x + 20, c3.y + 16, ctx.col(.muted), tr("SKELETONS, SPARKLINES & CONTROLES", "SKELETONS, SPARKLINES & CONTROLS"));

    _ = comp.textField(ctx, dl, lk.id("mtf", 0), .{ .x = c3.x + 20, .y = c3.y + 44, .w = 270, .h = 34 }, &Estado.mot_field, .{
        .hint = tr("Pesquisar eventos…", "Search events…"),
        .prefix = ">",
    });
    if (lk.motion.slidingTabs(ctx, dl, lk.id("mtabs", 0), .{ .x = c3.x + 302, .y = c3.y + 44, .w = c3.w - 322, .h = 34 }, &.{ "1h", "24h", "7d" }, Estado.mot_tab, &Estado.mot_tabs)) |i| {
        Estado.mot_tab = i;
    }

    // Dois skeleton cards pulsando.
    lk.motion.skeletonCard(ctx, dl, .{ .x = c3.x + 20, .y = c3.y + 94, .w = c3.w - 40, .h = 52 }, 0);
    lk.motion.skeletonCard(ctx, dl, .{ .x = c3.x + 20, .y = c3.y + 154, .w = c3.w - 40, .h = 52 }, 1);

    // Dois sparklines lado a lado no rodapé de c3.
    const sp_w = (c3.w - 54) / 2;
    const sp1: d.Rect = .{ .x = c3.x + 20, .y = c3.y + 220, .w = sp_w, .h = c3.bottom() - (c3.y + 236) };
    const sp2: d.Rect = .{ .x = sp1.right() + 14, .y = sp1.y, .w = sp_w, .h = sp1.h };
    d.rect(dl, sp1, ctx.col(.bg).alpha(0.55), 8);
    d.border(dl, sp1, ctx.col(.border), 8, 1);
    d.text(dl, font(ctx, .medium), 11, sp1.x + 10, sp1.y + 8, ctx.col(.muted), "CPU · 4.2%");
    lk.motion.sparkline(dl, .{ .x = sp1.x + 10, .y = sp1.y + 28, .w = sp1.w - 20, .h = sp1.h - 36 }, &.{ 8, 11, 9, 14, 12, 18, 15, 11, 9, 7, 8, 6 }, ctx.col(.accent), .{});

    d.rect(dl, sp2, ctx.col(.bg).alpha(0.55), 8);
    d.border(dl, sp2, ctx.col(.border), 8, 1);
    d.text(dl, font(ctx, .medium), 11, sp2.x + 10, sp2.y + 8, ctx.col(.muted), "FPS · 60 / idle 0");
    lk.motion.sparkline(dl, .{ .x = sp2.x + 10, .y = sp2.y + 28, .w = sp2.w - 20, .h = sp2.h - 36 }, &.{ 60, 60, 58, 60, 60, 45, 12, 0, 0, 60, 60, 60 }, ctx.col(.online), .{});

    // 4) Bottom-Right: Avatares + Pílulas + QR + ContextMenu aberto.
    const c4: d.Rect = .{ .x = c1.right() + gap, .y = c1.bottom() + gap, .w = col_w, .h = row_h };
    cartao(ctx, c4);
    d.text(dl, font(ctx, .semibold), 12, c4.x + 20, c4.y + 16, ctx.col(.muted), tr("AVATARES, PÍLULAS, QR & MENU DE CONTEXTO", "AVATARS, PILLS, QR & CONTEXT MENU"));

    const members = [_]struct { name: []const u8, role: []const u8, online: bool }{
        .{ .name = "Rsha Dev", .role = "Maintainer", .online = true },
        .{ .name = "Luna Synth", .role = "Themes", .online = true },
        .{ .name = "Kai Mesh", .role = "Network", .online = false },
    };
    var my = c4.y + 46;
    for (members) |m| {
        const mr: d.Rect = .{ .x = c4.x + 20, .y = my, .w = 274, .h = 48 };
        d.rect(dl, mr, ctx.col(.elevated).alpha(0.65), 10);
        d.border(dl, mr, ctx.col(.border).alpha(0.7), 10, 1);
        comp.avatar(ctx, dl, mr.x + 24, mr.y + 24, 16, m.name, !m.online);
        comp.statusDot(dl, mr.x + 35, mr.y + 35, 4.5, if (m.online) ctx.col(.online) else ctx.col(.idle), ctx.col(.elevated));
        d.text(dl, font(ctx, .semibold), 13, mr.x + 50, mr.y + 9, ctx.col(.text), m.name);
        d.text(dl, font(ctx, .regular), 11, mr.x + 50, mr.y + 27, ctx.col(.muted), m.role);
        const pw = comp.pillWidth(ctx, if (m.online) "Online" else "Idle", true);
        _ = comp.pill(ctx, dl, mr.right() - pw - 10, mr.y + 13, if (m.online) ctx.col(.online) else ctx.col(.idle), if (m.online) "Online" else "Idle", true);
        my += 56;
    }

    // QR compacto no canto inferior esquerdo de c4.
    if (Estado.gr_qr_ok) {
        d.qr(dl, &Estado.gr_qr, .{ .x = c4.x + 20, .y = my + 4, .w = 88, .h = 88 }, d.Rgba.hex(0x0d1117), d.Rgba.white, 8);
    }
    d.text(dl, font(ctx, .semibold), 13, c4.x + 120, my + 14, ctx.col(.text), "larperkit://v0.3.0");
    d.text(dl, font(ctx, .regular), 12, c4.x + 120, my + 36, ctx.col(.muted), tr("Menu de contexto aberto ao lado →", "Context menu open on the right →"));
    _ = comp.pill(ctx, dl, c4.x + 120, my + 62, ctx.col(.accent), "lk.tray · SDL3", true);

    // Menu de contexto flutuante aberto à direita de c4.
    const mitems = [_]lk.menu.Item{
        .{ .label = tr("Abrir detalhes", "Open details"), .shortcut = "Enter" },
        .{ .label = tr("Copiar convite", "Copy invite"), .shortcut = "Ctrl+C" },
        .{ .label = tr("Enviar para bandeja", "Minimize to tray"), .shortcut = "Ctrl+H" },
        .{ .divider = true },
        .{ .label = tr("Desconectar nó", "Disconnect node"), .danger = true },
    };
    _ = Estado.mot_menu.draw(ctx, lk.id("mot-cm", 0), &mitems);

    // Toasts + partículas de confete por cima de tudo.
    lk.toast.draw(&Estado.mot_toasts, ctx);
}

// --- Animação (GIF multi-cena: Grafo → Motion/3D Flip/FFT → Troca de temas ao vivo) ----

fn animacao(app: *App, dir: []const u8) !void {
    var n: usize = 0;
    var pb: [1024]u8 = undefined;

    // ATO 1: Grafo de forças nascendo, estabilizando e mouse passando nos nós (64 quadros).
    Estado.reset();
    Estado.tema = noite;
    app.now_ms = 0;
    app.cursor = true;
    app.down = false;
    buildGraph(app, 6);
    for (0..64) |k| {
        const fk: f32 = @floatFromInt(k);
        if (k < 24) {
            app.mouse = .{ 880 - fk * 18, 600 - fk * 9 };
        } else if (k < 44) {
            // Passa por cima do hub central (acende vizinhos e esmaece resto).
            app.mouse = .{ 448, 415 };
        } else {
            // Troca para curvas Bézier e tema Neon!
            if (k == 44) {
                Estado.gr_mode = 1;
                Estado.tema = neon;
            }
            app.mouse = .{ 448 + (fk - 44) * 9, 415 - (fk - 44) * 3 };
        }
        const path = try std.fmt.bufPrintSentinel(&pb, "{s}/f{d:0>4}.png", .{ dir, n }, 0);
        frame(app, cenaGrafo, path);
        n += 1;
    }

    // ATO 2: Giro 3D do cartão + FFT ao vivo + confete + menu de contexto (58 quadros).
    Estado.reset();
    Estado.tema = neon;
    app.now_ms = 0;
    app.cursor = false;
    app.mouse = .{ -1000, -1000 };
    if (!Estado.gr_qr_ok) {
        Estado.gr_qr = lk.qr.encode("larperkit://v0.3.0/demo") catch return;
        Estado.gr_qr_ok = true;
    }
    Estado.mot_flip = .{ .flipped = false, .flip_ms = -10_000, .dur_ms = 520 };
    Estado.mot_menu_open(0);
    for (0..58) |k| {
        if (k == 8) {
            Estado.mot_flip.flip(app.now_ms);
            const cols = [_]d.Rgba{ d.Rgba.hex(0x00f5a0), d.Rgba.hex(0x00d2ff), d.Rgba.hex(0xff3ea5), d.Rgba.hex(0xffb547) };
            Estado.mot_toasts.confetti(310, 260, &cols, 42, 1.0);
            Estado.mot_toasts.push(app.now_ms, .success, tr("Giro 3D + FFT + Confete", "3D Flip + FFT + Confetti"));
        }
        if (k == 32) Estado.mot_tab = 1;
        if (k == 44) Estado.mot_flip.flip(app.now_ms);
        const path = try std.fmt.bufPrintSentinel(&pb, "{s}/f{d:0>4}.png", .{ dir, n }, 0);
        frame(app, cenaMotion, path);
        n += 1;
    }

    // ATO 3: Troca de temas ao vivo nas Configurações com cursor e toasts (96 quadros).
    Estado.reset();
    Estado.tema = noite;
    app.now_ms = 0;
    app.cursor = true;
    defer app.cursor = false;
    const Passo = struct { x: f32, y: f32, down: bool, quadros: usize, toast: ?[]const u8 = null };

    for (0..3) |_| frame(app, configuracoes, null);
    const compacto = lk.qa.find("toggle:Compact mode") orelse lk.qa.find("toggle:Modo compacto") orelse return error.SemMarca;
    const papel_r = lk.qa.find("seg:Papel") orelse return error.SemMarca;
    const terminal_r = lk.qa.find("seg:Terminal") orelse return error.SemMarca;
    const neon_r = lk.qa.find("seg:Neon") orelse return error.SemMarca;
    const noite_r = lk.qa.find("seg:Noite") orelse return error.SemMarca;

    const passos = [_]Passo{
        .{ .x = 960, .y = 620, .down = false, .quadros = 1 },
        .{ .x = compacto.right() - 24, .y = compacto.y + 16, .down = false, .quadros = 10 },
        .{ .x = compacto.right() - 24, .y = compacto.y + 16, .down = true, .quadros = 2 },
        .{ .x = compacto.right() - 24, .y = compacto.y + 16, .down = false, .quadros = 8 },
        .{ .x = papel_r.x + papel_r.w / 2, .y = papel_r.y + papel_r.h / 2, .down = false, .quadros = 10 },
        .{ .x = papel_r.x + papel_r.w / 2, .y = papel_r.y + papel_r.h / 2, .down = true, .quadros = 2 },
        .{ .x = papel_r.x + papel_r.w / 2, .y = papel_r.y + papel_r.h / 2, .down = false, .quadros = 14, .toast = tr("Tema: Papel", "Theme: Paper") },
        .{ .x = terminal_r.x + terminal_r.w / 2, .y = terminal_r.y + terminal_r.h / 2, .down = false, .quadros = 8 },
        .{ .x = terminal_r.x + terminal_r.w / 2, .y = terminal_r.y + terminal_r.h / 2, .down = true, .quadros = 2 },
        .{ .x = terminal_r.x + terminal_r.w / 2, .y = terminal_r.y + terminal_r.h / 2, .down = false, .quadros = 14, .toast = tr("Tema: Terminal", "Theme: Terminal") },
        .{ .x = neon_r.x + neon_r.w / 2, .y = neon_r.y + neon_r.h / 2, .down = false, .quadros = 8 },
        .{ .x = neon_r.x + neon_r.w / 2, .y = neon_r.y + neon_r.h / 2, .down = true, .quadros = 2 },
        .{ .x = neon_r.x + neon_r.w / 2, .y = neon_r.y + neon_r.h / 2, .down = false, .quadros = 14, .toast = tr("Tema: Neon", "Theme: Neon") },
        .{ .x = noite_r.x + noite_r.w / 2, .y = noite_r.y + noite_r.h / 2, .down = false, .quadros = 8 },
        .{ .x = noite_r.x + noite_r.w / 2, .y = noite_r.y + noite_r.h / 2, .down = true, .quadros = 2 },
        .{ .x = noite_r.x + noite_r.w / 2, .y = noite_r.y + noite_r.h / 2, .down = false, .quadros = 14, .toast = tr("Tema: Noite", "Theme: Night") },
    };
    var from: [2]f32 = .{ passos[0].x, passos[0].y };
    for (passos) |p| {
        if (p.toast) |msg| Estado.settings_toasts.push(app.now_ms, .success, msg);
        for (0..p.quadros) |k| {
            const t = d.easeOut(@as(f32, @floatFromInt(k + 1)) / @as(f32, @floatFromInt(p.quadros)));
            app.mouse = .{ from[0] + (p.x - from[0]) * t, from[1] + (p.y - from[1]) * t };
            app.down = p.down;
            const path = try std.fmt.bufPrintSentinel(&pb, "{s}/f{d:0>4}.png", .{ dir, n }, 0);
            frame(app, configuracoes, path);
            n += 1;
        }
        from = .{ p.x, p.y };
    }
    std.log.info("{d} quadros em {s}", .{ n, dir });
}
