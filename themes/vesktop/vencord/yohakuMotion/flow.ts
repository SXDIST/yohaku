/*
 * A list that moves instead of jumping.
 *
 * Discord changes a list in one go: a row comes in, goes, or grows, and everything after it is somewhere
 * else in the next frame. A Flow remembers where every row of one list stood (its place in the list's
 * content, from offsetTop, so no animation running on it is counted) and how far the list was scrolled.
 * After each change, before the frame is drawn, it compares: a row that is now elsewhere on screen slides
 * from where it was to where it is (translate, added onto whatever the row already plays, at the theme's
 * --yk-slow on --yk-emph). It also tells a row that came in where there was none (a category opened, a
 * person who came online, a folder of servers opened) from one Discord built because the list scrolled:
 * an inserted row pushes the rows below it down, or appears in view while nothing scrolls. Those it hands
 * to `inserted`; a row that comes in at the bottom while the rows above slide up (the list closing above
 * it) slides up with them.
 *
 * Scrolling moves nothing here (positions are kept in the list's content), and a change of width only
 * remembers anew: rows reflowed by a resize do not slide.
 */

import { curve, pace } from "./ghost";

export interface FlowOptions {
    rows(list: HTMLElement): Iterable<Element>;
    key?(row: HTMLElement): string | undefined;
    subtree?: boolean;
    // a row that came in where there was none, n counting them down the list
    inserted?(row: HTMLElement, n: number): void;
    // a row Discord took out, with where its top stood in the viewport
    removed?(row: HTMLElement, top: number): void;
    // after every change, before the frame is drawn
    changed?(recs: MutationRecord[] | undefined): void;
}

interface Item { row: HTMLElement; key: string; pos: number; dy?: number; below?: number; }

const SCROLLS = ["wheel", "touchmove", "keydown", "pointerdown"];
let serial = 0;
const ids = new WeakMap<Element, string>();

// the React key nearest above a row (the row's own: a channel's, a person's, a server's), else one of our own
export function reactKey(row: HTMLElement, list: HTMLElement) {
    const k = Object.keys(row).find(k => k.startsWith("__reactFiber$"));
    let f = k ? (row as any)[k] : undefined;
    for (let i = 0; f && i < 16; i++, f = f.return) {
        if (f.stateNode === list) break;
        if (f.key != null) return String(f.key);
    }
    let id = ids.get(row);
    if (!id) ids.set(row, id = `#${++serial}`);
    return id;
}

// whether the theme's opening window (--yk-fresh, set by its yk-window animation) is open over this element
export const windowOpen = (e: Element) => getComputedStyle(e).getPropertyValue("--yk-fresh").trim() === "1";

export class Flow {
    private pos = new Map<string, number>();
    private keys = new WeakMap<Element, string>();
    private st = 0;
    private w = -1;
    private lh = -1;   // the list's height and the scroller's, as last measured
    private vh = -1;
    private scrolled = 0;
    private touched = 0;
    private mo: MutationObserver;
    private ro: ResizeObserver;

    constructor(readonly list: HTMLElement, readonly sc: HTMLElement, private o: FlowOptions) {
        this.mo = new MutationObserver(recs => this.update(recs));
        this.mo.observe(list, { childList: true, subtree: !!o.subtree });
        this.ro = new ResizeObserver(() => this.update(undefined));
        this.ro.observe(list);
        this.ro.observe(sc);
        sc.addEventListener("scroll", this.onScroll, { passive: true });
        for (const t of SCROLLS) sc.addEventListener(t, this.onTouch, { passive: true });
        this.st = sc.scrollTop;
        this.update(undefined);
    }

    get alive() { return this.list.isConnected && this.sc.isConnected && this.sc.contains(this.list); }

    dispose() {
        this.mo.disconnect();
        this.ro.disconnect();
        this.sc.removeEventListener("scroll", this.onScroll);
        for (const t of SCROLLS) this.sc.removeEventListener(t, this.onTouch);
    }

