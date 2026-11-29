//! `zig build test-ui`: os componentes num ImGui de verdade, sem janela (nada abre na tela):
//! cada quadro passa pelo NewFrame e pelo Render do ImGui, com o mouse que o teste mexe.
const std = @import("std");
const lk = @import("larperkit");
const c = lk.c;
const d = lk.draw;
const comp = lk.components;
const testing = std.testing;

const Harness = struct {
    io: *c.ImGuiIO,
    family: d.Family,
    th: lk.theme.Theme,
    pressed: bool = false,

    fn init(theme_src: []const u8) !Harness {
        comp.register();
        _ = c.ImGui_CreateContext(null);
        const io = c.ImGui_GetIO();
        io.*.DisplaySize = .{ .x = 900, .y = 700 };
        io.*.DeltaTime = 1.0 / 60.0;
        io.*.IniFilename = null;
        // Sem renderer: o atlas das letras fica na memória e ninguém sobe textura.
        io.*.BackendFlags |= c.ImGuiBackendFlags_RendererHasTextures;
        const font = c.ImFontAtlas_AddFontDefault(io.*.Fonts, null);
        lk.qa.enable();
        lk.anim.dt = 1.0 / 60.0;
        return .{
            .io = io,
            .family = .{ .name = "padrão", .faces = .{ font, font, font, font, font } },
            .th = try lk.theme.load(testing.allocator, theme_src, null, null),
        };
    }

    fn deinit(h: *Harness) void {
        h.th.deinit();
        c.ImGui_DestroyContext(null);
    }

    fn mouse(h: *Harness, x: f32, y: f32, down: bool) void {
        c.ImGuiIO_AddMousePosEvent(h.io, x, y);
        if (down != h.pressed) c.ImGuiIO_AddMouseButtonEvent(h.io, 0, down);
        h.pressed = down;
    }

    /// Um quadro: `draw` desenha com o contexto pronto. Devolve se algo pediu outro quadro.
    fn frame(h: *Harness, draw: anytype) bool {
        lk.anim.active = false;
        lk.anim.next_wake_ms = std.math.maxInt(i64);
        lk.qa.beginFrame();
        c.ImGui_NewFrame();
        c.ImGui_SetNextWindowPos(.{ .x = 0, .y = 0 }, 0);
        c.ImGui_SetNextWindowSize(.{ .x = 900, .y = 700 }, 0);
        _ = c.ImGui_Begin("##teste", null, c.ImGuiWindowFlags_NoDecoration | c.ImGuiWindowFlags_NoBackground | c.ImGuiWindowFlags_NoMove);
        var ctx: d.Ctx = .{
            .th = &h.th,
            .ui = &h.family,
            .mono = &h.family,
            .dl = c.ImGui_GetWindowDrawList(),
            .fg = c.ImGui_GetForegroundDrawList(),
            .io = h.io,
            .mouse = h.io.*.MousePos,
            .now_ms = 0,
            .win = .{ .x = 0, .y = 0, .w = 900, .h = 700 },
        };
        draw.f(&ctx);
        c.ImGui_End();
        c.ImGui_Render();
        return lk.anim.active or lk.anim.next_wake_ms != std.math.maxInt(i64);
    }
};

const tema = "layout { spacer }";

/// A tela de teste: um de cada componente, e uma página com os de formulário.
const Tela = struct {
    var som = false;
    var volume: f32 = 0.5;
    var modo: usize = 0;
    var salvou: u32 = 0;
    var saiu: u32 = 0;
    var pg_toggle = true;
    var pg_seg: u8 = 1;
    var pg_slider: f32 = 0.25;

    fn f(ctx: *d.Ctx) void {
        const dl = ctx.dl;
        if (comp.button(ctx, dl, lk.ids.id("salvar", 0), .{ .x = 20, .y = 20, .w = comp.buttonWidth(ctx, "Salvar", .primary), .h = 36 }, "Salvar", .{})) salvou += 1;
        _ = comp.button(ctx, dl, lk.ids.id("cancelar", 0), .{ .x = 140, .y = 20, .w = comp.buttonWidth(ctx, "Cancelar", .soft), .h = 36 }, "Cancelar", .{ .kind = .soft });
        if (comp.button(ctx, dl, lk.ids.id("sair", 0), .{ .x = 280, .y = 24, .w = comp.buttonWidth(ctx, "Sair", .pill), .h = 28 }, "Sair", .{ .kind = .pill, .danger = true })) saiu += 1;
        _ = comp.toggle(ctx, dl, lk.ids.id("som", 0), .{ .x = 20, .y = 80, .w = 40, .h = 24 }, &som, .{ .label = "Som" });
        _ = comp.slider(ctx, dl, lk.ids.id("volume", 0), .{ .x = 100, .y = 88, .w = 200, .h = 8 }, &volume, 0, 1, .{ .label = "Volume" });
        if (comp.segmented(ctx, dl, lk.ids.id("modo", 0), .{ .x = 20, .y = 130, .w = 400, .h = 44 }, &.{ "A", "B", "C" }, modo, .{})) |i| modo = i;
        _ = comp.segmented(ctx, dl, lk.ids.id("ruido", 0), .{ .x = 20, .y = 190, .w = 400, .h = 42 }, &.{ "Desligado", "Ligado" }, 0, .{ .style = .plain, .tag = "ruido" });
        var p: comp.Page = .{ .ctx = ctx, .dl = dl, .x = 460, .y = 20, .w = 400, .scope = lk.ids.id("pagina", 0) };
        p.title("Página");
        p.toggle("Avisos", "Mostra um aviso quando algo muda.", &pg_toggle);
        p.slider("Brilho", &pg_slider, 0, 1, "{d:.0}%", 100);
        p.segmented(&.{ "Um", "Dois" }, &pg_seg);
        _ = p.button("Aplicar", false);
        p.sameLine();
        _ = p.buttonSoft("Voltar");
    }
};

