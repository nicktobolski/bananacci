/* Bananacci Volume: marketing site behaviour. Vanilla JS, no dependencies. */
(() => {
  'use strict';

  // Same values as VOLUME_LEVELS in BananacciVolume.ahk. Index = number of bananas shown.
  const LEVELS = [0, 1, 3, 5, 8, 13, 21, 32, 44, 57, 70, 83, 92, 100];
  const LABELS = [
    'Muted', 'Barely audible', 'Whisper', 'Very quiet', 'Quiet', 'Very low', 'Low',
    'Low-medium', 'Medium-low', 'Medium', 'Medium-high', 'High', 'Very high',
    'Maximum (sorry, neighbors)',
  ];
  const MAX_STEP = LEVELS.length - 1; // 13

  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
  const isReduced = () => reducedMotion.matches;
  const $ = (sel) => document.querySelector(sel);
  const rand = (min, max) => min + Math.random() * (max - min);

  let currentEmoji = '🍌';

  /* ------------------------------------------------------------------------
     Particle engine: one full-screen canvas, emoji pre-rendered to sprites.
     ------------------------------------------------------------------------ */
  const boom = (() => {
    const canvas = $('#boom');
    const ctx = canvas.getContext('2d');
    const sprites = new Map();
    const SPRITE_PX = 96;
    let parts = [];
    let running = false;
    let last = 0;
    let W = 0;
    let H = 0;

    function resize() {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      W = window.innerWidth;
      H = window.innerHeight;
      canvas.width = Math.round(W * dpr);
      canvas.height = Math.round(H * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    }
    resize();
    window.addEventListener('resize', resize);

    function sprite(emoji) {
      if (!sprites.has(emoji)) {
        const c = document.createElement('canvas');
        c.width = c.height = SPRITE_PX;
        const g = c.getContext('2d');
        g.font = `${SPRITE_PX * 0.78}px "Segoe UI Emoji","Apple Color Emoji","Noto Color Emoji",sans-serif`;
        g.textAlign = 'center';
        g.textBaseline = 'middle';
        g.fillText(emoji, SPRITE_PX / 2, SPRITE_PX / 2 + SPRITE_PX * 0.05);
        sprites.set(emoji, c);
      }
      return sprites.get(emoji);
    }

    function add(p) {
      parts.push(p);
      if (!running) {
        running = true;
        last = performance.now();
        requestAnimationFrame(tick);
      }
    }

    function tick(now) {
      const dt = Math.min((now - last) / 16.667, 3); // 1.0 == one 60fps frame
      last = now;
      ctx.clearRect(0, 0, W, H);

      const alive = [];
      for (const p of parts) {
        p.vx *= Math.pow(p.drag, dt);
        p.vy = p.vy * Math.pow(p.drag, dt) + p.g * dt;
        p.x += p.vx * dt;
        p.y += p.vy * dt;
        p.rot += p.vr * dt;
        p.life -= dt;

        const offscreen = p.y - p.size > H || p.x < -p.size * 2 || p.x > W + p.size * 2;
        if (p.life <= 0 || offscreen) continue;
        alive.push(p);

        const alpha = Math.min(1, p.life / 30);
        ctx.globalAlpha = alpha;
        ctx.save();
        ctx.translate(p.x, p.y);
        ctx.rotate(p.rot);
        ctx.drawImage(p.img, -p.size / 2, -p.size / 2, p.size, p.size);
        ctx.restore();
      }
      ctx.globalAlpha = 1;
      parts = alive;

      if (parts.length) {
        requestAnimationFrame(tick);
      } else {
        running = false;
        ctx.clearRect(0, 0, W, H);
      }
    }

    /** Radial explosion from (x, y) in viewport coordinates. */
    function burst(x, y, { count = 140, power = 1, extras = true, emoji = '🍌' } = {}) {
      if (isReduced()) return;
      const small = W < 640;
      const n = Math.round(small ? count * 0.6 : count);
      for (let i = 0; i < n; i++) {
        const angle = Math.random() * Math.PI * 2;
        const speed = rand(4, 22) * power * (small ? 0.75 : 1);
        const roll = Math.random();
        const e = extras && roll < 0.06 ? '💥' : extras && roll < 0.12 ? '✨' : emoji;
        add({
          img: sprite(e),
          x, y,
          vx: Math.cos(angle) * speed,
          vy: Math.sin(angle) * speed - rand(2, 8) * power,
          g: 0.42,
          drag: 0.985,
          rot: rand(0, Math.PI * 2),
          vr: rand(-0.35, 0.35),
          size: rand(18, 58) * (small ? 0.8 : 1) * Math.max(0.6, Math.min(power, 1.2)),
          life: rand(140, 260),
        });
      }
    }

    /** Bananas raining from the top of the screen. */
    function shower(count = 90) {
      if (isReduced()) return;
      const n = Math.round(W < 640 ? count * 0.6 : count);
      for (let i = 0; i < n; i++) {
        add({
          img: sprite(i % 9 === 0 ? '✨' : '🍌'),
          x: rand(0, W),
          y: rand(-H * 0.9, -40),
          vx: rand(-1.5, 1.5),
          vy: rand(1, 5),
          g: 0.18,
          drag: 0.995,
          rot: rand(0, Math.PI * 2),
          vr: rand(-0.12, 0.12),
          size: rand(22, 54),
          life: 600,
        });
      }
    }

    return { burst, shower };
  })();

  const centerOf = (el) => {
    const r = el.getBoundingClientRect();
    return [r.left + r.width / 2, r.top + r.height / 2];
  };

  /* ------------------------------------------------------------------------
     Hero: floating bananas you can pop.
     ------------------------------------------------------------------------ */
  function initHeroField() {
    const field = $('#hero-field');
    if (!field) return;
    const count = window.innerWidth < 640 ? 9 : 16;

    function place(el) {
      el.style.left = `${rand(2, 94)}%`;
      el.style.top = `${rand(4, 90)}%`;
      el.style.fontSize = `${rand(1.4, 4.2).toFixed(2)}rem`;
      el.style.setProperty('--dur', `${rand(6, 13).toFixed(1)}s`);
      el.style.setProperty('--delay', `${rand(-10, 0).toFixed(1)}s`);
      el.style.setProperty('--dx', `${rand(-40, 40).toFixed(0)}px`);
      el.style.setProperty('--dy', `${rand(-60, 20).toFixed(0)}px`);
      el.style.setProperty('--r0', `${rand(-40, 0).toFixed(0)}deg`);
      el.style.setProperty('--r1', `${rand(0, 45).toFixed(0)}deg`);
    }

    for (let i = 0; i < count; i++) {
      const b = document.createElement('span');
      b.className = 'floater';
      b.textContent = '🍌';
      place(b);
      b.addEventListener('click', () => {
        if (b.classList.contains('popped')) return;
        const [x, y] = centerOf(b);
        boom.burst(x, y, { count: 22, power: 0.45, extras: false });
        b.classList.add('popped');
        setTimeout(() => {
          place(b);
          b.classList.remove('popped');
        }, 2500);
      });
      field.appendChild(b);
    }
  }

  /* ------------------------------------------------------------------------
     Interactive demo.
     ------------------------------------------------------------------------ */
  const demo = (() => {
    const overlay = $('#demo-overlay');
    const slider = $('#vol-slider');
    const pctEl = $('#vol-pct');
    const labelEl = $('#vol-label');
    const up = $('#vol-up');
    const down = $('#vol-down');
    if (!overlay || !slider) return { refresh() {} };

    const slots = [];
    for (let i = 0; i < MAX_STEP; i++) {
      const s = document.createElement('span');
      s.className = 'slot';
      overlay.appendChild(s);
      slots.push(s);
    }

    let step = Number(slider.value);
    let shownPct = LEVELS[step];
    let tweenId = 0;

    // The real app fades the volume between steps; the readout does the same.
    function tweenPct(to) {
      cancelAnimationFrame(tweenId);
      if (isReduced()) {
        shownPct = to;
        pctEl.textContent = `${to}%`;
        return;
      }
      const from = shownPct;
      const t0 = performance.now();
      const dur = 260;
      const frame = (now) => {
        const t = Math.min(1, (now - t0) / dur);
        shownPct = from + (to - from) * (1 - Math.pow(1 - t, 3));
        pctEl.textContent = `${Math.round(shownPct)}%`;
        if (t < 1) tweenId = requestAnimationFrame(frame);
      };
      tweenId = requestAnimationFrame(frame);
    }

    function render() {
      slots.forEach((s, i) => {
        s.textContent = currentEmoji;
        s.classList.toggle('on', i < step);
      });
      slider.value = String(step);
      slider.style.setProperty('--fill', `${(step / MAX_STEP) * 100}%`);
      slider.setAttribute('aria-valuetext', `${step} of ${MAX_STEP} bananas, ${LEVELS[step]}%`);
      labelEl.textContent = LABELS[step];
      tweenPct(LEVELS[step]);
    }

    function set(next) {
      next = Math.max(0, Math.min(MAX_STEP, next));
      if (next === step) return;
      step = next;
      render();
    }

    slider.addEventListener('input', () => set(Number(slider.value)));

    // Press-and-hold repeats, like holding a volume key.
    function holdable(btn, delta) {
      let timer = 0;
      const stop = () => clearTimeout(timer);
      const go = (delay) => {
        set(step + delta);
        timer = setTimeout(() => go(90), delay);
      };
      btn.addEventListener('pointerdown', (e) => {
        if (e.button !== 0) return;
        e.preventDefault();
        btn.setPointerCapture?.(e.pointerId);
        go(380);
      });
      ['pointerup', 'pointercancel', 'lostpointercapture'].forEach((t) => btn.addEventListener(t, stop));
      // Keyboard activation (Enter/Space) arrives as a click with detail 0.
      btn.addEventListener('click', (e) => { if (e.detail === 0) set(step + delta); });
    }
    holdable(up, +1);
    holdable(down, -1);

    document.addEventListener('keydown', (e) => {
      const t = e.target;
      if (t instanceof HTMLInputElement || t instanceof HTMLTextAreaElement || e.ctrlKey || e.metaKey || e.altKey) return;
      if (e.key === '+' || e.key === '=' || e.key === 'AudioVolumeUp') set(step + 1);
      else if (e.key === '-' || e.key === '_' || e.key === 'AudioVolumeDown') set(step - 1);
    });

    // A little clock for the fake taskbar.
    const clock = $('#demo-clock');
    if (clock) {
      const tickClock = () => {
        clock.textContent = new Date().toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
      };
      tickClock();
      setInterval(tickClock, 30000);
    }

    render();
    return { refresh: render };
  })();

  /* ------------------------------------------------------------------------
     "Problem" section tracks: Windows' 2% comb vs Bananacci's curve.
     ------------------------------------------------------------------------ */
  function initTracks() {
    const win = $('#track-windows');
    const ban = $('#track-bananacci');
    const label = (track, text, end) => {
      const l = document.createElement('span');
      l.className = `track__label${end ? ' track__label--end' : ''}`;
      l.textContent = text;
      track.appendChild(l);
    };
    if (win) {
      for (let p = 0; p <= 100; p += 2) {
        const d = document.createElement('span');
        d.className = 'track__dot';
        d.style.left = `${p}%`;
        win.appendChild(d);
      }
      label(win, '0%');
      label(win, '100%', true);
    }
    if (ban) {
      LEVELS.slice(1).forEach((p) => {
        const d = document.createElement('span');
        d.className = 'track__dot';
        d.textContent = '🍌';
        d.style.left = `${p}%`;
        ban.appendChild(d);
      });
      label(ban, '0%');
      label(ban, '100%', true);
    }
  }

  /* ------------------------------------------------------------------------
     Emoji swapper (mirrors the app's Settings window).
     ------------------------------------------------------------------------ */
  function initEmojiSwap() {
    const preview = $('#swap-preview');
    const chips = Array.from(document.querySelectorAll('.chip'));
    const input = $('#custom-emoji');
    const PREVIEW_COUNT = 8;

    const previewSlots = [];
    for (let i = 0; i < MAX_STEP; i++) {
      const s = document.createElement('span');
      if (i >= PREVIEW_COUNT) s.style.visibility = 'hidden';
      preview.appendChild(s);
      previewSlots.push(s);
    }

    const segmenter = typeof Intl !== 'undefined' && Intl.Segmenter
      ? new Intl.Segmenter(undefined, { granularity: 'grapheme' })
      : null;
    const firstGrapheme = (str) => {
      const s = str.trim();
      if (!s) return '';
      if (segmenter) return segmenter.segment(s)[Symbol.iterator]().next().value.segment;
      return Array.from(s)[0];
    };

    function use(emoji) {
      currentEmoji = emoji;
      previewSlots.forEach((s) => { s.textContent = emoji; });
      chips.forEach((c) => c.setAttribute('aria-pressed', String(c.dataset.emoji === emoji)));
      demo.refresh();
      scrollMeter.refresh();
    }

    chips.forEach((c) => c.addEventListener('click', () => {
      input.value = '';
      use(c.dataset.emoji);
    }));
    input.addEventListener('input', () => {
      const g = firstGrapheme(input.value);
      if (g) use(g);
    });

    use(currentEmoji);
  }

  /* ------------------------------------------------------------------------
     Scroll meter: the app's overlay, but your scroll position is the volume.
     Shows while scrolling, fades out when you stop.
     ------------------------------------------------------------------------ */
  const scrollMeter = (() => {
    const el = $('#scroll-overlay');
    const slots = [];
    for (let i = 0; i < MAX_STEP; i++) {
      const s = document.createElement('span');
      el.appendChild(s);
      slots.push(s);
    }
    let hideTimer = 0;
    let lastY = window.scrollY;

    function render() {
      const max = document.documentElement.scrollHeight - window.innerHeight;
      const p = max > 0 ? window.scrollY / max : 0;
      const n = Math.round(p * MAX_STEP);
      slots.forEach((s, i) => {
        s.textContent = currentEmoji;
        s.classList.toggle('on', i < n);
      });
    }

    function onScroll() {
      render();
      if (Math.abs(window.scrollY - lastY) < 2) return;
      lastY = window.scrollY;
      el.classList.add('show');
      clearTimeout(hideTimer);
      hideTimer = setTimeout(() => el.classList.remove('show'), 1100);
    }

    return { render, onScroll, refresh: render };
  })();

  /* ------------------------------------------------------------------------
     The Known Issues easter egg: the banana grows and shakes as you scroll,
     then explodes. Once per page load.
     ------------------------------------------------------------------------ */
  const mega = (() => {
    const section = $('#issues');
    const banana = $('#mega-banana');
    const caption = $('#mega-caption');
    const stage = document.querySelector('main'); // shaken on explosion (not body: a transform there would break the fixed canvas)
    if (!section || !banana) return { update() {} };

    const TRIGGER = 0.82;
    const AFTERMATH = [
      'Well. That escalated.',
      'We have filed a ticket.',
      'Cleanup on aisle 🍌.',
    ];
    let exploded = false;
    let progress = 0;
    let visible = false;
    let shakeRaf = 0;

    if (isReduced()) {
      caption.textContent = '(Imagine it exploding. We respected your reduced-motion setting.)';
    }

    function explode() {
      if (exploded || isReduced()) return;
      exploded = true;
      cancelAnimationFrame(shakeRaf);
      const [x, y] = centerOf(banana);
      banana.classList.add('gone');
      boom.burst(x, y, { count: 170, power: 1.15 });
      setTimeout(() => boom.burst(x, y, { count: 40, power: 0.6, extras: false }), 120);
      stage.classList.remove('shake');
      void stage.offsetWidth; // restart the animation
      stage.classList.add('shake');
      setTimeout(() => stage.classList.remove('shake'), 500);
      caption.textContent = '💥 ' + AFTERMATH[Math.floor(Math.random() * AFTERMATH.length)];
    }

    // Continuous jitter while on screen; amplitude scales with progress.
    function shake() {
      if (!visible || exploded) return;
      const amp = Math.pow(progress / TRIGGER, 3) * 14;
      banana.style.setProperty('--sx', `${rand(-amp, amp).toFixed(1)}px`);
      banana.style.setProperty('--sy', `${rand(-amp, amp).toFixed(1)}px`);
      banana.style.setProperty('--rot', `${rand(-amp, amp).toFixed(1)}deg`);
      shakeRaf = requestAnimationFrame(shake);
    }

    function update() {
      if (exploded || isReduced()) return;
      const r = section.getBoundingClientRect();
      const runway = r.height - window.innerHeight;
      progress = runway > 0 ? Math.max(0, Math.min(1, -r.top / runway)) : 0;
      const p = Math.min(progress / TRIGGER, 1);
      banana.style.setProperty('--s', (0.5 + p * p * 2.6).toFixed(3));
      banana.style.setProperty('--glow', p.toFixed(3));
      caption.textContent = p > 0.75 ? 'uh oh…' : p > 0.4 ? 'is it… getting bigger?' : '';
      if (progress >= TRIGGER) explode();
    }

    new IntersectionObserver(([entry]) => {
      visible = entry.isIntersecting;
      if (visible && !isReduced()) {
        cancelAnimationFrame(shakeRaf);
        shakeRaf = requestAnimationFrame(shake);
      }
    }).observe(section);

    // Impatient? Click it.
    banana.addEventListener('click', explode);

    return { update };
  })();

  /* ------------------------------------------------------------------------
     Reveal-on-scroll, chart growth, and the footer shower.
     ------------------------------------------------------------------------ */
  function initReveals() {
    const targets = document.querySelectorAll('.reveal, #chart');
    if (isReduced() || !('IntersectionObserver' in window)) {
      targets.forEach((t) => t.classList.add('in'));
      return;
    }
    const io = new IntersectionObserver((entries) => {
      entries.forEach((e) => {
        if (e.isIntersecting) {
          e.target.classList.add('in');
          io.unobserve(e.target);
        }
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 });
    targets.forEach((t) => io.observe(t));
  }

  function initFooterShower() {
    const footer = $('#footer');
    if (!footer) return;
    const io = new IntersectionObserver(([e]) => {
      if (e.isIntersecting && e.intersectionRatio > 0.6) {
        boom.shower(100);
        io.disconnect();
      }
    }, { threshold: [0.6] });
    io.observe(footer);
  }

  /* ------------------------------------------------------------------------
     Boot.
     ------------------------------------------------------------------------ */
  initHeroField();
  initTracks();
  initEmojiSwap();
  initReveals();
  initFooterShower();

  let scrollQueued = false;
  window.addEventListener('scroll', () => {
    if (scrollQueued) return;
    scrollQueued = true;
    requestAnimationFrame(() => {
      scrollQueued = false;
      scrollMeter.onScroll();
      mega.update();
    });
  }, { passive: true });
  scrollMeter.render();
  mega.update();
})();
