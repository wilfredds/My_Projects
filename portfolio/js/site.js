/* ==========================================================================
   Shared by every page: theme, search, phone menu, image viewer, name intro.

   Everything here adds to pages that already work without it. The buttons it
   needs are created here, and the stylesheet leaves out the things to try when
   scripts are off, so nobody without JavaScript sees a dead control.
   ========================================================================== */
(() => {
  'use strict';

  const root = document.documentElement;
  const $ = (sel, from = document) => from.querySelector(sel);
  const $$ = (sel, from = document) => Array.from(from.querySelectorAll(sel));
  const still = window.matchMedia('(prefers-reduced-motion: reduce)');

  // Links in the search work from any page because they resolve against the
  // site root, one level up from this file.
  const siteRoot = new URL('../', document.currentScript.src);

  /* ------------------------------------------------------- small helpers -- */
  const el = (tag, cls, text) => {
    const node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text) node.textContent = text;
    return node;
  };

  const ICONS = {
    search: 'M10.5 18a7.5 7.5 0 1 1 0-15 7.5 7.5 0 0 1 0 15zM21 21l-5.2-5.2',
    moon: 'M20 14.2A8.3 8.3 0 1 1 9.8 4a6.6 6.6 0 0 0 10.2 10.2z',
    sun: 'M12 16.5a4.5 4.5 0 1 0 0-9 4.5 4.5 0 0 0 0 9zM12 2v2.4M12 19.6V22M2 12h2.4M19.6 12H22M4.9 4.9l1.7 1.7M17.4 17.4l1.7 1.7M4.9 19.1l1.7-1.7M17.4 6.6l1.7-1.7',
    menu: 'M4 7h16M4 12h16M4 17h16',
    close: 'M6 6l12 12M18 6L6 18',
    left: 'M15 5l-7 7 7 7',
    right: 'M9 5l7 7-7 7'
  };
  const icon = (name) => {
    const ns = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(ns, 'svg');
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.setAttribute('aria-hidden', 'true');
    const path = document.createElementNS(ns, 'path');
    path.setAttribute('d', ICONS[name]);
    svg.append(path);
    return svg;
  };
  const button = (cls, label, ...children) => {
    const b = el('button', cls);
    b.type = 'button';
    if (label) b.setAttribute('aria-label', label);
    b.append(...children);
    return b;
  };

  const copyText = async (text) => {
    try {
      await navigator.clipboard.writeText(text);
      return true;
    } catch (e) {
      return false;
    }
  };

  const top = $('.top');
  const tools = $('.tools');
  const menu = $('.menu');

  /* --------------------------------------------------------------- theme --
     boot.js has already applied a saved choice before the first paint.      */
  const darkSystem = window.matchMedia('(prefers-color-scheme: dark)');
  const theme = () => root.dataset.theme || (darkSystem.matches ? 'dark' : 'light');
  let themeButton = null;

  const describeTheme = () => {
    const next = theme() === 'dark' ? 'light' : 'dark';
    themeButton.setAttribute('aria-label', `Switch to the ${next} theme`);
    themeButton.replaceChildren(icon(next === 'dark' ? 'moon' : 'sun'));
  };
  const switchTheme = () => {
    const apply = () => {
      root.dataset.theme = theme() === 'dark' ? 'light' : 'dark';
      try { localStorage.setItem('theme', root.dataset.theme); } catch (e) { /* still holds for this visit */ }
      describeTheme();
    };
    if (document.startViewTransition && !still.matches) document.startViewTransition(apply); else apply();
  };

  /* -------------------------------------------------------------- search --
     A native dialog: the browser supplies the focus trap, Escape, and an
     inert page behind it. Focus stays in the text box; the arrow keys move
     the selection through aria-activedescendant.                            */
  const mailLink = $('a[href^="mailto:"]');
  const mail = mailLink ? mailLink.getAttribute('href').replace('mailto:', '').split('?')[0] : '';

  const INDEX = [
    ['Projects', 'FloodGuard', 'River levels and text warnings for Noveleta', 'projects/floodguard.html', 'react leaflet node.js nodejs express mysql python opencv computer vision sms flood capstone mdrrmo'],
    ['Projects', 'Flare', 'Training for the firefighters of Imus', 'projects/flare.html', 'nextjs next.js react typescript tailwind firebase firestore bfp bureau of fire protection lms figma'],
    ['Projects', 'AutoCare', 'Job records for a car care shop in Tanza', 'projects/autocare.html', 'nextjs next.js react typescript prisma postgresql postgres sql pwa talyer automotive'],
    ['Projects', 'Hiroshi Master Grill', 'Table bookings for a restaurant in General Trias', 'projects/hiroshi-master-grill.html', 'nextjs next.js react typescript supabase postgresql postgres rls reservation freelance client samgyupsal'],
    ['Projects', 'RallyReady', 'Badminton training for one', 'projects/rallyready.html', 'react typescript supabase vite pwa offline taglish'],
    ['Projects', 'Hiraya', 'A Filipino online RPG', 'https://hiraya-online.vercel.app', 'unity c# csharp webgl game mmorpg'],
    ['Projects', 'BadmintonPH', 'Tournaments, live scores and rankings', 'https://badminton-ph.web.app', 'react firebase'],
    ['Projects', 'CycleMind AI', 'A bike doctor that works from a photograph', 'projects/cyclemind-ai.html', 'flutter dart firebase claude ai vision mobile'],
    ['Projects', 'Bike Guide PH', 'Gears, routes and rides for beginners', 'projects/bike-guide-ph.html', 'html css javascript pwa firebase offline cycling'],
    ['Projects', 'Corruption Watch PH', 'Reports without a name attached', 'projects/corruption-watch-ph.html', 'firebase firestore security rules anonymous coding camp'],
    ['On the home page', 'Four clients on a map', 'Noveleta, Imus, Tanza and General Trias', 'index.html#work', 'work portfolio projects cavite'],
    ['On the home page', 'Six more projects', 'Badminton, cycling, a game and a report line', 'index.html#more', 'work portfolio projects'],
    ['On the home page', 'Skills, and where to check them', 'Twenty-six skills against ten projects', 'index.html#skills', 'skills languages tools technologies stack'],
    ['On the home page', 'Compare your job post', 'Paste the requirements, see the evidence', 'index.html#fit-form', 'hiring recruiter hr match requirements fit description'],
    ['On the home page', 'Work and study', 'Certicode, LPU Cavite, the coding camp', 'index.html#experience', 'experience intern internship education school university ojt'],
    ['On the home page', 'Certificates', 'Nine, each readable at full size', 'index.html#certificates', 'ccsa cloud cisco ccna aws datacamp sap python aspiree cybersecurity networking'],
    ['On the home page', 'Contact', 'Email, GitHub and LinkedIn', 'index.html#contact', 'hire message reach'],
    ['Résumé', 'Résumé', 'Read it as a page', 'resume.html', 'cv curriculum vitae'],
    ['Résumé', 'Download the résumé', 'PDF, two A4 pages', 'assets/francis-wilfred-antiporda-cv.pdf', 'cv curriculum vitae pdf'],
    ['Do', 'Switch theme', 'Light or dark, remembered on this device', switchTheme, 'dark light mode colour color'],
    ['Do', 'Open my GitHub', 'github.com/wilfredds', 'https://github.com/wilfredds', 'code source repositories']
  ];
  if (mail) INDEX.push(['Do', 'Copy my email address', mail, 'copy', 'contact clipboard']);

  // "resume" finds Résumé and "next js" finds Next.js. One character in, one
  // character out, so a match can be marked at the same place in the title.
  const fold = (text) => text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9#]/g, ' ');
  const entries = INDEX.map(([group, title, note, go, keys], order) => ({
    group, title, note, go, order, plain: fold(title), words: fold(`${title} ${note} ${keys}`).split(/\s+/)
  }));

  // Every word typed has to match something. The start of the title counts
  // most, then a word in the title, then anything else about the entry.
  const rank = (entry, terms) => {
    let total = 1;
    for (const term of terms) {
      const at = entry.plain.indexOf(term);
      if (at === 0) total += 100;
      else if (at > 0 && entry.plain[at - 1] === ' ') total += 60;
      else if (entry.words.some((w) => w.startsWith(term))) total += 25;
      else if (term.length > 2 && entry.words.some((w) => w.includes(term))) total += 8;
      else return 0;
    }
    return total;
  };

  const buildSearch = () => {
    const isMac = /Mac|iPhone|iPad/.test(navigator.platform || '');
    const dialog = el('dialog', 'find');
    dialog.setAttribute('aria-label', 'Search this site');
    const box = el('div', 'find-in');
    const bar = el('div', 'find-bar');
    const field = el('input');
    field.type = 'text';
    field.placeholder = 'Search projects, skills and pages';
    Object.entries({ role: 'combobox', 'aria-expanded': 'true', 'aria-controls': 'find-list', 'aria-autocomplete': 'list',
      'aria-label': 'Search projects, skills and pages', autocomplete: 'off', spellcheck: 'false', enterkeyhint: 'go' })
      .forEach(([k, v]) => field.setAttribute(k, v));
    const shut = button('tool', 'Close search', icon('close'));
    bar.append(icon('search'), field, shut);
    const list = el('div', 'find-list');
    list.id = 'find-list';
    list.setAttribute('role', 'listbox');
    list.setAttribute('aria-label', 'Results');
    const count = el('p', 'sr-only');
    count.setAttribute('role', 'status');
    box.append(bar, list, count);
    dialog.append(box);
    document.body.append(dialog);

    let rows = [];
    let active = 0;

    const select = (i, scroll) => {
      if (!rows.length) { field.removeAttribute('aria-activedescendant'); return; }
      active = (i + rows.length) % rows.length;
      rows.forEach((r, n) => r.node.setAttribute('aria-selected', String(n === active)));
      field.setAttribute('aria-activedescendant', rows[active].node.id);
      if (scroll) rows[active].node.scrollIntoView({ block: 'nearest' });
    };

    const titleWithMarks = (entry, terms) => {
      const node = el('span', 'find-title');
      const hits = terms.map((t) => [entry.plain.indexOf(t), t.length]).filter(([at]) => at !== -1).sort((a, b) => a[0] - b[0]);
      let pos = 0;
      hits.forEach(([at, len]) => {
        if (at < pos) return;
        node.append(entry.title.slice(pos, at), el('mark', '', entry.title.slice(at, at + len)));
        pos = at + len;
      });
      node.append(entry.title.slice(pos));
      return node;
    };

    let announce = 0;
    const render = () => {
      const terms = fold(field.value).split(/\s+/).filter(Boolean);
      const found = entries.map((e) => ({ e, score: rank(e, terms) })).filter((r) => r.score)
        .sort((a, b) => b.score - a.score || a.e.order - b.e.order);
      const groups = [...new Set(found.map((r) => r.e.group))];
      rows = [];
      list.replaceChildren(...groups.map((name, g) => {
        const block = el('div', 'find-group');
        const head = el('p', 'find-head', name);
        head.id = `find-g${g}`;
        block.setAttribute('role', 'group');
        block.setAttribute('aria-labelledby', head.id);
        block.append(head);
        found.filter((r) => r.e.group === name).forEach(({ e }) => {
          const node = el('div', 'find-row');
          node.id = `find-${rows.length}`;
          node.setAttribute('role', 'option');
          node.append(titleWithMarks(e, terms), el('span', 'find-note', e.note));
          rows.push({ e, node });
          block.append(node);
        });
        return block;
      }));
      if (!rows.length) list.append(el('p', 'find-none', `Nothing matches “${field.value.trim()}”. Try a skill, like Flutter, or a town, like Imus.`));
      select(0, true);
      clearTimeout(announce);
      announce = setTimeout(() => { count.textContent = rows.length === 1 ? '1 result' : `${rows.length} results`; }, 350);
    };

    const open = () => {
      if (dialog.open || $('dialog[open]')) return;
      field.value = '';
      dialog.showModal();
      render();
      field.focus();
    };

    const run = async (row) => {
      if (!row) return;
      const { go } = row.e;
      if (typeof go === 'function') { dialog.close(); go(); return; }
      if (go === 'copy') {
        const ok = await copyText(mail);
        $('.find-note', row.node).textContent = ok ? 'Copied' : mail;
        count.textContent = ok ? 'Email address copied' : `The address is ${mail}`;
        if (ok) setTimeout(() => dialog.close(), 700);
        return;
      }
      const url = new URL(go, siteRoot);
      if (url.origin !== siteRoot.origin) { window.open(url, '_blank', 'noopener'); dialog.close(); return; }
      if (url.pathname.endsWith('.pdf')) {
        const a = el('a');
        a.href = url.href;
        a.download = '';
        a.click();
        dialog.close();
        return;
      }
      const tidy = (path) => path.replace(/\.html$/, '').replace(/\/index$/, '/');
      const target = url.hash && tidy(url.pathname) === tidy(location.pathname) && document.getElementById(url.hash.slice(1));
      dialog.close();
      if (!target) { location.href = url.href; return; }
      history.pushState(null, '', url.hash);
      target.scrollIntoView();
      // Focus follows the reader, so the next Tab starts from here.
      if (!target.matches('a, button, input, [tabindex]')) target.tabIndex = -1;
      target.focus({ preventScroll: true });
    };

    field.addEventListener('input', render);
    field.addEventListener('keydown', (e) => {
      const step = { ArrowDown: 1, ArrowUp: -1 }[e.key];
      if (step) { e.preventDefault(); select(active + step, true); }
      if (e.key === 'Enter') { e.preventDefault(); run(rows[active]); }
    });
    const rowAt = (e) => rows.findIndex((r) => r.node.contains(e.target));
    // mousemove, so a list scrolling under a still pointer keeps the keyboard's place.
    list.addEventListener('mousemove', (e) => { const i = rowAt(e); if (i !== -1 && i !== active) select(i); });
    list.addEventListener('click', (e) => run(rows[rowAt(e)]));
    shut.addEventListener('click', () => dialog.close());
    dialog.addEventListener('click', (e) => { if (e.target === dialog) dialog.close(); });

    document.addEventListener('keydown', (e) => {
      const typing = e.target instanceof Element && e.target.closest('input, textarea, select, [contenteditable]');
      const combo = e.key.toLowerCase() === 'k' && (e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey;
      const slash = e.key === '/' && !typing && !e.ctrlKey && !e.metaKey && !e.altKey;
      if (!combo && !slash) return;
      e.preventDefault();
      if (dialog.open) dialog.close(); else open();
    });

    const keys = el('kbd', '', isMac ? '⌘ K' : 'Ctrl K');
    keys.setAttribute('aria-hidden', 'true');
    const opener = button('tool tool-search', `Search this site, ${keys.textContent}`, icon('search'), keys);
    opener.setAttribute('aria-haspopup', 'dialog');
    opener.setAttribute('aria-keyshortcuts', isMac ? 'Meta+K' : 'Control+K');
    opener.addEventListener('click', open);
    return opener;
  };

  /* ---------------------------------------------------------- phone menu -- */
  const buildMenu = () => {
    const toggle = button('tool tool-menu', 'Open the menu', icon('menu'));
    toggle.setAttribute('aria-controls', menu.id);
    toggle.setAttribute('aria-expanded', 'false');
    const set = (open) => {
      menu.classList.toggle('is-open', open);
      toggle.setAttribute('aria-expanded', String(open));
      toggle.setAttribute('aria-label', open ? 'Close the menu' : 'Open the menu');
      toggle.replaceChildren(icon(open ? 'close' : 'menu'));
    };
    const isOpen = () => menu.classList.contains('is-open');
    toggle.addEventListener('click', () => set(!isOpen()));
    menu.addEventListener('click', (e) => { if (e.target.closest('a')) set(false); });
    document.addEventListener('pointerdown', (e) => { if (isOpen() && !top.contains(e.target)) set(false); });
    document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && isOpen()) { set(false); toggle.focus(); } });
    // Tabbing out of an open menu closes it, so focus is never behind it.
    menu.addEventListener('focusout', (e) => { if (isOpen() && e.relatedTarget && !top.contains(e.relatedTarget)) set(false); });
    window.matchMedia('(min-width: 940px)').addEventListener('change', () => set(false));
    return toggle;
  };

  if (tools) {
    themeButton = button('tool');
    describeTheme();
    themeButton.addEventListener('click', switchTheme);
    darkSystem.addEventListener('change', describeTheme);
    tools.append(buildSearch(), themeButton);
    if (menu) tools.append(buildMenu());
  }

  /* -------------------------------------------------------------- header -- */
  if (top) {
    const moved = () => top.classList.toggle('is-moved', window.scrollY > 8);
    window.addEventListener('scroll', moved, { passive: true });
    moved();
  }
  // The section you are reading is marked in the menu, or in the list beside a
  // case study.
  const links = $$('.menu a[href^="#"], .toc a');
  if (links.length) {
    const parts = links.map((a) => document.getElementById(a.hash.slice(1))).filter(Boolean);
    const mark = (id) => links.forEach((a) => {
      if (a.hash === `#${id}`) a.setAttribute('aria-current', 'true'); else a.removeAttribute('aria-current');
    });
    const spy = new IntersectionObserver((seen) => seen.forEach((e) => {
      if (e.isIntersecting) mark(e.target.id);
    }), { rootMargin: '-45% 0px -54% 0px' });
    parts.forEach((s) => spy.observe(s));
    // Back above the first section, nothing is being read yet.
    new IntersectionObserver(([e]) => { if (!e.isIntersecting) mark(''); }, { rootMargin: '99999px 0px -54% 0px' }).observe(parts[0]);
  }

  /* -------------------------------------------------------- image viewer --
     Any link marked data-view opens here instead of leaving the page, and
     the arrow keys walk through the other links in its data-set group.
     Without JavaScript they are ordinary links to the image.                */
  const views = $$('a[data-view]');
  if (views.length) {
    const dialog = el('dialog', 'viewer');
    const picture = el('img');
    const title = el('p', 'viewer-title');
    const note = el('p', 'viewer-note');
    const full = el('a', '', 'Open the image');
    full.target = '_blank';
    full.rel = 'noopener';
    const back = button('tool', 'Previous', icon('left'));
    const next = button('tool', 'Next', icon('right'));
    const shut = button('tool', 'Close', icon('close'));
    const words = el('div', 'viewer-words');
    words.append(title, note, full);
    words.setAttribute('aria-live', 'polite');
    const keys = el('div', 'viewer-keys');
    keys.append(back, next, shut);
    const foot = el('div', 'viewer-foot');
    foot.append(words, keys);
    const inside = el('div', 'viewer-in');
    inside.append(picture, foot);
    dialog.append(inside);
    dialog.setAttribute('aria-label', 'Image viewer');
    document.body.append(dialog);

    let group = [];
    let at = 0;
    const show = (i) => {
      at = (i + group.length) % group.length;
      const link = group[at];
      picture.src = link.href;
      picture.alt = $('img', link).alt;
      title.textContent = link.dataset.title;
      note.textContent = [link.dataset.note, group.length > 1 ? `${at + 1} of ${group.length}` : ''].filter(Boolean).join(', ');
      full.href = link.href;
      [back, next].forEach((b) => { b.hidden = group.length < 2; });
    };
    views.forEach((link) => link.addEventListener('click', (e) => {
      if (e.ctrlKey || e.metaKey || e.shiftKey) return;
      e.preventDefault();
      const set = link.closest('[data-set]');
      group = set ? $$('a[data-view]', set) : [link];
      show(group.indexOf(link));
      dialog.showModal();
    }));
    back.addEventListener('click', () => show(at - 1));
    next.addEventListener('click', () => show(at + 1));
    shut.addEventListener('click', () => dialog.close());
    dialog.addEventListener('click', (e) => { if (e.target === dialog || e.target === inside) dialog.close(); });
    dialog.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowLeft') show(at - 1);
      if (e.key === 'ArrowRight') show(at + 1);
    });
    dialog.addEventListener('close', () => group[at].focus());
  }

  /* -------------------------------------------------------- copy buttons -- */
  $$('[data-copy]').forEach((b) => {
    if (!navigator.clipboard) return;
    b.hidden = false;
    const label = b.textContent;
    b.addEventListener('click', async () => {
      b.textContent = (await copyText(b.dataset.copy)) ? 'Copied' : 'Press Ctrl C on the address';
      setTimeout(() => { b.textContent = label; }, 1800);
    });
  });

  $$('[data-year]').forEach((y) => { y.textContent = new Date().getFullYear(); });
  $$('[data-print]').forEach((b) => { b.hidden = false; b.addEventListener('click', () => window.print()); });

  /* --------------------------------------------------- things that arrive --
     Marked parts get .is-in once, when they come into view. What that does is
     up to the stylesheet: a court draws its lines, a table fills in.         */
  const arrive = new IntersectionObserver((seen) => {
    seen.filter((e) => e.isIntersecting).forEach((e) => { e.target.classList.add('is-in'); arrive.unobserve(e.target); });
  }, { rootMargin: '0px 0px -18% 0px' });
  $$('[data-in]').forEach((n) => arrive.observe(n));

  /* ---------------------------------------------------------- name intro --
     boot.js decides, before the first paint, whether this visit gets it:
     once per session, home page only, never with reduced motion. The name
     appears, then settles into its place in the header. Any key, click or
     scroll hurries it along. If this never runs, the stylesheet still fades
     the intro out by itself.                                                */
  const intro = $('.intro');
  if (intro && root.classList.contains('intro-play')) {
    const name = $('.intro-name', intro);
    const brand = $('.brand');
    // Listening starts at once, because someone may press before the font has
    // loaded and the name can be measured.
    const events = ['pointerdown', 'keydown', 'wheel', 'touchstart'];
    let early = false;
    let hurry = () => { early = true; };
    const pressed = () => hurry();
    events.forEach((type) => window.addEventListener(type, pressed, { passive: true }));

    const start = async () => {
      const from = name.getBoundingClientRect();
      const to = brand.getBoundingClientRect();
      const scale = to.width / from.width;
      const x = to.left - from.left;
      const y = to.top + to.height / 2 - (from.top + (from.height * scale) / 2);
      const timing = { duration: 760, delay: 900, easing: 'cubic-bezier(.7, 0, .16, 1)', fill: 'both' };
      const travel = name.animate([{ transform: 'none' }, { transform: `translate(${x}px, ${y}px) scale(${scale})` }], timing);
      const sea = $('.intro-sea', intro).animate([{ opacity: 1 }, { opacity: 0 }], { ...timing, easing: 'ease-in' });
      // Until the page shows through, a press belongs to the intro and not to
      // whatever link happens to be underneath it.
      const leave = () => {
        intro.classList.add('is-leaving');
        document.dispatchEvent(new Event('intro-leaving'));
      };
      const leaving = setTimeout(leave, 1050);
      hurry = () => {
        hurry = () => {};
        clearTimeout(leaving);
        leave();
        [travel, sea].forEach((a) => { a.currentTime = Math.max(a.currentTime, 900); a.playbackRate = 2.2; });
      };
      if (early) hurry();
      await travel.finished;
      events.forEach((type) => window.removeEventListener(type, pressed));
      root.classList.remove('intro-play');
      intro.remove();
    };
    // Measure with the real font, but never hold the page up for it.
    Promise.race([document.fonts.ready, new Promise((r) => { setTimeout(r, 500); })]).then(start);
  } else if (intro) {
    intro.remove();
  }
})();