test "parado, nenhum componente pede quadro" {
    var h = try Harness.init(tema);
    defer h.deinit();
    h.mouse(-1000, -1000, false);
    // O primeiro quadro guarda os valores; daí em diante, nada se mexe.
    for (0..3) |_| _ = h.frame(Tela);
    for (0..5) |_| try testing.expect(!h.frame(Tela));
}

test "cada clicável deixa a marca do QA" {
    var h = try Harness.init(tema);
    defer h.deinit();
    h.mouse(-1000, -1000, false);
    for (0..2) |_| _ = h.frame(Tela);
    const want = [_][]const u8{ "button:Salvar", "button:Cancelar", "button:Sair", "toggle:Som", "slider:Volume", "seg:A", "seg:B", "seg:C", "ruido:0", "ruido:1", "toggle:Avisos", "slider:Brilho", "seg:Um", "seg:Dois", "button:Aplicar", "button:Voltar" };
    for (want) |k| {
        if (lk.qa.find(k) == null) {
            std.debug.print("sem a marca {s}\n", .{k});
            return error.SemMarca;
        }
    }
    // Lado a lado depois de `sameLine`.
    const a = lk.qa.find("button:Aplicar").?;
    const v = lk.qa.find("button:Voltar").?;
    try testing.expectEqual(a.y, v.y);
    try testing.expect(v.x > a.right());
}

test "clique: o botão responde ao soltar, e o interruptor anima e depois para" {
    var h = try Harness.init(tema);
    defer h.deinit();
    h.mouse(-1000, -1000, false);
    for (0..2) |_| _ = h.frame(Tela);
    const r = lk.qa.find("button:Salvar").?;
    const antes = Tela.salvou;
    h.mouse(r.x + r.w / 2, r.y + r.h / 2, false);
    _ = h.frame(Tela);
    h.mouse(r.x + r.w / 2, r.y + r.h / 2, true);
    _ = h.frame(Tela);
    h.mouse(r.x + r.w / 2, r.y + r.h / 2, false);
    _ = h.frame(Tela);
    try testing.expectEqual(antes + 1, Tela.salvou);

    const t = lk.qa.find("toggle:Som").?;
    const som = Tela.som;
    h.mouse(t.x + 10, t.y + 10, false);
    _ = h.frame(Tela);
    h.mouse(t.x + 10, t.y + 10, true);
    _ = h.frame(Tela);
    h.mouse(t.x + 10, t.y + 10, false);
    _ = h.frame(Tela);
    h.mouse(-1000, -1000, false);
    try testing.expect(Tela.som != som);
    // Mexendo, pede quadro; em menos de um segundo chega e para.
    var parou = false;
    for (0..60) |_| {
        if (!h.frame(Tela)) {
            parou = true;
            break;
        }
    }
    try testing.expect(parou);
}

