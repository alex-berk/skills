#!/bin/bash
# A driver for the tests. Each tab is a folder in $FAKE_TABS with its title, its output and what was typed.
# While $FAKE_TABS/broken exists, every command fails.
# While $FAKE_TABS/open-late exists, open reports a failure after a moment, although the tab is open.
set -euo pipefail

command=$1
shift
[ ! -e "$FAKE_TABS/broken" ] || { echo "fake driver: broken" >&2; exit 7; }

if [ "$command" = open ]; then
  title=$1 dir=$2
  shift 3 # also the --
  id="tab $(($(find "$FAKE_TABS" -name title | wc -l) + 1))"
  mkdir "$FAKE_TABS/$id"
  echo "$title" >"$FAKE_TABS/$id/title"
  cd "$dir"
  "$@" >"$FAKE_TABS/$id/output" 2>&1 </dev/null &
  echo $! >"$FAKE_TABS/$id/pid"
  [ ! -e "$FAKE_TABS/open-late" ] || { /bin/sleep 0.5; echo "fake driver: timed out" >&2; exit 7; }
  echo "$id"
  exit
fi

if [ "$command" = list ]; then
  for tab in "$FAKE_TABS"/*/; do
    [ ! -e "$tab/pid" ] || basename "$tab"
  done
  exit
fi

tab=$FAKE_TABS/$1
[ -e "$tab/pid" ] || { echo "fake driver: no tab '$1'" >&2; exit 1; }
case $command in
  read) cat "$tab/output" ;;
  send) echo "$2" >>"$tab/typed" ;;
  close) kill "$(cat "$tab/pid")" 2>/dev/null || true; rm "$tab/pid" ;;
esac
