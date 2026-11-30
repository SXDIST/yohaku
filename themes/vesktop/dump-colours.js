// Paste into Vesktop's devtools console (Ctrl Shift I) with no theme on; it copies Discord's dark-theme colours,
// resolved, one per line, to the clipboard. Save them as dump.tsv, then: python3 palette.py dump.tsv > colours.css
(() => {
    const names = [];
    for (const sheet of document.styleSheets) {
        let rules; try { rules = sheet.cssRules; } catch (e) { continue; }
        for (const r of rules) if (r.selectorText === ".theme-dark") for (let i = 0; i < r.style.length; i++) names.push(r.style[i]);
    }
    const box = document.createElement("div"), probe = document.createElement("span");
    box.className = "theme-dark"; box.appendChild(probe); document.body.appendChild(box);
    const cs = getComputedStyle(box), out = [];
    for (const n of names) {
        const raw = cs.getPropertyValue(n).trim();
        let col = "";
        if (raw && CSS.supports("color", raw)) { probe.style.color = raw; col = getComputedStyle(probe).color; }
        out.push(n + "\t" + (col || "-") + "\t" + raw);
    }
    box.remove();
    copy(out.join("\n"));
    return out.length + " colours copied";
})();
