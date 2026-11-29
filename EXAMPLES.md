<div align="center">

# Examples

**English** · [Português](EXAMPLES.pt-BR.md)

</div>

Every picture on this page comes from the gallery, [`examples/vitrine`](examples/vitrine/main.zig):
a small app that draws LarperKit's components with its themes and saves the frames. It never opens a
window: SDL's offscreen driver draws into memory, and the gallery reads the pixels back. The themes
are plain KDL files in [`examples/vitrine/temas`](examples/vitrine/temas).

## In motion

Three live acts in one loop: the force-directed topology graph settling, hovering neighbors and switching to curved Bézier edges; a 3D perspective card flip with real 1024-pt FFT audio spectrum bars and confetti; and live theme switching across Night, Paper, Terminal and Neon with spring toasts. Every animation sleeps at 0% CPU once settled.

![Force-directed graph, 3D flip, live FFT spectrum, confetti and four themes in motion](docs/images/demo-en.gif)

## Force-directed graph & network map

Interactive ForceAtlas2-style physics (`lk.graph` + `lk.graph_sim` + `lk.camera`) with adaptive dot grid, mouse-anchored wheel zoom, node dragging, neighbor highlight/dimming, pulsing packets along edges, sunflower-spiral orphan ring, latency sparkline (`lk.motion.sparkline`), waveform bars (`lk.motion.waveformBars`), and an ISO 18004 QR code (`lk.qr` + `lk.draw.qr`):

![Interactive force-directed graph, sparkline, waveform and QR code](docs/images/graph-en.png)

## Motion, 3D flip, audio FFT & overlays

3D perspective card flip (`lk.motion.FlipCard` / `lk.draw.flip3d`) with vertex shading (`shade`) and radial `softGlow`, live 24-band FFT spectrum (`lk.audio_bands`), waveform seekbar (`lk.waveform`), idle-throttled spinner & typing dots, pulsing skeleton cards, dual sparklines, sliding tabs, text field, avatars with status dots, pills, QR code, and an animated right-click context menu (`lk.menu`):

![3D perspective card flip, live FFT spectrum, skeletons, avatars and context menu](docs/images/motion-en.png)

## A native workspace

Animated tab bar (`lk.tabs`), file explorer, multi-language syntax highlighter (`lk.syntax`), `Ctrl+K` command palette (`lk.palette`) with fuzzy-matched character highlights (`lk.fuzzy`), shortcut keycaps, status bar, and a spring toast (`lk.toast`) — all in one screen:

![A workspace with tabs, syntax highlighting, command palette and toast](docs/images/workspace-en.png)

## Theme Studio & HSV color picker

A hand-drawn HSV color picker (`lk.color_picker`: SV square, hue bar, checkerboard alpha bar, hex input, recent swatches) paired with live harmonious palette generation (`lk.theme_editor.generate`) that enforces WCAG contrast automatically:

![A theme studio with HSV color picker and harmonious palette generator](docs/images/studio-en.png)

## A settings page

The form page (`lk.components.Page`): headings, switches with a description, a disabled switch, a
slider, buttons side by side, a segmented control, a select and radio buttons. Each one leaves a mark
for the visual tests and gets its id from a name.

![The settings page in the night theme](docs/images/settings-en.png)

The same page in the paper theme. The code doesn't change, only the theme file:

![The settings page in the paper theme](docs/images/settings-paper-en.png)

## A dashboard

Cards, sparklines, a chart, switches and progress bars, drawn with the kit's primitives
(`lk.draw`) and its components. The background is the theme's own: an aurora in the night theme,
a starfield in the terminal one.

![A dashboard in the night theme](docs/images/dashboard-en.png)

![The same dashboard in the terminal theme](docs/images/dashboard-terminal-en.png)

## Four themes, one code

The same card in four themes: colors, fonts, corner radius and the procedural background all come
from the theme file.

![The same card in the night, paper, terminal and neon themes](docs/images/themes-en.png)

## Parts with states

A theme can restyle each piece of a component per state, with a `parts` block. On the left, the
block from [`neon.kdl`](examples/vitrine/temas/neon.kdl); on the right, the components it draws (the
first button with the mouse over it):

![The parts block of the neon theme and the components it restyles](docs/images/parts-en.png)

## A minimal app

[`examples/hello`](examples/hello) is a separate Zig project that depends on the kit through its
`build.zig.zon`, the way any app does: a window that only draws when something changes, a theme,
a form page, and a clock that another thread updates with `lk.window.wake`.

## Making them again

```sh
tools/deps.sh                       # the Inter and JetBrains Mono fonts
zig build vitrine
SDL_VIDEO_DRIVER=offscreen zig-out/bin/vitrine --out docs/images --fonts .deps/fonts --lang en --frames frames
ffmpeg -framerate 30 -i frames/f%04d.png \
  -vf "fps=20,scale=880:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
  docs/images/demo-en.gif
```

`--lang pt` makes the Portuguese pictures.