test "as partes do tema mudam os componentes por estado" {
    var h = try Harness.init(
        \\parts {
        \\    part "button:hover" bg="#ff0000" radius=2
        \\    part "toggle.knob:on" color="@accent"
        \\    part "segment:selected" border="#00ff00" border-width=3
        \\}
        \\layout { spacer }
    );
    defer h.deinit();
    const P = comp.P;
    try testing.expect(P.get(h.th.parts, .button, .{ .hover = true }).bg != null);
    try testing.expectEqual(@as(?f32, 2), P.get(h.th.parts, .button, .{ .hover = true }).radius);
    try testing.expect(P.get(h.th.parts, .button, .{}).bg == null);
    try testing.expect(P.get(h.th.parts, .toggle_knob, .{ .on = true }).color != null);
    try testing.expectEqual(@as(f32, 3), P.get(h.th.parts, .segment, .{ .selected = true }).border_width);
    // E desenha com elas sem tropeçar.
    h.mouse(-1000, -1000, false);
    for (0..2) |_| _ = h.frame(Tela);
}

/// Uma dica sempre visível sobre `alvo`, numa janela de largura `w`.
const Dica = struct {
    var w: f32 = 900;
    var alvo: d.Rect = .{ .x = 400, .y = 300, .w = 24, .h = 24 };
    var label: []const u8 = "";
    var linhas: usize = 0;
    var pedacos: [3][]const u8 = undefined;
    var quebra_de: []const u8 = "";
    var quebra_em: f32 = 0;

    fn f(ctx: *d.Ctx) void {
        ctx.win.w = w;
        d.tip(ctx, alvo, label, true);
        if (quebra_de.len > 0) linhas = d.breakLines(ctx.ui.get(.semibold), 13, quebra_de, quebra_em, &pedacos);
    }

    /// Dois quadros (o QA lê as marcas do anterior) e o retângulo da dica.
    fn rect(h: *Harness) !d.Rect {
        for (0..2) |_| _ = h.frame(Dica);
        return lk.qa.find("tip") orelse error.SemDica;
    }

    fn quebra(h: *Harness, s: []const u8, max_w: f32) []const []const u8 {
        quebra_de = s;
        quebra_em = max_w;
        _ = h.frame(Dica);
        quebra_de = "";
        return pedacos[0..linhas];
    }
};

test "a dica cabe na janela: quebra em linhas e não derruba o app numa janela menor que ela" {
    var h = try Harness.init(tema);
    defer h.deinit();
    h.mouse(-1000, -1000, false);
    const font = h.family.get(.semibold);

    // Curta: o retângulo de sempre, centrado 8 acima do botão.
    Dica.w = 900;
    Dica.label = "Copiar";
    var r = try Dica.rect(&h);
    const tw = d.width(font, 13, "Copiar");
    try testing.expectEqual(@as(f32, 26), r.h);
    try testing.expectEqual(tw + 20, r.w);
    try testing.expectEqual(Dica.alvo.y - 34, r.y);
    try testing.expectEqual(Dica.alvo.x + Dica.alvo.w / 2 - r.w / 2, r.x);

    // Longa numa janela estreita, com o botão encostado na direita: várias linhas, dentro.
    Dica.w = 200;
    Dica.alvo.x = 170;
    Dica.label = "Rede virtual desligada: ligue o adaptador nas configurações para ver os outros computadores";
    r = try Dica.rect(&h);
    try testing.expect(r.h > 26);
    try testing.expect(r.x >= 4 and r.right() <= Dica.w - 4);

    // Janela menor que qualquer dica: a borda da esquerda ganha, sem o panic do clamp.
    Dica.w = 20;
    r = try Dica.rect(&h);
    try testing.expectEqual(@as(f32, 4), r.x);
}

test "breakLines: espaços, \\n, palavra que não cabe e o limite de linhas" {
    var h = try Harness.init(tema);
    defer h.deinit();
    h.mouse(-1000, -1000, false);
    Dica.w = 900;
    Dica.label = "";
    const font = h.family.get(.semibold);
    const eq = testing.expectEqualDeep;

    try eq(@as([]const []const u8, &.{"um  dois"}), Dica.quebra(&h, "  um  dois ", 1000));
    try eq(@as([]const []const u8, &.{ "um", "dois" }), Dica.quebra(&h, "um dois", d.width(font, 13, "um dois") - 1));
    try eq(@as([]const []const u8, &.{ "um", "dois" }), Dica.quebra(&h, "um\ndois", 1000));
    // A palavra que sozinha não cabe fica numa linha só dela.
    try eq(@as([]const []const u8, &.{ "a", "enormeenormeenorme", "b" }), Dica.quebra(&h, "a enormeenormeenorme b", d.width(font, 13, "a b")));
    // Três linhas no máximo: o resto vai na última.
    try eq(@as([]const []const u8, &.{ "a", "b", "c d e" }), Dica.quebra(&h, "a b c d e", 1));
    try eq(@as([]const []const u8, &.{""}), Dica.quebra(&h, "   ", 100));
}

