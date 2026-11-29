/* LarperKit site: temas ao vivo (F2), i18n EN/PT, paleta Ctrl+K, grafo interativo, flip 3D, playground KDL e lightbox. */
(() => {
  const THEMES = [
    { id: "noite", name: "Noite", shot: "demo" },
    { id: "papel", name: "Papel", shot: "settings-paper" },
    { id: "terminal", name: "Terminal", shot: "dashboard-terminal" },
    { id: "neon", name: "Neon", shot: "motion" },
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

  const html = document.documentElement;
  const qs = (s, r = document) => r.querySelector(s);
  const qsa = (s, r = document) => [...r.querySelectorAll(s)];

  // --- Idioma (EN / PT) ---
  function detectLang() {
    const p = new URLSearchParams(location.search).get("lang");
    if (p === "pt" || p === "en") return p;
    const saved = localStorage.getItem("lk-lang");
    if (saved === "pt" || saved === "en") return saved;
    return (navigator.language || "").toLowerCase().startsWith("pt") ? "pt" : "en";
  }

  let lang = detectLang();
  let theme = localStorage.getItem("lk-theme") || "noite";
  if (!THEMES.some((t) => t.id === theme)) theme = "noite";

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
    const langBtn = qs("[data-lang-toggle]");
    if (langBtn) langBtn.textContent = lang === "pt" ? "EN" : "PT";
    renderModules();
    updateHeroShot();
  }

  function applyTheme(next) {
    theme = next;
    localStorage.setItem("lk-theme", theme);
    html.dataset.theme = theme;
    qsa("[data-apply-theme]").forEach((b) => {
      b.setAttribute("aria-selected", b.dataset.applyTheme === theme ? "true" : "false");
    });
    const sbName = qs("[data-theme-name]");
    const tObj = THEMES.find((t) => t.id === theme) || THEMES[0];
    if (sbName) sbName.textContent = tObj.name;
    updateHeroShot();
  }

  function nextTheme() {
    const i = THEMES.findIndex((t) => t.id === theme);
    applyTheme(THEMES[(i + 1) % THEMES.length].id);
  }

  function updateHeroShot() {
    const heroImg = qs("[data-hero-shot]");
    if (!heroImg) return;
    const tObj = THEMES.find((t) => t.id === theme) || THEMES[0];
    const ext = tObj.shot === "demo" ? "gif" : "png";
    heroImg.src = `images/${tObj.shot}-${lang}.${ext}`;
    const title = qs("[data-win-title]");
    if (title) title.textContent = `larperkit · ${tObj.id}.kdl`;
  }

  // --- Catálogo de Módulos ---
  let modCat = "all";
  let modQuery = "";

  function renderModules() {
    const grid = qs("[data-mod-grid]");
    if (!grid) return;
    const q = modQuery.trim().toLowerCase();
    const list = MODULES.filter((m) => {
      if (modCat !== "all" && m.cat !== modCat) return false;
      if (!q) return true;
      return m.id.toLowerCase().includes(q) || m[lang].toLowerCase().includes(q) || m.src.toLowerCase().includes(q);
    });
    grid.innerHTML = list
      .map(
        (m) => `
      <article class="mod-card">
        <div class="mod-card-top">
          <code>${m.id}</code>
          <span class="mod-cat">${m.cat}</span>
        </div>
        <p>${m[lang]}</p>
        <a href="https://github.com/RshaCuDeVidro/LarperKit/blob/main/${m.src}" target="_blank" rel="noopener">${m.src} ↗</a>
      </article>`
      )
      .join("");
  }

  // --- Playground: Grafo de Forças interativo em Canvas ---
  function initGraphLab() {
    const cv = qs("#graph-canvas");
    if (!cv) return;
    const ctx = cv.getContext("2d");
    const names = [
      "gateway-sp", "alpha-node", "bravo-edge", "core-db", "media-sfo",
      "relay-eu", "worker-01", "worker-02", "cache-rio", "sync-vault",
      "auth-kms", "metrics", "standby-a", "standby-b", "staging-01"
    ];
    const edges = [
      [0, 1], [0, 2], [0, 3], [0, 8], [0, 10],
      [1, 6], [1, 7], [1, 11], [2, 4], [2, 7],
      [3, 6], [3, 9], [3, 10], [4, 5], [8, 9], [10, 11]
    ];
    let nodes = [];
    let curved = false;
    let drag = -1;
    let hover = -1;
    let alpha = 1;
    let pulseT = 0;

    function seed() {
      const w = cv.clientWidth || 620;
      const h = cv.clientHeight || 420;
      nodes = names.map((label, i) => {
        const ang = i * 2.39996323;
        const r = i === 0 ? 0 : 45 + Math.sqrt(i) * 38;
        return {
          label,
          x: w / 2 + Math.cos(ang) * r,
          y: h / 2 + Math.sin(ang) * r,
          vx: 0,
          vy: 0,
          deg: 0,
          pinned: i === 0,
        };
      });
      edges.forEach(([a, b]) => {
        nodes[a].deg++;
        nodes[b].deg++;
      });
      alpha = 1;
    }

    function resize() {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const w = cv.clientWidth || 620;
      const h = cv.clientHeight || 420;
      cv.width = w * dpr;
      cv.height = h * dpr;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      if (!nodes.length) seed();
    }

    function cssVar(name) {
      return getComputedStyle(html).getPropertyValue(name).trim();
    }

    function step() {
      const w = cv.clientWidth || 620;
      const h = cv.clientHeight || 420;
      const cx = w / 2;
      const cy = h / 2;
      if (alpha > 0.004 || drag >= 0) {
        const link = 76;
        for (let i = 0; i < nodes.length; i++) {
          if (nodes[i].deg === 0 && !nodes[i].pinned) continue;
          for (let j = i + 1; j < nodes.length; j++) {
            if (nodes[j].deg === 0 && !nodes[j].pinned) continue;
            const dx = nodes[j].x - nodes[i].x;
            const dy = nodes[j].y - nodes[i].y;
            const dist = Math.max(Math.hypot(dx, dy), 1);
            const f = (920 / (dist * dist)) * alpha;
            const fx = (dx / dist) * f;
            const fy = (dy / dist) * f;
            nodes[i].vx -= fx;
            nodes[i].vy -= fy;
            nodes[j].vx += fx;
            nodes[j].vy += fy;
          }
        }
        for (const [ai, bi] of edges) {
          const a = nodes[ai], b = nodes[bi];
          const dx = b.x - a.x, dy = b.y - a.y;
          const dist = Math.max(Math.hypot(dx, dy), 1);
          const k = ((dist - link) / dist) * 0.06 * alpha;
          a.vx += dx * k; a.vy += dy * k;
          b.vx -= dx * k; b.vy -= dy * k;
        }
        let orp = 0;
        for (const n of nodes) {
          if (n.pinned) {
            if (n === nodes[0] && drag !== 0) { n.x = cx; n.y = cy; }
            continue;
          }
          if (n.deg === 0) {
            const ang = orp * 2.39996323 + 0.5;
            const rr = Math.min(w, h) * 0.42;
            n.x += (cx + Math.cos(ang) * rr - n.x) * 0.12;
            n.y += (cy + Math.sin(ang) * rr - n.y) * 0.12;
            orp++;
            continue;
          }
          n.vx += (cx - n.x) * 0.002 * alpha;
          n.vy += (cy - n.y) * 0.002 * alpha;
          n.vx *= 0.72;
          n.vy *= 0.72;
          n.x = Math.max(24, Math.min(w - 24, n.x + n.vx));
          n.y = Math.max(24, Math.min(h - 24, n.y + n.vy));
        }
        if (drag < 0) alpha *= 0.985;
      }

      pulseT = (pulseT + 0.008) % 1;
      const bg = cssVar("--code-bg") || "#0a0d14";
      const accent = cssVar("--accent") || "#8b7bff";
      const online = cssVar("--online") || "#3ddc97";
      const faint = cssVar("--faint") || "#5c657d";
      const text = cssVar("--text") || "#eef1f8";
      const border = cssVar("--border") || "#252c3e";
      const overlay = cssVar("--overlay") || "#161b28";

      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, w, h);

      // Grade pontilhada adaptativa
      ctx.fillStyle = faint;
      ctx.globalAlpha = 0.22;
      for (let gx = 20; gx < w; gx += 32) {
        for (let gy = 20; gy < h; gy += 32) ctx.fillRect(gx, gy, 2, 2);
      }
      ctx.globalAlpha = 1;

      const nb = new Set();
      if (hover >= 0) {
        edges.forEach(([a, b]) => {
          if (a === hover) nb.add(b);
          if (b === hover) nb.add(a);
        });
      }

      // Arestas + pacotes pulsando
      edges.forEach(([ai, bi], idx) => {
        const a = nodes[ai], b = nodes[bi];
        const lit = hover >= 0 && (ai === hover || bi === hover);
        ctx.strokeStyle = lit ? accent : ai === 0 ? online : faint;
        ctx.globalAlpha = lit ? 0.95 : hover >= 0 ? 0.14 : 0.42;
        ctx.lineWidth = lit ? 2 : 1.25;
        ctx.beginPath();
        ctx.moveTo(a.x, a.y);
        const mx = (a.x + b.x) / 2 - (b.y - a.y) * 0.14;
        const my = (a.y + b.y) / 2 + (b.x - a.x) * 0.14;
        if (curved) ctx.quadraticCurveTo(mx, my, b.x, b.y);
        else ctx.lineTo(b.x, b.y);
        ctx.stroke();

        if (ai === 0 || idx % 3 === 0) {
          const t = (pulseT + (idx % 5) * 0.2) % 1;
          let px, py;
          if (curved) {
            const u = 1 - t;
            px = u * u * a.x + 2 * u * t * mx + t * t * b.x;
            py = u * u * a.y + 2 * u * t * my + t * t * b.y;
          } else {
            px = a.x + (b.x - a.x) * t;
            py = a.y + (b.y - a.y) * t;
          }
          ctx.globalAlpha = hover >= 0 && !lit ? 0.15 : 0.95;
          ctx.fillStyle = ai === 0 ? online : accent;
          ctx.beginPath();
          ctx.arc(px, py, 2.5, 0, Math.PI * 2);
          ctx.fill();
        }
      });

      // Nós e rótulos
      ctx.globalAlpha = 1;
      nodes.forEach((n, i) => {
        const isH = i === hover;
        const isNb = nb.has(i);
        const dim = hover >= 0 && !isH && !isNb;
        const rad = i === 0 ? 10 : n.deg === 0 ? 4 : 5 + Math.sqrt(n.deg) * 1.4;
        ctx.globalAlpha = dim ? 0.22 : 1;
        if (i === 0) {
          ctx.strokeStyle = online;
          ctx.lineWidth = 1.8;
          ctx.beginPath();
          ctx.arc(n.x, n.y, rad + 4.5, 0, Math.PI * 2);
          ctx.stroke();
        }
        ctx.fillStyle = i === 0 ? accent : n.deg === 0 ? faint : i % 2 === 0 ? online : accent;
        ctx.beginPath();
        ctx.arc(n.x, n.y, isH ? rad * 1.25 : rad, 0, Math.PI * 2);
        ctx.fill();

        if (isH || isNb || i === 0 || (hover < 0 && n.deg >= 2)) {
          ctx.font = `${isH ? 600 : 400} 11px "DM Mono", monospace`;
          const tw = ctx.measureText(n.label).width;
          const bx = n.x - tw / 2 - 5, by = n.y + rad + 5;
          ctx.fillStyle = overlay;
          ctx.strokeStyle = isH ? accent : border;
          ctx.lineWidth = 1;
          ctx.beginPath();
          ctx.roundRect(bx, by, tw + 10, 18, 5);
          ctx.fill();
          ctx.stroke();
          ctx.fillStyle = text;
          ctx.fillText(n.label, n.x - tw / 2, by + 12.5);
        }
      });
      ctx.globalAlpha = 1;
      requestAnimationFrame(step);
    }

    function hit(ev) {
      const r = cv.getBoundingClientRect();
      const x = ev.clientX - r.left, y = ev.clientY - r.top;
      for (let i = 0; i < nodes.length; i++) {
        if (Math.hypot(nodes[i].x - x, nodes[i].y - y) < 16) return i;
      }
      return -1;
    }

    cv.addEventListener("pointermove", (ev) => {
      const r = cv.getBoundingClientRect();
      if (drag >= 0) {
        nodes[drag].x = ev.clientX - r.left;
        nodes[drag].y = ev.clientY - r.top;
        alpha = Math.max(alpha, 0.35);
      } else {
        hover = hit(ev);
      }
    });
    cv.addEventListener("pointerdown", (ev) => {
      const h = hit(ev);
      if (h >= 0) {
        drag = h;
        nodes[h].pinned = true;
        cv.setPointerCapture(ev.pointerId);
      }
    });
    cv.addEventListener("pointerup", () => {
      if (drag > 0) nodes[drag].pinned = false;
      drag = -1;
    });
    cv.addEventListener("pointerleave", () => { if (drag < 0) hover = -1; });

    qs("[data-graph-curved]")?.addEventListener("click", (e) => {
      curved = !curved;
      e.currentTarget.classList.toggle("on", curved);
    });
    qs("[data-graph-center]")?.addEventListener("click", () => seed());

    window.addEventListener("resize", resize);
    resize();
    requestAnimationFrame(step);
  }

  // --- Equalizador ao vivo no Lab ---
  function initEq() {
    const box = qs("[data-eq-bars]");
    if (!box) return;
    box.innerHTML = Array.from({ length: 20 }, () => "<i></i>").join("");
    const bars = qsa("i", box);
    let t = 0;
    setInterval(() => {
      t += 0.22;
      bars.forEach((b, i) => {
        const v = 18 + Math.abs(Math.sin(t + i * 0.45) * 44 + Math.cos(t * 1.4 - i * 0.3) * 28);
        b.style.height = `${Math.min(100, v)}%`;
      });
    }, 90);
  }

  // --- Playground KDL ao vivo ---
  function initKdlPlayground() {
    const ta = qs("[data-kdl-input]");
    const st = qs("[data-kdl-status]");
    const pv = qs("[data-kdl-preview]");
    if (!ta || !st || !pv) return;

    const DEFAULT_KDL = `meta { name "Custom Theme" }
metrics { radius 12 }
colors {
    bg "#0e111a"
    surface "#171c2b"
    accent "#8b7bff"
    border "#2b334a"
    text "#eef1f8"
}`;

    function parseAndApply() {
      const src = ta.value;
      const open = (src.match(/\{/g) || []).length;
      const close = (src.match(/\}/g) || []).length;
      if (open !== close) {
        st.textContent = lang === "pt" ? `Erro KDL: chaves desbalanceadas (${open} '{' vs ${close} '}')` : `KDL error: unbalanced braces (${open} '{' vs ${close} '}')`;
        st.classList.add("err");
        return;
      }
      const getHex = (key) => {
        const m = src.match(new RegExp(`\\b${key}\\s+"(#[0-9a-fA-F]{6})"`));
        return m ? m[1] : null;
      };
      const rad = src.match(/\bradius\s+(\d+)/);
      const map = { bg: "--kp-bg", surface: "--kp-surface", accent: "--kp-accent", border: "--kp-border", text: "--kp-text" };
      for (const [k, css] of Object.entries(map)) {
        const v = getHex(k);
        if (v) pv.style.setProperty(css, v);
      }
      if (rad) pv.style.setProperty("--kp-rad", `${Math.min(28, Number(rad[1]))}px`);
      st.textContent = lang === "pt" ? "✓ Tema KDL válido · 0 avisos (recarga instantânea)" : "✓ Valid KDL theme · 0 warnings (hot reload ready)";
      st.classList.remove("err");
    }

    ta.value = DEFAULT_KDL;
    parseAndApply();
    ta.addEventListener("input", parseAndApply);
    qs("[data-kdl-reset]")?.addEventListener("click", () => { ta.value = DEFAULT_KDL; parseAndApply(); });
    qs("[data-kdl-break]")?.addEventListener("click", () => { ta.value = DEFAULT_KDL.slice(0, -2); parseAndApply(); });
  }

  // --- Paleta Ctrl+K ---
  function initPalette() {
    const bg = qs("#palette-modal");
    const inp = qs("#palette-input");
    const list = qs("#palette-list");
    if (!bg || !inp || !list) return;
    let sel = 0;

    function getCommands() {
      return [
        { label: lang === "pt" ? "Tema: Noite" : "Theme: Night", hint: "F2", run: () => applyTheme("noite") },
        { label: lang === "pt" ? "Tema: Papel (claro)" : "Theme: Paper (light)", hint: "F2", run: () => applyTheme("papel") },
        { label: lang === "pt" ? "Tema: Terminal (CRT)" : "Theme: Terminal (CRT)", hint: "F2", run: () => applyTheme("terminal") },
        { label: lang === "pt" ? "Tema: Neon" : "Theme: Neon", hint: "F2", run: () => applyTheme("neon") },
        { label: lang === "pt" ? "Trocar idioma (English / Português)" : "Switch language (EN / PT-BR)", hint: "i18n", run: () => applyLang(lang === "pt" ? "en" : "pt") },
        { label: lang === "pt" ? "Ir para Playground Interativo" : "Jump to Live Playground", hint: "#playground", run: () => (location.href = "index.html#playground") },
        { label: lang === "pt" ? "Ir para Galeria da Vitrine" : "Jump to Gallery", hint: "#gallery", run: () => (location.href = "index.html#gallery") },
        { label: lang === "pt" ? "Ir para Módulos" : "Jump to Modules", hint: "#modules", run: () => (location.href = "index.html#modules") },
        { label: lang === "pt" ? "Abrir Guia Completo" : "Open Guide", hint: "guide.html", run: () => (location.href = "guide.html") },
        { label: lang === "pt" ? "Abrir Referência da API" : "Open API Reference", hint: "api.html", run: () => (location.href = "api.html") },
        { label: "GitHub · RshaCuDeVidro/LarperKit", hint: "v0.3.0", run: () => window.open("https://github.com/RshaCuDeVidro/LarperKit", "_blank") },
      ];
    }

    let filtered = [];
    function render() {
      const q = inp.value.trim().toLowerCase();
      filtered = getCommands().filter((c) => !q || c.label.toLowerCase().includes(q) || c.hint.toLowerCase().includes(q));
      sel = Math.min(sel, Math.max(0, filtered.length - 1));
      list.innerHTML = filtered
        .map((c, i) => `<button type="button" class="palette-item ${i === sel ? "sel" : ""}" data-pi="${i}"><span>${c.label}</span><small>${c.hint}</small></button>`)
        .join("");
      qsa(".palette-item", list).forEach((b) =>
        b.addEventListener("click", () => {
          filtered[Number(b.dataset.pi)]?.run();
          close();
        })
      );
    }

    function open() {
      bg.classList.add("open");
      inp.value = "";
      sel = 0;
      render();
      inp.focus();
    }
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
    });
  }

  // --- Lightbox da galeria ---
  function initLightbox() {
    const bg = qs("#lightbox-modal");
    const img = qs("#lightbox-img");
    const cap = qs("#lightbox-cap");
    if (!bg || !img || !cap) return;
    qsa(".shot-card").forEach((card) => {
      card.addEventListener("click", () => {
        const cImg = qs("img", card);
        const title = qs("strong", card)?.textContent || "";
        img.src = cImg.src;
        img.alt = cImg.alt;
        cap.textContent = title;
        bg.classList.add("open");
      });
    });
    bg.addEventListener("click", (e) => { if (e.target === bg || e.target.closest("[data-close-lb]")) bg.classList.remove("open"); });
    window.addEventListener("keydown", (e) => { if (e.key === "Escape") bg.classList.remove("open"); });
  }

  // --- Barra de status (progresso de rolagem + relógio) ---
  function initStatusBar() {
    const prog = qs(".sb-prog");
    const pos = qs(".sb-pos");
    const clock = qs(".sb-clock");
    function onScroll() {
      const h = document.documentElement.scrollHeight - window.innerHeight;
      const pct = h > 0 ? Math.min(1, Math.max(0, window.scrollY / h)) : 0;
      if (prog) prog.style.transform = `scaleX(${pct})`;
      if (pos) pos.textContent = `${Math.round(pct * 100)}%`;
    }
    function tickClock() {
      if (!clock) return;
      const d = new Date();
      clock.textContent = d.toTimeString().slice(0, 5);
    }
    window.addEventListener("scroll", onScroll, { passive: true });
    onScroll();
    tickClock();
    setInterval(tickClock, 15000);
  }

  // --- Eventos gerais ---
  document.addEventListener("DOMContentLoaded", () => {
    qsa("[data-apply-theme]").forEach((b) => b.addEventListener("click", () => applyTheme(b.dataset.applyTheme)));
    qs("[data-next-theme]")?.addEventListener("click", nextTheme);
    qs("[data-lang-toggle]")?.addEventListener("click", () => applyLang(lang === "pt" ? "en" : "pt"));

    // Menu mobile
    const burger = qs(".nav-burger");
    const nav = qs(".nav");
    burger?.addEventListener("click", () => nav?.classList.toggle("open"));

    // Flip 3D
    qs("[data-flip-card]")?.addEventListener("click", (e) => e.currentTarget.classList.toggle("flipped"));

    // Abas do playground
    qsa(".pg-tab").forEach((t) => {
      t.addEventListener("click", () => {
        qsa(".pg-tab").forEach((x) => x.classList.remove("active"));
        t.classList.add("active");
        qsa(".pg-panel").forEach((p) => (p.hidden = p.dataset.panel !== t.dataset.target));
      });
    });

    // Busca & filtros de módulos
    qs("[data-mod-search]")?.addEventListener("input", (e) => { modQuery = e.target.value; renderModules(); });
    qsa("[data-mod-cat]").forEach((c) => {
      c.addEventListener("click", () => {
        modCat = c.dataset.modCat;
        qsa("[data-mod-cat]").forEach((x) => x.classList.remove("active"));
        c.classList.add("active");
        renderModules();
      });
    });

    // Copiar comandos
    qsa("[data-copy]").forEach((btn) => {
      btn.addEventListener("click", () => {
        navigator.clipboard?.writeText(btn.dataset.copy);
        const prev = btn.textContent;
        btn.textContent = lang === "pt" ? "copiado!" : "copied!";
        setTimeout(() => (btn.textContent = prev), 1400);
      });
    });

    applyTheme(theme);
    applyLang(lang);
    initGraphLab();
    initEq();
    initKdlPlayground();
    initPalette();
    initLightbox();
    initStatusBar();
  });
})();
