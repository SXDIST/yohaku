// Player: cover + track, synced lyrics or equalizer, dot-matrix spectrum on a log frequency axis.
// Live data later: MPRIS (Quickshell.Services.Mpris) · cava raw output · LRCLIB · Easy Effects presets.
const INK = '205,196,186';
const F_MIN = 20, F_MAX = 20000;
const fx = (f, w) => (Math.log10(f) - Math.log10(F_MIN)) / (Math.log10(F_MAX) - Math.log10(F_MIN)) * w;

function rng(seed) { return () => (seed = (seed * 16807) % 2147483647) / 2147483647; }

// Plausible music spectrum: strong lows, a vocal bump, rolling off to the top.
function spectrum(n, seed = 11) {
  const r = rng(seed), v = [];
  for (let i = 0; i < n; i++) {
    const x = i / (n - 1);
    let b = 0.50 - 0.40 * x + 0.30 * Math.exp(-((x - 0.15) ** 2) / 0.002) + 0.16 * Math.exp(-((x - 0.47) ** 2) / 0.006)
          + 0.10 * Math.exp(-((x - 0.71) ** 2) / 0.003);
    b *= 1.5 * (0.55 + 0.75 * r() * r() + 0.25 * r());            // spiky, like a real frame of music
    v.push(Math.max(0.03, Math.min(0.98, b)));
  }
  return v.map((_, i) => (v[Math.max(0, i - 1)] + 3 * v[i] + v[Math.min(n - 1, i + 1)]) / 5);
}

function matrix(canvas, { cols, rows, dot, gap, values, peaks = true, seed = 3, off = 0.055 }) {
  const p = dot + gap, r = rng(seed);
  canvas.width = cols * p - gap; canvas.height = rows * p - gap;
  const c = canvas.getContext('2d');
  for (let i = 0; i < cols; i++) {
    const lit = Math.max(1, Math.round(values[i] * rows));
    const peak = peaks && r() > 0.45 ? Math.min(rows - 1, lit + 1 + Math.floor(r() * 3)) : -1;
    for (let j = 0; j < rows; j++) {
      let a = off;
      if (j < lit) a = 0.16 + 0.74 * ((j + 1) / lit) ** 2;   // each column brightest at its top
      if (j === peak) a = 0.8;
      c.fillStyle = `rgba(${INK},${a})`;
      c.fillRect(i * p, canvas.height - (j + 1) * p + gap, dot, dot);
    }
  }
}

const BANDS = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
const AXIS = ['32', '64', '125', '250', '500', '1k', '2k', '4k', '8k', '16k'];

function spectrumBlock({ w, rows, eq }) {
  const id = 'sp' + Math.random().toString(36).slice(2, 7);
  setTimeout(() => {
    const dot = 4, gap = 3, cols = Math.floor((w + gap) / (dot + gap));
    matrix(document.getElementById(id), { cols, rows, dot, gap, values: spectrum(cols) });
    if (eq) eqCurve(document.getElementById(id + 'e'), w, rows * (dot + gap) - gap, eq);
  });
  const axis = BANDS.map((f, i) => `<span style="left:${fx(f, w)}px" class="${eq && i === eq.sel ? 'on' : ''}">${AXIS[i]}</span>`).join('');
  return `<div class="sp"><canvas id="${id}"></canvas>${eq ? `<svg class="eqsvg" id="${id}e"></svg>` : ''}<div class="axis" style="width:${w}px">${axis}</div></div>`;
}