/// Um cartão de vidro (fundo translúcido) com sombra projetada. Guarda os triângulos que a
/// sombra pôs na lista de desenho, para ver onde ela pinta.
const Sombra = struct {
    var ren: ?*c.SDL_Renderer = null;
    var box: lk.fx.Box = .{};
    const card: d.Rect = .{ .x = 100, .y = 100, .w = 160, .h = 90 };
    var radius: f32 = 0;
    var tris: [1024][3]c.ImVec2 = undefined;
    var n: usize = 0;

    fn semTokens(_: []const u8) ?u8 {
        return null;
    }

    fn f(ctx: *d.Ctx) void {
        ctx.renderer = ren;
        const dl = ctx.dl;
        const antes: usize = @intCast(dl.*.IdxBuffer.Size);
        lk.ui_fx.dropShadow(ctx, dl, &box, card, radius);
        const idx = dl.*.IdxBuffer.Data;
        const vtx = dl.*.VtxBuffer.Data;
        const off = dl.*._CmdHeader.VtxOffset;
        n = 0;
        var i = antes;
        while (i + 3 <= @as(usize, @intCast(dl.*.IdxBuffer.Size)) and n < tris.len) : (i += 3) {
            var t: [3]c.ImVec2 = undefined;
            var pinta = false;
            for (0..3) |j| {
                const v = vtx[off + idx[i + j]];
                t[j] = v.pos;
                if (v.col >> 24 != 0) pinta = true;
            }
            if (!pinta) continue;
            tris[n] = t;
            n += 1;
        }
    }

    /// Distância de `p` até a borda do cartão arredondado (negativa dentro dele).
    fn borda(p: c.ImVec2) f32 {
        const hw = card.w / 2 - radius;
        const hh = card.h / 2 - radius;
        const qx = @abs(p.x - (card.x + card.w / 2)) - hw;
        const qy = @abs(p.y - (card.y + card.h / 2)) - hh;
        return std.math.hypot(@max(qx, 0), @max(qy, 0)) + @min(@max(qx, qy), 0) - radius;
    }

    fn lado(a: c.ImVec2, b: c.ImVec2, p: c.ImVec2) f32 {
        return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x);
    }

    fn cobre(p: c.ImVec2) bool {
        for (tris[0..n]) |t| {
            const area = lado(t[0], t[1], t[2]);
            if (@abs(area) < 1e-4) continue;
            const s = std.math.sign(area);
            if (lado(t[0], t[1], p) * s >= -1e-3 and lado(t[1], t[2], p) * s >= -1e-3 and lado(t[2], t[0], p) * s >= -1e-3) return true;
        }
        return false;
    }
};

test "sombra projetada no vidro: nada entra no cartão, e em volta dele não sobra buraco" {
    var h = try Harness.init(tema);
    defer h.deinit();
    h.mouse(-1000, -1000, false);
    // Um renderer de software numa superfície na memória, só para as texturas da sombra.
    const surf = c.SDL_CreateSurface(64, 64, c.SDL_PIXELFORMAT_RGBA32) orelse return error.SemSuperficie;
    defer c.SDL_DestroySurface(surf);
    Sombra.ren = c.SDL_CreateSoftwareRenderer(surf) orelse return error.SemRenderer;
    defer {
        lk.ui_fx.dropAll();
        c.SDL_DestroyRenderer(Sombra.ren);
        Sombra.ren = null;
    }
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var pal: [16]lk.color.Rgba = @splat(lk.color.Rgba.black);
    Sombra.box = .{ .drop_shadow = try lk.color.compile(arena.allocator(), "alpha(black, 0.5)", &pal, Sombra.semTokens) };
    const blur = Sombra.box.drop_shadow_size;
    const dy = Sombra.box.drop_shadow_y;
    const r = Sombra.card;
    // Raio menor que o deslocamento (sobra uma faixa cheia embaixo do cartão) e maior.
    for ([_]f32{ 6, 14 }) |rad| {
        Sombra.radius = rad;
        _ = h.frame(Sombra);
        try testing.expect(Sombra.n > 0);
        // Meio pixel de passo na caixa inteira da sombra, fora das emendas exatas.
        var y = r.y + dy - blur + 0.25;
        while (y < r.bottom() + dy + blur) : (y += 0.5) {
            var x = r.x - blur + 0.25;
            while (x < r.right() + blur) : (x += 0.5) {
                const p: c.ImVec2 = .{ .x = x, .y = y };
                const b = Sombra.borda(p);
                if (b < -1 and Sombra.cobre(p)) {
                    std.debug.print("raio {d}: sombra dentro do cartão em ({d}, {d})\n", .{ rad, x, y });
                    return error.SombraNoVidro;
                }
                if (b > 1 and !Sombra.cobre(p)) {
                    std.debug.print("raio {d}: buraco na sombra em ({d}, {d})\n", .{ rad, x, y });
                    return error.BuracoNaSombra;
                }
            }
        }
    }
}

