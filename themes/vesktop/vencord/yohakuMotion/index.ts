/*
 * Yohaku: the motion a theme cannot do alone (themes/vesktop/yohaku.css is the theme; this tells it what
 * happened and moves what CSS cannot see move). Every part works on Discord's page only by marks the theme
 * animates and by short translate animations; a theme without the marks' rules sees no change.
 *
 *  layers.ts  menus, popouts, modals and tooltips play the theme's closing animation instead of vanishing
 *  chat.ts    the conversation: new messages marked by Discord's own events, deleted ones and taken
 *             reactions leaving, everything on screen sliding instead of jumping as the list changes
 *  lists.ts   channels, direct messages and people sliding to new places; rows that came in marked;
 *             the theme's opening window closed as soon as a list is scrolled
 *  flow.ts    how a list remembers where its rows stood
 *  ghost.ts   what they share
 *
 * Nothing here watches the page broadly: the few layer hosts, the lists themselves, and Discord's events.
 * The page carries data-yk-motion on <html> while it runs, for the theme's rules that stand in for it.
 * GPL-3.0-or-later, as Vencord.
 */

import definePlugin from "@utils/types";

import { chatFlux, ensureChat, stopChat } from "./chat";
import { stopGhosts } from "./ghost";
import { findLayers, stopLayers } from "./layers";
import { ensureLists, onWindow, stopLists } from "./lists";

let timer: ReturnType<typeof setInterval> | undefined;

// what to watch, now and whenever Discord may have built it anew
function look() {
    findLayers();
    ensureChat();
    ensureLists();
}
// a list the theme opens a window on has just been built: look at once
function onAnimation(e: AnimationEvent) {
    if (e.animationName !== "yk-window") return;
    onWindow(e);
    ensureChat();
    ensureLists();
}

export default definePlugin({
    name: "YohakuMotion",
    description: "The Yohaku theme's motion that CSS cannot do alone: closing menus, popouts and modals; new and deleted messages, reactions and lists that move instead of jumping",
    authors: [{ name: "Yohaku", id: 0n }],
    enabledByDefault: true,
    flux: {
        ...chatFlux,
        // the conversation's list is built after these
        CHANNEL_SELECT() { setTimeout(look, 300); },
        LOAD_MESSAGES_SUCCESS() { requestAnimationFrame(ensureChat); setTimeout(ensureChat, 300); },
    },
    start() {
        document.documentElement.setAttribute("data-yk-motion", "");
        look();
        timer = setInterval(look, 2000);
        document.addEventListener("animationstart", onAnimation, true);
    },
    stop() {
        clearInterval(timer);
        document.removeEventListener("animationstart", onAnimation, true);
        stopLayers();
        stopChat();
        stopLists();
        stopGhosts();
        document.documentElement.removeAttribute("data-yk-motion");
    }
});
