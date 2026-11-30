// Yohaku for Spotify: the two things CSS alone cannot do (Spicetify injects this as the theme's script).
//
// 1. A closing menu, tooltip or dialog gets to play its way out. Spotify takes them out of the page at once:
//    first what a layer holds, then (for menus and tooltips) the layer itself. A copy of what was taken out
//    goes straight back in a copy of its layer, marked data-yk-leaving and inert; yohaku.css's yk-out…
//    animations run on it, then it goes. A copy, not the node: Spotify's tooltip library removes its node a
//    second time on its way out. The opening animations a copy replays on going in are finished at once,
//    so it never types in a second time. Watched: the body's own children (where Spotify mounts menus,
//    tooltips and Spicetify's popups) and those layers one level deep; never the page or its lists.
//    (Spotify's own dialogs need none of this: it closes a <dialog> and takes it out a moment later, and
//    yohaku.css plays the way out in that moment.)
// 2. The playing title types itself again whenever the track changes, as the shell's bar does.
(function yohaku() {
    if (!document.body || !document.querySelector(".Root")) { setTimeout(yohaku, 300); return; }
    const LONGEST = 800;   // ms a copy may stay on the way out, whatever the theme says
    const LAYER = '[id^="tippy-"], .ReactModalPortal, generic-modal';

    const placed = new WeakMap();   // layer → its last style with a position (Spotify clears it before removal)

    function leave(layer, content, next) {
        const ghost = layer.cloneNode(false);
        if (content) ghost.appendChild(content.cloneNode(true));
        else for (const c of layer.childNodes) ghost.appendChild(c.cloneNode(true));
        ghost.removeAttribute("id");
        ghost.className = (ghost.className + " yk-leaving").trim();   // Spotify hides body > div with neither id nor class
        if (placed.has(layer)) ghost.setAttribute("style", placed.get(layer));
        ghost.style.pointerEvents = "none";
        ghost.setAttribute("data-yk-leaving", "");
        ghost.setAttribute("aria-hidden", "true");
        ghost.inert = true;
        document.body.insertBefore(ghost, next && next.parentNode === document.body ? next : null);
        play(ghost);
    }
    function play(ghost) {
        const out = [];
        for (const a of ghost.getAnimations({ subtree: true })) {
            if ((a.animationName || "").startsWith("yk-out")) out.push(a.finished);
            else try { a.finish(); } catch { a.cancel(); }
        }
        if (!out.length) { ghost.remove(); return; }
        Promise.race([Promise.allSettled(out), new Promise(r => setTimeout(r, LONGEST))]).then(() => ghost.remove());
    }
    const held = new MutationObserver(recs => {
        for (const r of recs) {
            if (r.type === "attributes") {
                const st = r.target.getAttribute("style") || "";
                if (st.includes("transform") || st.includes("inset")) placed.set(r.target, st);
                continue;
            }
            for (const n of r.removedNodes)
                if (n instanceof HTMLElement && !n.isConnected) leave(r.target, n, r.target.nextSibling);
        }
    });
    const hold = n => { if (n instanceof HTMLElement && !n.hasAttribute("data-yk-leaving") && n.matches(LAYER)) {
        held.observe(n, { childList: true, attributes: true, attributeFilter: ["style"] });
        const st = n.getAttribute("style") || "";
        if (st.includes("transform") || st.includes("inset")) placed.set(n, st);
    } };
    new MutationObserver(recs => {
        for (const r of recs) {
            for (const n of r.addedNodes) hold(n);
            for (const n of r.removedNodes)
                if (n instanceof HTMLElement && !n.isConnected && !n.hasAttribute("data-yk-leaving") && n.matches(LAYER) && n.firstElementChild)
                    leave(n, null, r.nextSibling);
        }
    }).observe(document.body, { childList: true });
    for (const n of document.body.children) hold(n);

    // the playing title: restart its typing when its words change
    const TITLE = "a > .encore-text-body-small";   // the title's words; the artists under it are marginal text
    let widget = null, last = "";
    const titled = new MutationObserver(() => {
        const t = widget && widget.querySelector(TITLE);
        if (!t || t.textContent === last) return;
        last = t.textContent;
        // a finished typing is no longer one of its animations (it only fills backwards), so take the name
        // away and give it back: one style pass, no layout
        t.style.animationName = "none";
        void getComputedStyle(t).animationName;
        t.style.animationName = "";
    });
    function watch() {
        if (widget && widget.isConnected) return;
        widget = document.querySelector('[data-testid="now-playing-widget-v2"]');
        titled.disconnect();
        if (widget) {
            last = widget.querySelector(TITLE)?.textContent || "";
            titled.observe(widget, { childList: true, subtree: true, characterData: true });
        }
    }
    watch();
    setInterval(watch, 3000);
})();
