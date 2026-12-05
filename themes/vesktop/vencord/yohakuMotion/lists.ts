/*
 * The lists beside the conversation, and the theme's opening window.
 *
 * Channels (and a category opening or closing, a voice channel's people), direct messages (one moving to the
 * top as a message comes) and the people beside the conversation (someone coming online, going to another
 * group) each get a Flow: rows slide to their new places, and a row that came in where there was none is
 * marked data-yk-in="<its place among those that came>" for the theme to bring it in. (Not the servers:
 * Discord moves those itself, with springs, and a second slide on top doubles theirs.)
 *
 * The theme brings a list's rows in only in a window after the list appears (--yk-fresh, its yk-window
 * animation, 3 s), so rows built as you scroll never move. That window is closed here as soon as you scroll
 * the list (data-yk-settled), so even in those first seconds nothing you scroll to comes out of nothing.
 */

import { Flow, FlowOptions } from "./flow";

const inserted = (row: HTMLElement, n: number) => {
    row.setAttribute("data-yk-in", String(n));
    setTimeout(() => row.removeAttribute("data-yk-in"), 1500);
};

const LISTS: (Omit<FlowOptions, "inserted"> & { sel: string; })[] = [
    // channels, or direct messages (a voice channel's people are inside its row: subtree)
    { sel: 'nav ul[class*="content_"]', rows: l => l.children, subtree: true },
    // people
    { sel: '[class*="members_"] > [class*="content_"]', rows: l => l.children },
];
const flows = new Map<string, Flow>();

export function ensureLists() {
    for (const o of LISTS) {
        const list = document.querySelector<HTMLElement>(o.sel);
        const f = flows.get(o.sel);
        if (f?.list === list && f.alive) continue;
        f?.dispose();
        flows.delete(o.sel);
        const sc = list?.matches('[class*="scroller"]') ? list : list?.closest<HTMLElement>('[class*="scroller"]');
        if (list && sc) flows.set(o.sel, new Flow(list, sc, { ...o, inserted }));
    }
}

// ── the opening window ───────────────────────────────────────────────────────────────────────────────
const SCROLLS = ["wheel", "touchmove", "keydown"];
export function onWindow(e: AnimationEvent) {
    if (e.animationName !== "yk-window" || !(e.target instanceof HTMLElement)) return;
    const box = e.target;
    const close = (ev: Event) => {
        if (ev instanceof KeyboardEvent && (!/^(Arrow(Up|Down)|Page(Up|Down)|Home|End| )$/.test(ev.key)
            || (ev.target as Element).closest?.('[contenteditable="true"], input, textarea'))) return;
        box.setAttribute("data-yk-settled", "");
        for (const t of SCROLLS) box.removeEventListener(t, close, true);
    };
    for (const t of SCROLLS) box.addEventListener(t, close, { capture: true, passive: true });
    setTimeout(() => { for (const t of SCROLLS) box.removeEventListener(t, close, true); }, 3500);
}

export function stopLists() {
    for (const f of flows.values()) f.dispose();
    flows.clear();
    document.querySelectorAll("[data-yk-settled]").forEach(e => e.removeAttribute("data-yk-settled"));
}
