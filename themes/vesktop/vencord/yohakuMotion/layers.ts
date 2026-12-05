/*
 * Menus, popouts, modals and tooltips leaving.
 *
 * Discord takes these layers out of the page at once, so a theme alone cannot animate them closing. This
 * puts a layer it just took out straight back, marked data-yk-leaving and inert, lets the theme's
 * animations named yk-out… run on it (themes/vesktop/yohaku.css, "on the way out"), and then removes it.
 * A theme without such animations sees no change: the layer is removed in the same frame. The opening
 * animations a layer replays on going back in are finished at once, so it never types in a second time.
 * A modal Discord keeps on screen, whole, until it takes it away: only its veil fades. So when the top
 * veil starts to fade, its modal is marked data-yk-leaving at once and leaves with the veil.
 *
 * Only the few containers Discord keeps for layers are watched, never the chat or the lists.
 */

import { playOut } from "./ghost";

const HOSTS = '[class*="notAppAsidePanel_"] > [class*="contents_"] > [class*="contents_"]';

let watched: Element[] = [];
const ghosts = new WeakSet<Node>();             // layers put back for their way out: a second removal is final
const closing = new WeakMap<Element, number>(); // modals marked leaving while Discord still had them: since when
// the observer sees every change inside open layers too (an emoji picker scrolling, a profile loading), so
// it looks only at what comes and goes straight under a host and allocates nothing otherwise
const observer = new MutationObserver(recs => {
    let roots: Set<Element> | undefined;
    for (const r of recs) {
        if (!watched.includes(r.target as Element)) continue;
        if (r.removedNodes.length) (roots ??= new Set()).add(r.target as Element);
        for (const n of r.addedNodes)
            if (n instanceof HTMLElement && n.matches('[class*="scrim_"]')) veils.observe(n, { attributes: true, attributeFilter: ["style"] });
    }
    if (roots) for (const root of roots) leave(root, recs);
});

// a modal's veil: Discord fades it in and out through its inline opacity
const veilWas = new WeakMap<Element, number>();
const veils = new MutationObserver(recs => {
    for (const r of recs) {
        const veil = r.target as HTMLElement;
        const now = parseFloat(veil.style.opacity), was = veilWas.get(veil);
        veilWas.set(veil, now);
        // fading out from whole (rising to it never counts, nor a spring's overshoot settling back to 1)
        if (was === undefined || !(was >= .95 && now < .9)) continue;
        // only the top veil: a lower one may dim when another modal opens over it
        let top = true;
        for (let e = veil.nextElementSibling; e; e = e.nextElementSibling) if (e.matches('[class*="scrim_"]')) top = false;
        const layer = veil.nextElementSibling as HTMLElement | null;
        if (!top || !layer?.matches('[class*="layer_"]') || closing.has(layer)) continue;
        closing.set(layer, performance.now());
        layer.setAttribute("data-yk-leaving", "");
        layer.inert = true;
        // should Discord keep it after all, give it back
        setTimeout(() => {
            if (!layer.isConnected || ghosts.has(layer)) return;
            layer.removeAttribute("data-yk-leaving");
            layer.inert = false;
            closing.delete(layer);
        }, 2000);
    }
});

// the hosts: the classless div that holds menus and tooltips, and the layer containers for popouts.
// Discord builds them once the app is up and again when it rebuilds itself, so look now and then
export function findLayers() {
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
            if (n instanceof HTMLElement && !n.isConnected && !ghosts.has(n))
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
        ghosts.add(node);
        root.insertBefore(node, next?.parentNode === root ? next : null);
        // a modal already on its way out starts its animations over on going back in: on from where it was
        const since = closing.get(node);
        playOut(node, since === undefined ? 0 : performance.now() - since);
    }
}

export function stopLayers() {
    observer.disconnect();
    veils.disconnect();
    watched = [];
}
