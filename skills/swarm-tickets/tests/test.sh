#!/bin/bash
# Tests swarm.sh with a fake driver, and drivers/rex.sh with a fake rex. Needs git and jq, but not Rex.
#   skills/swarm-tickets/tests/test.sh
# Everything happens in throwaway folders. Prints each failure, and exits 1 if there was one.
set -uo pipefail

tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
swarm=$tests/../swarm.sh
rex_driver=$tests/../drivers/rex.sh
tmp=$(cd "$(mktemp -d)" && pwd -P)
export FAKE_TABS
failures=0

cleanup() {
  local pid
  for pid in $(cat "$tmp"/*/tabs/*/pid 2>/dev/null); do kill "$pid" 2>/dev/null; done
  rm -rf "$tmp"
}
trap cleanup EXIT

# --- fakes for the programs that swarm.sh and the Rex driver run

mkdir "$tmp/bin"
cat >"$tmp/bin/claude" <<'FAKE'
#!/bin/bash
echo "claude in $PWD"
echo "$1"
FAKE
cat >"$tmp/bin/sleep" <<'FAKE'
#!/bin/bash
exec /bin/sleep 0.1
FAKE
cat >"$tmp/bin/docker" <<'FAKE'
#!/bin/bash
exit 1
FAKE
# Logs its arguments, and answers from the files in $FAKE_REX.
cat >"$tmp/bin/rex" <<'FAKE'
#!/bin/bash
{ printf '[%s]' "$@"; echo; } >>"$FAKE_REX/log"
[ ! -e "$FAKE_REX/broken" ] || { echo "Error: rex is broken" >&2; exit 5; }
case "$1 $2" in
  "window new") cat "$FAKE_REX/new" ;;
  "session ls") cat "$FAKE_REX/sessions" ;;
  "window ls") cat "$FAKE_REX/windows-$4" ;;
  "capture -b") echo "text of $3" ;;
