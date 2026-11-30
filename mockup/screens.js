// Helpers for the screens pages (settings, switcher, clipboard, capture, osd). Read-only users of scene.js / cc.js.
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');

// ASCII box: chafa text in the mono face, scaled to an exact w×h box (same idea as the ASCII cover).
function abox(text, w, h, cls = '') {
  setTimeout(() => document.fonts.ready.then(fitAbox));
  return `<div class="abox ${cls}" style="width:${w}px;height:${h}px"><pre>${esc(text)}</pre></div>`;
}
function fitAbox() {
  document.querySelectorAll('.abox pre').forEach(p => {
    const b = p.parentElement;
    p.style.transform = `scale(${b.clientWidth / p.scrollWidth}, ${b.clientHeight / p.scrollHeight})`;
  });
}

const seg = (opts, on) => `<div class="seg">${opts.map(o => `<span class="${o === on ? 'on' : ''}">${o}</span>`).join('')}</div>`;
const sw = on => `<span class="sw${on ? ' on' : ''}"></span>`;
const key = k => `<span class="key">${k}</span>`;
const hint = (k, t) => `<span class="hint">${key(k)}${t}</span>`;

// Settings row: name + optional description on the left, control on the right.
const srow = (name, desc, control, cls = '') =>
  `<div class="srow ${cls}"><div><div class="sn">${name}</div>${desc ? `<div class="sd">${desc}</div>` : ''}</div><div>${control}</div></div>`;
