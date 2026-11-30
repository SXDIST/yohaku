#!/usr/bin/env bash
# Shell conventions a reload would not catch. Run by dev/nested.sh start|reload; exits 1 on a finding.
#
#   scroll   anything that scrolls is Scroll / ScrollList (components/): their wheel glides frame by frame.
#            A bare Flickable / ListView / GridView jumps a notch at a time on Qt's timer. One that never
#            scrolls by hand says so on its line: `ListView {   // wheel: none — why`.
REPO=$(cd "$(dirname "$0")/.." && pwd)
cd "$REPO/shell" || exit 1
bad=$(grep -rnE '^\s*(Flickable|ListView|GridView|PathView|TableView|ScrollView)\s*\{' --include='*.qml' . \
      | grep -v '// wheel: none' | grep -vE '^\./components/Scroll(List)?\.qml:')
[ -z "$bad" ] && exit 0
echo "lint: bare scrollable — use Scroll / ScrollList, or mark it '// wheel: none — why':"
echo "$bad" | sed 's/^\.\//  shell\//'
exit 1
