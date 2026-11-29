/* LarperKit site — motor interativo completo inspirado no larperCord. */
(() => {
  const THEMES = [
    { id: "neon", name: "Neon", w1: "#ff2e97", w2: "#00e5ff", w3: "#0c0717", shot: "demo", en: "Cyber magenta/cyan, neon glow & per-state KDL parts", pt: "Magenta/ciano cyber, brilho neon e partes KDL por estado" },
    { id: "noite", name: "Noite", w1: "#8b7bff", w2: "#3ddc97", w3: "#121724", shot: "graph", en: "Deep indigo, aurora backdrop & ForceAtlas2 topology", pt: "Índigo profundo, fundo aurora e topologia ForceAtlas2" },
    { id: "papel", name: "Papel", w1: "#4a5fe2", w2: "#d6453d", w3: "#eae4d7", shot: "settings-paper", en: "Warm editorial paper, Fraunces display & ruled lines", pt: "Papel editorial claro, tipografia Fraunces e pautas" },
    { id: "terminal", name: "Terminal", w1: "#39ff7a", w2: "#00e5ff", w3: "#040a05", shot: "dashboard-terminal", en: "Phosphor green CRT scanlines & Departure Mono", pt: "Verde fósforo com scanlines CRT e Departure Mono" },
  ];

  const STAGE_SHOTS = [
    { id: "demo", label_en: "Live 3-Act Reel", label_pt: "Demo 3 Atos", ext: "gif" },
    { id: "graph", label_en: "Force Graph", label_pt: "Grafo", ext: "png" },
    { id: "motion", label_en: "3D Flip & FFT", label_pt: "Giro 3D & FFT", ext: "png" },
    { id: "workspace", label_en: "Workspace", label_pt: "Workspace", ext: "png" },
    { id: "studio", label_en: "Theme Studio", label_pt: "Estúdio HSV", ext: "png" },
    { id: "parts", label_en: "KDL Parts", label_pt: "Partes KDL", ext: "png" },
  ];

  const MODULES = [
    { id: "lk.window", cat: "platform", src: "src/platform/window.zig", en: "Idle-first SDL3 + Dear ImGui loop (sleeps on SDL_WaitEvent at 0% CPU) + thread-safe wake().", pt: "Laço SDL3 + Dear ImGui ocioso (dorme em SDL_WaitEvent com 0% CPU) + wake() thread-safe." },
    { id: "lk.tray", cat: "platform", src: "src/platform/tray.zig", en: "Cross-platform SDL3 system tray icon, menu builder, dynamic labels and CloseGuard minimize-to-tray.", pt: "Ícone e menu na bandeja do sistema via SDL3, troca dinâmica de ícone e CloseGuard." },
    { id: "lk.watcher", cat: "platform", src: "src/platform/vigia.zig", en: "Hot-reload file/folder watcher (inotify on Linux, ReadDirectoryChangesW on Windows).", pt: "Vigia de arquivos/pastas para recarga ao vivo (inotify no Linux, ReadDirectoryChangesW no Windows)." },
    { id: "lk.graph", cat: "motion", src: "src/ui/graph.zig", en: "Interactive ForceAtlas2-style graph widget: pan/zoom, node drag, neighbor highlight, pulsing edges & priority labels.", pt: "Widget interativo de grafo de forças: pan/zoom, arrasto, destaque de vizinhos, pulsos e rótulos sem encavalar." },
    { id: "lk.motion", cat: "motion", src: "src/ui/motion.zig", en: "Spring physics, 3D FlipCard, stagger, popup open, spinner, typingDots, skeletonCard, sparkline, Sheet & slidingTabs.", pt: "Mola física, FlipCard 3D, stagger, popups, spinner, typingDots, skeletons, sparkline, Sheet e slidingTabs." },
    { id: "lk.draw", cat: "motion", src: "src/ui/draw.zig", en: "Vector primitives, flip3d, shade, glow, softGlow, bezier, dashedLine, arrowHead, QR renderer, Scroll & easings.", pt: "Primitivas vetoriais, flip3d, shade, glow, softGlow, bezier, tracejado, seta, desenho de QR, Scroll e easings." },
    { id: "lk.anim", cat: "motion", src: "src/ui/anim.zig", en: "Exponential easing by ID (to/step/set), reduced-motion instant mode and throttled wake timers (every/at/atClock).", pt: "Easing exponencial por ID (to/step/set), modo reduzir movimento (instant) e despertadores econômicos." },
    { id: "lk.backdrop", cat: "motion", src: "src/ui/backdrop.zig", en: "10 procedural backdrops (starfield, orbit, aurora, dunes, topography, radar, rain, matrix, waves, particles).", pt: "10 fundos procedurais animados/estáticos (starfield, orbit, aurora, dunes, topography, radar, rain, matrix, waves, particles)." },
    { id: "lk.components", cat: "widgets", src: "src/ui/components.zig", en: "Button, toggle, slider, segmented, pill, avatar, statusDot, textField and Page form builder with per-state KDL parts.", pt: "Botão, interruptor, slider, segmentado, pílula, avatar, statusDot, textField e Page com partes KDL por estado." },
    { id: "lk.tabs", cat: "widgets", src: "src/ui/tabs.zig", en: "Animated tab strip with sliding pill/underline, dirty dot, hover close and ghost shrink-out on close.", pt: "Faixa de abas animada com indicador deslizante, bolinha de alterado, fechar no hover e aba fantasma." },
    { id: "lk.palette", cat: "widgets", src: "src/ui/palette.zig", en: "Ctrl+K fuzzy command palette with matched-character highlights, shortcut keycaps and spring entrance.", pt: "Paleta de comandos Ctrl+K com busca aproximada, letras casadas em destaque, atalhos e entrada com mola." },
    { id: "lk.toast", cat: "widgets", src: "src/ui/toast.zig", en: "Spring slide-in toast notifications with deduplication and physics-based confetti particle bursts.", pt: "Avisos com entrada por mola, deduplicação e explosão de confete com física." },
    { id: "lk.dropdown", cat: "widgets", src: "src/ui/dropdown.zig", en: "Auto-flipping floating panel anchored to any rect with internal scrolling and Esc/click-outside dismissal.", pt: "Lista flutuante ancorada que vira para cima quando falta espaço, rola por dentro e fecha com Esc/clique fora." },
    { id: "lk.menu", cat: "widgets", src: "src/ui/menu.zig", en: "Animated right-click ContextMenu with shortcuts, dividers, danger items and automatic viewport clamping.", pt: "Menu de contexto animado de botão direito com atalhos, separadores, ações perigosas e ajuste à borda." },
    { id: "lk.color_picker", cat: "widgets", src: "src/ui/color_picker.zig", en: "Hand-drawn HSV color picker: SV square, hue bar, checkerboard alpha bar, hex input & recent swatches.", pt: "Seletor de cor HSV desenhado à mão: quadrado SV, matiz, alfa xadrez, hex e cores recentes." },
    { id: "lk.dialog", cat: "widgets", src: "src/ui/dialog.zig", en: "Modal dialogs for confirm, text prompt and choice with spring animation and keyboard navigation.", pt: "Diálogos modais de confirmação, texto e escolha com mola e navegação por teclado." },
    { id: "lk.theme", cat: "theme", src: "src/theme/theme.zig", en: "KDL theme engine with inheritance (extends), vars, color math (mix/alpha), schema warnings and LSP.", pt: "Motor de temas KDL com herança (extends), variáveis, contas de cor, avisos com sugestão e servidor LSP." },
    { id: "lk.theme_editor", cat: "theme", src: "src/theme/editor_source.zig", en: "Surgical KDL source patcher and WCAG-accessible dark/light harmonious palette generator.", pt: "Editor de código-fonte KDL cirúrgico e gerador de paleta harmoniosa claro/escuro com contraste WCAG." },
    { id: "lk.i18n", cat: "theme", src: "src/ui/i18n.zig", en: "Zero-alloc tr/fmt, embedded compressed .kdl translations, plural forms, live reload and FriBidi RTL.", pt: "tr/fmt sem alocação, traduções .kdl comprimidas embutidas, plurais, recarga ao vivo e FriBidi RTL." },
    { id: "lk.graph_sim", cat: "core", src: "src/core/graph_sim.zig", en: "Pure Zig force-directed graph physics (mass repulsion, collision, custom springs, sunflower orphan ring).", pt: "Simulação pura de grafo de forças em Zig (repulsão por massa, colisão, molas customizadas, anel de girassol)." },
    { id: "lk.camera", cat: "core", src: "src/core/camera.zig", en: "Pure 2D infinite camera: world↔screen, cursor-anchored wheel zoom, fitBounds and smooth flyTo.", pt: "Câmera 2D infinita pura: mundo↔tela, zoom ancorado no cursor, fitBounds e voo suave flyTo." },
    { id: "lk.qr", cat: "core", src: "src/core/qr.zig", en: "Zero-allocator ISO/IEC 18004 QR Code encoder (Reed-Solomon GF(256), versions 1–10 level M).", pt: "Codificador QR Code ISO/IEC 18004 zero-alocador (Reed-Solomon GF(256), versões 1–10 nível M)." },
    { id: "lk.audio_bands", cat: "core", src: "src/core/audio_bandas.zig", en: "1024-pt Cooley-Tukey FFT + 24 logarithmic frequency bands + asymmetric meter smoothing.", pt: "FFT Cooley-Tukey de 1024 pontos + 24 bandas logarítmicas + suavização assimétrica de medidor." },
    { id: "lk.waveform", cat: "core", src: "src/core/audio_onda.zig", en: "PCM RMS peak accumulator, bar downsampling, seek math and idle-friendly wake timer.", pt: "Acumulador RMS de forma de onda PCM, redução de barras, busca de tempo e timer ocioso." },
    { id: "lk.syntax", cat: "core", src: "src/core/syntax.zig", en: "16-language + diff line-by-line syntax highlighter (Zig, KDL, Rust, C, JS/TS, Python, Lua, Go, SQL…).", pt: "Realce de sintaxe linha a linha para 16 linguagens + diff (Zig, KDL, Rust, C, JS/TS, Python, Lua…)." },
    { id: "lk.fuzzy", cat: "core", src: "src/core/fuzzy.zig", en: "Subsequence fuzzy scorer with Latin folding and matched-index positions for highlights.", pt: "Busca aproximada por subsequência com normalização latina e posições das letras casadas." },
    { id: "lk.png", cat: "core", src: "src/core/png_escrita.zig", en: "Pure Zig PNG encoder + stb_image async GPU cache (lk.images) + UI sound synth (lk.synth / lk.sound).", pt: "Codificador PNG puro em Zig + cache assíncrono stb_image (lk.images) + sintetizador de sons (lk.synth)." },
  ];

  // Layouts 3D reais para o Morph do Hero (1280x800)
  const MORPH_LAYOUTS = {
    neon: [
      { k: "topbar", tag: "tabs indicator=pill", x: 24, y: 20, w: 1232, h: 68, z: 72, r: 12 },
      { k: "sidebar", tag: "sidebar width=260", x: 24, y: 104, w: 260, h: 620, z: 42, r: 12 },
      { k: "main", tag: "flip3d + audio_bands", x: 300, y: 104, w: 620, h: 380, z: 24, r: 14 },
      { k: "inspector", tag: "context-menu + qr", x: 936, y: 104, w: 320, h: 620, z: 58, r: 12 },
      { k: "bottom", tag: "sparkline + skeleton", x: 300, y: 500, w: 620, h: 224, z: 48, r: 12 },
      { k: "status", tag: "toast spring=#true", x: 24, y: 740, w: 1232, h: 42, z: 86, r: 8 },
    ],
    noite: [
      { k: "topbar", tag: "header slidingTabs", x: 24, y: 20, w: 1232, h: 64, z: 72, r: 14 },
      { k: "main", tag: "graph ForceAtlas2", x: 24, y: 100, w: 860, h: 624, z: 26, r: 14 },
      { k: "inspector", tag: "inspector sparkline+qr", x: 900, y: 100, w: 356, h: 440, z: 62, r: 14 },
      { k: "bottom", tag: "waveformBars", x: 900, y: 556, w: 356, h: 168, z: 50, r: 14 },
      { k: "sidebar", tag: "palette Ctrl+K", x: 330, y: 150, w: 460, h: 260, z: 96, r: 16 },
      { k: "status", tag: "statusbar 0%_cpu", x: 24, y: 740, w: 1232, h: 40, z: 82, r: 10 },
    ],
    papel: [
      { k: "sidebar", tag: "nav-sections", x: 24, y: 24, w: 280, h: 700, z: 46, r: 10 },
      { k: "topbar", tag: "page title", x: 324, y: 24, w: 932, h: 74, z: 68, r: 10 },
      { k: "main", tag: "components.Page", x: 324, y: 114, w: 580, h: 610, z: 28, r: 10 },
      { k: "inspector", tag: "color_picker HSV", x: 920, y: 114, w: 336, h: 380, z: 60, r: 10 },
      { k: "bottom", tag: "theme_editor WCAG", x: 920, y: 510, w: 336, h: 214, z: 52, r: 10 },
      { k: "status", tag: "i18n tr() live", x: 24, y: 740, w: 1232, h: 40, z: 80, r: 8 },
    ],
    terminal: [
      { k: "topbar", tag: "tmux-tabs mono", x: 16, y: 16, w: 1248, h: 48, z: 74, r: 0 },
      { k: "main", tag: "syntax.zig 16-lang", x: 16, y: 76, w: 760, h: 430, z: 24, r: 0 },
      { k: "inspector", tag: "sparkline telemetry", x: 788, y: 76, w: 476, h: 430, z: 54, r: 0 },
      { k: "sidebar", tag: "audio_bands FFT", x: 16, y: 518, w: 610, h: 214, z: 44, r: 0 },
      { k: "bottom", tag: "tray + watcher", x: 638, y: 518, w: 626, h: 214, z: 50, r: 0 },
      { k: "status", tag: "SDL_WaitEvent 0%", x: 16, y: 744, w: 1248, h: 40, z: 84, r: 0 },
    ],
  };

  const html = document.documentElement;
  const qs = (s, r = document) => r.querySelector(s);
  const qsa = (s, r = document) => [...r.querySelectorAll(s)];
  const calm = matchMedia("(prefers-reduced-motion: reduce)").matches;

  function detectLang() {
    const p = new URLSearchParams(location.search).get("lang");
    if (p === "pt" || p === "en") return p;
    const s = localStorage.getItem("lk-lang");
    if (s === "pt" || s === "en") return s;
    return (navigator.language || "").toLowerCase().startsWith("pt") ? "pt" : "en";
  }

  let lang = detectLang();
  let theme = localStorage.getItem("lk-theme") || "neon";
  if (!THEMES.some((t) => t.id === theme)) theme = "neon";
  if (localStorage.getItem("lk-fx") === "lite") html.classList.add("lite");

  let wipeEl = null, wiping = false, toastEl = null, toastTimer = 0;
  let stageShotId = "demo";
  let morphToFn = null;

  function showToast(msg) {
    if (!toastEl) {
      toastEl = document.createElement("div");
      toastEl.className = "toast";
      toastEl.setAttribute("role", "status");
      document.body.appendChild(toastEl);
    }
    toastEl.innerHTML = `<b>✓</b> ${msg}`;
    toastEl.classList.add("on");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove("on"), 1700);
  }

  function applyThemeNow(id) {
    theme = id;
    localStorage.setItem("lk-theme", theme);
    html.dataset.theme = theme;
    const tObj = THEMES.find((t) => t.id === theme) || THEMES[0];
    qsa("[data-apply-theme]").forEach((b) => b.setAttribute("aria-selected", b.dataset.applyTheme === theme ? "true" : "false"));
    qsa("[data-theme-name]").forEach((e) => (e.textContent = tObj.name));
    if (morphToFn) morphToFn(theme);
    const mf = qs("[data-morph-file]");
    const md = qs("[data-morph-desc]");
    if (mf) mf.textContent = `examples/vitrine/temas/${tObj.id}.kdl`;
    if (md) md.textContent = tObj[lang];
  }

  function setTheme(id, silent = false) {
    const tObj = THEMES.find((t) => t.id === id) || THEMES[0];
    if (!silent) showToast(`${tObj.id}.kdl · ${lang === "pt" ? "carregado" : "loaded"}`);
    if (calm || html.classList.contains("lite") || wiping || silent) return applyThemeNow(tObj.id);
    if (!wipeEl) {
      wipeEl = document.createElement("div");
      wipeEl.className = "wipe";
      wipeEl.setAttribute("aria-hidden", "true");
      for (let i = 0; i < 9; i++) {
        const bar = document.createElement("i");
        bar.style.setProperty("--n", String((i * 7) % 9));
        wipeEl.appendChild(bar);
      }
      document.body.appendChild(wipeEl);
    }
    wipeEl.style.setProperty("--w1", tObj.w1);
    wipeEl.style.setProperty("--w2", tObj.w2);
    wipeEl.style.setProperty("--w3", tObj.w3);
    wiping = true;
    wipeEl.classList.add("run");
    setTimeout(() => applyThemeNow(tObj.id), 220);
    setTimeout(() => { wipeEl.classList.remove("run"); wiping = false; }, 580);
  }

  function nextTheme() {
    const i = THEMES.findIndex((t) => t.id === theme);
    setTheme(THEMES[(i + 1) % THEMES.length].id);
  }

  function updateStageShot(id, withLaser = false) {
    stageShotId = id;
    const s = STAGE_SHOTS.find((x) => x.id === id) || STAGE_SHOTS[0];
    const img = qs("[data-stage-shot]");
    const win = qs("[data-win-title]");
    const laser = qs(".shot-laser");
    if (img) img.src = `images/${s.id}-${lang}.${s.ext}`;
    if (win) win.textContent = `vitrine --scene ${s.id} --lang ${lang}`;
    qsa("[data-stage-btn]").forEach((b) => b.classList.toggle("on", b.dataset.stageBtn === id));
    if (withLaser && laser && !calm) {
      laser.classList.remove("go");
      void laser.offsetWidth;
      laser.classList.add("go");
    }
  }

  function applyLang(next) {
    lang = next;
    localStorage.setItem("lk-lang", lang);
    html.lang = lang === "pt" ? "pt-BR" : "en";
    html.dataset.lang = lang;
    qsa("[data-en]").forEach((el) => {
      const val = el.dataset[lang];
      if (val !== undefined) el.innerHTML = val;
    });
    qsa("[data-ph-en]").forEach((el) => {
      el.placeholder = el.dataset[lang === "pt" ? "phPt" : "phEn"];
    });
    qsa("img[data-shot]").forEach((img) => {
      const name = img.dataset.shot;
      const ext = name === "demo" ? "gif" : "png";
      img.src = `images/${name}-${lang}.${ext}`;
    });
    const lb = qs("[data-lang-toggle]");
    if (lb) lb.textContent = lang === "pt" ? "EN" : "PT";
    const tObj = THEMES.find((t) => t.id === theme) || THEMES[0];
    const md = qs("[data-morph-desc]");
    if (md) md.textContent = tObj[lang];
    updateStageShot(stageShotId, false);
    renderModules();
  }

  // --- 3D Exploding Morph Scene no Hero ---
  function initMorph() {
    const scene = qs(".morph-scene");
    const app = qs(".morph-app");
    const tilt = qs(".morph-tilt");
    if (!scene || !app) return;

    const panels = {};
    function panelInner(k) {
      if (k === "topbar") return `<div class="pn-dots"><i></i><i></i><i></i><span class="pn-bar hi" style="width:140px;margin-left:18px"></span><span class="pn-bar" style="width:90px"></span><span class="pn-bar" style="width:90px"></span></div>`;
      if (k === "main") return `<div style="display:flex;justify-content:space-between;align-items:center"><span class="pn-bar hi" style="width:32%"></span><span class="pn-bar ok" style="width:14%"></span></div><svg class="pn-svg" viewBox="0 0 360 190"><g stroke="currentColor" stroke-opacity=".28" stroke-width="1.5"><line x1="180" y1="95" x2="82" y2="50"/><line x1="180" y1="95" x2="275" y2="55"/><line x1="180" y1="95" x2="105" y2="148"/><line x1="180" y1="95" x2="260" y2="144"/><line x1="82" y1="50" x2="275" y2="55"/><line x1="275" y1="55" x2="260" y2="144"/></g><circle cx="180" cy="95" r="14" fill="var(--accent)"/><circle cx="180" cy="95" r="20" fill="none" stroke="var(--online)" stroke-width="2"/><circle cx="82" cy="50" r="8" fill="var(--online)"/><circle cx="275" cy="55" r="9" fill="var(--mention)"/><circle cx="105" cy="148" r="7" fill="var(--accent)"/><circle cx="260" cy="144" r="8" fill="var(--online)"/></svg>`;
      if (k === "inspector") return `<span class="pn-bar hi" style="width:52%"></span><span class="pn-bar" style="width:84%"></span><span class="pn-bar" style="width:68%"></span><div style="margin-top:12px;height:80px;border:1px solid var(--border);border-radius:8px;background:var(--code-bg);padding:10px;display:flex;align-items:flex-end;gap:6px"><i style="flex:1;height:40%;background:var(--accent);border-radius:4px"></i><i style="flex:1;height:75%;background:var(--accent);border-radius:4px"></i><i style="flex:1;height:55%;background:var(--mention);border-radius:4px"></i><i style="flex:1;height:92%;background:var(--online);border-radius:4px"></i><i style="flex:1;height:66%;background:var(--online);border-radius:4px"></i></div><span class="pn-bar ok" style="width:46%;margin-top:auto"></span>`;
      if (k === "sidebar") return `<span class="pn-bar hi" style="width:60%"></span><span class="pn-bar" style="width:82%"></span><span class="pn-bar" style="width:70%"></span><span class="pn-bar ok" style="width:54%"></span><span class="pn-bar" style="width:76%"></span>`;
      if (k === "bottom") return `<div style="display:flex;gap:14px;height:100%;align-items:center"><span class="pn-bar hi" style="width:28%;height:14px"></span><span class="pn-bar ok" style="width:42%;height:14px"></span><span class="pn-bar" style="width:20%;height:14px"></span></div>`;
      return `<div style="display:flex;justify-content:space-between;align-items:center;height:100%"><span class="pn-bar ok" style="width:120px;height:8px"></span><span class="pn-bar" style="width:180px;height:8px"></span></div>`;
    }

    function ensure(k) {
      if (panels[k]) return panels[k];
      const el = document.createElement("div");
      el.className = "pn";
      const body = document.createElement("div");
      body.className = "pn-body";
      body.innerHTML = panelInner(k);
      const tag = document.createElement("span");
      tag.className = "pn-tag";
      el.append(body, tag);
      app.appendChild(el);
      return (panels[k] = { el, tag, rect: null, z: 30 });
    }

    function place(name, mult = 1) {
      const spec = MORPH_LAYOUTS[name] || MORPH_LAYOUTS.neon;
      spec.forEach((n, i) => {
        const p = ensure(n.k);
        const was = p.rect;
        const s = p.el.style;
        s.left = `${n.x}px`;
        s.top = `${n.y}px`;
        s.width = `${n.w}px`;
        s.height = `${n.h}px`;
        s.borderRadius = `${n.r}px`;
        p.tag.textContent = n.tag;
        p.z = n.z;
        p.rect = n;
        if (mult > 1 && was) {
          s.transition = "none";
          s.transform = `translateZ(${n.z * mult}px) translate(${was.x - n.x}px,${was.y - n.y}px) scale(${was.w / n.w},${was.h / n.h})`;
          void p.el.offsetWidth;
          s.transition = "";
          s.transitionDelay = `${i * 22}ms`;
          s.transform = `translateZ(${n.z * mult}px)`;
        } else {
          s.transitionDelay = "0ms";
          s.transform = `translateZ(${n.z * mult}px)`;
        }
      });
    }

    let busy = false;
    function morphTo(name) {
      if (calm || html.classList.contains("lite")) return place(name, 1);
      if (busy) return place(name, 1);
      busy = true;
      app.classList.add("ex");
      Object.values(panels).forEach((p) => { p.el.style.transform = `translateZ(${p.z * 2.4}px)`; });
      setTimeout(() => place(name, 2.4), 260);
      setTimeout(() => {
        app.classList.remove("ex");
        Object.values(panels).forEach((p) => { p.el.style.transitionDelay = "0ms"; p.el.style.transform = `translateZ(${p.z}px)`; });
      }, 940);
      setTimeout(() => { busy = false; }, 1320);
    }

    function fit() {
      const w = scene.clientWidth || 640;
      app.style.transform = `scale(${w / 1280})`;
      scene.style.height = `${w * 0.625}px`;
    }
    fit();
    window.addEventListener("resize", fit);
    place(theme, 1);
    morphToFn = morphTo;

    // Inclinação 3D com o ponteiro
    const hero = qs(".hero");
    if (!calm && hero && tilt && matchMedia("(hover: hover) and (pointer: fine)").matches) {
      hero.addEventListener("pointermove", (e) => {
        if (html.classList.contains("lite")) return;
        const r = hero.getBoundingClientRect();
        const x = (e.clientX - r.left) / r.width - 0.5;
        const y = (e.clientY - r.top) / r.height - 0.5;
        tilt.style.transform = `rotateY(${(x * 16).toFixed(2)}deg) rotateX(${(-y * 12).toFixed(2)}deg)`;
      }, { passive: true });
      hero.addEventListener("pointerleave", () => { tilt.style.transform = ""; });
    }
  }

  // --- Typewriter + Glitch no H1 ---
  function initHeroFx() {
    const h1 = qs(".hero h1");
    if (h1 && !calm) {
      setInterval(() => {
        if (html.classList.contains("lite")) return;
        h1.classList.add("glitching");
        setTimeout(() => h1.classList.remove("glitching"), 560);
      }, 4800);
    }
    const cmdEl = qs(".typed-cmd");
    const outEl = qs(".typed-out");
    if (!cmdEl || !outEl) return;
    const linesEn = [
      ["zig build test --summary all", " → 100% pass (0 SDL deps)"],
      ["top -p $(pidof myapp)", " → 0.0% CPU at idle"],
      ["lk.qr.encode(url)", " → ISO 18004 · 0 allocs"],
      ["lk.audio_bands.calcular()", " → 1024-pt FFT · 24 bands"],
      ["grep -c electron myapp", " → 0"],
    ];
    const linesPt = [
      ["zig build test --summary all", " → 100% passou (sem SDL)"],
      ["top -p $(pidof meuapp)", " → 0,0% CPU parado"],
      ["lk.qr.encode(url)", " → ISO 18004 · 0 alocações"],
      ["lk.audio_bands.calcular()", " → FFT 1024 pts · 24 faixas"],
      ["grep -c electron meuapp", " → 0"],
    ];
    let idx = 0, ch = 0, phase = "cmd";
    function tick() {
      const pair = (lang === "pt" ? linesPt : linesEn)[idx % linesEn.length];
      if (phase === "cmd") {
        ch++;
        cmdEl.textContent = "$ " + pair[0].slice(0, ch);
        outEl.textContent = "";
        if (ch >= pair[0].length) { phase = "out"; setTimeout(tick, 280); return; }
        setTimeout(tick, 42);
      } else {
        outEl.textContent = pair[1];
        phase = "cmd";
        ch = 0;
        idx++;
        setTimeout(tick, 2200);
      }
    }
    tick();
  }

  // --- Fundo de pixels no Hero + Spotlight + Anel do cursor ---
  function initAmbientFx() {
    if (calm) return;
    const cv = qs(".hero .pixels");
    if (cv) {
      const ctx = cv.getContext("2d");
      let pts = [];
      function setup() {
        const w = cv.clientWidth || window.innerWidth;
        const h = cv.clientHeight || 720;
        cv.width = w;
        cv.height = h;
        pts = Array.from({ length: 46 }, () => ({
          x: Math.random() * w, y: Math.random() * h,
          vx: (Math.random() - 0.5) * 0.25, vy: -0.15 - Math.random() * 0.25,
          s: 2 + Math.random() * 2.5, a: 0.15 + Math.random() * 0.45,
        }));
      }
      function draw() {
        if (!html.classList.contains("lite")) {
          const w = cv.width, h = cv.height;
          ctx.clearRect(0, 0, w, h);
          const col = getComputedStyle(html).getPropertyValue("--accent").trim() || "#ff2e97";
          ctx.fillStyle = col;
          for (const p of pts) {
            p.x += p.vx; p.y += p.vy;
            if (p.y < -10) { p.y = h + 10; p.x = Math.random() * w; }
            if (p.x < -10) p.x = w + 10;
            if (p.x > w + 10) p.x = -10;
            ctx.globalAlpha = p.a;
            ctx.fillRect(p.x, p.y, p.s, p.s);
          }
        }
        requestAnimationFrame(draw);
      }
      setup();
      window.addEventListener("resize", setup);
      requestAnimationFrame(draw);
    }

    if (matchMedia("(hover: hover) and (pointer: fine)").matches) {
      const spot = document.createElement("div");
      spot.className = "spot";
      const ring = document.createElement("div");
      ring.className = "ring";
      document.body.append(spot, ring);
      let rx = -100, ry = -100, tx = -100, ty = -100;
      window.addEventListener("pointermove", (e) => {
        if (html.classList.contains("lite")) return;
        tx = e.clientX; ty = e.clientY;
        spot.style.transform = `translate3d(${tx}px,${ty}px,0)`;
        spot.classList.add("on");
        ring.classList.add("on");
        ring.classList.toggle("big", !!e.target.closest("a,button,.flip-wrap,.shot-card,.tcard-shots"));
        const card = e.target.closest(".rules li,.stats div");
        if (card) {
          const r = card.getBoundingClientRect();
          card.style.setProperty("--gx", `${e.clientX - r.left}px`);
          card.style.setProperty("--gy", `${e.clientY - r.top}px`);
        }
      }, { passive: true });
      (function loopRing() {
        rx += (tx - rx) * 0.22;
        ry += (ty - ry) * 0.22;
        ring.style.transform = `translate3d(${rx.toFixed(1)}px,${ry.toFixed(1)}px,0)`;
        requestAnimationFrame(loopRing);
      })();
    }
  }

  // --- Sticky Feature Tour (estilo larperCord) ---
  function initTour() {
    const list = qsa(".tour-list li");
    const stage = qs(".tour-stage");
    if (!list.length || !stage) return;
    stage.innerHTML = "";
    const imgs = list.map((li, i) => {
      const srcImg = qs("img", li);
      const clone = document.createElement("img");
      clone.dataset.shot = srcImg.dataset.shot;
      clone.src = srcImg.src;
      clone.alt = srcImg.alt;
      if (i === 0) clone.classList.add("on");
      clone.addEventListener("click", () => openLightbox(clone.src, qs("h3", li)?.textContent || ""));
      stage.appendChild(clone);
      return clone;
    });

    function activate(i) {
      list.forEach((li, k) => li.classList.toggle("on", k === i));
      imgs.forEach((im, k) => im.classList.toggle("on", k === i));
    }
    activate(0);
    list.forEach((li, i) => li.addEventListener("click", () => activate(i)));

    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((en) => {
          if (en.isIntersecting) activate(list.indexOf(en.target));
        });
      },
      { rootMargin: "-35% 0px -45% 0px" }
    );
    list.forEach((li) => io.observe(li));
  }

  // --- Split-compare nas cartas de tema (hover desliza claro/escuro) ---
  function initSplitCards() {
    qsa(".tcard-shots[data-split]").forEach((card) => {
      card.addEventListener("pointermove", (e) => {
        const r = card.getBoundingClientRect();
        const pct = Math.max(0, Math.min(100, ((e.clientX - r.left) / r.width) * 100));
        card.style.setProperty("--x", `${pct.toFixed(1)}%`);
      });
      card.addEventListener("pointerleave", () => card.style.setProperty("--x", "100%"));
    });
  }

  // --- Confete ao virar o cartão 3D ---
  function burstConfetti(host) {
    const cv = qs(".confetti-layer", host);
    if (!cv || calm) return;
    cv.width = host.clientWidth;
    cv.height = host.clientHeight;
    const ctx = cv.getContext("2d");
    const cols = ["#ff2e97", "#00e5ff", "#00f5a0", "#ffb547", "#8b7bff"];
    const parts = Array.from({ length: 34 }, () => ({
      x: cv.width / 2, y: 95,
      vx: (Math.random() - 0.5) * 9, vy: -3 - Math.random() * 6,
      s: 4 + Math.random() * 4, r: Math.random() * 6, vr: (Math.random() - 0.5) * 0.25,
      c: cols[Math.floor(Math.random() * cols.length)], life: 1,
    }));
    function tick() {
      ctx.clearRect(0, 0, cv.width, cv.height);
      let alive = false;
      for (const p of parts) {
        p.x += p.vx; p.y += p.vy; p.vy += 0.28; p.r += p.vr; p.life -= 0.022;
        if (p.life <= 0) continue;
        alive = true;
        ctx.save();
        ctx.translate(p.x, p.y);
        ctx.rotate(p.r);
        ctx.globalAlpha = p.life;
        ctx.fillStyle = p.c;
        ctx.fillRect(-p.s / 2, -p.s / 2, p.s, p.s * 0.65);
        ctx.restore();
      }
      if (alive) requestAnimationFrame(tick);
      else ctx.clearRect(0, 0, cv.width, cv.height);
    }
    requestAnimationFrame(tick);
  }

  // --- Grafo interativo no Playground ---
  function initGraphLab() {
    const cv = qs("#graph-canvas");
    if (!cv) return;
    const ctx = cv.getContext("2d");
    const names = ["gateway-sp", "alpha-node", "bravo-edge", "core-db", "media-sfo", "relay-eu", "worker-01", "worker-02", "cache-rio", "sync-vault", "auth-kms", "metrics", "standby-a", "standby-b", "staging-01"];
    const edges = [[0, 1], [0, 2], [0, 3], [0, 8], [0, 10], [1, 6], [1, 7], [1, 11], [2, 4], [2, 7], [3, 6], [3, 9], [3, 10], [4, 5], [8, 9], [10, 11]];
    let nodes = [], curved = false, drag = -1, hover = -1, alpha = 1, pulseT = 0;

    function seed() {
      const w = cv.clientWidth || 620, h = cv.clientHeight || 440;
      nodes = names.map((label, i) => {
        const ang = i * 2.39996323, r = i === 0 ? 0 : 48 + Math.sqrt(i) * 40;
        return { label, x: w / 2 + Math.cos(ang) * r, y: h / 2 + Math.sin(ang) * r, vx: 0, vy: 0, deg: 0, pinned: i === 0 };
      });
      edges.forEach(([a, b]) => { nodes[a].deg++; nodes[b].deg++; });
      alpha = 1;
    }

    function resize() {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const w = cv.clientWidth || 620, h = cv.clientHeight || 440;
      cv.width = w * dpr; cv.height = h * dpr;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      if (!nodes.length) seed();
    }

    function css(v) { return getComputedStyle(html).getPropertyValue(v).trim(); }

    function step() {
      const w = cv.clientWidth || 620, h = cv.clientHeight || 440, cx = w / 2, cy = h / 2;
      if (alpha > 0.004 || drag >= 0) {
        const link = 78;
        for (let i = 0; i < nodes.length; i++) {
          if (nodes[i].deg === 0 && !nodes[i].pinned) continue;
          for (let j = i + 1; j < nodes.length; j++) {
            if (nodes[j].deg === 0 && !nodes[j].pinned) continue;
            const dx = nodes[j].x - nodes[i].x, dy = nodes[j].y - nodes[i].y;
            const dist = Math.max(Math.hypot(dx, dy), 1);
            const f = (960 / (dist * dist)) * alpha;
            const fx = (dx / dist) * f, fy = (dy / dist) * f;
            nodes[i].vx -= fx; nodes[i].vy -= fy;
            nodes[j].vx += fx; nodes[j].vy += fy;
          }
        }
        for (const [ai, bi] of edges) {
          const a = nodes[ai], b = nodes[bi], dx = b.x - a.x, dy = b.y - a.y;
          const dist = Math.max(Math.hypot(dx, dy), 1);
          const k = ((dist - link) / dist) * 0.06 * alpha;
          a.vx += dx * k; a.vy += dy * k; b.vx -= dx * k; b.vy -= dy * k;
        }
        let orp = 0;
        for (const n of nodes) {
          if (n.pinned) { if (n === nodes[0] && drag !== 0) { n.x = cx; n.y = cy; } continue; }
          if (n.deg === 0) {
            const ang = orp * 2.39996323 + 0.5, rr = Math.min(w, h) * 0.43;
            n.x += (cx + Math.cos(ang) * rr - n.x) * 0.12;
            n.y += (cy + Math.sin(ang) * rr - n.y) * 0.12;
            orp++; continue;
          }
          n.vx += (cx - n.x) * 0.002 * alpha; n.vy += (cy - n.y) * 0.002 * alpha;
          n.vx *= 0.72; n.vy *= 0.72;
          n.x = Math.max(24, Math.min(w - 24, n.x + n.vx));
          n.y = Math.max(24, Math.min(h - 24, n.y + n.vy));
        }
        if (drag < 0) alpha *= 0.985;
      }
      pulseT = (pulseT + 0.008) % 1;
      const bg = css("--code-bg"), accent = css("--accent"), online = css("--online"), mention = css("--mention"), faint = css("--faint"), text = css("--text"), border = css("--border"), overlay = css("--overlay");
      ctx.fillStyle = bg; ctx.fillRect(0, 0, w, h);
      ctx.fillStyle = faint; ctx.globalAlpha = 0.22;
      for (let gx = 20; gx < w; gx += 32) for (let gy = 20; gy < h; gy += 32) ctx.fillRect(gx, gy, 2, 2);
      ctx.globalAlpha = 1;

      const nb = new Set();
      if (hover >= 0) edges.forEach(([a, b]) => { if (a === hover) nb.add(b); if (b === hover) nb.add(a); });
      edges.forEach(([ai, bi], idx) => {
        const a = nodes[ai], b = nodes[bi], lit = hover >= 0 && (ai === hover || bi === hover);
        ctx.strokeStyle = lit ? accent : ai === 0 ? online : faint;
        ctx.globalAlpha = lit ? 0.95 : hover >= 0 ? 0.14 : 0.42;
        ctx.lineWidth = lit ? 2 : 1.25;
        ctx.beginPath(); ctx.moveTo(a.x, a.y);
        const mx = (a.x + b.x) / 2 - (b.y - a.y) * 0.14, my = (a.y + b.y) / 2 + (b.x - a.x) * 0.14;
        if (curved) ctx.quadraticCurveTo(mx, my, b.x, b.y); else ctx.lineTo(b.x, b.y);
        ctx.stroke();
        if (ai === 0 || idx % 3 === 0) {
          const t = (pulseT + (idx % 5) * 0.2) % 1;
          const u = 1 - t;
          const px = curved ? u * u * a.x + 2 * u * t * mx + t * t * b.x : a.x + (b.x - a.x) * t;
          const py = curved ? u * u * a.y + 2 * u * t * my + t * t * b.y : a.y + (b.y - a.y) * t;
          ctx.globalAlpha = hover >= 0 && !lit ? 0.15 : 0.95;
          ctx.fillStyle = ai === 0 ? online : mention;
          ctx.beginPath(); ctx.arc(px, py, 2.6, 0, Math.PI * 2); ctx.fill();
        }
      });
      ctx.globalAlpha = 1;
      nodes.forEach((n, i) => {
        const isH = i === hover, isNb = nb.has(i), dim = hover >= 0 && !isH && !isNb;
        const rad = i === 0 ? 10 : n.deg === 0 ? 4 : 5 + Math.sqrt(n.deg) * 1.4;
        ctx.globalAlpha = dim ? 0.22 : 1;
        if (i === 0) { ctx.strokeStyle = online; ctx.lineWidth = 1.8; ctx.beginPath(); ctx.arc(n.x, n.y, rad + 4.5, 0, Math.PI * 2); ctx.stroke(); }
        ctx.fillStyle = i === 0 ? accent : n.deg === 0 ? faint : i % 2 === 0 ? online : mention;
        ctx.beginPath(); ctx.arc(n.x, n.y, isH ? rad * 1.28 : rad, 0, Math.PI * 2); ctx.fill();
        if (isH || isNb || i === 0 || (hover < 0 && n.deg >= 2)) {
          ctx.font = `${isH ? 600 : 400} 11px "DM Mono", monospace`;
          const tw = ctx.measureText(n.label).width, bx = n.x - tw / 2 - 5, by = n.y + rad + 5;
          ctx.fillStyle = overlay; ctx.strokeStyle = isH ? accent : border; ctx.lineWidth = 1;
          ctx.beginPath(); ctx.roundRect(bx, by, tw + 10, 18, 4); ctx.fill(); ctx.stroke();
          ctx.fillStyle = text; ctx.fillText(n.label, n.x - tw / 2, by + 12.5);
        }
      });
      ctx.globalAlpha = 1;
      requestAnimationFrame(step);
    }

    function hit(ev) {
      const r = cv.getBoundingClientRect(), x = ev.clientX - r.left, y = ev.clientY - r.top;
      for (let i = 0; i < nodes.length; i++) if (Math.hypot(nodes[i].x - x, nodes[i].y - y) < 16) return i;
      return -1;
    }
    cv.addEventListener("pointermove", (ev) => {
      const r = cv.getBoundingClientRect();
      if (drag >= 0) { nodes[drag].x = ev.clientX - r.left; nodes[drag].y = ev.clientY - r.top; alpha = Math.max(alpha, 0.35); }
      else hover = hit(ev);
    });
    cv.addEventListener("pointerdown", (ev) => { const h = hit(ev); if (h >= 0) { drag = h; nodes[h].pinned = true; cv.setPointerCapture(ev.pointerId); } });
    cv.addEventListener("pointerup", () => { if (drag > 0) nodes[drag].pinned = false; drag = -1; });
    cv.addEventListener("pointerleave", () => { if (drag < 0) hover = -1; });
    qs("[data-graph-curved]")?.addEventListener("click", (e) => { curved = !curved; e.currentTarget.classList.toggle("on", curved); });
    qs("[data-graph-center]")?.addEventListener("click", seed);
    window.addEventListener("resize", resize);
    resize();
    requestAnimationFrame(step);
  }

  function initEq() {
    const box = qs("[data-eq-bars]");
    if (!box) return;
    box.innerHTML = Array.from({ length: 20 }, () => "<i></i>").join("");
    const bars = qsa("i", box);
    let t = 0;
    setInterval(() => {
      t += 0.24;
      bars.forEach((b, i) => {
        const v = 16 + Math.abs(Math.sin(t + i * 0.46) * 46 + Math.cos(t * 1.45 - i * 0.32) * 28);
        b.style.height = `${Math.min(100, v)}%`;
      });
    }, 90);
  }

  function initKdlPlayground() {
    const ta = qs("[data-kdl-input]");
    const st = qs("[data-kdl-status]");
    const pv = qs("[data-kdl-preview]");
    const sel = qs("[data-kdl-preset]");
    if (!ta || !st || !pv) return;
    const PRESETS = {
      neon: `meta { name "Neon" }\nmetrics { radius 12 }\ncolors {\n    bg "#080512"\n    surface "#130b26"\n    accent "#ff2e97"\n    border "#321c59"\n    text "#f0ecfa"\n}\nparts {\n    part "button:hover" border="#00e5ff" border-width=2\n}`,
      noite: `meta { name "Noite" }\nmetrics { radius 10 }\ncolors {\n    bg "#0b0e16"\n    surface "#131927"\n    accent "#8b7bff"\n    border "#263047"\n    text "#eef1f8"\n}`,
      papel: `meta { name "Papel" }\nmetrics { radius 8 }\ncolors {\n    bg "#f6f2e9"\n    surface "#fcfaf4"\n    accent "#4a5fe2"\n    border "#d8d0bf"\n    text "#1d1b18"\n}`,
      terminal: `meta { name "Terminal" }\nmetrics { radius 0 }\ncolors {\n    bg "#040a05"\n    surface "#09150b"\n    accent "#39ff7a"\n    border "#1a3820"\n    text "#d5f5da"\n}`,
    };
    function run() {
      const src = ta.value;
      const open = (src.match(/\{/g) || []).length, close = (src.match(/\}/g) || []).length;
      if (open !== close) {
        st.textContent = lang === "pt" ? `✗ Erro KDL: chaves desbalanceadas (${open} '{' vs ${close} '}')` : `✗ KDL error: unbalanced braces (${open} '{' vs ${close} '}')`;
        st.classList.add("err");
        return;
      }
      const hex = (k) => (src.match(new RegExp(`\\b${k}\\s+"(#[0-9a-fA-F]{6})"`)) || [])[1];
      const rad = (src.match(/\bradius\s+(\d+)/) || [])[1];
      for (const [k, css] of Object.entries({ bg: "--kp-bg", surface: "--kp-surface", accent: "--kp-accent", border: "--kp-border", text: "--kp-text" })) {
        const v = hex(k);
        if (v) pv.style.setProperty(css, v);
      }
      if (rad !== undefined) pv.style.setProperty("--kp-rad", `${Math.min(28, Number(rad))}px`);
      st.textContent = lang === "pt" ? "✓ Tema KDL válido · 0 avisos · recarga ao vivo" : "✓ Valid KDL theme · 0 warnings · hot reload ready";
      st.classList.remove("err");
    }
    ta.value = PRESETS.neon;
    run();
    ta.addEventListener("input", run);
    sel?.addEventListener("change", () => { ta.value = PRESETS[sel.value] || PRESETS.neon; run(); });
    qs("[data-kdl-reset]")?.addEventListener("click", () => { ta.value = PRESETS[sel?.value || "neon"]; run(); });
    qs("[data-kdl-break]")?.addEventListener("click", () => { ta.value = ta.value.replace(/\}\s*$/, ""); run(); });
  }

  // --- Catálogo de Módulos ---
  let modCat = "all", modQuery = "";
  function renderModules() {
    const grid = qs("[data-mod-grid]");
    if (!grid) return;
    const q = modQuery.trim().toLowerCase();
    const list = MODULES.filter((m) => (modCat === "all" || m.cat === modCat) && (!q || m.id.toLowerCase().includes(q) || m[lang].toLowerCase().includes(q) || m.src.toLowerCase().includes(q)));
    grid.innerHTML = list.map((m) => `<article class="mod-card"><div class="mod-card-top"><code>${m.id}</code><span class="mod-cat">${m.cat}</span></div><p>${m[lang]}</p><a href="https://github.com/RshaCuDeVidro/LarperKit/blob/main/${m.src}" target="_blank" rel="noopener">${m.src} ↗</a></article>`).join("");
  }

  // --- Lightbox ---
  function openLightbox(src, caption) {
    const bg = qs("#lightbox-modal"), img = qs("#lightbox-img"), cap = qs("#lightbox-cap");
    if (!bg || !img) return;
    img.src = src;
    if (cap) cap.textContent = caption || "";
    bg.classList.add("open");
  }

  // --- Paleta Ctrl+K com pontuação fuzzy igual a lk.fuzzy ---
  function initPalette() {
    const bg = qs("#palette-modal"), inp = qs("#palette-input"), list = qs("#palette-list");
    if (!bg || !inp || !list) return;
    let sel = 0, filtered = [];
    const norm = (s) => s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    function fuzzyScore(q, text) {
      if (!q) return 1;
      const t = norm(text); let i = 0, last = -2, s = 0;
      for (const ch of q) {
        const at = t.indexOf(ch, i);
        if (at < 0) return 0;
        s += at === last + 1 ? 4 : 1;
        if (at === 0 || " :-/.".includes(t[at - 1])) s += 5;
        last = at; i = at + 1;
      }
      return s - t.length * 0.01;
    }
    function getCommands() {
      const lite = html.classList.contains("lite");
      return [
        ...THEMES.map((t) => ({ label: `${lang === "pt" ? "Tema" : "Theme"}: ${t.name}`, hint: t.id === theme ? "✓" : "F2", run: () => setTheme(t.id) })),
        { label: lang === "pt" ? "Trocar idioma (English / Português)" : "Switch language (EN / PT-BR)", hint: "i18n", run: () => applyLang(lang === "pt" ? "en" : "pt") },
        { label: lite ? (lang === "pt" ? "Efeitos: ligar todos" : "Effects: turn all on") : (lang === "pt" ? "Efeitos: modo leve" : "Effects: lite mode"), hint: "fx", run: () => { html.classList.toggle("lite"); localStorage.setItem("lk-fx", html.classList.contains("lite") ? "lite" : "full"); } },
        { label: lang === "pt" ? "Seção: Playground Interativo" : "Section: Live Playground", hint: "#playground", run: () => (location.href = "index.html#playground") },
        { label: lang === "pt" ? "Seção: Tour dos Recursos" : "Section: Feature Tour", hint: "#tour", run: () => (location.href = "index.html#tour") },
        { label: lang === "pt" ? "Seção: Galeria de Temas" : "Section: Theme Wall", hint: "#gallery", run: () => (location.href = "index.html#gallery") },
        { label: lang === "pt" ? "Seção: Módulos lk.*" : "Section: Modules lk.*", hint: "#modules", run: () => (location.href = "index.html#modules") },
        { label: lang === "pt" ? "Abrir Guia Completo" : "Open Guide", hint: "guide.html", run: () => (location.href = "guide.html") },
        { label: lang === "pt" ? "Abrir Referência da API" : "Open API Reference", hint: "api.html", run: () => (location.href = "api.html") },
        ...MODULES.map((m) => ({ label: m.id, hint: m.src, run: () => window.open(`https://github.com/RshaCuDeVidro/LarperKit/blob/main/${m.src}`, "_blank") })),
      ];
    }
    function render() {
      const q = norm(inp.value.trim());
      filtered = getCommands().map((c) => ({ c, s: Math.max(fuzzyScore(q, c.label), fuzzyScore(q, c.hint) * 0.8) })).filter((x) => x.s > 0).sort((a, b) => b.s - a.s).slice(0, 14).map((x) => x.c);
      sel = Math.min(sel, Math.max(0, filtered.length - 1));
      list.innerHTML = filtered.map((c, i) => `<button type="button" class="palette-item ${i === sel ? "sel" : ""}" data-pi="${i}"><span>${c.label}</span><small>${c.hint}</small></button>`).join("");
      qsa(".palette-item", list).forEach((b) => b.addEventListener("click", () => { filtered[Number(b.dataset.pi)]?.run(); close(); }));
    }
    function open() { bg.classList.add("open"); inp.value = ""; sel = 0; render(); inp.focus(); }
    function close() { bg.classList.remove("open"); }
    inp.addEventListener("input", () => { sel = 0; render(); });
    inp.addEventListener("keydown", (e) => {
      if (e.key === "ArrowDown") { e.preventDefault(); sel = (sel + 1) % Math.max(1, filtered.length); render(); }
      else if (e.key === "ArrowUp") { e.preventDefault(); sel = (sel - 1 + filtered.length) % Math.max(1, filtered.length); render(); }
      else if (e.key === "Enter" && filtered[sel]) { e.preventDefault(); filtered[sel].run(); close(); }
      else if (e.key === "Escape") close();
    });
    bg.addEventListener("click", (e) => { if (e.target === bg) close(); });
    qsa("[data-open-palette]").forEach((b) => b.addEventListener("click", open));
    window.addEventListener("keydown", (e) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") { e.preventDefault(); bg.classList.contains("open") ? close() : open(); }
      else if (e.key === "F2") { e.preventDefault(); nextTheme(); }
      else if (e.key === "Escape") { qs("#lightbox-modal")?.classList.remove("open"); }
    });
  }

  // --- Reveal ao rolar + Statusbar ---
  function initScrollAndBar() {
    const rev = qsa(".reveal");
    if (rev.length) {
      const io = new IntersectionObserver((entries) => {
        entries.forEach((e) => { if (e.isIntersecting) { e.target.classList.add("seen"); io.unobserve(e.target); } });
      }, { rootMargin: "0px 0px -60px 0px" });
      rev.forEach((el) => io.observe(el));
    }
    const prog = qs(".sb-prog"), pos = qs(".sb-pos"), clock = qs(".sb-clock");
    function onScroll() {
      const h = Math.max(document.documentElement.scrollHeight - window.innerHeight, 1);
      const pct = Math.min(1, Math.max(0, window.scrollY / h));
      if (prog) prog.style.transform = `scaleX(${pct.toFixed(4)})`;
      if (pos) pos.textContent = pct < 0.005 ? (lang === "pt" ? "topo" : "top") : pct > 0.995 ? (lang === "pt" ? "fim" : "bot") : `${Math.round(pct * 100)}%`;
    }
    function tick() { if (clock) clock.textContent = new Date().toTimeString().slice(0, 5); }
    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll(); tick(); setInterval(tick, 15000);
  }

  document.addEventListener("DOMContentLoaded", () => {
    qsa("[data-apply-theme]").forEach((b) => b.addEventListener("click", () => setTheme(b.dataset.applyTheme)));
    qsa("[data-next-theme]").forEach((b) => b.addEventListener("click", nextTheme));
    qs("[data-lang-toggle]")?.addEventListener("click", () => applyLang(lang === "pt" ? "en" : "pt"));
    qs(".nav-burger")?.addEventListener("click", () => qs(".nav")?.classList.toggle("open"));

    // Stage switcher + tilt
    qsa("[data-stage-btn]").forEach((b) => b.addEventListener("click", () => updateStageShot(b.dataset.stageBtn, true)));
    const stWrap = qs(".stage"), stTilt = qs(".stage-tilt");
    if (!calm && stWrap && stTilt && matchMedia("(hover: hover) and (pointer: fine)").matches) {
      stWrap.addEventListener("pointermove", (e) => {
        if (html.classList.contains("lite")) return;
        const r = stWrap.getBoundingClientRect();
        const x = (e.clientX - r.left) / r.width - 0.5, y = (e.clientY - r.top) / r.height - 0.5;
        stTilt.style.transform = `rotateY(${(x * 8).toFixed(2)}deg) rotateX(${(-y * 6).toFixed(2)}deg)`;
      }, { passive: true });
      stWrap.addEventListener("pointerleave", () => { stTilt.style.transform = ""; });
    }

    // Flip 3D + confete real
    const flip = qs("[data-flip-card]");
    flip?.addEventListener("click", () => {
      flip.classList.toggle("flipped");
      burstConfetti(flip.closest(".lab-side"));
    });

    // Abas do playground
    qsa(".pg-tab").forEach((t) => t.addEventListener("click", () => {
      qsa(".pg-tab").forEach((x) => x.classList.remove("active"));
      t.classList.add("active");
      qsa(".pg-panel").forEach((p) => (p.hidden = p.dataset.panel !== t.dataset.target));
    }));

    // Módulos
    qs("[data-mod-search]")?.addEventListener("input", (e) => { modQuery = e.target.value; renderModules(); });
    qsa("[data-mod-cat]").forEach((c) => c.addEventListener("click", () => {
      modCat = c.dataset.modCat;
      qsa("[data-mod-cat]").forEach((x) => x.classList.remove("active"));
      c.classList.add("active");
      renderModules();
    }));

    // Lightbox em cards que não trocam tema
    qs("#lightbox-modal")?.addEventListener("click", (e) => {
      if (e.target.id === "lightbox-modal" || e.target.closest("[data-close-lb]")) qs("#lightbox-modal").classList.remove("open");
    });
    qsa("[data-zoom-shot]").forEach((btn) => btn.addEventListener("click", () => {
      const im = qs("img", btn);
      if (im) openLightbox(im.src, btn.dataset.zoomShot);
    }));

    // Copiar comandos
    qsa("[data-copy]").forEach((btn) => btn.addEventListener("click", () => {
      navigator.clipboard?.writeText(btn.dataset.copy);
      const prev = btn.textContent;
      btn.textContent = lang === "pt" ? "copiado!" : "copied!";
      setTimeout(() => (btn.textContent = prev), 1400);
    }));

    initMorph();
    setTheme(theme, true);
    applyLang(lang);
    initHeroFx();
    initAmbientFx();
    initTour();
    initSplitCards();
    initGraphLab();
    initEq();
    initKdlPlayground();
    initPalette();
    initScrollAndBar();
  });
})();
