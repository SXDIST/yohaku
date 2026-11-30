// Shared desktop layer: bar + two niri columns. Pages call scene({ title }).
// Bar: only what matters right now. No "LABEL value" pairs; state shows by exception.
//   always:      workspaces · window title · clock · tray · layout · volume · notifications
//   on trouble:  network lost, mic/screen recording, low disk … appear in --signal, then leave
// Now playing in the bar. Each part is the user's choice (right-click the item):
//   text: 'title' | 'lyrics' | 'none'     viz: 'small' | 'wide' | 'off'     edge: bottom hairline reacts to music
function npBar(m) {
  if (!m) return '';
  m = typeof m === 'string' ? { open: m === 'open' } : m;
  const viz = m.viz === 'off' ? '' : `<canvas class="mini${m.viz === 'wide' ? ' wide' : ''}"></canvas>`;
  const text = m.text === 'none' ? ''
    : m.text === 'lyrics' ? '<span class="lyr"><span class="done">ни следа, </span><span class="todo">ни письма, ни ответа —</span></span>'
    : 'Белый шум <span class="by">Полынь</span>';
  return `<span class="np-bar${m.open ? ' open' : ''}">${viz}${text}</span><span class="vsep" style="align-self:center;margin:0 10px"></span>`;
}

function bar(o = {}) {
  const alerts = (o.alerts ?? []).map(a => `<span class="alert">${ico(a.icon)}${a.text ? `<span>${a.text}</span>` : ''}</span>`).join('');
  return `
  <div class="bar grain${o.media && o.media.edge ? ' edged' : ''}">${o.media && o.media.edge ? '<canvas class="edge"></canvas>' : ''}
    <div class="l">
      <span class="mark cjk">余</span>
      <div class="ws"><span class="occ">01</span><span class="on">02</span><span class="occ">03</span><span class="${o.urgent === false ? 'occ' : 'urg'}">04</span><span>05</span></div>
      <span class="title">${o.title ?? '~/Work/Yohaku — ./render.sh'}</span>
    </div>
    <div class="clock">${npBar(o.media)}<span class="t">17:42</span><span class="label">Sun 29 Nov</span></div>
    <div class="r">
      ${alerts}
      <div class="tray">${ico('send')}${ico('gamepad-2')}${ico('message-square')}</div>
      <span class="vsep"></span>
      <div class="sys${o.ccOpen ? ' open' : ''}">
        <span class="kb">${o.kb ?? 'ru'}</span>
        ${ico(o.muted ? 'volume-x' : 'volume-2', o.muted ? 'dim' : '')}
        ${ico(o.unread === false ? 'bell' : 'bell-dot', o.unread === false ? 'dim' : 'unread')}
      </div>
    </div>
  </div>`;
}

function windows() {
  return `
  <div class="win term focus" style="left:16px; width:836px">
    <div><span class="p">~/Work/Yohaku</span> <span class="d">master</span> ❯ ./mockup/render.sh</div>
    <div class="d">rendering type, desktop, launcher, lock …</div>
    <div class="ok">✓ shots/desktop.png  2560×1440</div>
    <div class="ok">✓ shots/launcher.png 2560×1440</div>
    <div class="ok">✓ shots/lock.png     2560×1440</div>
    <div><span class="p">~/Work/Yohaku</span> <span class="d">master</span> ❯ niri msg workspaces</div>
    <div class="d">Output "DP-1":</div>
    <div>&nbsp;&nbsp;&nbsp;1</div><div>&nbsp;* 2</div><div>&nbsp;&nbsp;&nbsp;3</div><div>&nbsp;&nbsp;&nbsp;4</div>
    <div><span class="p">~/Work/Yohaku</span> <span class="d">master</span> ❯ <span style="background:var(--ink);color:#000">&nbsp;</span></div>
  </div>
  <div class="win app2" style="left:868px; width:836px">
    <div class="side">
      <div class="it sel"><div class="av"></div><div>Анна Соколова<small>Завтра в 10 у метро?</small></div></div>
      <div class="it"><div class="av"></div><div>Избранное<small>yohaku — шрифты.png</small></div></div>
      <div class="it"><div class="av"></div><div>niri chat<small>26.04 вышел</small></div></div>
      <div class="it"><div class="av"></div><div>Мама<small>Позвони, как сможешь</small></div></div>
    </div>
    <div class="chat">
      <div class="bub">В субботу получится?</div>
      <div class="bub me">Да, после обеда</div>
      <div class="bub">Завтра в 10 у метро? Захвати, пожалуйста, зарядку.</div>
    </div>
  </div>`;
}

function scene(o = {}) {
  document.body.insertAdjacentHTML('afterbegin', `<div class="wall"></div>${o.noWindows ? '' : windows()}${o.noBar ? '' : bar(o)}`);
}