test "ids de páginas diferentes não se cruzam" {
    var a: comp.Page = undefined;
    a.scope = lk.ids.id("pagina", 0);
    a.ids = 0;
    var b = a;
    b.scope = lk.ids.id("pagina", 1);
    for (0..50) |_| try testing.expect(a.id() != b.id());
}

test "o laço da janela dorme parado e acorda com wake de outra thread" {
    // Sem janela na tela: o driver offscreen da SDL desenha na memória.
    _ = c.SDL_SetHint(c.SDL_HINT_VIDEO_DRIVER, "offscreen");
    comp.register();
    var th = try lk.theme.load(testing.allocator, tema, null, null);
    defer th.deinit();
    const S = struct {
        var acordou: std.atomic.Value(i32) = .init(0);
        var sair: std.atomic.Value(bool) = .init(false);
        var quadros: std.atomic.Value(u32) = .init(0);
        var parado: u32 = 0;
        fn onWake(code: i32) void {
            _ = acordou.fetchAdd(code, .monotonic);
        }
        fn quit() bool {
            return sair.load(.acquire);
        }
        fn draw(_: void, ctx: *d.Ctx) void {
            _ = quadros.fetchAdd(1, .monotonic);
            Tela.f(ctx);
        }
        // Espera a janela abrir e assentar (no wine leva mais de meio segundo), conta os
        // quadros de meio segundo parado, acorda com um wake, e sai.
        fn outra() void {
            var n: u32 = 0;
            while (quadros.load(.monotonic) < 3 and n < 1000) : (n += 1) c.SDL_Delay(10);
            c.SDL_Delay(100);
            const inicio = quadros.load(.monotonic);
            c.SDL_Delay(500);
            parado = quadros.load(.monotonic) - inicio;
            lk.window.wake(5);
            c.SDL_Delay(300);
            sair.store(true, .release);
            lk.window.wake(0);
        }
    };
    const t = try std.Thread.spawn(.{}, S.outra, .{});
    try lk.window.run(.{ .title = "teste", .width = 900, .height = 700, .theme = &th, .on_wake = S.onWake, .should_quit = S.quit }, {}, S.draw);
    t.join();
    try testing.expectEqual(@as(i32, 5), S.acordou.load(.acquire));
    // Meio segundo parado: nenhum quadro (a 60 por segundo seriam uns 30).
    if (S.parado > 1) {
        std.debug.print("{d} quadros em meio segundo parado\n", .{S.parado});
        return error.DesenhouParado;
    }
}

