# Changelog

Every version of LarperKit, newest first. The API still changes whenever an app needs it to:
pin a version in your `build.zig.zon` and read the **Breaking** list before moving to the next.

## 0.3.0 (2026-11-28)

- **Force-directed graph & 2D camera:**
  - Pure ForceAtlas2-style physics engine (`lk.graph_sim`: mass repulsion, collision, custom per-edge spring lengths, sunflower-spiral orphan ring, position snapshot/restore, `alpha` cooling).
  - Pure infinite 2D camera (`lk.camera`: mouse-anchored zoom, pan, `fitBounds`, smooth `flyTo`, adaptive dot grid spacing).
  - Interactive graph widget (`lk.graph`: straight/curved Bézier/dashed/pulsing edges, node drag & reheat, hover neighbor highlight + dim, priority pill labels, center button, 0% CPU when settled).
- **Motion, 3D flip & indicators (`lk.motion` + `lk.draw`):**
  - 3D perspective card flip (`lk.motion.FlipCard` / `lk.draw.flip3d`), damped `Spring`, `stagger` / `enterItem` / `enterPopup`, `easeOutCubic`, `easeInOut`, `keepAlive`, `shade`, `glow`, `softGlow`, `dashedLine`, `bezier`, `arrowHead`.
  - Idle-friendly animated indicators: `spinner`, `typingDots`, `skeleton`, `skeletonCard`.
  - Compact data visuals: `sparkline`, `sparklineRange`, `waveformBars`.
  - Overlays & controls: slide-up bottom `Sheet`, `slidingTabs` segmented pill, floating `lk.dropdown`, animated right-click `lk.menu.ContextMenu`, and `lk.components` additions (`pill`, `avatar`, `statusDot`, `roleColor`, `textField`).
- **QR Code, audio analysis & system tray:**
  - Zero-allocator ISO/IEC 18004 QR Code encoder (`lk.qr`, versions 1–10 level M) + crisp renderer `lk.draw.qr`.
  - Pure audio waveform RMS accumulator (`lk.waveform`) and 1024-pt Cooley-Tukey FFT 24-band spectrum analyzer (`lk.audio_bands`).
  - Cross-platform SDL3 system tray wrapper & close-to-tray `CloseGuard` (`lk.tray`) + pure SNI tray protocol (`lk.tray_proto`).
- **Docs & gallery:** added `docs/GUIDE.md`, `docs/GUIDE.pt-BR.md`, `docs/API.md`; added `graph` and `motion` vitrine scenes and upgraded `demo-en.gif` / `demo-pt.gif` into a 3-act live highlight reel.

## 0.2.0 (2026-11-28)

- **New components:**
  - Animated tab bar (`lk.tabs`, backed by pure `lk.tabstrip`) with sliding indicator, dirty dot, hover close button, ghost shrink-out on close, and edge fade on scroll.
  - Command palette (`lk.palette`) with fuzzy matching (`lk.fuzzy`), matched-character highlights, shortcut keycaps and keyboard navigation.
  - Hand-drawn HSV color picker (`lk.color_picker`, backed by pure `lk.hsv`): SV square, hue bar, checkerboard alpha bar, hex input and recent swatches.
  - Spring toasts with deduplication and optional confetti (`lk.toast`).
  - Generic modal dialogs (`lk.dialog`: confirm, prompt, choose).
  - Resizable split-pane handles (`lk.resize`) with hover highlight and double-click reset.
- **New theme & tooling modules:**
  - Theme CLI runner (`lk.theme_cli`: `--theme-schema`, `--theme-check`, `--theme-lsp`).
  - Theme editor core (`lk.theme_editor`): KDL override source builder (`buildSource`), `slugify`, and accessible dark/light harmonious palette generator (`generate`).
  - Local wallpaper renderer (`lk.wallpaper`) decoupled from larperCord, using `third_party/stb/` and `lk.window.wake`.
  - Inspector dock layout (`lk.inspector_dock`).
- **New utilities & media:**
  - Async SDL3 + `stb_image` GPU texture cache (`lk.images`).
  - Multi-language line-by-line syntax highlighter (`lk.syntax`: 16 languages + `diff`, UTF-8 safe).
  - Pure Zig PNG encoder (`lk.png`), generic `Debounce(T)` (`lk.debounce`), keybinding parser/formatter (`lk.keybind`), WCAG 3:1 highlight calculator (`lk.highlight`), and procedural subtle UI sound synth (`lk.synth` + `lk.sound`).
  - Extra drawing primitives in `lk.draw`: `veil`, `ring`, `hramp`, `vramp`, `easeOutBack`, `lerp`, `Scroll`, `transformVertsXY`, and `anim.set`.
