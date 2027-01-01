#!/bin/bash
# Controls tabs in Rex. Knows nothing about tickets or git.
#   open TITLE DIR -- COMMAND...   open a tab in the background, run the command in it, print the tab ID
#   list                           print the ID of every open tab, one per line
#   read ID                        print the tab's recent text
#   send ID TEXT                   type the text and press Return
#   close ID                       close the tab
# Rex calls a tab a window, and the terminal inside it a block. A tab ID here is both: WINDOW/BLOCK.
set -euo pipefail

fail() { echo "rex driver: $*" >&2; exit 1; }

# Sets window and block. Given no block, rex could act on the tab it runs in, so a partial ID is refused.
split_id() {
  [[ $1 =~ ^(window:[^/]+)/(block:[^/]+)$ ]] || fail "not a tab ID: '$1'"
  window=${BASH_REMATCH[1]}
  block=${BASH_REMATCH[2]}
}

open_tab() {
  local title=$1 dir=$2 created id
  shift 3 # also the --
  created=$(rex window new "$title" -c "$dir" --focus=false --keep-open --json -- "$@")
  id=$(jq -r '"\(.window_id)/\(.block_ids[0])"' <<<"$created")
  split_id "$id"
  echo "$id"
}

# A split tab gets one line for each pane, so the ID that open printed is always among them.
list() {
  local sessions session windows
  sessions=$(rex session ls -q)
  for session in $sessions; do
    windows=$(rex window ls -s "$session" --json)
    jq -r '.windows[]? | .window_id as $window | .layers[]?.blocks[]? | "\($window)/\(.block_id)"' <<<"$windows"
  done
}

command=${1:-}
[ $# -eq 0 ] || shift
case $command in
  open) open_tab "$@" ;;
  list) list ;;
  read) split_id "$1"; rex capture -b "$block" --trim ;;
  send) split_id "$1"; rex send -b "$block" -- "$2" && rex send-key -b "$block" enter ;;
  close) split_id "$1"; rex window close "$window" ;;
  *) sed -n '2,8p' "${BASH_SOURCE[0]}"; exit 1 ;;
esac
