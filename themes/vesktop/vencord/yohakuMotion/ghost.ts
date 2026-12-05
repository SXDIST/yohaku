/*
 * What the modules share: a node played out of the page, the ghost layer over a scroller, the theme's pace.
 */

const LONGEST = 800;   // ms a ghost may stay on the way out, whatever the theme says
const ALL = new Set<Element>();

// Let what is in the page as a ghost run the theme's yk-out… animations, from `elapsed` ms in, and then go.
// The other animations it carries (the opening ones it replays on going back in) are finished at once.
// Without any yk-out… animation it goes in the same frame.
export function playOut(node: Element, elapsed = 0) {
    ALL.add(node);
    const out: Promise<unknown>[] = [];
    for (const a of node.getAnimations({ subtree: true })) {
        const name = (a as CSSAnimation).animationName ?? "";
        if (name.startsWith("yk-out")) {
            if (elapsed) a.currentTime = elapsed;
            out.push(a.finished);
        } else try { a.finish(); } catch { a.cancel(); }
    }
    const done = () => { ALL.delete(node); const host = node.parentElement; node.remove(); if (host?.hasAttribute("data-yk-ghosts") && !host.firstChild) host.remove(); };
    if (!out.length) { done(); return; }
    Promise.race([Promise.allSettled(out), new Promise(r => setTimeout(r, LONGEST))]).then(done);
}

// A layer of our own over a scroller, beside it (never inside what Discord renders), clipped to it, that
// ghosts are put in at the place they were seen. Discord never knows it.
export function ghostLayer(sc: HTMLElement) {
    const parent = sc.parentElement!;
    let layer = parent.querySelector<HTMLElement>(":scope > [data-yk-ghosts]");
    if (!layer) {
        layer = document.createElement("div");
        layer.setAttribute("data-yk-ghosts", "");
        layer.setAttribute("aria-hidden", "true");
        layer.inert = true;
        layer.style.cssText = "position: absolute; overflow: hidden; pointer-events: none; z-index: 1; margin: 0; padding: 0;";
        parent.appendChild(layer);
    }
    const base = (layer.offsetParent ?? document.documentElement).getBoundingClientRect(), r = sc.getBoundingClientRect();
    Object.assign(layer.style, { left: `${r.left - base.left}px`, top: `${r.top - base.top}px`, width: `${r.width}px`, height: `${r.height}px` });
    return { layer, left: r.left, top: r.top };
}

// put `node` (taken out of the page) back as a ghost over `sc`, where it stood (viewport rect)
export function ghostOver(sc: HTMLElement, node: HTMLElement, at: { left: number; top: number; width: number; }, kind: string) {
    const { layer, left, top } = ghostLayer(sc);
    node.setAttribute("data-yk-ghost", kind);
    node.style.position = "absolute";
    node.style.margin = "0";
    node.style.left = `${at.left - left}px`;
    node.style.top = `${at.top - top}px`;
    node.style.width = `${at.width}px`;
    layer.appendChild(node);
    playOut(node);
}

export function stopGhosts() {
    for (const n of ALL) n.remove();
    ALL.clear();
    document.querySelectorAll("[data-yk-ghosts], [data-yk-leaving]").forEach(e => e.remove());
}

// the theme's pace: a CSS time in ms (".42s", "240ms"); 0 when the theme has none
export function pace(name: string) {
    const v = getComputedStyle(document.documentElement).getPropertyValue(name).trim();
    const n = parseFloat(v);
    return n > 0 ? n * (v.endsWith("ms") ? 1 : 1000) : 0;
}
export function curve(name: string) {
    return getComputedStyle(document.documentElement).getPropertyValue(name).trim() || "ease-out";
}
