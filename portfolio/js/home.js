/* ==========================================================================
   The home page: a map of northern Cavite that follows the reader from
   client to client, four small demos, and a reflex game.

   Nothing here fetches data or stores anything. Without JavaScript the page
   still reads in full: the map stays on its overview and the demos show
   their first state.
   ========================================================================== */
(() => {
  'use strict';

  const $ = (sel, root = document) => root.querySelector(sel);
  const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));
  const stage = $('#work');
  if (!stage) return;

  const still = window.matchMedia('(prefers-reduced-motion: reduce)');
  const wide = window.matchMedia('(min-width: 1000px)');

  /* ----------------------------------------------------------- the map -- */
  // Positions are in the units of assets/map/cavite.svg. For each view: the
  // point to centre on, and how much ground must stay visible around it.
  const VIEWS = {
    all: { x: 606, y: 392, w: 440, h: 424 },
    small: { x: 622, y: 378, w: 330, h: 330 },
    noveleta: { x: 594, y: 342, w: 190, h: 176 },
    imus: { x: 704, y: 402, w: 250, h: 250 },
    tanza: { x: 492, y: 508, w: 270, h: 320 },
    gentri: { x: 624, y: 520, w: 270, h: 340 }
  };
  const map = $('.map', stage);
  const camera = $('.camera', stage);
  const labels = $$('.labels > *', stage).map((el) => ({ el, x: +el.dataset.x, y: +el.dataset.y, words: $('b', el) || el }));
  const column = $('.stop-in', stage);

  // Labels sit outside the scaled layer so they keep their size. A label and
  // the ground under it move together because both ease between two straight
  // line positions with the same timing.
  const moveTo = (name) => {
    const view = VIEWS[wide.matches ? name : 'small'];
    const width = map.clientWidth;
    const height = map.clientHeight;
    const left = wide.matches ? column.getBoundingClientRect().right + (name === 'all' ? 0 : 48) : 0;
    const top = wide.matches ? 64 : 0;
    const scale = Math.min((width - left) / view.w, (height - top) / view.h);
    const x = left + (width - left) / 2 - view.x * scale;
    const y = top + (height - top) / 2 - view.y * scale;
    camera.style.transform = `translate(${x.toFixed(1)}px, ${y.toFixed(1)}px) scale(${scale.toFixed(4)})`;
    const placed = labels.map((l) => {
      const px = x + l.x * scale;
      const py = y + l.y * scale;
      l.el.style.transform = `translate(${px.toFixed(1)}px, ${py.toFixed(1)}px)`;
      const pin = l.words !== l.el;
      const w = Math.max(l.words.offsetWidth, name === 'all' && pin ? $('i', l.el).offsetWidth : 0);
      const from = !pin ? px - w / 2 : l.el.classList.contains('pin-w') ? px - 16 - w : px + 16;
      return { el: l.el, pin, from, to: from + w, py, end: py + (pin && name === 'all' ? 18 : 2) };
    });
    // A name is left out where the panel, the header or the edge would cut it
    // in half, and a town's where it would run into a project's.
    placed.forEach((l) => {
      const cut = l.from < left + 6 || l.to > width - 6 || l.py < top + 22 || l.py > height - 16;
      const hit = !l.pin && placed.some((p) => p.pin && l.from < p.to + 4 && l.to > p.from - 4 && l.py + 10 > p.py - 18 && l.py - 10 < p.end);
      l.el.classList.toggle('is-cut', cut || hit);
    });
  };

  const show = (name) => {
    if (stage.dataset.view === name) return;
    stage.dataset.view = name;
    moveTo(name);
  };

  stage.classList.add('is-still');
  moveTo(stage.dataset.view);
  void map.offsetWidth;
  stage.classList.remove('is-still');
  // The shoreline and pins draw themselves in, after the name intro if it plays.
  const ready = () => requestAnimationFrame(() => stage.classList.add('is-ready'));
  if (document.documentElement.classList.contains('intro-play')) {
    document.addEventListener('intro-leaving', ready, { once: true });
    setTimeout(ready, 2600);
  } else {
    ready();
  }

  // The view belongs to whichever part crosses the middle of the screen.
  const middle = new IntersectionObserver((entries) => {
    entries.forEach((e) => { if (e.isIntersecting) show(e.target.dataset.view || 'all'); });
  }, { rootMargin: '-50% 0px -50% 0px' });
  $$('.hero, .stop', stage).forEach((el) => middle.observe(el));

  let resizing = 0;
  window.addEventListener('resize', () => {
    cancelAnimationFrame(resizing);
    resizing = requestAnimationFrame(() => {
      stage.classList.add('is-still');
      moveTo(stage.dataset.view);
      void map.offsetWidth;
      stage.classList.remove('is-still');
    });
  });

  // Point at a word in the headline and its town answers, and the reverse.
  const pairs = $$('.hero h1 a[data-town], .pin[data-town]', stage);
  const point = (town) => {
    if (town) stage.dataset.hot = town; else delete stage.dataset.hot;
    pairs.forEach((el) => el.classList.toggle('is-on', el.dataset.town === town));
  };
  pairs.forEach((el) => {
    el.addEventListener('pointerenter', () => point(el.dataset.town));
    el.addEventListener('pointerleave', () => point(null));
    el.addEventListener('focus', () => point(el.dataset.town));
    el.addEventListener('blur', () => point(null));
  });

  /* --------------------------------------------- FloodGuard: the river -- */
  // Levels and Filipino wording as published on the residents' page.
  const LEVELS = [
    { from: 4, key: 'pula', name: 'Pula, 4 m and up', fil: 'Lumikas na. Pumunta sa evacuation center.', en: 'Evacuate now. Go to the evacuation centre.' },
    { from: 3, key: 'orange', name: 'Orange, 3 to 4 m', fil: 'Maghanda nang lumikas.', en: 'Get ready to evacuate.' },
    { from: 1, key: 'dilaw', name: 'Dilaw, 1 to 3 m', fil: 'Maghanda ang nasa mababang lugar.', en: 'People in low-lying places should get ready.' },
    { from: 0, key: 'normal', name: 'Normal, under 1 m', fil: 'Walang kailangang gawin.', en: 'Nothing to do.' }
  ];
  const river = $('#river');
  const range = $('#river-range');
  const setRiver = () => {
    const metres = Number(range.value);
    const level = LEVELS.find((l) => metres >= l.from);
    river.style.setProperty('--m', metres);
    $('#river-out').textContent = `${metres.toFixed(1)} m`;
    range.setAttribute('aria-valuetext', `${metres.toFixed(1)} metres, ${level.name}`);
    if (stage.dataset.level === level.key) return;
    stage.dataset.level = level.key;
    $('#river-lvl').textContent = level.name;
    $('#river-fil').textContent = level.fil;
    $('#river-en').textContent = level.en;
  };
  range.addEventListener('input', setRiver);
  setRiver();

  /* ----------------------------------------------- Flare: the lesson ---- */
  const page = $('#rule-page');
  const lesson = { end: false, time: false, clip: false };
  const finish = (key) => {
    if (lesson[key]) return;
    lesson[key] = true;
    $(`#ck-${key}`).classList.add('is-done');
    if (lesson.end && lesson.time && lesson.clip) {
      $('#next-lesson').classList.add('is-open');
      $('#rule-status').textContent = 'Counted as read. Lesson 2 is open.';
    }
  };
  new IntersectionObserver((entries) => {
    if (entries.some((e) => e.isIntersecting) && page.scrollTop > 0) finish('end');
  }, { root: page, threshold: 1 }).observe($('#rule-end'));

  // The clock starts at the first sign of reading and stops when the tab is
  // hidden or the lesson leaves the screen.
  let onScreen = false;
  let reading = false;
  let spent = 0;
  let last = 0;
  const NEEDED = 12000;
  new IntersectionObserver((entries) => { onScreen = entries[0].isIntersecting; }).observe(page);
  const tick = (now) => {
    if (onScreen && !document.hidden) spent += Math.min(100, now - last);
    last = now;
    $('#ck-time').style.setProperty('--v', Math.min(1, spent / NEEDED).toFixed(3));
    if (spent >= NEEDED) finish('time'); else requestAnimationFrame(tick);
  };
  const startReading = () => {
    if (reading) return;
    reading = true;
    last = performance.now();
    requestAnimationFrame(tick);
  };
  ['scroll', 'pointerdown', 'focusin'].forEach((type) => page.addEventListener(type, startReading, { passive: true }));

  const clip = $('#rule-clip');
  clip.addEventListener('click', () => {
    if (clip.disabled) return;
    clip.disabled = true;
    startReading();
    const started = performance.now();
    const play = (now) => {
      const v = Math.min(1, (now - started) / 5000);
      clip.style.setProperty('--v', v.toFixed(3));
      $('#ck-clip').style.setProperty('--v', v.toFixed(3));
      $('.clip-text', clip).textContent = v < 1 ? `Playing, ${Math.ceil(5 - v * 5)} seconds left` : 'Clip played';
      if (v < 1) requestAnimationFrame(play); else finish('clip');
    };
    requestAnimationFrame(play);
  });

  /* ------------------------------------------------ AutoCare: the job --- */
  const screen = $('#job-img');
  const steps = $$('#job-steps button');
  const showStep = (button) => {
    steps.forEach((b) => b.setAttribute('aria-pressed', String(b === button)));
    const next = new Image();
    next.src = `assets/img/${button.dataset.img}.webp`;
    next.decode().catch(() => {}).then(() => {
      if (button.getAttribute('aria-pressed') !== 'true') return;
      screen.src = next.src;
      screen.alt = button.dataset.alt;
      if (!still.matches) {
        screen.animate([{ opacity: .2, transform: 'translateX(14px)' }, { opacity: 1, transform: 'none' }],
          { duration: 260, easing: 'cubic-bezier(.2, .8, .2, 1)' });
      }
    });
  };
  steps.forEach((b) => b.addEventListener('click', () => showStep(b)));
  // Fetch the other six screens once the visitor reaches the demo.
  new IntersectionObserver((entries, io) => {
    if (!entries[0].isIntersecting) return;
    io.disconnect();
    steps.slice(1).forEach((b) => { new Image().src = `assets/img/${b.dataset.img}.webp`; });
  }, { rootMargin: '300px' }).observe($('#job'));

  /* ------------------------------------------- Hiroshi: who is asking --- */
  // From hiroshi-grill/supabase/schema.sql, and the tests in verify-rls.sql.
  const ASKS = ['Request a table', 'See tonight’s bookings', 'Confirm a booking', 'Cancel a booking', 'See the staff list'];
  const ROLES = {
    guest: { who: 'a guest', can: [['Yes, as a pending request', 1], ['Not allowed', 0], ['Not allowed', 0], ['Not allowed', 0], ['Not allowed', 0]] },
    crew: { who: 'the crew', can: [['Yes, as a pending request', 1], ['Yes, and the portal masks phone numbers', 1], ['Yes', 1], ['Not allowed', 0], ['Only their own profile', 0]] },
    host: { who: 'the host', can: [['Yes, as a pending request', 1], ['Yes, with full phone numbers', 1], ['Yes', 1], ['Yes', 1], ['Only their own profile', 0]] },
    owner: { who: 'the owner', can: [['Yes, as a pending request', 1], ['Yes, with full phone numbers', 1], ['Yes', 1], ['Yes', 1], ['Yes', 1]] }
  };
  const rows = $$('#role-out tbody tr');
  $$('#role input').forEach((input) => input.addEventListener('change', () => {
    const role = ROLES[input.value];
    $('#role-out caption').textContent = `What the database allows ${role.who} to do`;
    rows.forEach((row, i) => {
      const [text, ok] = role.can[i];
      const cell = $('td', row);
      const changed = cell.textContent !== text;
      $('th', row).textContent = ASKS[i];
      cell.textContent = text;
      row.className = ok ? 'yes' : 'no';
      if (changed && !still.matches) {
        cell.animate([{ opacity: 0, transform: 'translateY(6px)' }, { opacity: 1, transform: 'none' }],
          { duration: 240, delay: i * 45, fill: 'backwards', easing: 'ease-out' });
      }
    });
  }));

  /* ------------------------------------------------- the time in Cavite -- */
  const clock = $('#here-now');
  if (clock) {
    const format = new Intl.DateTimeFormat('en-US', { timeZone: 'Asia/Manila', weekday: 'long', hour: 'numeric', minute: '2-digit' });
    const tell = () => {
      const part = Object.fromEntries(format.formatToParts(new Date()).map((p) => [p.type, p.value]));
      clock.textContent = ` It is ${part.weekday}, ${part.hour}:${part.minute} ${part.dayPeriod.toLowerCase()} here now.`;
    };
    tell();
    setInterval(tell, 20000);
  }

  /* ------------------------------------------- the skills table fills in -- */
  $$('#skill-grid tbody tr').forEach((row, i) => row.style.setProperty('--r', i));

  /* ---------------------------------------------- RallyReady: reflexes --- */
  // A short take on Reflex Rush, the game in RallyReady.
  const court = $('#court');
  const corners = $$('[data-c]', court);
  const card = $('#court-card');
  const go = $('#court-go');
  const say = $('#court-status');
  const KEYS = ['q', 'w', 'a', 's', 'z', 'x'];
  const ROUNDS = 10;
  const PATIENCE = 2500;
  let game = null;

  const endGame = (finished) => {
    if (!game) return;
    clearTimeout(game.timer);
    corners.forEach((c) => { c.disabled = true; c.classList.remove('is-lit', 'is-hit', 'is-miss'); });
    const { times, slips } = game;
    game = null;
    card.hidden = false;
    if (finished && times.length) {
      const mean = Math.round(times.reduce((a, b) => a + b, 0) / times.length);
      $('.court-title', card).textContent = `${mean} ms on average`;
      $('#court-text').textContent = `Fastest ${Math.round(Math.min(...times))} ms. ` +
        (slips ? `${slips} wrong or missed.` : 'No mistakes.');
    } else {
      $('.court-title', card).textContent = 'Reflex Rush, the short version';
      $('#court-text').textContent = 'Ten corners. Tap each one the moment it lights up.';
    }
    go.textContent = finished ? 'Play again' : 'Start';
    say.textContent = finished ? `Finished. ${$('.court-title', card).textContent}.` : 'Stopped.';
  };

  const nextCorner = () => {
    if (!game) return;
    corners.forEach((c) => c.classList.remove('is-lit', 'is-hit', 'is-miss'));
    if (game.round === ROUNDS) { endGame(true); return; }
    game.round += 1;
    say.textContent = `Corner ${game.round} of ${ROUNDS}`;
    game.timer = setTimeout(() => {
      let pick;
      do { pick = Math.floor(Math.random() * corners.length); } while (pick === game.lit);
      game.lit = pick;
      game.open = true;
      corners[pick].classList.add('is-lit');
      game.since = performance.now();
      game.timer = setTimeout(() => {
        game.open = false;
        game.slips += 1;
        corners[pick].classList.replace('is-lit', 'is-miss');
        game.timer = setTimeout(nextCorner, 420);
      }, PATIENCE);
    }, 480 + Math.random() * 720);
  };

  const hit = (i) => {
    if (!game || !game.open) return;
    if (i !== game.lit) {
      game.slips += 1;
      corners[i].classList.add('is-miss');
      setTimeout(() => corners[i].classList.remove('is-miss'), 260);
      return;
    }
    game.open = false;
    clearTimeout(game.timer);
    game.times.push(performance.now() - game.since);
    corners[i].classList.replace('is-lit', 'is-hit');
    game.timer = setTimeout(nextCorner, 260);
  };

  go.addEventListener('click', () => {
    card.hidden = true;
    corners.forEach((c) => { c.disabled = false; });
    game = { round: 0, lit: -1, open: false, times: [], slips: 0, since: 0, timer: 0 };
    corners[0].focus({ preventScroll: true });
    nextCorner();
  });
  corners.forEach((c, i) => {
    c.addEventListener('pointerdown', (e) => { e.preventDefault(); hit(i); });
    // Enter or Space on a focused corner arrives as a click with no pointer.
    c.addEventListener('click', (e) => { if (e.detail === 0) hit(i); });
  });
  document.addEventListener('keydown', (e) => {
    if (!game || e.ctrlKey || e.metaKey || e.altKey) return;
    if (e.key === 'Escape') { endGame(false); go.focus(); return; }
    const i = KEYS.indexOf(e.key.toLowerCase());
    if (i !== -1) { e.preventDefault(); hit(i); }
  });
  document.addEventListener('visibilitychange', () => { if (document.hidden) endGame(false); });
  new IntersectionObserver((entries) => { if (!entries[0].isIntersecting) endGame(false); }).observe(court);
})();