test "novos componentes: parados não pedem quadro e respondem a interação" {
    var h = try Harness.init(tema);
    defer h.deinit();
    h.mouse(-1000, -1000, false);

    const S = struct {
        var toasts: lk.toast.State = .{};
        var pal: lk.palette.State = .{};
        var dlg: lk.dialog.State = .{};
        var tab_st: lk.tabs.State = .{};
        var res_st: lk.resize.State = .{};
        var cp_st: lk.color_picker.State = .{};
        var col: lk.color.Rgba = lk.color.Rgba.hex(0x9d7bff);
        var split_w: i16 = 0;
        var active_tab: usize = 0;
        var chosen_pal: ?usize = null;
        var dlg_res: lk.dialog.Result = .pending;
        var tab_res: lk.tabs.Result = .{};
        var now: i64 = 0;

        const pal_items = [_]lk.palette.Item{
            .{ .label = "Abrir configurações", .detail = "Ctrl+,", .is_shortcut = true },
            .{ .label = "Trocar tema", .detail = "Tema" },
        };
        const tab_items = [_]lk.tabs.Tab{
            .{ .uid = 1, .label = "Principal" },
            .{ .uid = 2, .label = "Notas", .dirty = true },
        };

        fn f(ctx: *d.Ctx) void {
            ctx.now_ms = now;
            tab_res = lk.tabs.draw(&tab_st, ctx, ctx.dl, .{ .x = 20, .y = 10, .w = 400, .h = 34 }, &tab_items, active_tab, .{});
            if (tab_res.selected) |i| active_tab = i;
            _ = lk.color_picker.draw(&cp_st, ctx, ctx.dl, lk.id("cp", 0), .{ .x = 20, .y = 60, .w = 220, .h = lk.color_picker.preferredHeight(220, .{}) }, &col, .{});
            res_st.add(.{ .name = "##resize:side", .x = 280, .y = 60, .h = 200, .value = &split_w, .shown = split_w });
            _ = res_st.submit(ctx, pal.open or dlg.isOpen());
            if (lk.palette.draw(&pal, testing.allocator, ctx, &pal_items, .{})) |idx| chosen_pal = idx;
            dlg_res = lk.dialog.draw(&dlg, testing.allocator, ctx);
            lk.toast.draw(&toasts, ctx);
        }
    };
    defer S.pal.deinit(testing.allocator);
    defer S.dlg.deinit(testing.allocator);

    // Assenta e fica parado sem pedir quadros.
    for (0..3) |_| _ = h.frame(S);
    for (0..5) |_| try testing.expect(!h.frame(S));

    // Marcas de QA presentes para abas, color picker e resize.
    try testing.expect(lk.qa.find("tab:Principal") != null);
    try testing.expect(lk.qa.find("tab:Notas") != null);
    try testing.expect(lk.qa.find("color-picker:sv") != null);
    try testing.expect(lk.qa.find("resize:side") != null);

    // Clicar na segunda aba troca `active_tab`.
    const t2 = lk.qa.find("tab:Notas").?;
    h.mouse(t2.x + 10, t2.y + t2.h / 2, false);
    _ = h.frame(S);
    h.mouse(t2.x + 10, t2.y + t2.h / 2, true);
    _ = h.frame(S);
    h.mouse(t2.x + 10, t2.y + t2.h / 2, false);
    _ = h.frame(S);
    try testing.expectEqual(@as(usize, 1), S.active_tab);

    // Toast pede quadro enquanto vivo e para de pedir depois de vencer.
    S.toasts.push(0, .success, "Salvo");
    try testing.expect(h.frame(S));
    try testing.expect(h.frame(S));
    try testing.expect(lk.qa.find("toast:Salvo") != null);
    S.now = 5000;
    for (0..3) |_| _ = h.frame(S);
    h.mouse(-1000, -1000, false);
    for (0..30) |_| _ = h.frame(S);
    try testing.expect(!h.frame(S));

    // Paleta abre, mostra itens e escolhe o primeiro com clique.
    S.pal.openWith(S.now, "");
    for (0..2) |_| _ = h.frame(S);
    const pi = lk.qa.find("palette-item:Abrir configurações").?;
    h.mouse(pi.x + 20, pi.y + pi.h / 2, false);
    _ = h.frame(S);
    h.mouse(pi.x + 20, pi.y + pi.h / 2, true);
    _ = h.frame(S);
    h.mouse(pi.x + 20, pi.y + pi.h / 2, false);
    _ = h.frame(S);
    try testing.expectEqual(@as(?usize, 0), S.chosen_pal);
    try testing.expect(!S.pal.open);

    // Diálogo de confirmação responde ao clique em Confirmar.
    S.dlg.openConfirm(S.now, .{ .title = "Apagar?", .message = "Essa ação não tem volta.", .ok_label = "Sim" });
    for (0..2) |_| _ = h.frame(S);
    const okb = lk.qa.find("button:Sim").?;
    h.mouse(okb.x + okb.w / 2, okb.y + okb.h / 2, false);
    _ = h.frame(S);
    h.mouse(okb.x + okb.w / 2, okb.y + okb.h / 2, true);
    _ = h.frame(S);
    h.mouse(okb.x + okb.w / 2, okb.y + okb.h / 2, false);
    _ = h.frame(S);
    try testing.expectEqual(lk.dialog.Result.confirmed, S.dlg_res);
    try testing.expect(!S.dlg.isOpen());
}

test "images.fromMemory decodifica PNG gerado por lk.png.encode" {
    const surf = c.SDL_CreateSurface(16, 16, c.SDL_PIXELFORMAT_RGBA32) orelse return error.SemSuperficie;
    defer c.SDL_DestroySurface(surf);
    const ren = c.SDL_CreateSoftwareRenderer(surf) orelse return error.SemRenderer;
    defer c.SDL_DestroyRenderer(ren);

    var px: [8 * 6 * 4]u8 = undefined;
    for (0..8 * 6) |i| px[i * 4 ..][0..4].* = .{ 0x20, 0x80, 0xf0, 0xff };
    const encoded = try lk.png.encode(testing.allocator, &px, 8, 6, 8 * 4);
    defer testing.allocator.free(encoded);
    const img = lk.images.Cache.fromMemory(ren, encoded) orelse return error.SemImagem;
    defer c.SDL_DestroyTexture(img.tex.?);
    try testing.expectEqual(@as(f32, 8), img.w);
    try testing.expectEqual(@as(f32, 6), img.h);
}