// EQ curve over the spectrum: ±12 dB, zero line dashed, square knobs, selected band labelled.
function eqCurve(svg, w, h, { gains, sel }) {
  svg.setAttribute('width', w); svg.setAttribute('height', h);
  const y = g => h / 2 - g / 12 * (h / 2 - 8);
  const pts = BANDS.map((f, i) => [fx(f, w), y(gains[i])]);
  const all = [[0, pts[0][1]], ...pts, [w, pts[pts.length - 1][1]]];
  let d = `M${all[0][0]},${all[0][1]}`;
  for (let i = 0; i < all.length - 1; i++) {           // Catmull-Rom → Bézier
    const p0 = all[Math.max(0, i - 1)], p1 = all[i], p2 = all[i + 1], p3 = all[Math.min(all.length - 1, i + 2)];
    d += ` C${p1[0] + (p2[0] - p0[0]) / 6},${p1[1] + (p2[1] - p0[1]) / 6} ${p2[0] - (p3[0] - p1[0]) / 6},${p2[1] - (p3[1] - p1[1]) / 6} ${p2[0]},${p2[1]}`;
  }
  const s = pts[sel];
  svg.innerHTML = `
    <rect width="${w}" height="${h}" fill="rgba(11,10,9,.38)"/>
    <line x1="0" x2="${w}" y1="${h / 2}" y2="${h / 2}" stroke="rgba(${INK},.28)" stroke-dasharray="2 4"/>
    <text x="${w - 2}" y="${h / 2 - 6}" text-anchor="end" fill="rgba(${INK},.45)" font-family="Geist Mono" font-size="10">0 dB</text>
    <line x1="${s[0]}" x2="${s[0]}" y1="0" y2="${h}" stroke="rgba(${INK},.35)"/>
    <path d="${d}" fill="none" stroke="rgb(${INK})" stroke-width="1.5"/>
    ${pts.map(([x, yy], i) => `<rect x="${x - 4.5}" y="${yy - 4.5}" width="9" height="9" fill="${i === sel ? `rgb(${INK})` : '#0b0a09'}" stroke="rgb(${INK})"/>`).join('')}
    <text x="${s[0] + 12}" y="${s[1] - 12}" fill="rgb(${INK})" font-family="Geist Mono" font-size="12">${AXIS[sel]} Hz  ${gains[sel] > 0 ? '+' : ''}${gains[sel].toFixed(1)} dB</text>`;
}

const LYRICS = [
  ['1:12', 'Мы оставили свет в коридоре'],
  ['1:18', 'и забыли, кто первым ушёл.'],
  ['1:25', 'Между нами — белое поле,'],
  ['1:31', 'по которому каждый прошёл'],
  ['1:38', ['ни следа, ', 'ни письма, ни ответа —']],
  ['1:46', 'только снег, только ровный шум.'],
  ['1:53', 'Я держу эту паузу где-то'],
  ['2:00', 'между тем, что скажу и прошу.'],
];

function left(compact) {
  return `
  <div class="pl${compact ? ' compact' : ''}">
    ${ascii(compact ? "md" : "lg", compact ? 120 : 336)}
    <div class="meta"><div class="tt">Белый шум</div>
    <div class="ar">Полынь</div>
    <div class="al">Поля · 2024</div></div>
    <div class="prog"><span>1:42</span>${rail(41)}<span>4:08</span></div>
    <div class="ctl"><span class="dim">${ico('shuffle')}</span>${ico('skip-back')}<span class="pp">${ico('pause')}</span>${ico('skip-forward')}<span class="dim">${ico('repeat')}</span></div>
  </div>`;
}

function lyrics() {
  const cur = 4;
  return `<div class="ly"><div class="lyw">${LYRICS.map(([t, x], i) => {
    const cls = i < cur ? 'past' : i === cur ? 'cur' : '';
    const tx = Array.isArray(x) ? `<span class="done">${x[0]}</span><span class="todo">${x[1]}</span>` : x;
    return `<div class="ln ${cls}"><span class="ts">${t}</span><span class="tx">${tx}</span></div>`;
  }).join('')}</div>
  <div class="lyfoot"><span class="label">Synced · LRCLIB</span></div></div>`;
}