- **Gallery:** redesigned `examples/vitrine` with two new scenes (`workspace`, `studio`), syntax-highlighted code, smooth gradient charts, and refreshed PNGs/GIFs in English and Portuguese.

## 0.1.5 (2026-11-25)

- **Fixed:** a drop shadow under a translucent (glass) card left a lighter square in each
  rounded corner, and a light strip under the card when `drop-shadow-y` is larger than the
  corner radius. The light triangle fixed in 0.1.3 really came from the fill between the
  card's rounded corner and the shadow: in two of the four corners it was drawn the wrong
  way around, and ImGui put part of it inside the card. It is now drawn the right way, and
  the corners and the strip are back for every card, glass or not.
- **Breaking:** `fx.dropShadow` no longer takes the `opaco` argument added in 0.1.3. No part
  of the shadow is drawn inside the card any more, so the card's background doesn't matter.

## 0.1.4 (2026-11-25)

- **Fixed:** `draw.tip` crashed when the tip was wider than the window (a panic in Debug and
  ReleaseSafe, undefined behavior in ReleaseFast). A tip now never goes past the window: long
  text breaks into lines (about 28 letters wide, less in a narrow window), a word that doesn't
  fit on a line by itself is cut with "…", and right-to-left text is aligned to the right. A
  short tip looks the same as before.
- **New:** `draw.breakLines` splits a text into lines that fit a width (at spaces; `\n` always
  breaks a line).
- `draw.tip` leaves the QA mark `tip`.

## 0.1.3 (2026-11-24)

- **New:** transparent windows for glass themes. `lk.window.Options.transparent` (on by
  default) creates the window with `SDL_WINDOW_TRANSPARENT`, and each frame is cleared with
  the theme's `bg` including its alpha, premultiplied. On Linux the compositor blurs what is
  behind (Hyprland does it on its own); on Windows the DWM shows the desktop. An opaque theme
  (`bg` with alpha 1) looks the same as before.
- **Fixed:** a drop shadow under a translucent card showed through it, as a light triangle in
  the bottom corners. The pieces of the shadow that fall inside the card are drawn only when
  the card's background is opaque.
- **Breaking:** `fx.dropShadow` takes a new last argument, `opaco`.

## 0.1.2 (2026-11-24)

- **Fixed:** building for Windows still failed in 0.1.1: the SDL3 headers were looked up under
  a folder that the downloaded package doesn't have.

## 0.1.1 (2026-11-24)

- **Fixed:** building for Windows failed with "hash mismatch" on the SDL3 package: 0.1.0 had
  the wrong hash in `build.zig.zon`.
- **Fixed:** `tools/sdl3_linux.sh` now builds SDL3 without X11 and Wayland (only the offscreen
  and dummy drivers), the way a CI machine has it.
- New build option `sdl_mingw`: the `x86_64-w64-mingw32` folder of an already extracted SDL3 for
  MinGW, for Windows builds without network.

## 0.1.0 (2026-11-24)

The first version an app can depend on.

- **Themes:** the theme engine from larperCord (KDL, schema with warnings and suggestions,
  `extends` and `vars`, parts with states, effects, procedural backgrounds, the theme LSP).
  Apps register their own components, parts, thumbnails and built-in themes at startup
  (`lk.schema.register`, `lk.bases.builtins`).
- **Translations:** languages from `.kdl` files, plural forms, live reload and coverage.
  `translations(b, kit.builder, "i18n")` in the app's `build.zig` embeds its files,
  and `lk.i18n.embed(@import("translations"))` hands them over.
- **Drawing:** `lk.draw` (primitives, text with right-to-left support, hit areas), effects,
  backgrounds, the Inspector recording and the QA marks.
- **Components:** button (primary, soft, pill), toggle, slider, segmented control and the
  form page (`lk.components.Page`), with the kit's theme parts and ids from names (`lk.id`).
- **Window:** `lk.window.run`, a loop that sleeps while nothing changes, and `lk.window.wake`
  to wake it from any thread.
- **Build:** the `larperkit` module brings Dear ImGui, the SDL3 backends, libc++ and SDL3
  (downloaded for Windows), and exports its C as `lk.c`. Options: `imgui`, `link_sdl`, `qa`.
