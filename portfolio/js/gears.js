/* ==========================================================================
   Bike Guide PH: the gear demo on its case study.

   The numbers and the rule are the app's own, from
   bike-guide-app/js/gear-simulator.js: a 3 by 7 mountain bike, where the
   small ring with the two smallest cogs, or the big ring with the two
   biggest, pulls the chain across at a hard angle. The app shows it as a
   table. This page draws the same thing from above.
   ========================================================================== */
(() => {
  'use strict';

  const box = document.getElementById('gear');
  if (!box) return;

  const FRONT = [22, 32, 42];
  const REAR = [34, 28, 24, 21, 18, 15, 12];
  const RING_X = 128;
  const COG_X = 396;
  const ringY = (i) => 86 + i * 34;
  const cogY = (i) => 72 + i * 16;

  const kind = (f, r) => {
    if ((f === 0 && r >= 5) || (f === 2 && r <= 1)) return 'crossed';
    const ratio = FRONT[f] / REAR[r];
    if (ratio < 1.1) return 'easy';
    return ratio < 2 ? 'medium' : 'hard';
  };

  const SAY = {
    crossed: ['Crossed chain, avoid this one', 'The chain is pulled sideways, which wears it out. Pick a ring and a cog that sit closer to the same line.'],
    easy: ['Steep climbs', 'Keep your legs quick, 70 to 80 pedal turns a minute.'],
    medium: ['Flat roads and rolling hills', 'Aim for 80 to 90 pedal turns a minute.'],
    hard: ['Downhill and speed', 'Slower legs are fine here, 60 to 70 pedal turns a minute.']
  };

  /* ------------------------------------------------------------- drawing -- */
  const view = box.querySelector('.gears-view');
  const make = (tag, attrs, text) => {
    const n = document.createElementNS('http://www.w3.org/2000/svg', tag);
    Object.entries(attrs).forEach(([k, v]) => n.setAttribute(k, v));
    if (text) n.textContent = text;
    return n;
  };
  const plate = (teeth, x, y, h, cls) => {
    const w = teeth * 3.7;
    return make('rect', { x: x - w / 2, y: y - h / 2, width: w, height: h, rx: h / 2, class: cls });
  };

  view.replaceChildren(
    make('path', { class: 'gv-axle', d: `M${RING_X} 48V196M${COG_X} 48V196` }),
    ...FRONT.map((t, i) => plate(t, RING_X, ringY(i), 9, 'gv-plate')),
    ...REAR.map((t, i) => plate(t, COG_X, cogY(i), 7, 'gv-plate')),
    ...FRONT.map((t, i) => make('text', { x: 34, y: ringY(i) + 5, class: 'gv-no' }, String(i + 1))),
    ...REAR.map((t, i) => make('text', { x: 482, y: cogY(i) + 4.5, class: 'gv-no is-small' }, String(i + 1))),
    make('text', { x: RING_X, y: 226, class: 'gv-label' }, 'Front rings'),
    make('text', { x: COG_X, y: 226, class: 'gv-label' }, 'Rear cogs')
  );
  const chain = make('g', { class: 'gv-chain' });
  chain.append(make('path', { d: 'M0 0H268' }), make('path', { class: 'gv-links', d: 'M0 0H268' }));
  view.append(chain);

  /* -------------------------------------------------------------- choose -- */
  const title = document.getElementById('gear-title');
  const text = document.getElementById('gear-text');
  const plates = Array.from(view.querySelectorAll('.gv-plate'));
  const chosen = (name) => Number(box.querySelector(`input[name="${name}"]:checked`).value);

  const show = () => {
    const f = chosen('ring');
    const r = chosen('cog');
    const k = kind(f, r);
    const dy = cogY(r) - ringY(f);
    chain.style.setProperty('--y', `${ringY(f)}px`);
    chain.style.setProperty('--turn', `${(Math.atan2(dy, COG_X - RING_X) * 180) / Math.PI}deg`);
    chain.style.setProperty('--long', String(Math.hypot(dy, COG_X - RING_X) / 268));
    plates.forEach((p, i) => p.classList.toggle('is-on', i === f || i === FRONT.length + r));
    box.dataset.kind = k;
    title.textContent = SAY[k][0];
    text.textContent = `One turn of the pedals turns the wheel ${(FRONT[f] / REAR[r]).toFixed(2)} times. ${SAY[k][1]}`;
  };
  box.addEventListener('change', show);
  show();
})();