function equalizer() {
  return `
  <div class="eq">
    <div class="col"><span class="label">Presets · Easy Effects</span>
      <div class="chips">
        <div class="chip"><span class="radio"></span><span>Flat</span><span class="m"></span></div>
        <div class="chip"><span class="radio"></span><span>Tunes Bass</span><span class="m"></span></div>
        <div class="chip"><span class="radio"></span><span>Tunes Bass Punch</span><span class="m"></span></div>
        <div class="chip on"><span class="radio on"></span><span>Tunes Bass · edited</span><span class="act">SAVE</span></div>
      </div>
      <div class="gainrow"><span class="k">Pre-amp</span>${rail(42)}<span class="v">−3.0 dB</span></div>
    </div>
    <div class="col"><span class="label">Chain</span>
      <div class="fx"><span class="n">Equalizer</span><span class="sw on"></span><span class="s">10 bands · IIR</span></div>
      <div class="fx"><span class="n">Limiter</span><span class="sw on"></span><span class="s">−1.0 dB ceiling</span></div>
      <div class="fx"><span class="n">Bass enhancer</span><span class="sw"></span><span class="s">Off</span></div>
      <div class="fx"><span class="n">Bypass all</span><span class="sw"></span><span class="s">Hear the track untouched</span></div>
    </div>
  </div>`;
}

function player({ tab = 'lyrics' } = {}) {
  const eq = tab === 'eq' ? { gains: [7, 8, 5, 1.5, -1, -1.5, 0, 1.5, 2.5, 2], sel: 1 } : null;
  return `
  <div class="player panel grain ticks">
    <div class="ph">
      <div class="src"><span class="label">Now playing</span><span class="label" style="color:var(--ink-2)">Spotify</span></div>
      <div class="tabs"><span class="${tab === 'lyrics' ? 'on' : ''}">Lyrics</span><span class="${tab === 'eq' ? 'on' : ''}">Equalizer</span></div>
      <div class="chain">${ico('speaker')}<b>Speakers</b><span>·</span><span>Tunes Bass${tab === 'eq' ? ' · edited' : ''}</span></div>
    </div>
    <div class="pb${tab === 'eq' ? '' : ' tall'}">${left(tab === 'eq')}${tab === 'eq' ? equalizer() : lyrics()}</div>
    ${spectrumBlock({ w: 1192, rows: tab === 'eq' ? 40 : 20, eq })}
  </div>`;
}

// Bar indicators: small 5×4, wide 40×6, and the edge (the bar's bottom hairline turned into a spectrum).
function drawMinis() {
  document.querySelectorAll('canvas.mini:not(.wide)').forEach(c =>
    matrix(c, { cols: 5, rows: 4, dot: 2, gap: 1, values: [0.9, 0.55, 0.8, 0.35, 0.6], peaks: false }));
  document.querySelectorAll('canvas.mini.wide').forEach(c =>
    matrix(c, { cols: 40, rows: 6, dot: 2, gap: 1, values: spectrum(40, 5).map(v => Math.min(1, v * 1.7)), peaks: false, off: 0.08 }));
  document.querySelectorAll('canvas.edge').forEach(c => {
    const w = c.parentElement.clientWidth, cols = Math.floor((w + 1) / 3);
    matrix(c, { cols, rows: 3, dot: 2, gap: 1, values: spectrum(cols, 9).map(v => Math.min(1, v * 1.3)), peaks: false, off: 0.10 });
  });
}

// ASCII cover: text in the mono face, scaled to an exact square box.
function ascii(k, size) {
  setTimeout(() => document.fonts.ready.then(fitAscii));
  return `<div class="ascii" style="width:${size}px;height:${size}px"><pre>${ART[k].replace(/&/g, '&amp;').replace(/</g, '&lt;')}</pre></div>`;
}
function fitAscii() {
  document.querySelectorAll('.ascii pre').forEach(p => {
    const box = p.parentElement;
    p.style.transform = `scale(${box.clientWidth / p.scrollWidth}, ${box.clientHeight / p.scrollHeight})`;
  });
}