    // Discord keeps the conversation at its end itself as it grows, by scrolling it at once; the scroll event
    // comes in the next frame before anything else here (and before it is painted). If the list changed size,
    // that scroll is what moved the rows: measure before taking the new scroll as the one they were seen at
    private onScroll = () => {
        if (this.list.offsetHeight !== this.lh || this.sc.clientHeight !== this.vh) this.update(undefined);
        this.st = this.sc.scrollTop;
        this.scrolled = performance.now();
    };
    // you scrolling: the wheel, a finger, the scroll keys, the scrollbar (a click on a row is not)
    private onTouch = (e: Event) => {
        if (e instanceof KeyboardEvent && !/^(Arrow(Up|Down)|Page(Up|Down)|Home|End)$/.test(e.key)) return;
        if (e instanceof PointerEvent && e.offsetX < this.sc.clientWidth) return;
        this.touched = performance.now();
    };

    private update(recs: MutationRecord[] | undefined) {
        const { list, sc, o } = this;
        if (!list.isConnected) return;
        const st = sc.scrollTop, w = sc.clientWidth, h = sc.clientHeight;
        const scTop = sc.getBoundingClientRect().top;
        const bases = new Map<Element, number>();
        const items: Item[] = [];
        const now = new Map<string, number>();
        for (const r of o.rows(list)) {
            const row = r as HTMLElement;
            if (!row.offsetParent) continue;   // not shown
            let key = this.keys.get(row);
            if (key === undefined) {
                key = o.key ? o.key(row) : reactKey(row, list);
                if (!key) continue;
                this.keys.set(row, key);
            }
            if (now.has(key)) continue;
            // its place in the content: offsets (which neither scrolling nor transforms change) up to the
            // scroller, or to the last box inside it, which is then measured once
            let off = 0, e: HTMLElement = row;
            for (let p = e.offsetParent as HTMLElement | null; p && sc.contains(p); p = e.offsetParent as HTMLElement | null) {
                off += e.offsetTop;
                e = p;
                if (p === sc) break;
            }
            let b = bases.get(e);
            if (b === undefined) bases.set(e, b = e === sc ? 0 : e.getBoundingClientRect().top - scTop + st);
            const pos = off + b;
            now.set(key, pos);
            items.push({ row, key, pos });
        }

        const was = this.st;
        if (recs && o.removed) for (const r of recs) for (const n of r.removedNodes) {
            if (!(n instanceof HTMLElement) || n.isConnected) continue;
            const key = this.keys.get(n);
            const p = key === undefined || now.has(key) ? undefined : this.pos.get(key);
            if (p !== undefined) o.removed(n, scTop + p - was);
        }

        if (this.pos.size && w === this.w) this.move(items, st, h);
        this.pos = now;
        this.st = st;
        this.w = w;
        this.lh = list.offsetHeight;
        this.vh = h;
        o.changed?.(recs);
    }

    private move(items: Item[], st: number, h: number) {
        const t = performance.now();
        // while you scroll, nothing slides: what moves is what you moved
        if (t - this.touched < 400) return;
        const scrolling = t - this.scrolled < 150;
        for (const it of items) {
            const p = this.pos.get(it.key);
            if (p !== undefined) it.dy = (p - this.st) - (it.pos - st);
        }
        let below: number | undefined;
        for (let i = items.length - 1; i >= 0; i--) {
            if (items[i].dy !== undefined) below = items[i].dy;
            else items[i].below = below;
        }
        let above = 0, n = 0, rise: boolean | undefined;
        const insert = (row: HTMLElement) => {
            rise ??= !!this.o.inserted && !windowOpen(this.list);
            if (rise) this.o.inserted!(row, n++);
        };
        for (const it of items) {
            if (it.dy !== undefined) { above = it.dy; continue; }
            const y = it.pos - st;
            if (it.below !== undefined && it.below < -1) insert(it.row);
            else if (above > 1) it.dy = above;
            else if (it.below === undefined && !scrolling && y > -40 && y < h + 40) insert(it.row);
        }
        let ms = -1, ease = "";
        for (const it of items) {
            const dy = it.dy!;
            if (!(Math.abs(dy) >= 1.5) || Math.abs(dy) > h * 1.5) continue;
            const y = it.pos - st;
            if ((y > h + 100 || y < -200) && (y + dy > h + 100 || y + dy < -200)) continue;
            if (ms < 0) { ms = pace("--yk-slow"); ease = curve("--yk-emph"); }
            if (!ms) return;
            it.row.animate([{ translate: `0 ${dy}px` }, { translate: "0 0" }], { duration: ms, easing: ease, composite: "add" });
        }
    }
}
