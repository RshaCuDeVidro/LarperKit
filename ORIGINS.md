# Origins

Where every file in this repository came from, so fixes can be ported in both directions.
Files not listed here were written for LarperKit. Files under `pendente/` came over but don't
compile in the kit yet (see [pendente/README.md](pendente/README.md)).

To see what changed upstream since a file was copied, run `git diff <commit>..<newer> -- <path>`
in the source repository.

## larperCord

[larperCord](https://github.com/RshaCuDeVidro/larperCord), branch `int/0.7`. Paths are the same
in both repositories.

### `ac44662` (2026-11-24)

`ac446623500de1b10f0882804a2af7cd76a20504`. These files are identical in `b5b3fc2`.

| Path | Notes |
| --- | --- |
| `src/theme/bases.zig` | |
| `src/theme/color.zig` | |
| `src/theme/custom.zig` | |
| `src/theme/fx.zig` | |
| `src/theme/heranca.zig` | |
| `src/theme/kdl.zig` | |
| `src/theme/layout.zig` | |
| `src/theme/lsp_tema.zig` | |
| `src/theme/manager.zig` | |
| `src/theme/parts.zig` | |
| `src/theme/path.zig` | |
| `src/theme/schema.zig` | |
| `src/theme/theme.zig` | |
| `src/ui/anim.zig` | |
| `src/ui/backdrop.zig` | |
| `src/ui/bidi.zig` | |
| `src/ui/draw.zig` | |
| `src/ui/fx.zig` | |
| `src/ui/i18n.zig` | |
| `src/ui/i18n_pasta.zig` | |
| `src/ui/procgen.zig` | |
| `src/platform/vigia.zig` | |
| `src/core/embutido.zig` | |
| `src/core/i18n_cabecalho.zig` | |
| `src/core/lsp.zig` | |
| `src/net/jsonx.zig` | |
| `tools/comprimir.zig` | |
| `third_party/fribidi/` | GNU FriBidi, as vendored by larperCord |

### `b5b3fc2` (2026-11-24)

`b5b3fc20cd13ab2ab0ad252c2688bf219168cf2d`. Includes the merges of larperCord PRs #48 and #31
(`src/ui/fonts.zig`).

| Path | Notes |
| --- | --- |
| `src/ui/camada.zig` | |
| `src/ui/carimbo.zig` | |
| `src/ui/display_text.zig` | |
| `src/ui/dropdown.zig` | moved out of `pendente/` |
| `pendente/src/ui/font_blocks.zig` | |
| `pendente/src/ui/font_metrics.cpp` | |
| `pendente/src/ui/font_names.zig` | |
| `pendente/src/ui/fonts.zig` | |
| `pendente/src/ui/fuzzy.zig` | |
| `src/ui/i18n_xx.kdl` | |
| `src/ui/icons.zig` | |
| `pendente/src/ui/ime.zig` | |
| `src/ui/parts.zig` | |
| `pendente/src/ui/plugin_confirm.zig` | |
| `pendente/src/ui/plugin_panel.zig` | |
| `pendente/src/ui/plugins_page.zig` | |
| `src/ui/qa.zig` | |
| `src/ui/quadro.zig` | |
| `pendente/src/ui/syntax.zig` | |
| `src/ui/tint.zig` | |
| `pendente/src/ui/wallpaper.zig` | |
| `src/ui/wallpaper_fit.zig` | |
| `pendente/src/ui/widgets.zig` | |
| `src/inspect/captura.zig` | |
| `src/inspect/ganchos.cpp` | the ImGui item hooks `captura.zig` reads |
| `src/platform/apagar.zig` | |
| `pendente/src/platform/fc_warm.zig` | |
| `src/platform/fsutil.zig` | |
| `src/platform/sys.zig` | |
| `pendente/src/core/plain_letters.zig` | |
| `src/core/sort.zig` | |
| `pendente/src/plugins/engine.zig` | |
| `pendente/src/plugins/host.zig` | |
| `pendente/src/plugins/http_curl.zig` | |
| `pendente/src/plugins/http_policy.zig` | |
| `pendente/src/plugins/json.zig` | |
| `pendente/src/plugins/loc.zig` | |
| `pendente/src/plugins/lua.zig` | |
| `pendente/src/plugins/manifest.zig` | |
| `pendente/src/plugins/panel.zig` | |
| `pendente/src/plugins/runtime.zig` | |
| `pendente/src/plugins/sync.zig` | |
| `pendente/src/plugins/wire.zig` | |
| `pendente/src/plugins/testdata/` | |
| `third_party/imgui/` | Dear ImGui with the changes marked `[larperCord]` |
| `third_party/dcimgui/` | Dear Bindings (C API of Dear ImGui) |
| `third_party/stb/` | stb_image (moved out of `pendente/`) |
| `pendente/third_party/lua/` | Lua 5.4 |

### Additional ports from larperCord (2026-11-28)

| Path | Notes |
| --- | --- |
| `src/core/debounce.zig` | Generic `Debounce(T)` |
| `src/core/png_escrita.zig` | Pure Zig PNG encoder + `stb_image` test helper |
| `src/core/combinacao.zig` | Keybinding parser/formatter (`Ctrl+Shift+P`, etc.) |
| `src/ui/destaque.zig` | WCAG 3:1 contrast highlight color calculation |
| `src/ui/resize.zig` | Adapted into stateful, app-independent `lk.resize.State` |
| `src/theme/cli.zig` | `--theme-schema`, `--theme-check`, `--theme-lsp` CLI runner |
| `src/inspect/doca.zig` | Dock layout reservation (`right`/`bottom`/`floating`) |
| `src/ui/wallpaper.zig` | Decoupled from larperCord settings/cache using `stb_image` + `lk.window.wake` |
| `src/ui/dropdown.zig` | Moved out of `pendente/`, decoupled using `core/bandeja.zig` `placePopup` |
| `src/core/audio_onda.zig` | Pure PCM RMS waveform accumulator, downsampling and seek math |
| `src/core/audio_bandas.zig` | Pure 1024-pt FFT + 24 log frequency bands + meter smoothing |
| `src/core/bandeja.zig` | Pure SNI tray pipe protocol + popup/menu placement (`core/bandeja.zig` + `core/janela.zig`) |
| `src/ui/motion.zig` | `typingDots`, `enterPopup`, pulsing skeletons (combined with larperNotes & larperRadmin) |
| `src/ui/menu.zig` | Animated right-click context menu (inspired by `popup.zig` and `larperRadmin`) |
| `src/platform/tray.zig` | Cross-platform SDL3 system tray wrapper (inspired by `platform/tray.zig` and `larperRadmin`) |

## larperNotes

Adapted into app-independent kit modules (2026-11-28):

| Path here | Path there | Notes |
| --- | --- | --- |
| `src/core/tabstrip.zig` | `src/core/tabstrip.zig` | Pure tab strip layout, scroll and edge-fade math |
| `src/core/synth.zig` | `src/core/synth.zig` | Procedural subtle UI sound synthesizer |
| `src/core/fuzzy.zig` | `src/core/fuzzy.zig` | Merged with larperCord's `fuzzy.zig`, standalone UTF-8 Latin folding |
| `src/core/syntax.zig` | `src/ui/syntax.zig` | Merged with larperCord's `syntax.zig` (adds `diff`, Zig multiline strings, Lua block comments, Rust lifetimes) |
| `src/core/hsv.zig` | `src/ui/theme_editor.zig` | Pure HSV/HSL conversion, quantization and hex helpers |
| `src/theme/editor_source.zig` | `src/ui/theme_editor.zig` | Pure KDL override builder, slugify and harmonious dark/light palette generator |
| `src/ui/toast.zig` | `src/ui/toast.zig` | Decoupled from `App`, deterministic `now_ms`, QA marks |
| `src/ui/palette.zig` | `src/ui/palette.zig` | Generic `Ctrl+K` command palette using `core/fuzzy.zig` |
| `src/ui/color_picker.zig` | `src/ui/theme_editor.zig` | Standalone HSV color picker widget (SV square, hue/alpha bars, hex, recents) |
| `src/ui/tabs.zig` | `src/ui/tabs.zig` | Generic animated tab bar using `core/tabstrip.zig` |
| `src/ui/dialog.zig` | `src/plugins/ui.zig` | Generic modal dialogs (`confirm`, `prompt`, `choose`) |
| `src/ui/images.zig` | `src/ui/images.zig` | Async SDL3 + `stb_image` GPU texture cache with `lk.window.wake` |
| `src/ui/sound.zig` | `src/ui/sound.zig` | Optional SDL3 subtle UI sound playback backed by `core/synth.zig` |
| `src/ui/draw.zig` | `src/ui/draw.zig` | Added `veil`, `ring`, `hramp`, `vramp`, `easeOutCubic`, `easeInOut`, `easeOutBack`, `lerp`, `keepAlive`, `shade`, `glow`, `softGlow`, `flip3d`, `dashedLine`, `bezier`, `arrowHead`, `qr`, `Scroll`, `transformVertsXY` |
| `src/core/camera.zig` | `src/ui/graph.zig`, `src/ui/canvas_view.zig` | Pure 2D pan/zoom/anchored-zoom/fly-to camera |
| `src/core/graph_sim.zig` | `src/ui/graph.zig` | Unified ForceAtlas2-style simulation (merged with `larperRadmin/src/gui/grafo.zig`) |
| `src/ui/graph.zig` | `src/ui/graph.zig` | Interactive force-directed graph widget (merged with `larperRadmin/src/gui/grafo.zig`) |
| `src/ui/motion.zig` | `src/ui/flashcards.zig`, `src/ui/editor.zig` | `FlipCard` 3D flip, `stagger`, `enterItem`, `Spring` |

## larperRadmin

Adapted into app-independent kit modules (2026-11-28):

| Path here | Path there | Notes |
| --- | --- | --- |
| `src/core/qr.zig` | `src/qr.zig` | Pure Zig ISO/IEC 18004 QR Code encoder (versions 1–10, level M, zero allocator) |
| `src/core/graph_sim.zig` | `src/gui/grafo.zig` | Custom per-edge spring lengths, adaptive grid, position preservation |
| `src/ui/graph.zig` | `src/gui/grafo.zig` | Priority pill labels, adaptive 2×2 grid, click-vs-drag detection |
| `src/ui/motion.zig` | `src/gui/ui.zig`, `src/gui/pecas.zig` | `spinner`, `skeletonCard`, `sparkline`, `Sheet` bottom sheet, `slidingTabs` |
| `src/ui/components.zig` | `src/gui/pecas.zig` | `pill`, `pillWidth`, `avatar`, `statusDot`, `roleColor`, `textField` |
| `src/platform/tray.zig` | `src/gui/main.zig` | SDL3 `SDL_CreateTray` wrapper and `CloseGuard` minimize-to-tray filter |

### Test fixtures

`src/theme/example_cord.zig` registers larperCord's components, parts and thumbnails the way
an app does, so the theme tests run against a real app. Its tables were moved out of
`src/theme/schema.zig` and `src/theme/parts.zig` (`ac44662`). `src/theme/example_cord/classico.kdl`
and `zen.kdl` are `themes/classico.kdl` and `themes/zen.kdl` from `b5b3fc2`.

`src/ui/example_i18n/ja.kdl` and `ru.kdl` hold the entries of larperCord's `i18n/ja.kdl` and
`i18n/ru.kdl` (`b5b3fc2`) that the tests in `src/ui/i18n.zig` use, plus some more Japanese ones;
`keys.txt` lists the keys of `ja.kdl`.

## WooferSoundPad

[WooferSoundPad](https://github.com/RshaCuDeVidro/WooferSoundPad), branch `main`.

### `c0cb5b3` (2026-10-24)

`c0cb5b305f8a7f28112ca29ef3545b7f8eb69658`.

| Path here | Path there | Notes |
| --- | --- | --- |
| `pendente/src/woofer/ui.zig` | `src/ui.zig` | Component API and behavior; the raylib drawing stays behind |
| `pendente/src/woofer/LICENSE` | `LICENSE` | MIT, Copyright (c) 2026 RshaCuDeVidro |

`pendente/src/woofer/ui.zig` is MIT-licensed (see `pendente/src/woofer/LICENSE`). It is reference material and is
not part of the build while it depends on raylib.
