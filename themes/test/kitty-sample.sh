#!/usr/bin/env bash
# What a terminal usually shows: prompt, ls colours, a diff, the 16 ANSI colours. Then waits for the screenshot.
p() { printf '\e[38;5;7m~/Work/Yohaku\e[0m \e[38;5;8mmaster\e[0m ❯ %s\n' "$1"; }
p "ls --color"
ls --color=always -F "$(cd "$(dirname "$0")/../.." && pwd)" /usr/bin/bash 2>/dev/null | head -6
p "git diff --stat"
printf ' mockup/tokens.css | 4 \e[32m++\e[31m--\e[0m\n'
printf '\e[1mdiff --git a/tokens.css b/tokens.css\e[0m\n\e[36m@@ -31,4 +31,4 @@\e[0m\n'
printf '\e[31m-  --ink-3: rgba(205,196,186,.38);\e[0m\n\e[32m+  --ink-3: rgba(205,196,186,.46);\e[0m\n'
p "colours"
for i in 0 1 2 3 4 5 6 7; do printf '\e[48;5;%sm   \e[0m' $i; done; echo
for i in 8 9 10 11 12 13 14 15; do printf '\e[48;5;%sm   \e[0m' $i; done; echo
for i in 1 2 3 4 5 6; do printf '\e[38;5;%sm■ colour %s\e[0m  ' $i $i; done; echo
printf '\e[33mwarning:\e[0m unused variable · \e[31merror:\e[0m no such file · \e[34minfo:\e[0m Кириллица 0O1lI\n'
p ""
sleep 30
