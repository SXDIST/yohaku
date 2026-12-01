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
 *
 * It also lets a category of channels unfold. A theme cannot tell rows Discord adds because a category was
 * opened from rows it adds because the list scrolled, so the plugin marks them: on a click (or Enter, Space)
 * on a category it notes where the rows are, and when Discord has changed the list it gives each row that
 * came in data-yk-unfold="<its place>" (the theme animates [data-yk-unfold]) and slides the rows that moved
 * from where they were to where they are, so nothing jumps, closing too. The slide takes the theme's own
 * --yk-slow and --yk-emph; a theme without them gets no slide.
 * GPL-3.0-or-later, as Vencord.
 */

import definePlugin from "@utils/types";

const HOSTS = '[class*="notAppAsidePanel_"] > [class*="contents_"] > [class*="contents_"]';
const LONGEST = 800;   // ms a layer may stay on the way out, whatever the theme says

let watched: Element[] = [];
// the observer sees every change inside open layers too (an emoji picker scrolling, a profile loading), so
// it looks only for a removal straight from a host and allocates nothing otherwise
const observer = new MutationObserver(recs => {
    let roots: Set<Element> | undefined;
    for (const r of recs)
        if (r.removedNodes.length && watched.includes(r.target as Element)) (roots ??= new Set()).add(r.target as Element);
    if (roots) for (const root of roots) leave(root, recs);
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

// ── categories unfolding ──────────────────────────────────────────────────────────────────────────────
const LIST = 'nav ul[class*="content_"]';
let unfold: { list: Element; tops: Map<Element, number>; opening: boolean; mo: MutationObserver; t: ReturnType<typeof setTimeout>; } | undefined;

function onToggle(e: Event) {
    if (e instanceof KeyboardEvent && e.key !== "Enter" && e.key !== " ") return;
    const button = (e.target as Element | null)?.closest?.('[role="button"][aria-expanded]');
    const row = button?.closest("li");
    const list = row?.parentElement;
    if (!button || !list?.matches(LIST)) return;
    const css = getComputedStyle(document.documentElement);
    // (the slow pace: on the emphasized curve a quicker slide is mostly over in its first frame)
    const slow = css.getPropertyValue("--yk-slow").trim();
    const ms = parseFloat(slow) * (slow.endsWith("ms") ? 1 : 1000);
    // where every row on screen is now, before Discord changes the list (this runs before its own handler)
    const view = list.closest('[class*="scroller"]')?.getBoundingClientRect();
    const tops = new Map<Element, number>();
    for (const li of list.children) {
        const r = li.getBoundingClientRect();
        if (!view || (r.bottom > view.top - 200 && r.top < view.bottom + 200)) tops.set(li, r.top);
    }
    stopUnfold();
    const mo = new MutationObserver(recs => settle(recs, ms, css.getPropertyValue("--yk-emph").trim() || "ease-out"));
    mo.observe(list, { childList: true });
    unfold = { list, tops, opening: button.getAttribute("aria-expanded") === "false", mo, t: setTimeout(stopUnfold, 600) };
}

function settle(recs: MutationRecord[], ms: number, easing: string) {
    if (!unfold) return;
    const { list, tops, opening } = unfold;
    stopUnfold();
    const added = new Set<Element>();
    for (const r of recs) for (const n of r.addedNodes) if (n instanceof Element && n.parentNode === list) added.add(n);
    // the rows that came in, in their order down the list
    if (opening) {
        let i = 0;
        for (const li of list.children) if (added.has(li)) {
            li.setAttribute("data-yk-unfold", String(i++));
            setTimeout(() => li.removeAttribute("data-yk-unfold"), 1500);
        }
    }
    if (!(ms > 0)) return;
    // and the rows that moved slide from where they were; a row Discord adds further down as the list closes
    // (to fill the view) moves with the row above it
    let dy = 0;
    for (const li of list.children) {
        const was = tops.get(li);
        if (was !== undefined) dy = was - li.getBoundingClientRect().top;
        else if (opening || !added.has(li)) { dy = 0; continue; }
        if (Math.abs(dy) < .5) continue;
        li.animate([{ translate: `0 ${dy}px` }, { translate: "0 0" }], { duration: ms, easing });
    }
}

function stopUnfold() {
    if (!unfold) return;
    unfold.mo.disconnect();
    clearTimeout(unfold.t);
    unfold = undefined;
}

export default definePlugin({
    name: "YohakuLeave",
    description: "Menus, popouts and tooltips play the theme's closing animation instead of vanishing, and a category's channels unfold (for the Yohaku theme)",
    authors: [{ name: "Yohaku", id: 0n }],
    enabledByDefault: true,
    start() {
        find();
        timer = setInterval(find, 3000);
        document.addEventListener("click", onToggle, true);
        document.addEventListener("keydown", onToggle, true);
    },
    stop() {
        clearInterval(timer);
        observer.disconnect();
        document.removeEventListener("click", onToggle, true);
        document.removeEventListener("keydown", onToggle, true);
        stopUnfold();
        watched = [];
        document.querySelectorAll("[data-yk-leaving]").forEach(e => e.remove());
    }
});
