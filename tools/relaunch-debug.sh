#!/bin/zsh
# Quits politely and waits: two copies would share one database, and a killed one loses its session.
set -u
app="${1:?path to Nimbus.app}"
running() { pgrep -f 'Nimbus\.app/Contents/MacOS/Nimbus' }
if running >/dev/null; then
    osascript -e 'tell application id "io.github.dearonski.Nimbus" to quit' || exit 1
    for _ in {1..40}; do running >/dev/null || break; sleep 0.25; done
    running >/dev/null && { echo "Nimbus is still running, not opening a second copy"; exit 1 }
fi
open "$app" && sleep 2
ps -axo pid,lstart,command | grep '[N]imbus.app/Contents/MacOS/Nimbus'
