// Control centre markup. One column: header · toggles · sound · media · system · notifications · power.
// Each tile has two targets: the tile toggles, the chevron drills into its page (see control-detail.html).
const rail = (pct) => `<div class="rail"><i style="width:${pct}%"></i><b style="left:${pct}%"></b></div>`;

function tile({ icon, name, state, on = false }) {
  return `<div class="tile${on ? ' on' : ''}">${ico(icon)}<span class="n">${name}</span>${ico('chevron-right', 'chev')}<span class="s">${state}</span></div>`;
}

function cc() {
  return `
  <div class="cc panel grain ticks">
    <div class="cch"><span class="date">Sunday, 29 November</span><div class="ib">${ico('settings')}</div></div>
    <div class="tiles">
      ${tile({ icon: 'ethernet-port', name: 'Network', state: 'Wired · 1 Gbps' })}
      ${tile({ icon: 'bluetooth', name: 'Bluetooth', state: 'WH-1000XM5', on: true })}
      ${tile({ icon: 'bell-off', name: 'Do not disturb', state: 'Off' })}
      ${tile({ icon: 'sunset', name: 'Night light', state: 'From 21:00' })}
    </div>
    <div class="sec">
      <div class="sl">${ico('volume-2')}${rail(64)}<span class="v">64</span>
        <span class="dev">Speakers · FiiO K7 ${ico('chevron-right')}</span></div>
      <div class="sl">${ico('mic')}${rail(48)}<span class="v">48</span>
        <span class="dev">Blue Yeti ${ico('chevron-right')}</span></div>
    </div>
    <div class="sec media">
      ${typeof ascii === "function" ? ascii("sm", 80) : '<img src="assets/art.png" alt="">'}
      <div>
        <div class="tt">Aqua</div><div class="ar">Ryuichi Sakamoto · BTTB</div>
        <div class="prog"><span>1:42</span>${rail(38)}<span>4:31</span></div>
        <div class="ctl">${ico('skip-back')}${ico('pause', 'play')}${ico('skip-forward')}</div>
      </div>
    </div>
    <div class="sec stats">
      <div class="stat"><div class="num">12<small>%</small></div><div class="cap">Processor</div><div class="meter"><i style="width:12%"></i></div></div>
      <div class="stat"><div class="num">38<small>%</small></div><div class="cap">Memory</div><div class="meter"><i style="width:38%"></i></div></div>
      <div class="stat"><div class="num">41<small>°</small></div><div class="cap">Graphics</div><div class="meter"><i style="width:41%"></i></div></div>
      <div class="stat"><div class="num">61<small>%</small></div><div class="cap">Disk</div><div class="meter"><i style="width:61%"></i></div></div>
    </div>
    <div class="sec">
      <div class="nh"><span class="label">Notifications</span><span class="act">CLEAR</span></div>
      <div class="nt"><span class="who">Анна Соколова<span class="src">Telegram</span></span><span class="when">2m</span>
        <span class="what">Завтра в 10 у метро? Захвати, пожалуйста, зарядку.</span></div>
      <div class="nt"><span class="who">Download complete<span class="src">Steam</span></span><span class="when">1h</span>
        <span class="what">Disco Elysium — The Final Cut is ready to play.</span></div>
      <div class="nt"><span class="who">Screenshot saved<span class="src">Yohaku</span></span><span class="when">3h</span>
        <span class="what">~/Pictures/Screenshots/2026-11-29_14-08.png</span></div>
    </div>
    <div class="ccf"><span class="up">up 4h 12m</span>
      <div class="pw"><span>${ico('lock')}</span><span>${ico('moon')}</span><span>${ico('log-out')}</span><span>${ico('rotate-ccw')}</span><span>${ico('power')}</span></div>
    </div>
  </div>`;
}

function bluetoothPage() {
  return `
  <div class="cc panel grain ticks">
    <div class="dh"><span class="back">${ico('chevron-left')}</span><span class="t">Bluetooth</span><span class="sw on"></span></div>
    <div class="grp"><div class="label">Connected</div>
      <div class="row">${ico('headphones')}<span class="n">WH-1000XM5</span><span class="r">80%</span><span class="s">Headphones · audio output</span></div>
    </div>
    <div class="grp"><div class="label">Paired</div>
      <div class="row hov">${ico('keyboard')}<span class="n">Keychron K3</span><span class="r"><span class="btn">CONNECT</span></span><span class="s">Keyboard · last seen yesterday</span></div>
      <div class="row">${ico('gamepad-2')}<span class="n">DualSense</span><span class="r"></span><span class="s">Controller</span></div>
    </div>
    <div class="grp" style="padding-bottom:16px"><div class="nh" style="margin:0"><span class="label">Nearby</span><span class="scan">searching ···</span></div>
      <div class="row">${ico('speaker')}<span class="n">Marshall Emberton</span><span class="r"></span><span class="s">Speaker</span></div>
    </div>
  </div>`;
}

function soundPage() {
  return `
  <div class="cc panel grain ticks">
    <div class="dh"><span class="back">${ico('chevron-left')}</span><span class="t">Sound</span></div>
    <div class="grp"><div class="label">Output</div>
      <div class="row"><span class="radio on"></span><span class="n">Speakers</span><span class="r">FiiO K7</span><span class="s">USB · 24 bit / 96 kHz</span></div>
      <div class="row hov"><span class="radio"></span><span class="n">WH-1000XM5</span><span class="r">80%</span><span class="s">Bluetooth · LDAC</span></div>
      <div class="row"><span class="radio"></span><span class="n">DELL S2721DGF</span><span class="r">DP-1</span><span class="s">DisplayPort</span></div>
    </div>
    <div class="grp apps" style="padding-bottom:18px"><div class="label" style="margin-bottom:16px">Apps</div>
      <div class="sl">${ico('monitor')}<span class="nm">Firefox</span>${rail(80)}<span class="v">80</span></div>
      <div class="sl">${ico('send')}<span class="nm">Telegram</span>${rail(45)}<span class="v">45</span></div>
      <div class="sl">${ico('gamepad-2')}<span class="nm">Steam</span>${rail(100)}<span class="v">100</span></div>
    </div>
  </div>`;
}
