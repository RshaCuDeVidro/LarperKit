# LarperKit API Reference

[Guide (EN)](GUIDE.md) · [Guia (PT-BR)](GUIDE.pt-BR.md)

All public modules are exported from `@import("larperkit")` (`lk`).

## Platform & Windowing

| Module | Source | Highlights |
| --- | --- | --- |
| `lk.window` | [window.zig](../src/platform/window.zig) | `run`, `open`, `loop`, `close`, `wake(code)` — idle-first SDL3 + ImGui loop |
| `lk.tray` | [tray.zig](../src/platform/tray.zig) | `Tray.create`, `setIconPng`, `setTooltip`, `setLabel`, `CloseGuard` |
| `lk.watcher` | [vigia.zig](../src/platform/vigia.zig) | File/folder hot-reload watcher (inotify / ReadDirectoryChangesW) |

## Drawing, Motion & Visual Effects

| Module | Source | Highlights |
| --- | --- | --- |
| `lk.draw` | [draw.zig](../src/ui/draw.zig) | `Ctx`, `rect`, `border`, `circle`, `ring`, `line`, `dashedLine`, `bezier`, `arrowHead`, `hramp`, `vramp`, `shade`, `glow`, `softGlow`, `flip3d`, `qr`, `shadow`, `drawStyle`, `text`, `textClipped`, `tip`, `hit`, `transformVerts`, `transformVertsXY`, `easeOut`, `easeOutCubic`, `easeInOut`, `easeOutBack`, `lerp`, `keepAlive`, `Scroll` |
| `lk.anim` | [anim.zig](../src/ui/anim.zig) | `to`, `step`, `set`, `instant`, `active`, `at`, `every`, `atClock`, `napFor` |
| `lk.motion` | [motion.zig](../src/ui/motion.zig) | `Spring`, `stagger`, `enterItem`, `enterPopup`, `FlipCard`, `spinner`, `typingDots`, `skeleton`, `skeletonCard`, `sparkline`, `sparklineRange`, `waveformBars`, `Sheet`, `slidingTabs` |
| `lk.backdrop` | [backdrop.zig](../src/ui/backdrop.zig) | 10 procedural backdrops (`starfield`, `orbit`, `aurora`, `dunes`, `topography`, `radar`, `rain`, `matrix`, `waves`, `particles`) |
| `lk.ui_fx` / `lk.procgen` | [fx.zig](../src/ui/fx.zig) | KDL-driven gradients, patterns, noise textures, shadows, shapes |
| `lk.wallpaper` | [wallpaper.zig](../src/ui/wallpaper.zig) | Cover/contain/tile wallpaper texture cache + glass backdrop helpers |

## Widgets & Overlays

| Module | Source | Highlights |
| --- | --- | --- |
| `lk.components` | [components.zig](../src/ui/components.zig) | `button`, `toggle`, `slider`, `segmented`, `pill`, `avatar`, `statusDot`, `textField`, `Page`, `register` |
| `lk.graph` | [graph.zig](../src/ui/graph.zig) | Interactive force-directed graph widget (`State`, `Opts`, `NodeStyle`, `EdgeStyle`, `draw`) |
| `lk.tabs` | [tabs.zig](../src/ui/tabs.zig) | Animated tab strip with sliding pill/underline, dirty dot, ghost close shrink-out |
| `lk.toast` | [toast.zig](../src/ui/toast.zig) | Spring slide-in notifications (`push`, `draw`) + physics `confetti` burst |
| `lk.palette` | [palette.zig](../src/ui/palette.zig) | Fuzzy command palette (`Ctrl+K`) with spring open & keyboard navigation |
| `lk.dialog` | [dialog.zig](../src/ui/dialog.zig) | Confirm & text-prompt modals (`openConfirm`, `openPrompt`, `draw`) |
| `lk.dropdown` | [dropdown.zig](../src/ui/dropdown.zig) | Auto-flipping floating panel with internal scroll (`toggle`, `begin`, `row`, `end`) |
| `lk.menu` | [menu.zig](../src/ui/menu.zig) | Right-click `ContextMenu` with shortcuts, dividers, danger items, animated open |
| `lk.color_picker` | [color_picker.zig](../src/ui/color_picker.zig) | HSV SV-square + hue/alpha bars + hex input + recent swatches |
| `lk.resize` | [resize.zig](../src/ui/resize.zig) | Drag splitter handle (`handle`, `hit`, `drag`) |
| `lk.images` / `lk.sound` | [images.zig](../src/ui/images.zig) | Async image/GIF texture cache (`stb_image`) & SDL3 audio playback |

## Theming & i18n

| Module | Source | Highlights |
| --- | --- | --- |
| `lk.theme` / `lk.kdl` | [theme.zig](../src/theme/theme.zig) | KDL parser, token resolution, expressions (`mix`, `alpha`), `load`, `loadWith` |
| `lk.parts` / `lk.schema` | [parts.zig](../src/theme/parts.zig) | Typed per-state `PartSet` and schema validation |
| `lk.theme_manager` / `lk.theme_cli` | [manager.zig](../src/theme/manager.zig) | Theme discovery, hot reload, `--theme-check`, `--theme-lsp`, `--theme-schema` |
| `lk.theme_editor` | [editor_source.zig](../src/theme/editor_source.zig) | Surgical in-place KDL color/metric patching |
| `lk.i18n` / `lk.bidi` | [i18n.zig](../src/ui/i18n.zig) | Zero-alloc `tr`/`fmt`, embedded compressed `.kdl` translations, FriBidi RTL |

## Pure Core Utilities (Zero SDL / ImGui)

| Module | Source | Highlights |
| --- | --- | --- |
| `lk.graph_sim` | [graph_sim.zig](../src/core/graph_sim.zig) | ForceAtlas2-like physics engine (`Sim`, `Node`, `Edge`, `seedSpiral`, `snapshotPositions`) |
| `lk.camera` | [camera.zig](../src/core/camera.zig) | Infinite 2D pan/zoom camera (`worldToScreen`, `screenToWorld`, `zoomAt`, `fitBounds`, `flyTo`) |
| `lk.qr` | [qr.zig](../src/core/qr.zig) | ISO/IEC 18004 QR Code encoder (versions 1–10, level M, zero allocator) |
| `lk.waveform` | [audio_onda.zig](../src/core/audio_onda.zig) | PCM RMS waveform accumulator, downsampling, seek math, idle wake timer |
| `lk.audio_bands` | [audio_bandas.zig](../src/core/audio_bandas.zig) | 1024-pt Cooley-Tukey FFT + 24 log frequency bands + asymmetric meter smoothing |
| `lk.tray_proto` | [bandeja.zig](../src/core/bandeja.zig) | SNI tray pipe protocol, RGBA→ARGB32, popup & context-menu rect placement |
| `lk.fuzzy` / `lk.syntax` | [fuzzy.zig](../src/core/fuzzy.zig) | Subsequence fuzzy scorer + 10-language syntax tokenizer |
| `lk.synth` / `lk.hsv` / `lk.png` | [synth.zig](../src/core/synth.zig) | Procedural PCM UI sounds, HSV↔RGB, zero-dep PNG encoder |
| `lk.debounce` / `lk.keybind` / `lk.tabstrip` | [debounce.zig](../src/core/debounce.zig) | Debounce timers, key combo parser/matcher, tab strip geometry |
| `lk.qa` / `lk.inspector` | [qa.zig](../src/ui/qa.zig) | Hitbox QA marks (`mark`, `find`) & live UI inspector capture |