esac
FAKE
chmod +x "$tmp"/bin/*
PATH=$tmp/bin:$PATH

# --- helpers

test_case() {
  name=$1
  dir=$(mktemp -d "$tmp/XXXXXX")
  repo=$dir/repo
  FAKE_TABS=$dir/tabs
  export SWARM_DRIVER=$tests/fake-driver.sh
  mkdir "$FAKE_TABS"
  git init -q -b main "$repo"
  cd "$repo" || exit 1
  git config user.name test
  git config user.email test@example.com
  git commit -q --allow-empty -m first
}

bad() {
  failures=$((failures + 1))
  echo "FAIL: $name: $1"
  echo "  exit $code, output: $out"
}

# Runs a command, and keeps its output and exit code for the checks below.
run() { out=$("$@" 2>&1 </dev/null); code=$?; }
ok() { run "$@"; [ "$code" -eq 0 ] || bad "should work: $*"; }
refuses() { run "$@"; [ "$code" -ne 0 ] || bad "should fail: $*"; }
has() { [[ $out == *"$1"* ]] || bad "no '$1' in the output"; }
lacks() { [[ $out != *"$1"* ]] || bad "'$1' is in the output"; }
equals() { [ "$out" = "$1" ] || bad "the output isn't '$1'"; }
check() { "$@" || bad "not true: $*"; }

# open_ticket ID [OPTION...]
open_ticket() {
  local id=$1
  shift
  out=$(echo "Prompt of $id" | "$swarm" open --id "$id" --title "Title $id" --branch "feat/$id" "$@" 2>&1)
  code=$?
}

# Waits up to 10 seconds for text in a ticket's tab.
wait_for() {
  local id=$1 text=$2 i
  for ((i = 0; i < 100; i++)); do
    run "$swarm" read "$id"
    [[ $out != *"$text"* ]] || return 0
    /bin/sleep 0.1
  done
  bad "tab of $id never showed '$text'"
}

merge_ticket() { git merge -q --no-ff -m "merge $1" "feat/$1"; }

# --- swarm.sh

test_case "open starts the agent in its own worktree"
open_ticket 12
check [ "$code" -eq 0 ]
wait_for 12 "Prompt of 12"
has "claude in $repo/.claude/worktrees/swarm-12"
has "Done command: "
run cat "$FAKE_TABS/tab 1/title"
equals "swarm 12 Title 12"
run git -C .claude/worktrees/swarm-12 branch --show-current
equals "feat/12"

test_case "open refuses what it refused before"
open_ticket "../x"
has "not a usable ticket id"
open_ticket 12 --after 07
has "blocker 07 isn't in this swarm"
open_ticket 12 --after 12
has "can't wait for itself"
git branch feat/12
open_ticket 12
has "branch feat/12 already exists"
git branch -D feat/12 >/dev/null
mkdir -p .claude/worktrees/swarm-12
open_ticket 12
has "already has a worktree"
run ls "$FAKE_TABS"
equals ""

test_case "open fails with the driver's error and exit code"
touch "$FAKE_TABS/broken"
open_ticket 12
check [ "$code" -eq 7 ]
has "fake driver: broken"
rm "$FAKE_TABS/broken"
refuses "$swarm" read 12
has "no recorded tab"

test_case "a ticket waits for its blocker, and starts once that is done"
open_ticket 07
open_ticket 12 --after 07
wait_for 12 "waiting for ticket 07"
check [ ! -e .claude/worktrees/swarm-12 ]
wait_for 07 "Prompt of 07"
git -C .claude/worktrees/swarm-07 commit -q --allow-empty -m work
refuses "$swarm" done 07
has "isn't merged into main yet"
merge_ticket 07
ok "$swarm" done 07
has "Ticket 07 is done"
wait_for 12 "Prompt of 12"

test_case "list shows the recorded tickets whose tab is still open"
open_ticket 07
open_ticket 12
wait_for 07 "Prompt of 07"
wait_for 12 "Prompt of 12"
merge_ticket 07
"$swarm" done 07 >/dev/null
"$SWARM_DRIVER" open "swarm 99 of another repo" "$repo" -- true >/dev/null
ok "$swarm" list
has "swarm-12"
has "Done:
  07 "
has "Tabs:
  07  tab 1
  12  tab 2
Programs"
lacks "tab 3"
"$swarm" close 07
ok "$swarm" list
has "Tabs:
  12  tab 2
Programs"

test_case "list carries on when the driver can't check"
touch "$FAKE_TABS/broken"
ok "$swarm" list
has "tabs not checked"
has "Containers"

test_case "read, send and close use the ticket's own tab"
open_ticket 07
open_ticket 12
wait_for 07 "Prompt of 07"
wait_for 12 "Prompt of 12"
lacks "Prompt of 07"
ok "$swarm" send 12 "It's \"fine\" \$HOME  *"
run cat "$FAKE_TABS/tab 2/typed"
equals "It's \"fine\" \$HOME  *"
check [ ! -e "$FAKE_TABS/tab 1/typed" ]
ok "$swarm" close 12
run "$SWARM_DRIVER" list
equals "tab 1"
refuses "$swarm" read 12
refuses "$swarm" send 12 hello

test_case "read, send and close refuse a ticket without a record, and wrong arguments"
for command in read close; do
  refuses "$swarm" "$command" 12
  has "ticket 12 has no recorded tab"
  refuses "$swarm" "$command" ../12
  has "not a usable ticket id"
  refuses "$swarm" "$command"
  has "usage: "
done
refuses "$swarm" send 12 hello
has "ticket 12 has no recorded tab"
refuses "$swarm" send 12
has "usage: "
refuses "$swarm" send 12 two words
has "usage: "

test_case "opening a ticket again records the new tab"
open_ticket 07
open_ticket 12 --after 07
open_ticket 12 --after 07
ok "$swarm" send 12 hello
check [ -e "$FAKE_TABS/tab 3/typed" ]

test_case "forget deletes done marks and prompts, but a ticket in review keeps its tab"
open_ticket 07
open_ticket 12
wait_for 07 "Prompt of 07"
wait_for 12 "Prompt of 12"
merge_ticket 07
"$swarm" done 07 >/dev/null
ok "$swarm" forget
run git for-each-ref refs/swarm
equals ""
ok "$swarm" read 12
has "Prompt of 12"
open_ticket 13 --after 07
has "blocker 07 isn't in this swarm"
ok "$swarm" forget

# --- drivers/rex.sh

rex_case() {
  test_case "rex driver: $1"
  export FAKE_REX=$dir/rex
  mkdir "$FAKE_REX"
  : >"$FAKE_REX/log"
}
log() { run cat "$FAKE_REX/log"; }

rex_case "open makes a background tab and prints its ID"
echo '{"window_id": "window:w1", "block_ids": ["block:b1"], "revision": 4}' >"$FAKE_REX/new"
ok "$rex_driver" open "swarm 12 It's" /some/dir -- run.sh start 12 ""
equals "window:w1/block:b1"
log
equals "[window][new][swarm 12 It's][-c][/some/dir][--focus=false][--keep-open][--json][--][run.sh][start][12][]"

rex_case "open fails when Rex fails or gives no IDs"
echo '{"window_id": "window:w1", "block_ids": null}' >"$FAKE_REX/new"
refuses "$rex_driver" open title /some/dir -- true
touch "$FAKE_REX/broken"
refuses "$rex_driver" open title /some/dir -- true
equals "Error: rex is broken"
check [ "$code" -eq 5 ]

rex_case "list prints the tabs of every session, and each pane of a split tab"
printf 's1\ns2\ns3\n' >"$FAKE_REX/sessions"
echo '{"windows": [{"window_id": "window:w1", "layers": [{"blocks": [{"block_id": "block:b1"}, {"block_id": "block:b2"}]}]}]}' >"$FAKE_REX/windows-s1"
echo '{"windows": null}' >"$FAKE_REX/windows-s2"
echo '{"windows": [{"window_id": "window:w3", "layers": [{"blocks": [{"block_id": "block:b3"}]}, {"blocks": null}]}]}' >"$FAKE_REX/windows-s3"
ok "$rex_driver" list
equals "window:w1/block:b1
window:w1/block:b2
window:w3/block:b3"

rex_case "list fails when Rex fails"
echo s1 >"$FAKE_REX/sessions"
refuses "$rex_driver" list # no answer for session s1
touch "$FAKE_REX/broken"
refuses "$rex_driver" list

rex_case "read, send and close use the block or window ID"
ok "$rex_driver" read window:w1/block:b1
equals "text of block:b1"
ok "$rex_driver" send window:w1/block:b1 "--it's 1 line"
ok "$rex_driver" close window:w1/block:b1
log
equals "[capture][-b][block:b1][--trim]
[send][-b][block:b1][--][--it's 1 line]
[send-key][-b][block:b1][enter]
[window][close][window:w1]"

rex_case "read, send and close never reach Rex without a full tab ID"
for id in "" window:w1 block:b1 window:w1/ /block:b1; do
  refuses "$rex_driver" read "$id"
  refuses "$rex_driver" send "$id" hello
  refuses "$rex_driver" close "$id"
done
log
equals ""

rex_case "swarm.sh uses this driver when SWARM_DRIVER isn't set"
unset SWARM_DRIVER
echo '{"window_id": "window:w1", "block_ids": ["block:b1"]}' >"$FAKE_REX/new"
open_ticket 12
check [ "$code" -eq 0 ]
ok "$swarm" read 12
equals "text of block:b1"

if [ "$failures" -gt 0 ]; then
  echo "$failures failed"
  exit 1
fi
echo "All passed"
