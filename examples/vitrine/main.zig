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
        for (0..36) |_| frame(&app, f.cena, null);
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
        ws_tabs = .{};
        dash_tabs = .{};
        studio_tabs = .{};
        neon_tabs = .{};
        grade_tabs = @splat(.{});
    }

    fn deinit(gpa: std.mem.Allocator) void {
        pal.deinit(gpa);
        syn_toks.deinit(gpa);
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

// --- Animação (GIF) ---------------------------------------------------------------------

fn animacao(app: *App, dir: []const u8) !void {
    Estado.reset();
    Estado.tema = noite;
    app.now_ms = 0;
    app.cursor = true;
    defer app.cursor = false;
    var n: usize = 0;
    var pb: [1024]u8 = undefined;
    const Passo = struct { x: f32, y: f32, down: bool, quadros: usize, toast: ?[]const u8 = null };

    for (0..3) |_| frame(app, configuracoes, null);
    const salvar = lk.qa.find("button:Save") orelse lk.qa.find("button:Salvar") orelse return error.SemMarca;
    const compacto = lk.qa.find("toggle:Compact mode") orelse lk.qa.find("toggle:Modo compacto") orelse return error.SemMarca;
    const texto = lk.qa.find("slider:Text size") orelse lk.qa.find("slider:Tamanho do texto") orelse return error.SemMarca;
    const papel_r = lk.qa.find("seg:Papel") orelse return error.SemMarca;
    const terminal_r = lk.qa.find("seg:Terminal") orelse return error.SemMarca;
    const neon_r = lk.qa.find("seg:Neon") orelse return error.SemMarca;
    const noite_r = lk.qa.find("seg:Noite") orelse return error.SemMarca;
    const knob_x = texto.x + 8 + (texto.w - 16) * (Estado.texto - 0.8) / 0.6;

    const passos = [_]Passo{
        .{ .x = 1180, .y = 740, .down = false, .quadros = 1 },
        .{ .x = salvar.x + salvar.w / 2, .y = salvar.y + salvar.h / 2, .down = false, .quadros = 16 },
        .{ .x = salvar.x + salvar.w / 2, .y = salvar.y + salvar.h / 2, .down = false, .quadros = 8 },
        .{ .x = compacto.right() - 24, .y = compacto.y + 16, .down = false, .quadros = 14 },
        .{ .x = compacto.right() - 24, .y = compacto.y + 16, .down = true, .quadros = 3 },
        .{ .x = compacto.right() - 24, .y = compacto.y + 16, .down = false, .quadros = 12 },
        .{ .x = knob_x, .y = texto.y + texto.h / 2, .down = false, .quadros = 12 },
        .{ .x = knob_x, .y = texto.y + texto.h / 2, .down = true, .quadros = 3 },
        .{ .x = knob_x + 110, .y = texto.y + texto.h / 2, .down = true, .quadros = 16 },
        .{ .x = knob_x + 110, .y = texto.y + texto.h / 2, .down = false, .quadros = 6 },
        .{ .x = papel_r.x + papel_r.w / 2, .y = papel_r.y + papel_r.h / 2, .down = false, .quadros = 14 },
        .{ .x = papel_r.x + papel_r.w / 2, .y = papel_r.y + papel_r.h / 2, .down = true, .quadros = 3 },
        .{ .x = papel_r.x + papel_r.w / 2, .y = papel_r.y + papel_r.h / 2, .down = false, .quadros = 18, .toast = tr("Tema: Papel", "Theme: Paper") },
        .{ .x = terminal_r.x + terminal_r.w / 2, .y = terminal_r.y + terminal_r.h / 2, .down = false, .quadros = 10 },
        .{ .x = terminal_r.x + terminal_r.w / 2, .y = terminal_r.y + terminal_r.h / 2, .down = true, .quadros = 3 },
        .{ .x = terminal_r.x + terminal_r.w / 2, .y = terminal_r.y + terminal_r.h / 2, .down = false, .quadros = 18, .toast = tr("Tema: Terminal", "Theme: Terminal") },
        .{ .x = neon_r.x + neon_r.w / 2, .y = neon_r.y + neon_r.h / 2, .down = false, .quadros = 10 },
        .{ .x = neon_r.x + neon_r.w / 2, .y = neon_r.y + neon_r.h / 2, .down = true, .quadros = 3 },
        .{ .x = neon_r.x + neon_r.w / 2, .y = neon_r.y + neon_r.h / 2, .down = false, .quadros = 18, .toast = tr("Tema: Neon", "Theme: Neon") },
        .{ .x = noite_r.x + noite_r.w / 2, .y = noite_r.y + noite_r.h / 2, .down = false, .quadros = 12 },
        .{ .x = noite_r.x + noite_r.w / 2, .y = noite_r.y + noite_r.h / 2, .down = true, .quadros = 3 },
        .{ .x = noite_r.x + noite_r.w / 2, .y = noite_r.y + noite_r.h / 2, .down = false, .quadros = 22, .toast = tr("Tema: Noite", "Theme: Night") },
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