test "grafo de forças, motion, flip 3D, sheet, slidingTabs, dropdown, menu, QR e widgets ociosos" {
    var h = try Harness.init(tema);
    defer h.deinit();
    h.mouse(-1000, -1000, false);

    const qr_code = try lk.qr.encode("https://github.com/RshaCuDeVidro/LarperKit");

    const S = struct {
        var now: i64 = 1000;
        var gr: lk.graph.State = .{};
        var flip: lk.motion.FlipCard = .{};
        var sheet: lk.motion.Sheet = .{};
        var stabs: lk.motion.SlidingTabsState = .{};
        var stab_sel: usize = 0;
        var ctx_menu: lk.menu.ContextMenu = .{};
        var menu_picked: ?usize = null;
        var dd_picked: ?usize = null;
        var tf_buf: [64]u8 = @splat(0);
        var qr_val: lk.qr.Qr = undefined;
        var show_spin: bool = false;

        fn nodeStyle(_: ?*anyopaque, ctx: *const d.Ctx, idx: usize, _: lk.graph.Node) lk.graph.NodeStyle {
            const labels = [_][]const u8{ "Hub", "Alpha", "Beta", "Orphan" };
            return .{
                .label = labels[idx % labels.len],
                .accent_ring = idx == 0,
                .color = if (idx == 0) ctx.col(.accent) else ctx.col(.online),
            };
        }

        fn f(ctx: *d.Ctx) void {
            ctx.now_ms = now;
            lk.anim.now_ms = now;
            const dl = ctx.dl;

            // Grafo de forças.
            _ = lk.graph.draw(&gr, ctx, lk.id("g", 0), .{ .x = 20, .y = 20, .w = 340, .h = 220 }, .{
                .node_style = nodeStyle,
            });

            // Cartão 3D + glow + shade.
            const cr: d.Rect = .{ .x = 380, .y = 20, .w = 180, .h = 100 };
            const s0 = dl.*.VtxBuffer.Size;
            d.rect(dl, cr, ctx.col(.elevated), 12);
            d.shade(dl, s0, cr, ctx.col(.elevated), ctx.col(.surface), 1, 1);
            d.glow(dl, cr, 12, ctx.col(.accent).alpha(0.3), 4);
            d.softGlow(dl, cr.x + 30, cr.y + 30, 24, ctx.col(.accent).alpha(0.15));
            flip.apply(dl, s0, cr, ctx.now_ms);

            // Sparkline + waveform + QR.
            const vals = [_]f32{ 12, 18, 15, 29, 24, 38, 34 };
            lk.motion.sparkline(dl, .{ .x = 380, .y = 140, .w = 180, .h = 44 }, &vals, ctx.col(.accent), .{});
            const bars = [_]u8{ 40, 120, 210, 180, 90, 255, 160, 70 };
            lk.motion.waveformBars(dl, .{ .x = 380, .y = 196, .w = 180, .h = 36 }, &bars, 0.5, ctx.col(.accent), ctx.col(.faint), 3);
            d.qr(dl, &qr_val, .{ .x = 580, .y = 20, .w = 110, .h = 110 }, d.Rgba.black, d.Rgba.white, 8);

            // Widgets novos: pílula, avatar, statusDot, textField, slidingTabs.
            _ = comp.pill(ctx, dl, 580, 142, ctx.col(.online), "Online", true);
            comp.avatar(ctx, dl, 600, 186, 16, "Rsha Kit", false);
            comp.statusDot(dl, 612, 198, 4.5, ctx.col(.online), ctx.col(.bg));
            _ = comp.textField(ctx, dl, lk.id("tf", 0), .{ .x = 20, .y = 260, .w = 240, .h = 36 }, &tf_buf, .{
                .hint = "Buscar",
                .prefix = ">",
            });
            if (lk.motion.slidingTabs(ctx, dl, lk.id("st", 0), .{ .x = 280, .y = 260, .w = 260, .h = 36 }, &.{ "Um", "Dois" }, stab_sel, &stabs)) |i| stab_sel = i;

            // Indicadores animados só quando ativos.
            if (show_spin) {
                lk.motion.spinner(dl, 740, 50, 10, ctx.col(.accent), ctx.now_ms);
                lk.motion.typingDots(dl, 720, 80, ctx.col(.muted), ctx.now_ms);
                lk.motion.skeletonCard(ctx, dl, .{ .x = 710, .y = 100, .w = 170, .h = 48 }, 0);
            }

            // Dropdown + menu de contexto + bottom sheet.
            const anchor: d.Rect = .{ .x = 20, .y = 320, .w = 140, .h = 32 };
            if (lk.dropdown.begin(ctx, lk.id("dd", 0), anchor, 160, 60)) |dd_val| {
                var dd = dd_val;
                defer dd.end();
                if (dd.row(30, false).hit.clicked) {
                    dd_picked = 0;
                    lk.dropdown.close();
                }
                if (dd.row(30, true).hit.clicked) {
                    dd_picked = 1;
                    lk.dropdown.close();
                }
            }
            const mitems = [_]lk.menu.Item{
                .{ .label = "Copiar", .shortcut = "Ctrl+C" },
                .{ .divider = true },
                .{ .label = "Remover", .danger = true },
            };
            if (ctx_menu.draw(ctx, lk.id("cm", 0), &mitems)) |idx| menu_picked = idx;
            if (sheet.begin(ctx, lk.id("sh", 0), 200)) |sh| {
                d.text(sh.dl, ctx.ui.get(.semibold), 14, sh.body.x, sh.body.y, ctx.col(.text), "Detalhe");
            }
        }
    };
    S.qr_val = qr_code;
    defer S.gr.deinit(testing.allocator);

    const a = try S.gr.sim.addNode(testing.allocator, .{ .key = 1, .pinned = true, .radius_scale = 1.4 });
    const b = try S.gr.sim.addNode(testing.allocator, .{ .key = 2, .x = 30, .y = 10 });
    const c_n = try S.gr.sim.addNode(testing.allocator, .{ .key = 3, .x = -25, .y = 20 });
    _ = try S.gr.sim.addNode(testing.allocator, .{ .key = 4 });
    try S.gr.sim.addEdge(testing.allocator, a, b, 0);
    try S.gr.sim.addEdge(testing.allocator, a, c_n, 70);

    // Simula até estabilizar: depois disso, o grafo + widgets dormem sem pedir quadro!
    var settled = false;
    for (0..400) |_| {
        S.now += 16;
        if (!h.frame(S)) {
            settled = true;
            break;
        }
    }
    try testing.expect(settled);
    try testing.expect(lk.qa.find("graph-center") != null);
    try testing.expect(lk.qa.find("field:Buscar") != null);
    try testing.expect(lk.qa.find("stab:Dois") != null);

    // SlidingTabs troca no clique.
    const st2 = lk.qa.find("stab:Dois").?;
    h.mouse(st2.x + 10, st2.y + 10, false);
    _ = h.frame(S);
    h.mouse(st2.x + 10, st2.y + 10, true);
    _ = h.frame(S);
    h.mouse(st2.x + 10, st2.y + 10, false);
    _ = h.frame(S);
    try testing.expectEqual(@as(usize, 1), S.stab_sel);

    // FlipCard gira e depois assenta.
    S.flip.flip(S.now);
    S.now += 100;
    try testing.expect(h.frame(S));
    S.now += 500;
    h.mouse(-1000, -1000, false);
    for (0..40) |_| _ = h.frame(S);
    try testing.expect(!h.frame(S));

    // Indicadores animados pedem redesenho quando visíveis.
    S.show_spin = true;
    try testing.expect(h.frame(S));
    S.show_spin = false;

    // ContextMenu abre e responde ao clique num item.
    S.ctx_menu.open(100, 100, S.now);
    S.now += 200;
    for (0..2) |_| _ = h.frame(S);
    const mi = lk.qa.find("menu:Copiar").?;
    h.mouse(mi.x + 15, mi.y + 10, false);
    _ = h.frame(S);
    h.mouse(mi.x + 15, mi.y + 10, true);
    _ = h.frame(S);
    h.mouse(mi.x + 15, mi.y + 10, false);
    _ = h.frame(S);
    try testing.expectEqual(@as(?usize, 0), S.menu_picked);
    try testing.expect(!S.ctx_menu.visible);

    // Dropdown abre, marca QA e fecha.
    lk.dropdown.open(lk.id("dd", 0));
    for (0..2) |_| _ = h.frame(S);
    try testing.expect(lk.qa.find("dropdown") != null);
    lk.dropdown.close();

    // Sheet abre, marca QA e fecha.
    S.sheet.show();
    for (0..25) |_| _ = h.frame(S);
    try testing.expect(lk.qa.find("sheet") != null);
    S.sheet.close();
    for (0..40) |_| _ = h.frame(S);
    try testing.expect(!h.frame(S));

    // Bandeja sem SDL_Init devolve null sem quebrar.
    try testing.expect(lk.tray.Tray.create(.{ .tooltip = "Teste" }) == null);
}
