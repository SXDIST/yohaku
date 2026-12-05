/*
 * The conversation.
 *
 * A Flow over the list of messages: whatever changes in it (a message coming, going, growing as its embed or
 * reactions come; the field below growing with a reply or files) moves what is on screen there smoothly
 * instead of all at once. What a theme cannot know, Discord's own events say:
 *  - which messages just came: those, and only those, are marked data-yk-new (the theme prints them). Your
 *    own prints at once while it sends; the copy the server confirms takes over where it had got to.
 *  - which were deleted: those leave as a ghost (data-yk-ghost="message") over the list while the rest closes up.
 *  - whose reactions changed: a reaction taken away leaves as a ghost, one added is marked data-yk-new, the
 *    others slide to their new places.
 * The "is typing" line Discord takes away is put back for the theme's yk-out… animation, as the layers are.
 */

import { SelectedChannelStore } from "@webpack/common";

import { Flow, windowOpen } from "./flow";
import { ghostOver, pace, curve, playOut } from "./ghost";

const born = new Map<string, number>();   // messages that just came: since when they print
const sending = new Map<string, number>(); // your own, by nonce, while they send: since when they print
const gone = new Map<string, number>();   // messages deleted (id → when)
const reacting = new Map<string, () => void>(); // messages whose reactions are changing: how to stop watching them
const REACTIONS = '[class*="reactions_"] > div:has(> [class*="reaction_"])';

let flow: Flow | undefined;
let form: HTMLElement | null = null;
const typing = new MutationObserver(recs => {
    for (const r of recs) for (const n of r.removedNodes)
        if (n instanceof HTMLElement && !n.isConnected && !n.hasAttribute("data-yk-leaving") && n.matches('[class*="typing_"]') && form?.isConnected) {
            n.setAttribute("data-yk-leaving", "");
            n.setAttribute("aria-hidden", "true");
            n.inert = true;
            form.appendChild(n);
            playOut(n);
        }
});

const idOf = (li: Element) => li.id.slice(li.id.lastIndexOf("-") + 1);
const here = (channelId: string) => channelId === SelectedChannelStore.getChannelId();

function forget(m: Map<string, number>, older: number) {
    const t = performance.now() - older;
    for (const [k, v] of m) if (v < t) m.delete(k);
}

export function ensureChat() {
    const ol = document.querySelector<HTMLElement>('[data-list-id="chat-messages"]');
    if (flow?.list === ol && flow.alive) return;
    flow?.dispose();
    flow = undefined;
    typing.disconnect();
    const sc = ol?.closest<HTMLElement>('[class*="scroller_"]');
    if (!ol || !sc) return;
    flow = new Flow(ol, sc, {
        rows: list => list.children,
        key: row => row.tagName === "LI" ? row.id : undefined,
        removed(row, top) {
            const id = idOf(row);
            if (!gone.has(id)) return;
            gone.delete(id);
            const r = ol.getBoundingClientRect();
            ghostOver(sc, row, { left: r.left, top, width: r.width }, "message");
        },
        changed: recs => settle(ol, sc, recs),
    });
    form = sc.closest("main")?.querySelector("form") ?? null;
    if (form) typing.observe(form, { childList: true });
}

function settle(ol: HTMLElement, sc: HTMLElement, recs: MutationRecord[] | undefined) {
    // the messages that came
    if (recs && born.size) {
        const t = performance.now();
        for (const r of recs) {
            if (r.target !== ol) continue;
            for (const n of r.addedNodes) {
                if (!(n instanceof HTMLElement) || n.tagName !== "LI") continue;
                const since = born.get(idOf(n));
                if (since === undefined) continue;
                mark(n);
                // the copy the server confirmed: on from where the one that was sending had got to
                if (t - since > 30) for (const a of n.getAnimations({ subtree: true }))
                    if (/^yk-(print|fit)/.test((a as CSSAnimation).animationName ?? "")) a.currentTime = t - since;
            }
        }
    }
    // the last message as the channel opens prints too (the theme's opening window); marked, it goes on
    // printing after the window closes
    if (!recs || recs.some(r => r.target === ol && r.addedNodes.length)) {
        const last = ol.querySelector(":scope > li:last-of-type");
        if (last && !last.hasAttribute("data-yk-new") && windowOpen(ol)) mark(last);
    }
}

