#!/usr/bin/env bash
# The terminal in recordings (dev/nested.sh demo): a made-up prompt, the Yohaku logo and a little work,
# nothing of the computer it runs on.
cd "$(dirname "$0")/../.." || exit
p() { printf '\e[38;5;7m~/yohaku\e[0m \e[38;5;8mmain\e[0m ❯ %s\n' "$1"; }
case ${1:-} in
notes)
  p "cat notes.md"
  printf '\e[1m# 余白\e[0m\n\n'
  printf 'the space left on a page:\n'
  printf '  \e[38;5;8m–\e[0m bone on black, hairlines, square corners\n'
  printf '  \e[38;5;8m–\e[0m show a state only when it matters\n'
  printf '  \e[38;5;8m–\e[0m windows that exist only while they are open\n\n'
  p "" ;;
*)
  p "fastfetch --logo-only"
  sed "s/\\\$1/$(printf '\e[38;2;205;196;186m')/g" themes/fastfetch/yohaku.txt; printf '\e[0m\n'
  p "yohaku help"
  bin/yohaku help | sed -n '4,9p'
  echo
  p "" ;;
esac
[ -t 1 ] && exec sleep infinity
