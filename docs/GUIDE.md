# LarperKit Guide

[Português](GUIDE.pt-BR.md) · [API Reference](API.md) · [Examples](../EXAMPLES.md)

LarperKit is a Zig + SDL3 + Dear ImGui native UI toolkit built around two ideas:
1. **Sleep when idle** — when nothing moves, `lk.window.run` blocks on `SDL_WaitEvent` at 0% CPU.
2. **Themes are KDL files** — colors, metrics, procedural backdrops, and per-state component parts live in `.kdl` and are validated against a typed schema.

---

## 1. Minimal App

```zig
const std = @import("std");
const lk = @import("larperkit");
const d = lk.draw;
const comp = lk.components;

const State = struct {
    enabled: bool = true,
    volume: f32 = 0.7,
    toasts: lk.toast.State = .{},
};

pub fn main() !void {
    const gpa = std.heap.c_allocator;
    lk.app.name = "MyApp";
    comp.register();

    var th = try lk.theme.load(gpa, "colors { bg \"#0d1117\" accent \"#7c6cff\" }\nlayout { spacer }", null, null);
    defer th.deinit();

    var st: State = .{};
    try lk.window.run(.{ .title = "MyApp", .theme = &th }, &st, draw);
}

fn draw(st: *State, ctx: *d.Ctx) void {
    d.rect(ctx.dl, ctx.win, ctx.col(.bg), 0);
    var page: comp.Page = .{ .ctx = ctx, .dl = ctx.dl, .x = 40, .y = 32, .w = 420, .scope = lk.id("main", 0) };
    page.title("Settings");
    page.toggle("Notifications", "Show desktop alerts.", &st.enabled);
    page.slider("Volume", &st.volume, 0, 1, "{d:.0}%", 100);
    if (page.button("Save", false)) st.toasts.push(ctx.now_ms, .success, "Saved!");
    lk.toast.draw(&st.toasts, ctx);
}
```

Wake the UI from any background thread with `lk.window.wake(code)`.

---

## 2. Idle-First Animations & Motion

| Primitive | Use case | Sleeps when idle? |
| --- | --- | --- |
| `lk.anim.to(id, target, speed)` | Hover, toggle, opacity easing | Yes (snaps within `0.01`) |
| `lk.motion.Spring` | Bouncy physics values | Yes (`vel` & `dist < eps`) |
| `lk.motion.FlipCard` | 3D perspective front/back card flip | Yes (after `dur_ms`) |
| `lk.motion.stagger` / `enterPopup` | List cascade & popup open | Yes (at `k >= 1`) |
| `lk.motion.Sheet` | Slide-up bottom sheet with veil | Yes (closed or fully open) |
| `lk.motion.spinner` / `typingDots` / `skeletonCard` | Loading indicators | Throttled via `anim.every` |

Set `lk.anim.instant = true` for reduced-motion mode — every animation jumps straight to its target.

```zig
// 3D perspective card flip
if (card_hit.clicked) flip.flip(ctx.now_ms);
const start = dl.*.VtxBuffer.Size;
if (flip.showingBack(ctx.now_ms)) drawBack(ctx, dl, r) else drawFront(ctx, dl, r);
flip.apply(dl, start, r, ctx.now_ms);
```

---

## 3. Force-Directed Graph & 2D Camera

`lk.graph_sim` runs a ForceAtlas2-style physics simulation (mass-weighted repulsion, collision avoidance, custom spring rest lengths, sunflower-spiral orphan ring, and `alpha` cooling). `lk.graph.draw` renders it with an adaptive dot grid, mouse-anchored wheel zoom (`lk.camera`), node dragging, neighbor highlighting, curved/dashed/pulsing edges, and non-overlapping priority labels.

```zig
var g: lk.graph.State = .{};
defer g.deinit(gpa);

const hub = try g.sim.addNode(gpa, .{ .key = 1, .pinned = true, .radius_scale = 1.5 });
const peer = try g.sim.addNode(gpa, .{ .key = 2 });
try g.sim.addEdge(gpa, hub, peer, 60);
g.sim.seedSpiral(28);

// Inside draw():
const res = lk.graph.draw(&g, ctx, lk.id("net", 0), area, .{
    .curved_edges = false,
    .node_style = myNodeStyle,
    .edge_style = myEdgeStyle,
});
if (res.clicked) |idx| openDetails(idx);
```

Once `sim.alpha < sim.alpha_stop`, the simulation stops stepping and the app sleeps.

---

## 4. KDL Themes & Per-State Parts

A KDL theme can override tokens, metrics, procedural backdrops (`starfield`, `orbit`, `aurora`, `dunes`, `topography`, `radar`, `rain`, `matrix`, `waves`, `particles`), and component parts per state:

```kdl
meta { name "Neon" }
metrics { radius 12 }
colors {
    bg "#080614"
    surface "#120e24"
    accent "#ff2e97"
    online "#00f5c4"
}
parts {
    part "button" bg="@accent" radius=12
    part "button:hover" bg="mix(@accent, #ffffff, 0.16)" border="@online" border-width=2
    part "toggle:on" bg="@online"
}
layout { aurora motion=#true; spacer }
```

Use `lk.theme_cli.run` to ship `--theme-check`, `--theme-lsp`, and `--theme-schema` flags in your app.

---

## 5. Audio, QR Codes, Overlays & System Tray

- **QR Code (`lk.qr` + `lk.draw.qr`)**: zero-allocator ISO/IEC 18004 encoder (versions 1–10, up to 213 bytes).
  ```zig
  const q = try lk.qr.encode("https://example.com");
  lk.draw.qr(ctx.dl, &q, rect, d.Rgba.black, d.Rgba.white, 8);
  ```
- **Audio (`lk.waveform`, `lk.audio_bands`, `lk.synth`, `lk.sound`)**: RMS peak downsampling, 1024-point Hann FFT into 24 log frequency bands, procedural UI sound synth, and SDL3 playback.
- **Overlays (`lk.dropdown`, `lk.menu`, `lk.palette`, `lk.dialog`, `lk.motion.Sheet`)**: auto-clamped to window bounds, Esc/click-outside dismissal, animated open.
- **System Tray (`lk.tray`)**: cross-platform SDL3 tray icon & menu (`lk.tray.Tray.create`), `CloseGuard` for minimize-to-tray, plus pure StatusNotifierItem protocol helpers in `lk.tray_proto`.

---

## 6. Headless Testing & QA Marks

- `zig build test` — runs pure Zig unit tests (themes, layout, graph sim, camera, QR, audio FFT, waveform, tray protocol, syntax, fuzzy) with **no SDL or ImGui**.
- `zig build test-ui` — drives real ImGui frames offscreen using `lk.qa.find("button:Save")`, asserting click handling and that idle widgets never request extra frames.
- `zig build check` — compiles every public declaration across the toolkit.
