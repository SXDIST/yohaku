/*
 * Yohaku: a closing menu, popout or tooltip gets to play its way out.
 *
 * Discord takes these layers out of the page at once, so a theme alone cannot animate them closing. This
 * puts a layer it just took out straight back, marked data-yk-leaving and inert, lets the theme's
 * animations named yk-out… run on it (themes/vesktop/yohaku.css, "on the way out"), and then removes it.
 * A theme without such animations sees no change: the layer is removed in the same frame. The opening
 * animations a layer replays on going back in are finished at once, so it never types in a second time.
 *
 * Only the few containers Discord keeps for layers are watched, never the chat or the lists.
 * GPL-3.0-or-later, as Vencord.
 */

import definePlugin from "@utils/types";

const HOSTS = '[class*="notAppAsidePanel_"] > [class*="contents_"] > [class*="contents_"]';
const LONGEST = 800;   // ms a layer may stay on the way out, whatever the theme says

let watched: Element[] = [];
const observer = new MutationObserver(recs => {
    for (const root of new Set(recs.map(r => r.target).filter(t => watched.includes(t as Element))))
        leave(root as Element, recs);
});
let timer: ReturnType<typeof setInterval> | undefined;

// the hosts: the classless div that holds menus and tooltips, and the layer containers for popouts.
// Discord builds them once the app is up and again when it rebuilds itself, so look now and then
function find() {
    if (watched.length && watched.every(e => e.isConnected)) return;
    observer.disconnect();
    const host = document.querySelector(HOSTS);
    watched = host ? [...host.querySelectorAll(':scope > div:not([class]), :scope > [class*="layerContainer_"]')] : [];
    for (const e of watched) observer.observe(e, { childList: true, subtree: true });
}

function leave(root: Element, recs: MutationRecord[]) {
    const tops: { node: Element; next: Node | null; }[] = [];
    for (const r of recs) {
        if (r.target !== root) continue;
        for (const n of r.removedNodes)
            if (n instanceof HTMLElement && !n.isConnected && !n.hasAttribute("data-yk-leaving"))
                tops.push({ node: n, next: r.nextSibling });
    }
    if (!tops.length) return;
    // Discord also takes the layer out of its wrapper: put back what was taken out of anything now detached,
    // newest first, so each layer is whole again
    for (let i = recs.length - 1; i >= 0; i--) {
        const r = recs[i];
        if (r.target === root || r.target.isConnected) continue;
        for (let j = r.removedNodes.length - 1; j >= 0; j--) {
            const n = r.removedNodes[j];
            if (n.parentNode) continue;
            const next = r.nextSibling?.parentNode === r.target ? r.nextSibling : null;
            r.target.insertBefore(n, next);
        }
    }
    for (const { node, next } of tops) {
        if (!node.matches('[class*="layer_"]') && !node.querySelector('[class*="layer_"]')) continue;
        node.setAttribute("data-yk-leaving", "");
        node.setAttribute("aria-hidden", "true");
        (node as HTMLElement).inert = true;
        root.insertBefore(node, next?.parentNode === root ? next : null);
        const out: Promise<unknown>[] = [];
        for (const a of node.getAnimations({ subtree: true })) {
            const name = (a as CSSAnimation).animationName ?? "";
            if (name.startsWith("yk-out")) out.push(a.finished);
            else try { a.finish(); } catch { a.cancel(); }
        }
        if (!out.length) { node.remove(); continue; }
        Promise.race([Promise.allSettled(out), new Promise(r => setTimeout(r, LONGEST))]).then(() => node.remove());
    }
}

export default definePlugin({
    name: "YohakuLeave",
    description: "Menus, popouts and tooltips play the theme's closing animation instead of vanishing (for the Yohaku theme)",
    authors: [{ name: "Yohaku", id: 0n }],
    enabledByDefault: true,
    start() {
        find();
        timer = setInterval(find, 3000);
    },
    stop() {
        clearInterval(timer);
        observer.disconnect();
        watched = [];
        document.querySelectorAll("[data-yk-leaving]").forEach(e => e.remove());
    }
});
