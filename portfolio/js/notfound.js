/* ==========================================================================
   The not-found page. It says which address was asked for and, when one of the
   real pages has an address close to it, offers that page.
   ========================================================================== */
(() => {
  'use strict';

  const PAGES = [
    ['floodguard', 'FloodGuard'],
    ['flare', 'Flare'],
    ['autocare', 'AutoCare'],
    ['hiroshi-master-grill', 'Hiroshi Master Grill'],
    ['rallyready', 'RallyReady'],
    ['cyclemind-ai', 'CycleMind AI'],
    ['bike-guide-ph', 'Bike Guide PH'],
    ['corruption-watch-ph', 'Corruption Watch PH'],
    ['resume', 'my résumé']
  ];
  const ALSO = { cv: 'resume', 'curriculum-vitae': 'resume' };

  // How many slips turn one word into the other: a letter added, dropped or
  // changed, or two neighbours typed the wrong way round.
  const slips = (a, b) => {
    const t = Array.from({ length: a.length + 1 }, (_, i) => [i]);
    for (let j = 1; j <= b.length; j++) t[0][j] = j;
    for (let i = 1; i <= a.length; i++) {
      for (let j = 1; j <= b.length; j++) {
        t[i][j] = Math.min(t[i - 1][j] + 1, t[i][j - 1] + 1, t[i - 1][j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
        if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) {
          t[i][j] = Math.min(t[i][j], t[i - 2][j - 2] + 1);
        }
      }
    }
    return t[a.length][b.length];
  };
  const letters = (text) => text.toLowerCase().replace(/[^a-z0-9]/g, '');

  // The address comes from outside, so it is only ever shown as text, and only
  // when it looks like an ordinary path.
  const path = window.location.pathname.replace(/^\/+|\/+$/g, '');
  if (!path || path.length > 60 || !/^[\w\-./]+$/.test(path)) return;
  document.getElementById('wanted').textContent = `/${path}`;

  const last = path.split('/').pop().replace(/\.html?$/i, '').toLowerCase();
  const asked = letters(ALSO[last] || last);
  if (asked.length < 4) return;

  // Close means at most one slip in every four letters.
  const [best] = PAGES
    .map(([slug, name]) => ({ slug, name, off: letters(slug).startsWith(asked) ? 0 : slips(asked, letters(slug)) }))
    .sort((a, b) => a.off - b.off);
  if (best.off > Math.ceil(best.slug.length / 4)) return;

  const link = document.createElement('a');
  link.href = best.slug === 'resume' ? '/resume.html' : `/projects/${best.slug}.html`;
  link.textContent = best.name;
  const near = document.getElementById('near');
  near.append('Were you looking for ', link, '?');
  near.hidden = false;
})();