function mark(el: Element) {
    el.setAttribute("data-yk-new", "");
    setTimeout(() => el.removeAttribute("data-yk-new"), 8000);
}

// ── Discord's events (the plugin's flux) ─────────────────────────────────────────────────────────────
export const chatFlux = {
    MESSAGE_CREATE({ channelId, message, optimistic }: { channelId: string; message: { id: string; nonce?: string; }; optimistic: boolean; }) {
        if (!here(channelId)) return;
        ensureChat();   // (it must be watching when Discord draws it)
        forget(born, 10000);
        forget(sending, 30000);
        const t = performance.now();
        if (optimistic) {
            born.set(message.id, t);
            sending.set(message.nonce ?? message.id, t);
        } else {
            const since = message.nonce ? sending.get(message.nonce) : undefined;
            born.set(message.id, since ?? t);
            if (since !== undefined) sending.delete(message.nonce!);
        }
    },
    MESSAGE_DELETE({ channelId, id }: { channelId: string; id: string; }) {
        if (!here(channelId)) return;
        forget(gone, 5000);
        gone.set(id, performance.now());
    },
    MESSAGE_DELETE_BULK({ channelId, ids }: { channelId: string; ids: string[]; }) {
        if (!here(channelId)) return;
        forget(gone, 5000);
        for (const id of ids) gone.set(id, performance.now());
    },
    MESSAGE_REACTION_ADD: react,
    MESSAGE_REACTION_ADD_MANY: react,
    MESSAGE_REACTION_REMOVE: react,
    MESSAGE_REACTION_REMOVE_ALL: react,
    MESSAGE_REACTION_REMOVE_EMOJI: react,
};

// where each reaction of the message stands now, before Discord draws the change (it draws it later, after
// the event); then, watching only that message for a moment, what changed each time it draws (the first
// reaction comes in two steps: an empty box, and the reaction a few frames later). Looked at in the frame
// the change is drawn in, before it is painted.
function react({ channelId, messageId }: { channelId: string; messageId: string; }) {
    if (!here(channelId) || reacting.has(messageId)) return;
    const li = document.getElementById(`chat-messages-${channelId}-${messageId}`);
    const sc = li?.closest<HTMLElement>('[class*="scroller_"]');
    if (!li || !sc) return;
    let liWas = li.getBoundingClientRect();
    let was = new Map<HTMLElement, DOMRect>();
    for (const el of li.querySelectorAll<HTMLElement>(REACTIONS)) was.set(el, el.getBoundingClientRect());
    let queued = false;
    const look = () => {
        queued = false;
        const liNow = li.getBoundingClientRect();
        const now = new Map<HTMLElement, DOMRect>();
        let ms = -1, ease = "";
        for (const el of li.querySelectorAll<HTMLElement>(REACTIONS)) {
            const r = el.getBoundingClientRect(), w = was.get(el);
            now.set(el, r);
            if (!w) { mark(el); continue; }
            const dx = (w.left - liWas.left) - (r.left - liNow.left), dy = (w.top - liWas.top) - (r.top - liNow.top);
            if (Math.abs(dx) < 1 && Math.abs(dy) < 1) continue;
            if (ms < 0) { ms = pace("--yk-mid"); ease = curve("--yk-emph"); }
            if (ms) el.animate([{ translate: `${dx}px ${dy}px` }, { translate: "0 0" }], { duration: ms, easing: ease, composite: "add" });
        }
        for (const [el, r] of was) if (!el.isConnected) ghostOver(sc, el, { left: r.left, top: r.top, width: r.width }, "reaction");
        was = now;
        liWas = liNow;
    };
    const mo = new MutationObserver(() => { if (!queued) { queued = true; requestAnimationFrame(look); } });
    const t = setTimeout(() => done(), 600);
    const done = () => { mo.disconnect(); clearTimeout(t); reacting.delete(messageId); };
    mo.observe(li, { childList: true, subtree: true });
    reacting.set(messageId, done);
}

export function stopChat() {
    flow?.dispose();
    flow = undefined;
    typing.disconnect();
    for (const done of [...reacting.values()]) done();
    born.clear(); sending.clear(); gone.clear();
}
