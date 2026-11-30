pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import "pages.js" as P

// What the search found: the rows themselves, working, under the page they live on. A part with a page of
// its own (Displays, Shortcuts…) shows as a way there.
Column {
    id: root
    property string query: ""
    signal open(string page, string key)
    readonly property var list: P.search(query)
    // [{page, rows: [row]}] in page order
    readonly property var byPage: {
        const out = [];
        for (const r of list) {
            let g = out.find(x => x.page === r.page);
            if (!g) { g = { page: r.page, rows: [] }; out.push(g); }
            g.rows.push(r.row);
        }
        return out;
    }

    Text {
        text: root.list.length ? "Search" : "Nothing matches “" + root.query + "”."
        color: root.list.length ? Theme.ink : Theme.ink3
        font.family: Theme.fDisplay; font.weight: Font.Light; font.italic: !root.list.length
        font.pixelSize: Theme.px(root.list.length ? 44 : 20)
        bottomPadding: Theme.px(30)
    }
    Repeater {
        model: root.byPage
        SetGroup {
            required property var modelData
            required property int index
            width: root.width
            number: index + 1
            group: ({ title: modelData.page.title, rows: modelData.rows })
            inSearch: true
            query: root.query
            pageId: modelData.page.id
            onOpen: p => root.open(p, "")
        }
    }
}
