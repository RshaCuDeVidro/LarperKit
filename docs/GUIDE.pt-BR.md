# Guia do LarperKit

[English](GUIDE.md) · [Referência da API](API.md) · [Exemplos](../EXAMPLES.pt-BR.md)

O LarperKit é um toolkit nativo em Zig + SDL3 + Dear ImGui guiado por duas ideias:
1. **Dormir quando nada muda** — parado, `lk.window.run` dorme em `SDL_WaitEvent` com 0% de CPU.
2. **Temas em KDL** — cores, métricas, fundos procedurais e partes de componentes por estado vivem em arquivos `.kdl` validados por esquema.

---

## 1. App mínimo

```zig
const std = @import("std");
const lk = @import("larperkit");
const d = lk.draw;
const comp = lk.components;

const Estado = struct {
    ativo: bool = true,
    volume: f32 = 0.7,
    toasts: lk.toast.State = .{},
};

pub fn main() !void {
    const gpa = std.heap.c_allocator;
    lk.app.name = "MeuApp";
    comp.register();

    var th = try lk.theme.load(gpa, "colors { bg \"#0d1117\" accent \"#7c6cff\" }\nlayout { spacer }", null, null);
    defer th.deinit();

    var st: Estado = .{};
    try lk.window.run(.{ .title = "MeuApp", .theme = &th }, &st, desenha);
}

fn desenha(st: *Estado, ctx: *d.Ctx) void {
    d.rect(ctx.dl, ctx.win, ctx.col(.bg), 0);
    var page: comp.Page = .{ .ctx = ctx, .dl = ctx.dl, .x = 40, .y = 32, .w = 420, .scope = lk.id("main", 0) };
    page.title("Configurações");
    page.toggle("Notificações", "Mostra alertas na tela.", &st.ativo);
    page.slider("Volume", &st.volume, 0, 1, "{d:.0}%", 100);
    if (page.button("Salvar", false)) st.toasts.push(ctx.now_ms, .success, "Salvo!");
    lk.toast.draw(&st.toasts, ctx);
}
```

Para acordar a janela de outra thread (rede, arquivos), chame `lk.window.wake(codigo)`.

---

## 2. Animações que dormem quando assentam

| Primitiva | Uso | Dorme parado? |
| --- | --- | --- |
| `lk.anim.to(id, alvo, vel)` | Hover, toggle, opacidade | Sim (encerra abaixo de `0.01`) |
| `lk.motion.Spring` | Mola física amortecida | Sim (`vel` e distância `< eps`) |
| `lk.motion.FlipCard` | Giro 3D em perspectiva (frente/verso) | Sim (após `dur_ms`) |
| `lk.motion.stagger` / `enterPopup` | Entrada em cascata e popups | Sim (quando `k >= 1`) |
| `lk.motion.Sheet` | Folha deslizante de baixo | Sim (fechada ou aberta) |
| `lk.motion.spinner` / `typingDots` / `skeletonCard` | Indicadores de carregamento | Taxa reduzida via `anim.every` |

Ligando `lk.anim.instant = true` ("reduzir movimento"), todas as animações vão direto ao alvo.

---

## 3. Grafo de Forças e Câmera 2D

`lk.graph_sim` executa a simulação pura de forças (repulsão por massa, colisão, molas com comprimento por aresta, anel em espiral de girassol para órfãos e esfriamento `alpha`). `lk.graph.draw` desenha com grade adaptativa, zoom ancorado no cursor (`lk.camera`), arrasto de nós, destaque de vizinhos, arestas curvas/tracejadas/com pulso e rótulos por prioridade sem encavalar.

```zig
var g: lk.graph.State = .{};
defer g.deinit(gpa);

const hub = try g.sim.addNode(gpa, .{ .key = 1, .pinned = true, .radius_scale = 1.5 });
const peer = try g.sim.addNode(gpa, .{ .key = 2 });
try g.sim.addEdge(gpa, hub, peer, 60);
g.sim.seedSpiral(28);

// Dentro do desenho:
const res = lk.graph.draw(&g, ctx, lk.id("rede", 0), area, .{
    .node_style = estiloNo,
    .edge_style = estiloAresta,
});
if (res.clicked) |idx| abrirDetalhe(idx);
```

---

## 4. Temas KDL e Partes por Estado

Temas `.kdl` controlam paleta, métricas, 10 fundos procedurais (`starfield`, `orbit`, `aurora`, `dunes`, `topography`, `radar`, `rain`, `matrix`, `waves`, `particles`) e partes de componentes por estado (`:on`, `:selected`, `:danger`, `:hover`, `:pressed`, `:disabled`). Com `lk.theme_cli.run`, seu app ganha `--theme-check`, `--theme-lsp` e `--theme-schema`.

---

## 5. QR Code, Áudio, Overlays e Bandeja do Sistema

- **QR Code (`lk.qr` + `lk.draw.qr`)**: codificador ISO/IEC 18004 puro (versões 1–10, zero alocador) com desenho direto no `ImDrawList`.
- **Áudio (`lk.waveform`, `lk.audio_bands`, `lk.synth`, `lk.sound`)**: resumo RMS de onda, FFT de 1024 pontos em 24 bandas logarítmicas, sintetizador de sons de UI e reprodução via SDL3.
- **Overlays (`lk.dropdown`, `lk.menu`, `lk.palette`, `lk.dialog`, `lk.motion.Sheet`)**: posicionamento automático dentro da janela, fechamento por Esc/clique fora e entrada animada.
- **Bandeja (`lk.tray`)**: ícone e menu nativos via SDL3 (`lk.tray.Tray.create`), `CloseGuard` para esconder ao fechar e protocolo puro StatusNotifierItem em `lk.tray_proto`.

---

## 6. Testes sem janela

- `zig build test` — testa toda a lógica pura sem SDL nem ImGui.
- `zig build test-ui` — roda quadros reais do ImGui em memória, valida cliques com `lk.qa.find(...)` e garante que componentes parados não pedem novos quadros.
- `zig build check` — verifica a compilação de todas as declarações públicas do kit.
