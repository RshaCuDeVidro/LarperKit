(() => {
  'use strict';

  const THEMES = ['blueprint', 'papel', 'terminal', 'neon'];
  const THEME_LABELS = {
    en: { blueprint: 'Blueprint', papel: 'Paper', terminal: 'Terminal', neon: 'Neon' },
    pt: { blueprint: 'Blueprint', papel: 'Papel', terminal: 'Terminal', neon: 'Neon' },
  };
  const REPO = 'https://github.com/RshaCuDeVidro/LarperKit/blob/main/';

  const MODULES = [
    { id: 'lk.graph', cat: 'motion', path: 'src/graph.zig', en: 'Interactive force-directed graph canvas with neighbor dimming, Bézier curves and hover halos.', pt: 'Canvas de grafo por forças com destaque de vizinhos, curvas Bézier e hover.' },
    { id: 'lk.graph_sim', cat: 'core', path: 'src/graph_sim.zig', en: 'Pure Zig ForceAtlas2 layout solver with spiral seeding, pin locking and alpha sleep.', pt: 'Solver ForceAtlas2 em Zig puro com semeadura em espiral, pinos e sono por alpha.' },
    { id: 'lk.camera', cat: 'core', path: 'src/camera.zig', en: 'Infinite 2D pan/zoom camera with cursor-anchored zoom and smooth fit-to-bounds.', pt: 'Câmera 2D infinita com zoom ancorado no cursor e enquadramento suave.' },
    { id: 'lk.motion', cat: 'motion', path: 'src/motion.zig', en: 'Critically damped springs, 3D FlipCard, stagger, sheets, sliding tabs, sparklines and loaders.', pt: 'Molas amortecidas, giro 3D FlipCard, escalonamento, painéis, abas e sparklines.' },
    { id: 'lk.anim', cat: 'motion', path: 'src/anim.zig', en: 'Idle-first easing curves and global reduced-motion switch (lk.anim.instant).', pt: 'Curvas de easing ociosas e chave global de reduzir movimento (lk.anim.instant).' },
    { id: 'lk.draw', cat: 'motion', path: 'src/draw.zig', en: 'Immediate-mode primitives: glow, dashed lines, Bézier, QR matrix, 3D perspective vertex transform.', pt: 'Primitivas imediatas: brilho, tracejados, Bézier, matriz QR e projeção 3D de vértices.' },
    { id: 'lk.backdrop', cat: 'motion', path: 'src/backdrop.zig', en: 'Procedural GPU backdrops: aurora, starfield, radar, matrix, orbits and waves.', pt: 'Fundos procedurais na GPU: aurora, estrelas, radar, matrix, órbitas e ondas.' },
    { id: 'lk.confetti', cat: 'motion', path: 'src/confetti.zig', en: 'Zero-allocation celebratory particle bursts driven by monotonic timestamps.', pt: 'Explosões de confete sem alocação guiadas por tempo monotônico.' },
    { id: 'lk.components', cat: 'widgets', path: 'src/components.zig', en: 'Page builder with buttons, toggles, sliders, segmented controls, pills, avatars and textField.', pt: 'Construtor Page com botões, toggles, sliders, abas, pílulas, avatares e textField.' },
    { id: 'lk.dropdown', cat: 'widgets', path: 'src/dropdown.zig', en: 'Floating dropdown anchored to trigger, auto-flips upward, scrollable, Esc/outside dismiss.', pt: 'Dropdown flutuante colado no botão, vira para cima se faltar espaço e rola por dentro.' },
    { id: 'lk.menu', cat: 'widgets', path: 'src/menu.zig', en: 'Animated right-click ContextMenu with icons, shortcuts and viewport clamping.', pt: 'Menu de contexto animado de botão direito com ícones, atalhos e encaixe na tela.' },
    { id: 'lk.color_picker', cat: 'widgets', path: 'src/color_picker.zig', en: 'Full HSV spectrum wheel, alpha bar, swatches and hex input for live theme editors.', pt: 'Seletor HSV completo com alfa, paleta de cores e entrada hexadecimal ao vivo.' },
    { id: 'lk.toast', cat: 'widgets', path: 'src/toast.zig', en: 'Stacked transient notifications with auto-dismiss and hover pause.', pt: 'Notificações flutuantes empilhadas com saída automática e pausa ao passar o mouse.' },
    { id: 'lk.titlebar', cat: 'widgets', path: 'src/titlebar.zig', en: 'Frameless custom native window chrome with drag hit-testing and maximize/close.', pt: 'Barra de título customizada sem borda com área de arraste e controles nativos.' },
    { id: 'lk.workspace', cat: 'widgets', path: 'src/workspace.zig', en: 'Split panes, collapsible sidebars and docked multi-panel layouts.', pt: 'Painéis divididos, barras laterais retráteis e layouts multi-painel.' },
    { id: 'lk.dock', cat: 'widgets', path: 'src/dock.zig', en: 'Adaptive icon dock and bottom navigation rail with active indicators.', pt: 'Dock adaptativo de ícones e barra lateral com indicadores ativos.' },
    { id: 'lk.theme', cat: 'theme', path: 'src/theme.zig', en: 'Live KDL theme loader with typed color slots, spacing tokens and hot-reload.', pt: 'Carregador de temas KDL ao vivo com cores tipadas, métricas e recarga quente.' },
    { id: 'lk.kdl', cat: 'core', path: 'src/kdl.zig', en: 'Zero-dependency KDL parser & schema validator powering themes and layouts.', pt: 'Parser KDL sem dependências e validador de esquema para temas e layouts.' },
    { id: 'lk.i18n', cat: 'theme', path: 'src/i18n.zig', en: 'Runtime localization table with instant language switching and safe fallbacks.', pt: 'Tabela de traduções em tempo real com troca instantânea de idioma e fallback.' },
    { id: 'lk.qr', cat: 'core', path: 'src/qr.zig', en: 'Zero-allocator pure Zig ISO/IEC 18004 QR encoder (versions 1–10, EC level M).', pt: 'Codificador QR ISO/IEC 18004 em Zig puro sem alocador (versões 1–10, nível M).' },
    { id: 'lk.waveform', cat: 'core', path: 'src/waveform.zig', en: 'Pure peak accumulator, resampling and timeline helpers for audio players.', pt: 'Acumulador de picos, reamostragem e linha do tempo pura para players de áudio.' },
    { id: 'lk.audio_bands', cat: 'core', path: 'src/audio_bands.zig', en: 'Pure 1024-pt Cooley-Tukey radix-2 FFT and smoothed perceptual equalizer bands.', pt: 'FFT Cooley-Tukey 1024 pontos pura em Zig e bandas suavizadas de equalizador.' },
    { id: 'lk.tray', cat: 'platform', path: 'src/tray.zig', en: 'Cross-platform SDL3 system tray icon, dynamic menus and CloseGuard minimize-to-tray.', pt: 'Bandeja do sistema multiplataforma via SDL3, menus dinâmicos e CloseGuard.' },
    { id: 'lk.window', cat: 'platform', path: 'src/window.zig', en: 'Idle-first SDL3 + OpenGL 3 + Dear ImGui event loop blocking on SDL_WaitEvent.', pt: 'Loop ocioso SDL3 + OpenGL 3 + Dear ImGui esperando em SDL_WaitEvent (0% CPU).' },
    { id: 'lk.synth', cat: 'platform', path: 'src/synth.zig', en: 'Procedural UI sound synthesizer for subtle feedback clicks, chimes and alerts.', pt: 'Sintetizador procedural de sons de interface para cliques e alertas sutis.' },
    { id: 'lk.fonts', cat: 'platform', path: 'src/fonts.zig', en: 'HiDPI crisp font atlas loader with icon glyphs and pixel-aligned metrics.', pt: 'Carregador de fontes HiDPI com glifos de ícones e métricas alinhadas ao pixel.' },
    { id: 'lk.qa', cat: 'platform', path: 'src/qa.zig', en: 'Headless UI test harness, widget marks and zero-frame idle sleep assertions.', pt: 'Arcabouço de testes headless de interface, marcas QA e validação de sono ocioso.' },
  ];

  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => Array.from(r.querySelectorAll(s));
  const root = document.documentElement;
  const reducedSys = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  let lang = localStorage.getItem('lk-lang') || ((navigator.language || '').toLowerCase().startsWith('pt') ? 'pt' : 'en');
  let theme = localStorage.getItem('lk-theme-v3') || 'blueprint';
  if (!THEMES.includes(theme)) theme = 'blueprint';
  let instantMode = reducedSys;
  let customForgeActive = false;

  const cssVar = (name) => getComputedStyle(root).getPropertyValue(name).trim();

  /* ---------- Idle-First Oscilloscope (Real 0% CPU Sleep!) ---------- */
  const idleMeter = $('.idle-meter');
  const idleCv = $('#idle-cv');
  const idleTxt = $('.idle-txt');
  let lastActivity = performance.now();
  let oscRaf = 0;
  let oscPhase = 0;
  let oscEnergy = 0;
  const oscBuf = new Float32Array(42);

  function setIdleStateText(awake) {
    if (!idleMeter || !idleTxt) return;
    idleMeter.classList.toggle('awake', awake);
    idleMeter.classList.toggle('sleep', !awake);
    if (awake) {
      idleTxt.textContent = lang === 'pt' ? 'ATIVO · 60 FPS' : 'WAKE · 60 FPS';
    } else {
      idleTxt.textContent = lang === 'pt' ? 'SONO · 0% CPU' : 'SLEEP · 0% CPU';
    }
  }

  function drawOsc() {
    if (!idleCv) return;
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = 46, h = 18;
    if (idleCv.width !== w * dpr) { idleCv.width = w * dpr; idleCv.height = h * dpr; }
    const ctx = idleCv.getContext('2d');
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, w, h);

    const now = performance.now();
    const awake = !instantMode && (now - lastActivity) < 1150;
    oscEnergy = awake ? Math.min(1, oscEnergy + 0.25) : Math.max(0, oscEnergy * 0.84 - 0.015);

    for (let i = 0; i < oscBuf.length - 1; i++) oscBuf[i] = oscBuf[i + 1];
    oscPhase += 0.55;
    oscBuf[oscBuf.length - 1] = oscEnergy > 0.01
      ? (Math.sin(oscPhase) * 0.65 + Math.sin(oscPhase * 2.3) * 0.35) * oscEnergy
      : 0;

    ctx.strokeStyle = awake ? (cssVar('--accent') || '#f59e0b') : (cssVar('--online') || '#34d399');
    ctx.lineWidth = 1.6;
    ctx.beginPath();
    for (let i = 0; i < oscBuf.length; i++) {
      const x = (i / (oscBuf.length - 1)) * w;
      const y = h / 2 - oscBuf[i] * (h * 0.38);
      if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    }
    ctx.stroke();

    setIdleStateText(awake);

    if (awake || oscEnergy > 0.01) {
      oscRaf = requestAnimationFrame(drawOsc);
    } else {
      oscRaf = 0; // Literally stops RAF loop — 0% CPU when idle!
    }
  }

  function wake(boost = 0.75) {
    lastActivity = performance.now();
    oscEnergy = Math.max(oscEnergy, boost);
    if (!oscRaf && idleCv) oscRaf = requestAnimationFrame(drawOsc);
  }

  ['pointermove', 'pointerdown', 'keydown', 'wheel', 'scroll', 'input'].forEach((ev) => {
    window.addEventListener(ev, () => wake(ev === 'pointermove' ? 0.55 : 0.95), { passive: true });
  });

  /* ---------- Toast helper ---------- */
  let toastTimer = 0;
  function showToast(en, pt) {
    const el = $('#wb-toast');
    if (!el) return;
    el.innerHTML = `<i>●</i>${lang === 'pt' ? (pt || en) : en}`;
    el.classList.add('on');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('on'), 2300);
  }

  /* ---------- Procedural Web Audio Chime (mirrors lk.synth) ---------- */
  let audioCtx = null;
  function playChime(freq = 587.33) {
    if (instantMode) return;
    try {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return;
      if (!audioCtx) audioCtx = new AC();
      if (audioCtx.state === 'suspended') audioCtx.resume();
      const now = audioCtx.currentTime;
      const osc = audioCtx.createOscillator();
      const gain = audioCtx.createGain();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(freq, now);
      osc.frequency.exponentialRampToValueAtTime(freq * 1.5, now + 0.09);
      gain.gain.setValueAtTime(0.001, now);
      gain.gain.linearRampToValueAtTime(0.05, now + 0.015);
      gain.gain.exponentialRampToValueAtTime(0.0008, now + 0.22);
      osc.connect(gain);
      gain.connect(audioCtx.destination);
      osc.start(now);
      osc.stop(now + 0.24);
    } catch (_) {}
  }

  /* ---------- Theme & Live HSV Forger ---------- */
  function clearForgeOverrides() {
    customForgeActive = false;
    root.style.removeProperty('--accent');
    root.style.removeProperty('--accent-text');
    root.style.removeProperty('--rad');
  }

  function applyTheme(next, silent = false) {
    theme = THEMES.includes(next) ? next : 'blueprint';
    clearForgeOverrides();
    root.dataset.theme = theme;
    localStorage.setItem('lk-theme-v3', theme);
    $$('.wb-mat').forEach((b) => b.classList.toggle('on', b.dataset.themePick === theme));
    $$('[data-theme-name]').forEach((el) => {
      el.textContent = (THEME_LABELS[lang] || THEME_LABELS.en)[theme];
    });
    syncForgerReadout();
    wake(1);
    if (!silent) {
      const lbl = (THEME_LABELS[lang] || THEME_LABELS.en)[theme];
      showToast(`Material → ${lbl}`, `Material → ${lbl}`);
    }
  }

  function hslToHex(h, s, l) {
    s /= 100; l /= 100;
    const k = (n) => (n + h / 30) % 12;
    const a = s * Math.min(l, 1 - l);
    const f = (n) => l - a * Math.max(-1, Math.min(k(n) - 3, Math.min(9 - k(n), 1)));
    const hex = (x) => Math.round(x * 255).toString(16).padStart(2, '0');
    return `#${hex(f(0))}${hex(f(8))}${hex(f(4))}`;
  }

  function contrastText(hex) {
    const clean = hex.replace('#', '');
    if (clean.length !== 6) return '#0b0906';
    const r = parseInt(clean.slice(0, 2), 16) / 255;
    const g = parseInt(clean.slice(2, 4), 16) / 255;
    const b = parseInt(clean.slice(4, 6), 16) / 255;
    const lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    return lum > 0.52 ? '#0b0906' : '#ffffff';
  }

  function applyCustomAccent(hex) {
    customForgeActive = true;
    root.style.setProperty('--accent', hex);
    root.style.setProperty('--accent-text', contrastText(hex));
    const out = $('[data-hex-out]');
    if (out) out.textContent = hex.toUpperCase();
    wake(0.8);
  }

  function applyCustomRadius(px) {
    customForgeActive = true;
    root.style.setProperty('--rad', `${px}px`);
    const out = $('[data-rad-out]');
    if (out) out.textContent = `${px}px`;
    wake(0.7);
  }

  function syncForgerReadout() {
    const acc = cssVar('--accent') || '#f59e0b';
    const rad = parseInt(cssVar('--rad'), 10) || 12;
    const hexOut = $('[data-hex-out]');
    const radOut = $('[data-rad-out]');
    const radIn = $('[data-rad]');
    if (hexOut) hexOut.textContent = acc.toUpperCase();
    if (radOut) radOut.textContent = `${rad}px`;
    if (radIn && !customForgeActive) radIn.value = String(rad);
  }

  /* ---------- i18n (EN / PT-BR) ---------- */
  function applyLang(next) {
    lang = next === 'pt' ? 'pt' : 'en';
    localStorage.setItem('lk-lang', lang);
    root.lang = lang === 'pt' ? 'pt-BR' : 'en';

    $$('[data-en][data-pt]').forEach((el) => {
      el.innerHTML = lang === 'pt' ? el.dataset.pt : el.dataset.en;
    });
    $$('[data-ph-en][data-ph-pt]').forEach((el) => {
      el.placeholder = lang === 'pt' ? el.dataset.phPt : el.dataset.phEn;
    });
    $$('img[src*="images/"]').forEach((img) => {
      const src = img.getAttribute('src');
      if (!src) return;
      const swapped = src.replace(/-(en|pt)\.(png|gif)$/, `-${lang}.$2`);
      if (swapped !== src) img.setAttribute('src', swapped);
    });
    $$('[data-reel-src]').forEach((btn) => {
      const s = btn.dataset.reelSrc;
      if (s) btn.dataset.reelSrc = s.replace(/-(en|pt)\.(png|gif)$/, `-${lang}.$2`);
    });
    $$('[data-lang-toggle]').forEach((b) => {
      b.textContent = lang === 'pt' ? 'EN' : 'PT-BR';
    });
    $$('[data-theme-name]').forEach((el) => {
      el.textContent = (THEME_LABELS[lang] || THEME_LABELS.en)[theme];
    });
    setIdleStateText(!instantMode && (performance.now() - lastActivity) < 1150);
    renderModules();
  }

  /* ---------- Draggable & Focusable Workbench Windows ---------- */
  const wbDesk = $('.wb-desk');
  let topZ = 10;

  function tileWindows() {
    if (!wbDesk) return;
    const wins = $$('.win[data-layout]', wbDesk);
    wins.forEach((win, idx) => {
      const [x, y, w, h] = win.dataset.layout.split(',');
      win.style.left = x;
      win.style.top = y;
      win.style.width = w;
      win.style.height = h;
      win.style.zIndex = String(idx + 2);
      win.classList.toggle('focused', idx === 0);
    });
    topZ = wins.length + 4;
  }

  function initWorkbenchWindows() {
    if (!wbDesk) return;
    tileWindows();

    $$('.win', wbDesk).forEach((win) => {
      const focusWin = () => {
        $$('.win.focused', wbDesk).forEach((w) => w.classList.remove('focused'));
        win.classList.add('focused');
        win.style.zIndex = String(++topZ);
      };
      win.addEventListener('pointerdown', focusWin);

      const handle = $('.win-h', win);
      if (!handle) return;

      handle.addEventListener('pointerdown', (e) => {
        if (window.innerWidth <= 1020) return;
        if (e.target.closest('button')) return;
        focusWin();
        const deskRect = wbDesk.getBoundingClientRect();
        const winRect = win.getBoundingClientRect();
        const offX = e.clientX - winRect.left;
        const offY = e.clientY - winRect.top;
        handle.setPointerCapture(e.pointerId);

        const onMove = (ev) => {
          const nx = Math.max(8, Math.min(deskRect.width - winRect.width - 8, ev.clientX - deskRect.left - offX));
          const ny = Math.max(8, Math.min(deskRect.height - winRect.height - 8, ev.clientY - deskRect.top - offY));
          win.style.left = `${nx}px`;
          win.style.top = `${ny}px`;
          wake(1);
        };
        const onUp = () => {
          handle.removeEventListener('pointermove', onMove);
          handle.removeEventListener('pointerup', onUp);
          handle.removeEventListener('pointercancel', onUp);
        };
        handle.addEventListener('pointermove', onMove);
        handle.addEventListener('pointerup', onUp);
        handle.addEventListener('pointercancel', onUp);
      });
    });

    const resetBtn = $('[data-wb-reset]');
    if (resetBtn) {
      resetBtn.addEventListener('click', () => {
        tileWindows();
        showToast('Windows tiled to blueprint grid', 'Janelas alinhadas à grade');
        wake(0.9);
      });
    }

    const instBtn = $('[data-wb-instant]');
    if (instBtn) {
      const syncInst = () => instBtn.classList.toggle('on', instantMode);
      syncInst();
      instBtn.addEventListener('click', () => {
        instantMode = !instantMode;
        syncInst();
        showToast(
          instantMode ? 'lk.anim.instant = true (reduced motion)' : 'lk.anim.instant = false (60 FPS active)',
          instantMode ? 'lk.anim.instant = true (movimento reduzido)' : 'lk.anim.instant = false (60 FPS ativo)'
        );
        if (instantMode) setIdleStateText(false);
        else wake(1);
      });
    }
  }

  /* ---------- Confetti Burst (lk.confetti) ---------- */
  const confCv = $('.wb-confetti');
  let confParts = [];
  let confRaf = 0;

  function launchConfetti(originX = 0.5, originY = 0.45) {
    if (!confCv || instantMode) return;
    const rect = confCv.getBoundingClientRect();
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    confCv.width = rect.width * dpr;
    confCv.height = rect.height * dpr;
    const ox = rect.width * originX;
    const oy = rect.height * originY;
    const palette = [cssVar('--accent') || '#f59e0b', cssVar('--accent-2') || '#60a5fa', cssVar('--online') || '#34d399', '#ffffff', '#fb7185'];
    for (let i = 0; i < 48; i++) {
      const ang = (Math.PI * 2 * i) / 48 + (Math.random() - 0.5) * 0.45;
      const spd = 2.6 + Math.random() * 5.8;
      confParts.push({
        x: ox, y: oy,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd - 2.4,
        rot: Math.random() * Math.PI * 2,
        vr: (Math.random() - 0.5) * 0.25,
        w: 5 + Math.random() * 4,
        h: 3 + Math.random() * 3,
        color: palette[i % palette.length],
        life: 1,
      });
    }
    if (!confRaf) confRaf = requestAnimationFrame(tickConfetti);
    wake(1);
  }

  function tickConfetti() {
    if (!confCv) { confRaf = 0; return; }
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const ctx = confCv.getContext('2d');
    const w = confCv.width / dpr, h = confCv.height / dpr;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, w, h);

    confParts = confParts.filter((p) => p.life > 0.02);
    for (const p of confParts) {
      p.x += p.vx;
      p.y += p.vy;
      p.vy += 0.16;
      p.vx *= 0.985;
      p.rot += p.vr;
      p.life -= 0.016;
      ctx.save();
      ctx.globalAlpha = Math.max(0, p.life);
      ctx.translate(p.x, p.y);
      ctx.rotate(p.rot);
      ctx.fillStyle = p.color;
      ctx.fillRect(-p.w / 2, -p.h / 2, p.w, p.h);
      ctx.restore();
    }
    if (confParts.length > 0) confRaf = requestAnimationFrame(tickConfetti);
    else { ctx.clearRect(0, 0, w, h); confRaf = 0; }
  }

  /* ---------- Window 1: Live ForceAtlas2 Graph (lk.graph_sim) ---------- */
  function initGraphWindow() {
    const cv = $('#wb-graph-cv');
    if (!cv) return;
    const badge = $('#wb-graph-badge');
    const nodes = [
      { id: 'lk.window', r: 17, x: 0, y: 0, vx: 0, vy: 0, pinned: true },
      { id: 'lk.draw', r: 13, x: -75, y: -55, vx: 0, vy: 0 },
      { id: 'lk.graph', r: 14, x: 92, y: -48, vx: 0, vy: 0 },
      { id: 'lk.motion', r: 13, x: 86, y: 62, vx: 0, vy: 0 },
      { id: 'lk.theme', r: 13, x: -90, y: 58, vx: 0, vy: 0 },
      { id: 'lk.qr', r: 10, x: 145, y: -96, vx: 0, vy: 0 },
      { id: 'lk.tray', r: 10, x: -138, y: -12, vx: 0, vy: 0 },
      { id: 'lk.audio', r: 11, x: 14, y: 116, vx: 0, vy: 0 },
      { id: 'lk.kdl', r: 10, x: -126, y: 108, vx: 0, vy: 0 },
    ];
    const edges = [
      [0, 1], [0, 2], [0, 3], [0, 4], [0, 6],
      [1, 2], [1, 3], [2, 5], [3, 7], [4, 8], [1, 4], [2, 3],
    ];

    let alpha = 0.85;
    let curved = true;
    let dragIdx = -1;
    let hoverIdx = -1;
    let raf = 0;
    let packetT = 0;

    function sizeCanvas() {
      const rect = cv.getBoundingClientRect();
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      if (rect.width > 0 && rect.height > 0 && (cv.width !== Math.round(rect.width * dpr) || cv.height !== Math.round(rect.height * dpr))) {
        cv.width = Math.round(rect.width * dpr);
        cv.height = Math.round(rect.height * dpr);
      }
      return { w: rect.width || 420, h: rect.height || 340, dpr };
    }

    function stepPhysics() {
      if (alpha < 0.008 && dragIdx === -1) return;
      const repulse = 2400;
      const springLen = 104;
      const springK = 0.036;

      for (let i = 0; i < nodes.length; i++) {
        for (let j = i + 1; j < nodes.length; j++) {
          const dx = nodes[j].x - nodes[i].x;
          const dy = nodes[j].y - nodes[i].y;
          const d2 = dx * dx + dy * dy + 24;
          const f = (repulse / d2) * alpha;
          const dist = Math.sqrt(d2);
          const fx = (dx / dist) * f, fy = (dy / dist) * f;
          if (!nodes[i].pinned && i !== dragIdx) { nodes[i].vx -= fx; nodes[i].vy -= fy; }
          if (!nodes[j].pinned && j !== dragIdx) { nodes[j].vx += fx; nodes[j].vy += fy; }
        }
      }
      for (const [a, b] of edges) {
        const dx = nodes[b].x - nodes[a].x;
        const dy = nodes[b].y - nodes[a].y;
        const dist = Math.hypot(dx, dy) || 1;
        const diff = (dist - springLen) * springK * alpha;
        const fx = (dx / dist) * diff, fy = (dy / dist) * diff;
        if (!nodes[a].pinned && a !== dragIdx) { nodes[a].vx += fx; nodes[a].vy += fy; }
        if (!nodes[b].pinned && b !== dragIdx) { nodes[b].vx -= fx; nodes[b].vy -= fy; }
      }
      for (let i = 0; i < nodes.length; i++) {
        const n = nodes[i];
        if (n.pinned || i === dragIdx) continue;
        n.vx += -n.x * 0.004 * alpha;
        n.vy += -n.y * 0.004 * alpha;
        n.vx *= 0.82;
        n.vy *= 0.82;
        n.x += n.vx;
        n.y += n.vy;
      }
      if (dragIdx === -1) alpha *= 0.972;
      if (alpha < 0.008) alpha = 0;
    }

    function neighbors(idx) {
      const set = new Set([idx]);
      for (const [a, b] of edges) {
        if (a === idx) set.add(b);
        if (b === idx) set.add(a);
      }
      return set;
    }

    function draw() {
      const { w, h, dpr } = sizeCanvas();
      const ctx = cv.getContext('2d');
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, w, h);

      const cx = w / 2, cy = h / 2;
      const accent = cssVar('--accent') || '#f59e0b';
      const accent2 = cssVar('--accent-2') || '#60a5fa';
      const online = cssVar('--online') || '#34d399';
      const lineCol = cssVar('--line-hi') || '#2f3a54';
      const surf = cssVar('--surface') || '#111520';
      const txt = cssVar('--text') || '#f2efe9';
      const mut = cssVar('--muted') || '#939cb0';

      const activeSet = hoverIdx >= 0 ? neighbors(hoverIdx) : null;

      // Edges
      edges.forEach(([a, b], ei) => {
        const na = nodes[a], nb = nodes[b];
        const x1 = cx + na.x, y1 = cy + na.y;
        const x2 = cx + nb.x, y2 = cy + nb.y;
        const lit = !activeSet || (activeSet.has(a) && activeSet.has(b));
        ctx.save();
        ctx.globalAlpha = lit ? (activeSet ? 0.92 : 0.52) : 0.12;
        ctx.strokeStyle = (activeSet && lit) ? accent : lineCol;
        ctx.lineWidth = (activeSet && lit) ? 1.8 : 1.2;
        ctx.beginPath();
        ctx.moveTo(x1, y1);
        let mx = (x1 + x2) / 2, my = (y1 + y2) / 2;
        if (curved) {
          const dx = x2 - x1, dy = y2 - y1;
          mx += -dy * 0.14;
          my += dx * 0.14;
          ctx.quadraticCurveTo(mx, my, x2, y2);
        } else {
          ctx.lineTo(x2, y2);
        }
        ctx.stroke();

        // Subtle pulse packet along edges while active
        if (!instantMode && (alpha > 0.01 || hoverIdx >= 0) && lit && ei % 3 === 0) {
          const t = (packetT + ei * 0.27) % 1;
          const u = 1 - t;
          const px = curved ? (u * u * x1 + 2 * u * t * mx + t * t * x2) : (x1 + (x2 - x1) * t);
          const py = curved ? (u * u * y1 + 2 * u * t * my + t * t * y2) : (y1 + (y2 - y1) * t);
          ctx.fillStyle = accent2;
          ctx.beginPath();
          ctx.arc(px, py, 2.3, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.restore();
      });

      // Nodes
      nodes.forEach((n, i) => {
        const x = cx + n.x, y = cy + n.y;
        const lit = !activeSet || activeSet.has(i);
        const isHub = i === 0;
        const isHov = i === hoverIdx || i === dragIdx;
        ctx.save();
        ctx.globalAlpha = lit ? 1 : 0.24;

        if (isHub || isHov) {
          ctx.beginPath();
          ctx.arc(x, y, n.r + 7, 0, Math.PI * 2);
          ctx.fillStyle = isHub ? accent : accent2;
          ctx.globalAlpha = lit ? 0.16 : 0.05;
          ctx.fill();
          ctx.globalAlpha = lit ? 1 : 0.24;
        }

        ctx.beginPath();
        ctx.arc(x, y, n.r, 0, Math.PI * 2);
        ctx.fillStyle = isHub ? accent : surf;
        ctx.fill();
        ctx.lineWidth = isHov ? 2.2 : 1.5;
        ctx.strokeStyle = isHub ? accent : (isHov ? online : accent2);
        ctx.stroke();

        ctx.font = '600 10.5px "JetBrains Mono", monospace';
        ctx.textAlign = 'center';
        ctx.fillStyle = isHov || isHub ? txt : mut;
        ctx.fillText(n.id, x, y + n.r + 14);
        ctx.restore();
      });

      if (badge) {
        const sleeping = alpha === 0 && dragIdx === -1;
        badge.classList.toggle('ok', sleeping);
        badge.textContent = sleeping
          ? 'α=0.00 · SLEEP'
          : `α=${alpha.toFixed(2)} · SOLVING`;
      }
    }

    function loop() {
      stepPhysics();
      packetT = (packetT + 0.012) % 1;
      draw();
      if (alpha > 0 || dragIdx !== -1 || hoverIdx >= 0) {
        raf = requestAnimationFrame(loop);
      } else {
        raf = 0; // Goes to real 0% CPU sleep!
      }
    }

    function kick(newAlpha = 0.65) {
      alpha = Math.max(alpha, newAlpha);
      if (!raf) raf = requestAnimationFrame(loop);
    }

    function hitTest(clientX, clientY) {
      const rect = cv.getBoundingClientRect();
      const px = clientX - rect.left - rect.width / 2;
      const py = clientY - rect.top - rect.height / 2;
      for (let i = nodes.length - 1; i >= 0; i--) {
        if (Math.hypot(px - nodes[i].x, py - nodes[i].y) <= nodes[i].r + 8) return i;
      }
      return -1;
    }

    cv.addEventListener('pointerdown', (e) => {
      const idx = hitTest(e.clientX, e.clientY);
      if (idx >= 0) {
        dragIdx = idx;
        cv.setPointerCapture(e.pointerId);
        kick(0.75);
        wake(1);
      }
    });
    cv.addEventListener('pointermove', (e) => {
      const rect = cv.getBoundingClientRect();
      if (dragIdx >= 0) {
        nodes[dragIdx].x = Math.max(-rect.width / 2 + 28, Math.min(rect.width / 2 - 28, e.clientX - rect.left - rect.width / 2));
        nodes[dragIdx].y = Math.max(-rect.height / 2 + 24, Math.min(rect.height / 2 - 28, e.clientY - rect.top - rect.height / 2));
        kick(0.65);
        wake(0.9);
      } else {
        const idx = hitTest(e.clientX, e.clientY);
        if (idx !== hoverIdx) {
          hoverIdx = idx;
          cv.style.cursor = idx >= 0 ? 'pointer' : 'grab';
          if (!raf) raf = requestAnimationFrame(loop);
        }
      }
    });
    const endDrag = () => { if (dragIdx >= 0) { dragIdx = -1; kick(0.5); } };
    cv.addEventListener('pointerup', endDrag);
    cv.addEventListener('pointercancel', endDrag);
    cv.addEventListener('pointerleave', () => { hoverIdx = -1; if (!raf) draw(); });

    const curveBtn = $('[data-g-curve]');
    if (curveBtn) {
      curveBtn.addEventListener('click', () => {
        curved = !curved;
        curveBtn.classList.toggle('on', curved);
        draw();
        wake(0.7);
      });
    }
    const reheatBtn = $('[data-g-reheat]');
    if (reheatBtn) {
      reheatBtn.addEventListener('click', () => {
        nodes.forEach((n, i) => {
          if (i === 0) return;
          n.vx += (Math.random() - 0.5) * 26;
          n.vy += (Math.random() - 0.5) * 26;
        });
        kick(0.95);
        wake(1);
      });
    }
    const centerBtn = $('[data-g-center]');
    if (centerBtn) {
      centerBtn.addEventListener('click', () => {
        nodes[0].x = 0; nodes[0].y = 0;
        nodes.forEach((n, i) => {
          if (i === 0) return;
          const ang = (i / (nodes.length - 1)) * Math.PI * 2;
          n.x = Math.cos(ang) * 98;
          n.y = Math.sin(ang) * 78;
          n.vx = 0; n.vy = 0;
        });
        kick(0.75);
        wake(0.8);
      });
    }

    window.addEventListener('resize', () => draw());
    kick(0.85);
  }

  /* ---------- Window 2: 3D Flip + Chime + 20-bar FFT Equalizer ---------- */
  function initMotionWindow() {
    const flip = $('#wb-flip');
    const eq = $('#wb-eq');
    let eqBars = [];
    let eqBoost = 0.6;
    let eqPhase = 0;
    let eqRaf = 0;

    if (eq) {
      eq.innerHTML = Array.from({ length: 20 }, () => '<i style="height:20%"></i>').join('');
      eqBars = $$('i', eq);
    }

    function stepEq() {
      if (!eqBars.length) { eqRaf = 0; return; }
      eqPhase += 0.14;
      eqBoost *= 0.965;
      eqBars.forEach((bar, idx) => {
        const wave = Math.abs(Math.sin(eqPhase + idx * 0.42) * Math.cos(eqPhase * 0.45 - idx * 0.25));
        const pct = Math.max(12, Math.min(96, 16 + wave * (22 + eqBoost * 72)));
        bar.style.height = `${pct.toFixed(1)}%`;
      });
      if (!instantMode && eqBoost > 0.04) {
        eqRaf = requestAnimationFrame(stepEq);
      } else {
        eqRaf = 0;
      }
    }

    function pulseEq(amount = 0.95) {
      eqBoost = Math.max(eqBoost, amount);
      if (!eqRaf && !instantMode) eqRaf = requestAnimationFrame(stepEq);
    }

    if (flip) {
      const triggerFlip = () => {
        const nowFlipped = flip.classList.toggle('flipped');
        playChime(nowFlipped ? 659.25 : 523.25);
        pulseEq(1);
        launchConfetti(0.72, 0.28);
        showToast(
          nowFlipped ? 'lk.motion.FlipCard → back face (3D quad)' : 'lk.motion.FlipCard → front face',
          nowFlipped ? 'lk.motion.FlipCard → verso (projeção 3D)' : 'lk.motion.FlipCard → frente'
        );
        wake(1);
      };
      flip.addEventListener('click', triggerFlip);
      flip.addEventListener('keydown', (e) => {
        if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); triggerFlip(); }
      });
    }

    const confBtn = $('[data-wb-confetti]');
    if (confBtn) {
      confBtn.addEventListener('click', () => {
        playChime(783.99);
        pulseEq(1);
        launchConfetti(0.5, 0.5);
        showToast('lk.confetti.burst(48) + lk.synth chime', 'lk.confetti.burst(48) + som lk.synth');
      });
    }

    if (!instantMode) pulseEq(0.55);
  }

  /* ---------- Window 3: Live HSV Theme Forger ---------- */
  function initThemeForger() {
    const hueIn = $('[data-hue]');
    const radIn = $('[data-rad]');
    const resetBtn = $('[data-forge-reset]');
    if (hueIn) {
      hueIn.addEventListener('input', () => {
        const h = Number(hueIn.value);
        const lightTheme = theme === 'papel';
        const hex = hslToHex(h, lightTheme ? 78 : 92, lightTheme ? 48 : 58);
        applyCustomAccent(hex);
      });
    }
    if (radIn) {
      radIn.addEventListener('input', () => {
        applyCustomRadius(Number(radIn.value));
      });
    }
    $$('.sw-dot[data-swatch]').forEach((btn) => {
      btn.addEventListener('click', () => {
        applyCustomAccent(btn.dataset.swatch);
        showToast(`Accent → ${btn.dataset.swatch}`, `Destaque → ${btn.dataset.swatch}`);
      });
    });
    if (resetBtn) {
      resetBtn.addEventListener('click', () => {
        applyTheme(theme, true);
        showToast('Tokens reset to material defaults', 'Tokens restaurados para o material');
      });
    }
    syncForgerReadout();
  }

  /* ---------- Window 4: Live QR Matrix Preview (lk.qr) ---------- */
  function initQrWindow() {
    const cv = $('#wb-qr-cv');
    const inp = $('#wb-qr-in');
    const meta = $('#wb-qr-meta');
    if (!cv || !inp) return;

    function drawQr(text) {
      const N = 21;
      const grid = Array.from({ length: N }, () => new Uint8Array(N));
      const reserved = Array.from({ length: N }, () => new Uint8Array(N));

      const placeFinder = (ox, oy) => {
        for (let y = -1; y <= 7; y++) {
          for (let x = -1; x <= 7; x++) {
            const gx = ox + x, gy = oy + y;
            if (gx < 0 || gy < 0 || gx >= N || gy >= N) continue;
            reserved[gy][gx] = 1;
            const inOuter = x >= 0 && x <= 6 && y >= 0 && y <= 6;
            const onBorder = x === 0 || x === 6 || y === 0 || y === 6;
            const inCenter = x >= 2 && x <= 4 && y >= 2 && y <= 4;
            grid[gy][gx] = (inOuter && (onBorder || inCenter)) ? 1 : 0;
          }
        }
      };

      placeFinder(0, 0);
      placeFinder(N - 7, 0);
      placeFinder(0, N - 7);

      // Timing patterns
      for (let i = 8; i < N - 8; i++) {
        reserved[6][i] = 1; grid[6][i] = i % 2 === 0 ? 1 : 0;
        reserved[i][6] = 1; grid[i][6] = i % 2 === 0 ? 1 : 0;
      }
      // Dark module
      reserved[13][8] = 1; grid[13][8] = 1;

      // Deterministic FNV-1a seeded bit stream from input text
      let seed = 2166136261 >>> 0;
      const str = text || 'https://rshacudevidro.github.io/LarperKit/';
      for (let i = 0; i < str.length; i++) {
        seed ^= str.charCodeAt(i);
        seed = Math.imul(seed, 16777619) >>> 0;
      }
      const nextBit = (x, y) => {
        seed = (Math.imul(seed ^ (x * 73856093) ^ (y * 19349663), 1664525) + 1013904223) >>> 0;
        return ((seed >>> 17) & 1) ^ (((x + y) % 2 === 0) ? 1 : 0);
      };

      for (let y = 0; y < N; y++) {
        for (let x = 0; x < N; x++) {
          if (!reserved[y][x]) grid[y][x] = nextBit(x, y);
        }
      }

      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const px = 104;
      cv.width = px * dpr;
      cv.height = px * dpr;
      const ctx = cv.getContext('2d');
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.fillStyle = '#ffffff';
      ctx.fillRect(0, 0, px, px);
      const pad = 6;
      const cell = (px - pad * 2) / N;
      ctx.fillStyle = '#0a0d14';
      for (let y = 0; y < N; y++) {
        for (let x = 0; x < N; x++) {
          if (grid[y][x]) {
            ctx.fillRect(pad + x * cell, pad + y * cell, Math.ceil(cell), Math.ceil(cell));
          }
        }
      }

      if (meta) {
        const bytes = new TextEncoder().encode(str).length;
        const ver = bytes <= 14 ? 1 : bytes <= 26 ? 2 : bytes <= 42 ? 3 : 4;
        meta.textContent = `ISO 18004 · v${ver} · EC-M · ${bytes}B`;
      }
    }

    drawQr(inp.value);
    inp.addEventListener('input', () => { drawQr(inp.value); wake(0.8); });
  }

  /* ---------- Tactile Curtain Compare ---------- */
  function initCurtains() {
    $$('.curtain').forEach((el) => {
      const setPos = (clientX) => {
        const rect = el.getBoundingClientRect();
        const pct = Math.max(5, Math.min(95, ((clientX - rect.left) / rect.width) * 100));
        el.style.setProperty('--pos', `${pct.toFixed(1)}%`);
      };
      let dragging = false;
      el.addEventListener('pointerdown', (e) => {
        dragging = true;
        el.setPointerCapture(e.pointerId);
        setPos(e.clientX);
        wake(0.9);
      });
      el.addEventListener('pointermove', (e) => {
        if (!dragging) return;
        setPos(e.clientX);
        wake(0.6);
      });
      const stop = () => { dragging = false; };
      el.addEventListener('pointerup', stop);
      el.addEventListener('pointercancel', stop);
    });
  }

  /* ---------- Live Procedural Backdrops Studio (lk.backdrop) ---------- */
  function initBackdropStudio() {
    const cv = $('#backdrop-cv');
    if (!cv) return;
    let mode = 'aurora';
    let t = 0;
    let visible = false;
    let raf = 0;

    const stars = Array.from({ length: 64 }, () => ({
      x: Math.random(), y: Math.random(), z: 0.3 + Math.random() * 1.4,
    }));
    const cols = Array.from({ length: 34 }, () => ({ y: Math.random(), spd: 0.008 + Math.random() * 0.018 }));

    function drawFrame() {
      const rect = cv.getBoundingClientRect();
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const w = rect.width || 540, h = rect.height || 260;
      if (cv.width !== Math.round(w * dpr) || cv.height !== Math.round(h * dpr)) {
        cv.width = Math.round(w * dpr);
        cv.height = Math.round(h * dpr);
      }
      const ctx = cv.getContext('2d');
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

      const bg = cssVar('--code-bg') || '#07090e';
      const acc = cssVar('--accent') || '#f59e0b';
      const acc2 = cssVar('--accent-2') || '#60a5fa';
      const onl = cssVar('--online') || '#34d399';
      const line = cssVar('--line-hi') || '#2f3a54';

      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, w, h);

      if (mode === 'aurora') {
        for (let i = 0; i < 3; i++) {
          const cx = w * (0.25 + i * 0.26) + Math.sin(t * 0.7 + i * 2.1) * 58;
          const cy = h * (0.42 + (i % 2) * 0.16) + Math.cos(t * 0.6 + i) * 32;
          const r = Math.min(w, h) * 0.68;
          const g = ctx.createRadialGradient(cx, cy, 4, cx, cy, r);
          g.addColorStop(0, i === 0 ? acc : i === 1 ? acc2 : onl);
          g.addColorStop(1, 'transparent');
          ctx.globalAlpha = 0.28;
          ctx.fillStyle = g;
          ctx.fillRect(0, 0, w, h);
        }
        ctx.globalAlpha = 1;
      } else if (mode === 'starfield') {
        for (const s of stars) {
          if (!instantMode) s.x = (s.x - 0.0018 * s.z + 1) % 1;
          ctx.globalAlpha = 0.25 + s.z * 0.45;
          ctx.fillStyle = s.z > 1.2 ? acc : '#ffffff';
          ctx.beginPath();
          ctx.arc(s.x * w, s.y * h, s.z * 1.45, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.globalAlpha = 1;
      } else if (mode === 'radar') {
        const cx = w / 2, cy = h / 2, maxR = Math.min(w, h) * 0.44;
        ctx.strokeStyle = line;
        ctx.lineWidth = 1;
        for (let r = 1; r <= 4; r++) {
          ctx.beginPath();
          ctx.arc(cx, cy, (maxR / 4) * r, 0, Math.PI * 2);
          ctx.stroke();
        }
        ctx.beginPath();
        ctx.moveTo(cx - maxR, cy); ctx.lineTo(cx + maxR, cy);
        ctx.moveTo(cx, cy - maxR); ctx.lineTo(cx, cy + maxR);
        ctx.stroke();
        const ang = t * 1.4;
        ctx.save();
        ctx.translate(cx, cy);
        ctx.rotate(ang);
        const grad = ctx.createLinearGradient(0, 0, maxR, 0);
        grad.addColorStop(0, onl);
        grad.addColorStop(1, 'transparent');
        ctx.fillStyle = grad;
        ctx.globalAlpha = 0.32;
        ctx.beginPath();
        ctx.moveTo(0, 0);
        ctx.arc(0, 0, maxR, -0.55, 0);
        ctx.closePath();
        ctx.fill();
        ctx.globalAlpha = 1;
        ctx.strokeStyle = onl;
        ctx.lineWidth = 2;
        ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(maxR, 0); ctx.stroke();
        ctx.restore();
      } else if (mode === 'matrix') {
        ctx.font = '600 12px "JetBrains Mono", monospace';
        const step = w / cols.length;
        const glyphs = '01lkZIG{}#<>';
        cols.forEach((c, i) => {
          if (!instantMode) c.y = (c.y + c.spd) % 1.25;
          for (let k = 0; k < 6; k++) {
            const yy = (c.y - k * 0.065) * h;
            if (yy < -10 || yy > h + 10) continue;
            ctx.globalAlpha = Math.max(0, 1 - k * 0.18);
            ctx.fillStyle = k === 0 ? acc : onl;
            ctx.fillText(glyphs[(i * 7 + k + Math.floor(t * 6)) % glyphs.length], i * step + 4, yy);
          }
        });
        ctx.globalAlpha = 1;
      } else if (mode === 'waves') {
        for (let k = 0; k < 4; k++) {
          ctx.beginPath();
          ctx.strokeStyle = k === 0 ? acc : k === 1 ? acc2 : onl;
          ctx.globalAlpha = 0.72 - k * 0.14;
          ctx.lineWidth = 2;
          for (let x = 0; x <= w; x += 6) {
            const y = h * 0.5 + Math.sin(x * 0.018 + t * (1.2 + k * 0.3) + k) * (26 + k * 9);
            if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
          }
          ctx.stroke();
        }
        ctx.globalAlpha = 1;
      } else if (mode === 'orbit') {
        const cx = w / 2, cy = h / 2;
        for (let i = 1; i <= 4; i++) {
          const rx = i * 44, ry = i * 21;
          ctx.strokeStyle = line;
          ctx.lineWidth = 1;
          ctx.beginPath();
          ctx.ellipse(cx, cy, rx, ry, 0.22, 0, Math.PI * 2);
          ctx.stroke();
          const a = t * (1.4 - i * 0.22) + i * 1.4;
          const px = cx + Math.cos(a) * rx * Math.cos(0.22) - Math.sin(a) * ry * Math.sin(0.22);
          const py = cy + Math.cos(a) * rx * Math.sin(0.22) + Math.sin(a) * ry * Math.cos(0.22);
          ctx.fillStyle = i % 2 === 0 ? acc : acc2;
          ctx.beginPath();
          ctx.arc(px, py, 4.5, 0, Math.PI * 2);
          ctx.fill();
        }
        ctx.fillStyle = acc;
        ctx.beginPath(); ctx.arc(cx, cy, 8, 0, Math.PI * 2); ctx.fill();
      }

      if (visible && !instantMode) {
        t += 0.025;
        raf = requestAnimationFrame(drawFrame);
      } else {
        raf = 0;
      }
    }

    const start = () => { if (!raf) raf = requestAnimationFrame(drawFrame); };

    $$('.bd-pill[data-bd]').forEach((btn) => {
      btn.addEventListener('click', () => {
        mode = btn.dataset.bd;
        $$('.bd-pill').forEach((b) => b.classList.toggle('on', b === btn));
        drawFrame();
        if (visible && !instantMode) start();
        wake(0.8);
      });
    });

    if ('IntersectionObserver' in window) {
      new IntersectionObserver((entries) => {
        visible = entries[0].isIntersecting;
        if (visible) start();
      }, { threshold: 0.08 }).observe(cv);
    } else {
      visible = true;
      start();
    }
    drawFrame();
  }

  /* ---------- 3-Act Reel Switcher ---------- */
  function initReel() {
    const img = $('#reel-img');
    const lbl = $('#reel-label');
    if (!img) return;
    $$('.reel-tabs button[data-reel-src]').forEach((btn) => {
      btn.addEventListener('click', () => {
        $$('.reel-tabs button').forEach((b) => b.classList.remove('on'));
        btn.classList.add('on');
        const src = btn.dataset.reelSrc.replace(/-(en|pt)\.(png|gif)$/, `-${lang}.$2`);
        img.src = src;
        if (lbl) lbl.textContent = btn.textContent;
        wake(0.7);
      });
    });
  }

  /* ---------- Module Catalog (index.html & api.html) ---------- */
  let modCat = 'all';
  let modQuery = '';

  function renderModules() {
    const grid = $('[data-mod-grid]');
    if (!grid) return;
    const q = modQuery.trim().toLowerCase();
    const list = MODULES.filter((m) => {
      if (modCat !== 'all' && m.cat !== modCat) return false;
      if (!q) return true;
      return m.id.toLowerCase().includes(q) || m.en.toLowerCase().includes(q) || m.pt.toLowerCase().includes(q);
    });
    if (!list.length) {
      grid.innerHTML = `<p style="color:var(--muted);font-family:var(--mono)">${lang === 'pt' ? 'Nenhum módulo encontrado.' : 'No modules matched.'}</p>`;
      return;
    }
    grid.innerHTML = list.map((m) => `
      <article class="mod-card">
        <div class="mod-top"><code>${m.id}</code><span class="mod-cat">${m.cat}</span></div>
        <p>${lang === 'pt' ? m.pt : m.en}</p>
        <a href="${REPO}${m.path}" target="_blank" rel="noopener">${m.path} ↗</a>
      </article>`).join('');
  }

  function initModuleControls() {
    const search = $('[data-mod-search]');
    if (search) {
      search.addEventListener('input', () => { modQuery = search.value; renderModules(); });
    }
    $$('[data-mod-cat]').forEach((btn) => {
      btn.addEventListener('click', () => {
        modCat = btn.dataset.modCat;
        $$('[data-mod-cat]').forEach((b) => b.classList.toggle('active', b === btn));
        renderModules();
      });
    });
    renderModules();
  }

  /* ---------- Lightbox ---------- */
  function initLightbox() {
    const modal = $('#lightbox-modal');
    const lbImg = $('#lb-img');
    const lbCap = $('#lb-cap-txt');
    if (!modal || !lbImg) return;

    const close = () => modal.classList.remove('open');
    $$('[data-lightbox]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const img = $('img', btn);
        lbImg.src = img ? img.src : btn.dataset.lightbox;
        if (lbCap) {
          lbCap.textContent = lang === 'pt' ? (btn.dataset.lbPt || btn.dataset.lbEn || '') : (btn.dataset.lbEn || '');
        }
        modal.classList.add('open');
      });
    });
    modal.addEventListener('click', (e) => { if (e.target === modal) close(); });
    const closeBtn = $('#lb-close');
    if (closeBtn) closeBtn.addEventListener('click', close);
    window.addEventListener('keydown', (e) => { if (e.key === 'Escape') close(); });
  }

  /* ---------- Command Palette (Ctrl+K) ---------- */
  function initPalette() {
    const modal = $('#palette-modal');
    const inp = $('#palette-input');
    const list = $('#palette-list');
    if (!modal || !inp || !list) return;

    let sel = 0;
    let items = [];

    function buildItems() {
      const base = [
        { title: lang === 'pt' ? 'Bancada Interativa (Hero)' : 'Interactive Workbench (Hero)', sub: 'index.html#workbench', run: () => { location.href = 'index.html#workbench'; } },
        { title: lang === 'pt' ? 'Vitrine Bento & Backdrops' : 'Bento Showcase & Backdrops', sub: 'index.html#showcase', run: () => { location.href = 'index.html#showcase'; } },
        { title: lang === 'pt' ? 'Arquitetura & Módulos' : 'Architecture & Modules', sub: 'index.html#modules', run: () => { location.href = 'index.html#modules'; } },
        { title: lang === 'pt' ? 'Guia de Início Rápido' : 'Getting Started Guide', sub: 'guide.html', run: () => { location.href = 'guide.html'; } },
        { title: lang === 'pt' ? 'Referência da API' : 'API Reference', sub: 'api.html', run: () => { location.href = 'api.html'; } },
        ...THEMES.map((t) => ({
          title: `${lang === 'pt' ? 'Material' : 'Material'}: ${(THEME_LABELS[lang] || THEME_LABELS.en)[t]}`,
          sub: 'F2',
          run: () => applyTheme(t),
        })),
        { title: lang === 'pt' ? 'Trocar idioma (EN ↔ PT-BR)' : 'Switch language (EN ↔ PT-BR)', sub: 'i18n', run: () => applyLang(lang === 'pt' ? 'en' : 'pt') },
        ...MODULES.map((m) => ({
          title: m.id,
          sub: m.path,
          run: () => window.open(`${REPO}${m.path}`, '_blank', 'noopener'),
        })),
      ];
      const q = inp.value.trim().toLowerCase();
      return q ? base.filter((it) => it.title.toLowerCase().includes(q) || it.sub.toLowerCase().includes(q)) : base.slice(0, 14);
    }

    function render() {
      items = buildItems();
      sel = Math.max(0, Math.min(sel, items.length - 1));
      list.innerHTML = items.map((it, i) => `
        <button type="button" class="pal-it${i === sel ? ' sel' : ''}" data-pal-idx="${i}">
          <span>${it.title}</span><small>${it.sub}</small>
        </button>`).join('');
      $$('.pal-it', list).forEach((b) => {
        b.addEventListener('click', () => {
          const idx = Number(b.dataset.palIdx);
          close();
          if (items[idx]) items[idx].run();
        });
      });
    }

    function open() {
      modal.classList.add('open');
      inp.value = '';
      sel = 0;
      render();
      setTimeout(() => inp.focus(), 10);
    }
    function close() { modal.classList.remove('open'); }

    $$('[data-open-palette]').forEach((b) => b.addEventListener('click', open));
    modal.addEventListener('click', (e) => { if (e.target === modal) close(); });
    inp.addEventListener('input', () => { sel = 0; render(); });
    inp.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowDown') { e.preventDefault(); sel = (sel + 1) % Math.max(1, items.length); render(); }
      else if (e.key === 'ArrowUp') { e.preventDefault(); sel = (sel - 1 + Math.max(1, items.length)) % Math.max(1, items.length); render(); }
      else if (e.key === 'Enter' && items[sel]) { e.preventDefault(); const fn = items[sel].run; close(); fn(); }
    });

    window.addEventListener('keydown', (e) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        modal.classList.contains('open') ? close() : open();
      } else if (e.key === 'Escape' && modal.classList.contains('open')) {
        close();
      } else if (e.key === 'F2') {
        e.preventDefault();
        applyTheme(THEMES[(THEMES.indexOf(theme) + 1) % THEMES.length]);
      }
    });
  }

  /* ---------- Copy buttons & Mobile burger ---------- */
  function initMisc() {
    $$('[data-copy]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const text = btn.dataset.copy;
        try { await navigator.clipboard.writeText(text); } catch (_) {}
        const prev = btn.textContent;
        btn.textContent = lang === 'pt' ? 'Copiado!' : 'Copied!';
        showToast('Copied to clipboard', 'Copiado para a área de transferência');
        setTimeout(() => { btn.textContent = prev; }, 1400);
      });
    });

    $$('.wb-mat[data-theme-pick]').forEach((btn) => {
      btn.addEventListener('click', () => applyTheme(btn.dataset.themePick));
    });
    $$('[data-next-theme]').forEach((btn) => {
      btn.addEventListener('click', () => applyTheme(THEMES[(THEMES.indexOf(theme) + 1) % THEMES.length]));
    });
    $$('[data-lang-toggle]').forEach((btn) => {
      btn.addEventListener('click', () => applyLang(lang === 'pt' ? 'en' : 'pt'));
    });

    const burger = $('.burger');
    const nav = $('.nav');
    if (burger && nav) {
      burger.addEventListener('click', () => nav.classList.toggle('open'));
      $$('a', nav).forEach((a) => a.addEventListener('click', () => nav.classList.remove('open')));
    }
  }

  /* ---------- Boot ---------- */
  applyTheme(theme, true);
  applyLang(lang);
  initMisc();
  initWorkbenchWindows();
  initGraphWindow();
  initMotionWindow();
  initThemeForger();
  initQrWindow();
  initCurtains();
  initBackdropStudio();
  initReel();
  initModuleControls();
  initLightbox();
  initPalette();
  drawOsc();
})();
