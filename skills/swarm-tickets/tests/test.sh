#!/bin/bash
# Tests swarm.sh and rex-check.sh with a fake driver, and drivers/rex.sh with a fake rex. Needs git and jq, but not Rex.
#   skills/swarm-tickets/tests/test.sh
# Everything happens in throwaway folders. Prints each failure, and exits 1 if there was one.
set -uo pipefail

tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
swarm=$tests/../swarm.sh
rex_driver=$tests/../drivers/rex.sh
tmp=$(cd "$(mktemp -d)" && pwd -P)
export FAKE_TABS
failures=0
cases=0
programs=()

cleanup() {
  local pid
  for pid in $(cat "$tmp"/*/tabs/*/pid 2>/dev/null) ${programs[@]+"${programs[@]}"}; do kill "$pid" 2>/dev/null; done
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
path=$tmp/bin:$PATH
PATH=$path

# --- helpers

test_case() {
  name=$1
  cases=$((cases + 1))
  PATH=$path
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

# open_titled ID TITLE [OPTION...]
open_titled() {
  local id=$1 title=$2
  shift 2
  out=$(echo "Prompt of $id" | "$swarm" open --id "$id" --title "$title" --branch "feat/$id" "$@" 2>&1)
  code=$?
}

# named TITLE FOLDER: ticket 12 with this title gets this worktree, and its tab shows the full title.
named() {
  test_case "the title '$1' gives the folder '$2'"
  open_titled 12 "$1"
  check [ "$code" -eq 0 ]
  wait_for 12 "claude in $repo/.claude/worktrees/$2
"
  run cat "$FAKE_TABS/tab 1/title"
  equals "12 $1"
}

# From here to the next test_case, osascript fails like on a system that doesn't have it.
without_osascript() {
  mkdir "$dir/bin"
  printf '#!/bin/bash\nexit 127\n' >"$dir/bin/osascript"
  chmod +x "$dir/bin/osascript"
  PATH=$dir/bin:$path
}

nothing_created() {
  check [ ! -e "$repo/.git/swarm" ]
  check [ ! -e "$repo/.claude" ]
  check [ -z "$(ls "$FAKE_TABS")" ]
}

# Starts a program in a folder, until the end of the tests.
run_in() { (cd "$1" && exec /bin/sleep 60) & programs+=($!); disown; }

# Waits up to 10 seconds for text in a ticket's tab. for text in a ticket's tab.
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
has "claude in $repo/.claude/worktrees/12-title-12"
has "Worktree: $repo/.claude/worktrees/12-title-12"
has "Done command: "
run cat "$FAKE_TABS/tab 1/title"
equals "12 Title 12"
run git -C .claude/worktrees/12-title-12 branch --show-current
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
mkdir -p .claude/worktrees/12-title-12
open_ticket 12
has ".claude/worktrees/12-title-12 already exists"
run ls "$FAKE_TABS"
equals ""

named "Dismiss failed" 12-dismiss-failed
named "  It's 2 \"odd\" \$HOME \\ things? " 12-it-s-2-odd-home-things
named "!!!" 12
if [ -x /usr/bin/osascript ]; then
  named "Fix café login" 12-fix-cafe-login
  named "Отклонить загрузку" 12-otklonit-zagruzku
  named "-l \"é\" \$(x)" 12-l-e-x

  test_case "open asks for --latin-title when letters are left over"
  open_titled 12 "የአማርኛ"
  check [ "$code" -ne 0 ]
  has "--latin-title"
  nothing_created
else
  echo "Not tested: titles that aren't in English, because there is no osascript"
fi

test_case "without osascript, open asks for --latin-title"
without_osascript
open_titled 12 "Fix café login"
check [ "$code" -ne 0 ]
has "--latin-title"
nothing_created
open_titled 12 "Fix café login" --latin-title "Fix café"
check [ "$code" -ne 0 ]
has "--latin-title"
nothing_created
open_titled 12 "Fix café login" --latin-title "Fix cafe login"
wait_for 12 "claude in $repo/.claude/worktrees/12-fix-cafe-login"
run cat "$FAKE_TABS/tab 1/title"
equals "12 Fix café login"

test_case "without osascript, an English title is fine"
without_osascript
open_titled 12 "Dismiss failed"
wait_for 12 "claude in $repo/.claude/worktrees/12-dismiss-failed"

test_case "open refuses a folder that another ticket's record has"
open_ticket 07
open_titled 12 "Dismiss failed" --after 07
open_titled 12-dismiss "Failed" --after 07
check [ "$code" -ne 0 ]
has "12-dismiss-failed belongs to ticket 12"

test_case "the worktree is in the record before the tab opens"
cat >"$dir/driver" <<'DRIVER'
#!/bin/bash
cat .git/swarm/12.record >"$FAKE_TABS/record" 2>&1
echo "tab 1"
DRIVER
chmod +x "$dir/driver"
SWARM_DRIVER=$dir/driver
open_ticket 12
run cat "$FAKE_TABS/record"
has "worktree=.claude/worktrees/12-title-12"
lacks "tab="
run cat .git/swarm/12.record
has "tab=tab 1"

test_case "an unknown command prints this script's own help, also when run by a relative path"
git worktree add -q "$dir/tree" -b tree
cp "$swarm" "$dir/tree/swarm.sh"
cd "$dir/tree" || exit 1
refuses ./swarm.sh bogus
has "prepare ID"
has "SWARM_DRIVER."
lacks "set -euo"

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
check [ ! -e .claude/worktrees/12-title-12 ]
wait_for 07 "Prompt of 07"
git -C .claude/worktrees/07-title-07 commit -q --allow-empty -m work
refuses "$swarm" "done" 07
has "isn't merged into main yet"
merge_ticket 07
ok "$swarm" "done" 07
has "Ticket 07 is done"
wait_for 12 "Prompt of 12"

test_case "list shows the recorded tickets whose tab is still open"
open_ticket 07
open_ticket 12
wait_for 07 "Prompt of 07"
wait_for 12 "Prompt of 12"
merge_ticket 07
"$swarm" "done" 07 >/dev/null
"$SWARM_DRIVER" open "99 of another repo" "$repo" -- true >/dev/null
ok "$swarm" list
has "$repo/.claude/worktrees/12-title-12 "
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

test_case "list shows only what belongs to this repo's recorded worktrees"
open_ticket 07
open_titled 12 "Dismiss"
wait_for 07 "Prompt of 07"
wait_for 12 "Prompt of 12"
git worktree add -q -b other .claude/worktrees/12-dismiss-failed
git worktree add -q -b old .claude/worktrees/swarm-13
mkdir .claude/worktrees/12-dismiss/src
for folder in 12-dismiss/src 12-dismiss-failed swarm-13; do run_in ".claude/worktrees/$folder"; done
cat >"$dir/docker" <<'DOCKER'
#!/bin/bash
[ "$1" = info ] && exit
w=$PWD/.claude/worktrees
printf 'compose\tUp\t%s\t\n' "$w/12-dismiss/src"
printf 'mounted\tUp\t\t%s\n' "volume,/host_mnt$w/07-title-07,other"
printf 'foreign\tUp\t%s\t%s\n' "$w/12-dismiss-failed" "$w/swarm-13"
DOCKER
chmod +x "$dir/docker"
mkdir "$dir/bin" && mv "$dir/docker" "$dir/bin/docker"
PATH=$dir/bin:$path
/bin/sleep 0.5
ok "$swarm" list
has "$repo/.claude/worktrees/12-dismiss "
has "/bin/sleep 60  $repo/.claude/worktrees/12-dismiss/src"
has "compose  Up"
has "mounted  Up"
lacks "12-dismiss-failed"
lacks "swarm-13"
lacks "foreign"

test_case "swarms in two repos don't see each other"
open_ticket 07
first=$repo
git init -q -b main "$dir/second"
cd "$dir/second" || exit 1
git -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m first
repo=$dir/second
open_ticket 08
wait_for 08 "Prompt of 08"
ok "$swarm" list
has "08  tab 2"
lacks "tab 1"
lacks "$first/"
cd "$first" || exit 1
ok "$swarm" list
has "07  tab 1"
lacks "tab 2"

test_case "a record from an older version, with only a tab, crashes nothing"
mkdir -p .git/swarm
echo "tab=old tab" >.git/swarm/12.record
echo "prompt" >.git/swarm/12.md
git worktree add -q -b old .claude/worktrees/swarm-12
ok "$swarm" list
has "12  worktree not recorded"
refuses "$swarm" "done" 12
has "git update-ref refs/swarm/done/12 main"
refuses "$swarm" read 12
has "no tab 'old tab'"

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

test_case "prepare makes the worktree, and launch runs claude in it"
# This driver's tab runs nothing, so the steps can be run by hand.
# shellcheck disable=SC2016 # the driver expands these when it runs
printf '#!/bin/bash\necho "$@" >"$FAKE_TABS/args"\necho "tab 1"\n' >"$dir/driver"
chmod +x "$dir/driver"
SWARM_DRIVER=$dir/driver
open_ticket 12
run cat "$FAKE_TABS/args"
[[ $out == *"/swarm.sh start 12" ]] || bad "the tab doesn't run just 'start 12'"
run cat .git/swarm/12.record
equals "worktree=.claude/worktrees/12-title-12
branch=feat/12
base=main
after=
tab=tab 1"
refuses "$swarm" launch 12
has "ticket 12 has no worktree"
lacks "claude in"
ok "$swarm" prepare 12
lacks "claude in"
run git -C .claude/worktrees/12-title-12 branch --show-current
equals "feat/12"
ok "$swarm" launch 12
equals "claude in $repo/.claude/worktrees/12-title-12
$(cat .git/swarm/12.md)"
git worktree remove .claude/worktrees/12-title-12
git branch -q -D feat/12
ok "$swarm" start 12
has "claude in $repo/.claude/worktrees/12-title-12
$(cat .git/swarm/12.md)"

test_case "prepare waits for every blocker in the record"
printf '#!/bin/bash\necho "tab 1"\n' >"$dir/driver"
chmod +x "$dir/driver"
SWARM_DRIVER=$dir/driver
mkdir .git/swarm
touch .git/swarm/07.md .git/swarm/08.md
open_ticket 12 --after 07,08
git update-ref refs/swarm/done/07 main
"$swarm" prepare 12 >"$dir/output" 2>&1 &
prepared=$!
/bin/sleep 1
run cat "$dir/output"
equals "Ticket 12 is waiting for ticket 08 to be approved and merged. Ctrl-C stops waiting."
check [ ! -e .claude/worktrees ]
git update-ref refs/swarm/done/08 main
check wait "$prepared"
check [ -d .claude/worktrees/12-title-12 ]

test_case "prepare, launch and start refuse a ticket they can't run, and wrong arguments"
mkdir .git/swarm
echo "tab=tab 1" >.git/swarm/13.record
echo "prompt" >.git/swarm/13.md
for command in prepare launch start; do
  refuses "$swarm" "$command" 12
  has "ticket 12 isn't open"
  refuses "$swarm" "$command" 13
  has "an older version opened ticket 13"
  refuses "$swarm" "$command" ../12
  has "not a usable ticket id"
  refuses "$swarm" "$command" 12 feat/12
  has "usage: "
done
check [ ! -e .claude ]

test_case "send refuses a line break"
open_ticket 12
wait_for 12 "Prompt of 12"
for text in $'one\ntwo' $'one\rtwo' $'one\n'; do
  refuses "$swarm" send 12 "$text"
  has "line break"
done
check [ ! -e "$FAKE_TABS/tab 1/typed" ]

test_case "open refuses a ticket that is still waiting, until its tab is closed"
open_ticket 07
open_ticket 12 --after 07
cp -R .git/swarm "$dir/before"
open_titled 12 "Another title" --after 07
check [ "$code" -ne 0 ]
has "ticket 12 still has its tab"
ok diff -r "$dir/before" .git/swarm
touch "$FAKE_TABS/broken"
open_ticket 12 --after 07
check [ "$code" -ne 0 ]
has "can't check"
rm "$FAKE_TABS/broken"
ok diff -r "$dir/before" .git/swarm
check [ ! -e "$FAKE_TABS/tab 3" ]
ok "$swarm" close 12
open_titled 12 "Another title" --after 07
check [ "$code" -eq 0 ]
ok "$swarm" send 12 hello
check [ -e "$FAKE_TABS/tab 3/typed" ]
run cat .git/swarm/12.record
has "12-another-title"
lacks "12-title-12"

test_case "open refuses a ticket whose worktree is left, also under another title and branch"
open_ticket 12
wait_for 12 "Prompt of 12"
"$swarm" close 12
git update-ref refs/swarm/done/12 main
cp -R .git/swarm "$dir/before"
open_titled 12 "Another title" --branch feat/other
check [ "$code" -ne 0 ]
has "ticket 12 still has .claude/worktrees/12-title-12"
ok diff -r "$dir/before" .git/swarm
ok git rev-parse --verify refs/swarm/done/12

for after in "" 07; do
  test_case "a tab that opens although open failed does nothing (blockers: '$after')"
  git update-ref refs/swarm/done/07 main
  mkdir .git/swarm
  touch .git/swarm/07.md "$FAKE_TABS/open-late"
  open_ticket 12 --after "$after"
  check [ "$code" -eq 7 ]
  has "timed out"
  check [ ! -e .git/swarm/12.md ]
  check [ ! -e .git/swarm/12.record ]
  /bin/sleep 0.5
  run cat "$FAKE_TABS/tab 1/output"
  has "ticket 12 isn't open"
  lacks "claude in"
  check [ ! -e .claude/worktrees ]
  run git branch --list "feat/*"
  equals ""
  rm "$FAKE_TABS/open-late"
  open_ticket 12 --after "$after"
  wait_for 12 "Prompt of 12"
done

for file in md record; do
  test_case "a waiting tab stops if its $file file is gone when the blocker is done"
  open_ticket 07
  open_ticket 12 --after 07
  wait_for 12 "waiting for ticket 07"
  rm ".git/swarm/12.$file"
  git update-ref refs/swarm/done/07 main
  for ((i = 0; i < 50; i++)); do
    run cat "$FAKE_TABS/tab 2/output"
    [[ $out != *"isn't open"* ]] || break
    /bin/sleep 0.1
  done
  has "ticket 12 isn't open"
  lacks "claude in"
  run git branch --list feat/12
  equals ""
done

test_case "forget refuses while a tab or worktree is left, and names the tickets"
open_ticket 07
open_ticket 12 --after 07
open_ticket 13
wait_for 07 "Prompt of 07"
wait_for 13 "Prompt of 13"
"$swarm" close 13
git worktree remove .claude/worktrees/13-title-13
"$swarm" close 07
git update-ref refs/swarm/done/13 main
cp -R .git/swarm "$dir/before"
refuses "$swarm" forget
has "ticket 07 still has .claude/worktrees/07-title-07"
has "ticket 12 still has its tab"
lacks "13"
git worktree remove .claude/worktrees/07-title-07
"$swarm" close 12
touch "$FAKE_TABS/broken"
refuses "$swarm" forget
has "can't check"
ok diff -r "$dir/before" .git/swarm
ok git rev-parse --verify refs/swarm/done/13
rm "$FAKE_TABS/broken"
ok "$swarm" forget
run git for-each-ref refs/swarm
equals ""
check [ ! -e .git/swarm ]
ok "$swarm" forget

test_case "open and forget with a record from an older version, with only a tab"
mkdir .git/swarm
"$SWARM_DRIVER" open "swarm 12" "$repo" -- /bin/sleep 60 >/dev/null
echo "tab=tab 1" >.git/swarm/12.record
echo "prompt" >.git/swarm/12.md
open_ticket 12
has "ticket 12 still has its tab"
refuses "$swarm" forget
has "ticket 12 still has its tab"
"$swarm" close 12
open_ticket 12
check [ "$code" -eq 0 ]
wait_for 12 "Prompt of 12"
"$swarm" close 12
git worktree remove .claude/worktrees/12-title-12
echo "tab=tab 1" >.git/swarm/12.record
ok "$swarm" forget
check [ ! -e .git/swarm ]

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

# --- rex-check.sh

# check_case NAME: a test case inside a repo made by rex-check.sh setup
check_case() {
  test_case "$1"
  git config --global user.name >/dev/null || export GIT_AUTHOR_NAME=test GIT_COMMITTER_NAME=test
  git config --global user.email >/dev/null || export GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_EMAIL=t@example.com
  repo="$dir/a check"
  ok "$tests/rex-check.sh" setup "$repo"
  cd "$repo" || exit 1
}

check_case "rex-check setup creates a clean repo whose tests pass, and refuses a folder that exists"
has "/alex-berk:swarm-tickets 01 02 03"
ok ./test.sh
run git status --porcelain
equals ""
run ls tickets
equals "01-subtract.md
02-multiply.md
03-subtract-three.md"
refuses "$tests/rex-check.sh" setup "$repo"
run git log --oneline
check [ "$(wc -l <<<"$out")" -eq 1 ]

check_case "rex-check verify names everything that a swarm leaves, and passes after teardown"
open_ticket 01
wait_for 01 "Prompt of 01"
run_in .claude/worktrees/01-title-01
"$swarm" "done" 01 >/dev/null
/bin/sleep 0.5
refuses "$tests/rex-check.sh" verify "$repo"
has "Left over: tabs
  01  tab 1"
has "$repo/.claude/worktrees/01-title-01 "
has "Left over: branches
  feat/01"
has "Left over: done marks
  01"
has "  .git/swarm/01.record"
has "/bin/sleep 60  $repo/.claude/worktrees/01-title-01"
touch "$FAKE_TABS/broken"
refuses "$tests/rex-check.sh" verify "$repo"
has "Not checked: tabs"
rm "$FAKE_TABS/broken"
"$swarm" close 01
git worktree remove .claude/worktrees/01-title-01
git branch -q -d feat/01
"$swarm" forget
refuses "$tests/rex-check.sh" verify "$repo"
has "Left over: programs" # found although its worktree and record are gone
lacks "Left over: tabs"
lacks "Left over: worktrees"
lacks "Left over: branches"
lacks "Left over: done marks"
lacks ".git/swarm"
kill "${programs[${#programs[@]}-1]}"
/bin/sleep 0.5
ok "$tests/rex-check.sh" verify "$repo"
has "Nothing is left over."

check_case "rex-check verify fails when one thing is left"
git branch left
refuses "$tests/rex-check.sh" verify "$repo"
has "  left"
git branch -q -D left
git update-ref refs/swarm/done/01 HEAD
refuses "$tests/rex-check.sh" verify "$repo"
has "Left over: done marks"
git update-ref -d refs/swarm/done/01
git worktree add -q --detach .claude/worktrees/01-x
refuses "$tests/rex-check.sh" verify "$repo"
has "Left over: worktrees"
git worktree remove .claude/worktrees/01-x
mkdir .git/swarm
refuses "$tests/rex-check.sh" verify "$repo"
has "  .git/swarm"
rmdir .git/swarm
echo 'exit 1' >tests/broken.sh
refuses "$tests/rex-check.sh" verify "$repo"
has "The repo's tests fail"
rm tests/broken.sh
ok "$tests/rex-check.sh" verify "$repo"

check_case "rex-check verify names containers from a worktree"
mkdir "$dir/bin"
cat >"$dir/bin/docker" <<'DOCKER'
#!/bin/bash
[ "$1" = info ] && exit
w=$PWD/.claude/worktrees
printf 'compose\tUp\t%s\t\n' "$w/01-x"
printf 'mounted\tUp\t\t%s\n' "volume,/host_mnt$w/02-x"
printf 'foreign\tUp\t%s\t%s\n' /elsewhere/.claude/worktrees/01-x "$PWD"
DOCKER
chmod +x "$dir/bin/docker"
PATH=$dir/bin:$path
refuses "$tests/rex-check.sh" verify "$repo"
has "Left over: containers
  compose  Up
  mounted  Up"
lacks "foreign"

if [ "$failures" -gt 0 ]; then
  echo "$failures failed"
  exit 1
fi
echo "All passed: $cases test cases"
