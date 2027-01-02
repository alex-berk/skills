#!/bin/bash
# Opens the tabs of a swarm and starts each agent once its blockers are done.
#   open --id ID --title TITLE --branch BRANCH [--after ID,ID] [--latin-title TITLE] < prompt
#               --latin-title: the title in English letters, for the folder name. open says when it needs it.
#               Refuses while the ticket still has a tab or worktree.
#   start ID    prepare, then launch. This is what the ticket's tab runs.
#   prepare ID  wait for the ticket's blockers, then create its worktree
#   launch ID   run claude with the ticket's prompt in its worktree
#   done ID     mark a merged ticket as done, which starts the ones waiting for it
#   list        show the swarm's worktrees, done marks, tabs, programs and containers
#   read ID     print the recent text of the ticket's tab
#   send ID TEXT  type the text, on one line, into the ticket's tab and press Return
#   close ID    close the ticket's tab, which ends its agent's session
#   forget      delete all done marks, prompts and records. Refuses while a ticket still has a tab or worktree.
# A done mark is a local git ref, refs/swarm/done/ID. Git doesn't push it.
# A ticket's worktree is .claude/worktrees/ID-TITLE, with the title in lowercase English letters and hyphens.
# A ticket's record is .git/swarm/ID.record. It holds its worktree, branch, base, blockers and tab ID.
# The tabs are controlled by drivers/rex.sh, or by the script whose full path is in SWARM_DRIVER.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
fail() { echo "swarm: $*" >&2; exit 1; }

git_dir=$(git rev-parse --path-format=absolute --git-common-dir) || fail "not in a git repository"
repo=$(dirname "$git_dir")
state=$git_dir/swarm
worktrees=.claude/worktrees # in $repo
driver=${SWARM_DRIVER:-$here/drivers/rex.sh}
cd "$repo"

check_id() { [[ $1 =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || fail "not a usable ticket id: '$1'"; }

is_done() { git rev-parse -q --verify "refs/swarm/done/$1" >/dev/null; }

# origin's default branch, or without a remote the branch of the main folder
base_branch() {
  if git remote get-url origin >/dev/null 2>&1; then
    git symbolic-ref -q --short refs/remotes/origin/HEAD ||
      fail "origin's default branch is unknown. Run: git remote set-head origin --auto"
  else
    git symbolic-ref -q --short HEAD || fail "the main folder isn't on a branch"
  fi
}

# field ID NAME: a value from the ticket's record. Empty if the record or the value isn't there.
field() {
  check_id "$1"
  [ ! -e "$state/$1.record" ] || sed -n "s/^$2=//p" "$state/$1.record"
}

recorded_ids() {
  local record
  for record in "$state"/*.record; do
    [ ! -e "$record" ] || basename "$record" .record
  done
}

# has_open_tab ID OPEN_TABS
has_open_tab() {
  local tab
  tab=$(field "$1" tab)
  [ -n "$tab" ] && grep -qxF -- "$tab" <<<"$2"
}

# left_of ID OPEN_TABS: what still exists of a recorded ticket. Empty if nothing does.
left_of() {
  local left="" worktree
  if has_open_tab "$1" "$2"; then left="its tab"; fi
  worktree=$(field "$1" worktree)
  if [ -n "$worktree" ] && [ -e "$worktree" ]; then left+="${left:+ and }$worktree"; fi
  echo "$left"
}

has_non_ascii() { [ -n "$(printf %s "$1" | LC_ALL=C tr -d '\000-\177')" ]; }

# Fails without macOS's osascript, and when letters are left that it can't write in English ones.
transliterate() {
  # shellcheck disable=SC2016 # $ is JavaScript's here, so the shell must not expand it
  osascript -l JavaScript -e 'function run(argv) {
    const text = $(argv[0]).stringByApplyingTransformReverse("Any-Latin; Latin-ASCII; Lower", false).js
    if (/[^\x00-\x7f]/u.test(text.replace(/\P{L}/gu, ""))) throw new Error("letters are left over")
    return text
  }' -- "$1" 2>/dev/null
}

# worktree_path ID TITLE LATIN_TITLE
worktree_path() {
  local id=$1 title=$2 latin=$3
  if [ -n "$latin" ]; then
    ! has_non_ascii "$latin" || fail "--latin-title still has non-English letters: '$latin'"
  elif has_non_ascii "$title"; then
    latin=$(transliterate "$title") ||
      fail "can't write '$title' in English letters here. Run open again with --latin-title 'TITLE IN ENGLISH LETTERS'"
  else
    latin=$title
  fi
  # shellcheck disable=SC2018,SC2019 # only English letters are wanted here
  latin=$(printf %s "$latin" | LC_ALL=C tr 'A-Z' 'a-z' | LC_ALL=C tr -cs 'a-z0-9' '-' | sed 's/^-//; s/-$//')
  echo "$worktrees/$id${latin:+-$latin}"
}

open_tab() {
  local id="" title="" branch="" after="" latin="" base blocker other worktree tab open_tabs left code
  while [ $# -gt 0 ]; do
    [ $# -ge 2 ] || fail "$1 needs a value"
    case $1 in
      --id) id=$2 ;;
      --title) title=$2 ;;
      --branch) branch=$2 ;;
      --after) after=$2 ;;
      --latin-title) latin=$2 ;;
      *) fail "unknown option $1" ;;
    esac
    shift 2
  done
  check_id "$id"
  [ -n "$title" ] || fail "--title is missing"
  git check-ref-format --branch "$branch" >/dev/null || fail "not a branch name: '$branch'"
  if [ -e "$state/$id.record" ]; then
    open_tabs=$("$driver" list) || fail "can't check whether ticket $id still has a tab, so nothing was changed"
    left=$(left_of "$id" "$open_tabs")
    [ -z "$left" ] ||
      fail "ticket $id still has $left. If it is only waiting, close its tab before you open it again. Otherwise tear it down first."
  fi
  ! git show-ref -q --verify "refs/heads/$branch" || fail "branch $branch already exists"
  worktree=$(worktree_path "$id" "$title" "$latin")
  [ ! -e "$worktree" ] || fail "the folder $worktree already exists"
  for other in $(recorded_ids); do
    [ "$other" = "$id" ] || [ "$(field "$other" worktree)" != "$worktree" ] ||
      fail "the folder $worktree belongs to ticket $other"
  done
  for blocker in ${after//,/ }; do
    check_id "$blocker"
    [ "$blocker" != "$id" ] || fail "ticket $id can't wait for itself"
    [ -e "$state/$blocker.md" ] || fail "blocker $blocker isn't in this swarm. Open it first."
  done
  base=$(base_branch)

  mkdir -p "$state" "$git_dir/info"
  grep -qxF '/.claude/worktrees/' "$git_dir/info/exclude" 2>/dev/null ||
    echo '/.claude/worktrees/' >>"$git_dir/info/exclude"
  git update-ref -d "refs/swarm/done/$id" # left over from an earlier swarm
  {
    cat <<TEXT
Build ticket $id as part of a swarm. First read $here/agent.md and follow it.

Id: $id
Worktree: $repo/$worktree
Branch: $branch
Base: $base
Main folder: $repo
Done command: $here/swarm.sh done $id

TEXT
    cat
  } >"$state/$id.md"

  printf '%s\n' "worktree=$worktree" "branch=$branch" "base=$base" "after=$after" >"$state/$id.record"
  tab=$("$driver" open "$id $title" "$repo" -- "$here/swarm.sh" start "$id") || {
    code=$?
    rm -f "$state/$id.md" "$state/$id.record" # a tab that opened anyway stops without them
    exit "$code"
  }
  echo "tab=$tab" >>"$state/$id.record"
  echo "Ticket $id is open in its own tab."
}

# The tab ID in a ticket's record.
tab_of() {
  local tab
  tab=$(field "$1" tab)
  [ -n "$tab" ] || fail "ticket $1 has no recorded tab"
  echo "$tab"
}

# For prepare and launch. The tab can open although the driver reported a failure. open then deletes both files.
check_files() {
  check_id "$1"
  [ -e "$state/$1.md" ] && [ -e "$state/$1.record" ] ||
    fail "ticket $1 isn't open: its prompt or record is gone, so nothing was started. Close this tab and open the ticket again."
}

prepare() {
  local id=$1 worktree branch base blocker
  check_files "$id"
  # open adds the tab ID once the driver has succeeded. Before that, it can still fail.
  until [ -n "$(field "$id" tab)" ]; do
    sleep 1
    check_files "$id"
  done
  worktree=$(field "$id" worktree)
  branch=$(field "$id" branch)
  base=$(field "$id" base)
  [ -n "$worktree" ] && [ -n "$branch" ] && [ -n "$base" ] ||
    fail "an older version opened ticket $id, so its branch isn't known. Close its tab and open it again."
  for blocker in $(field "$id" after | tr , ' '); do
    is_done "$blocker" ||
      echo "Ticket $id is waiting for ticket $blocker to be approved and merged. Ctrl-C stops waiting."
    until is_done "$blocker"; do sleep 15; done
  done
  if [[ $base == origin/* ]]; then git fetch origin; fi
  check_files "$id"
  git worktree add --no-track -b "$branch" "$worktree" "$base"
}

launch() {
  local id=$1 worktree
  check_files "$id"
  worktree=$(field "$id" worktree)
  [ -n "$worktree" ] || fail "an older version opened ticket $id, so its worktree isn't known"
  [ -d "$worktree" ] || fail "ticket $id has no worktree. Run prepare first."
  cd "$worktree"
  exec claude "$(cat "$state/$id.md")"
}

mark_done() {
  local id=$1 base tip worktree
  worktree=$(field "$id" worktree)
  base=$(base_branch)
  [ -n "$worktree" ] ||
    fail "ticket $id has no recorded worktree. If it is merged into $base, run: git update-ref refs/swarm/done/$id $base"
  [ -d "$worktree" ] || fail "ticket $id has no worktree"
  if [[ $base == origin/* ]]; then git fetch -q origin; fi
  tip=$(git -C "$worktree" rev-parse HEAD)
  [ "$tip" != "$(git merge-base "$tip" "$base")" ] &&
    fail "ticket $id isn't merged into $base yet, or was squashed. After a squash merge, run: git update-ref refs/swarm/done/$id $base"
  git update-ref "refs/swarm/done/$id" "$tip"
  echo "Ticket $id is done. Tickets waiting for it start within 15 seconds."
}

list() {
  local found
  echo "Worktrees:"
  found=$(list_worktrees)
  echo "${found:-  none}"
  echo "Done:"
  git for-each-ref --format='  %(refname:lstrip=3) %(objectname:short)' refs/swarm/done
  echo "Tabs:"
  tabs || echo "  tabs not checked: the driver failed"
  echo "Programs running in a worktree (pid, port, command, folder):"
  programs
  echo "Containers started from a worktree:"
  containers
}

# The recorded worktrees. A ticket that is still waiting has none yet.
list_worktrees() {
  local all id worktree
  all=$(git worktree list)
  for id in $(recorded_ids); do
    worktree=$(field "$id" worktree)
    if [ -z "$worktree" ]; then
      echo "  $id  worktree not recorded, because an older version opened it. See: git worktree list"
    else
      # The space after the path keeps 12-dismiss from matching 12-dismiss-failed.
      grep -F -- "$repo/$worktree " <<<"$all" || true
    fi
  done
}

# The recorded tickets whose tab is still open.
tabs() {
  local open_tabs id
  open_tabs=$("$driver" list) || return 1
  for id in $(recorded_ids); do
    if has_open_tab "$id" "$open_tabs"; then echo "  $id  $(field "$id" tab)"; fi
  done
}

# swarm_awk PROGRAM [OPTION...]: runs awk with a function in_swarm(path), which is true inside a recorded worktree.
# It matches whole folder names, so 12-dismiss isn't 12-dismiss-failed. The worktree's path needn't be at the start,
# because Docker can put /host_mnt before it.
swarm_awk() {
  local program=$1 id worktree roots=""
  shift
  for id in $(recorded_ids); do
    worktree=$(field "$id" worktree)
    [ -z "$worktree" ] || roots+=$repo/$worktree$'\n'
  done
  ROOTS=$roots awk "$@" '
    BEGIN {count = split(ENVIRON["ROOTS"], roots, "\n")}
    function in_swarm(path,  i) {
      for (i = 1; i <= count; i++) if (roots[i] != "" && index(path "/", roots[i] "/")) return 1
      return 0
    }'"$program"
}

# Agents, dev servers, watchers and shells, found by the folder they run in.
programs() {
  local pid dir ports
  { lsof -a -u "$(id -u)" -d cwd -Fpn 2>/dev/null || true; } |
    swarm_awk '/^p/ {pid = substr($0, 2)} /^n/ && in_swarm(substr($0, 2)) {print pid, substr($0, 2)}' |
    while read -r pid dir; do
      ports=$({ lsof -a -p "$pid" -iTCP -sTCP:LISTEN -P -Fn 2>/dev/null || true; } | sed -n 's/^n.*:/:/p' | sort -u | paste -sd, -)
      echo "  $pid  ${ports:--}  $(ps -o command= -p "$pid" | head -1 | cut -c1-80)  $dir"
    done
}

containers() {
  if ! docker info >/dev/null 2>&1; then
    echo "  not checked: Docker isn't running"
    return
  fi
  docker ps -a --format '{{.Names}}\t{{.Status}}\t{{.Label "com.docker.compose.project.working_dir"}}\t{{.Mounts}}' --no-trunc |
    swarm_awk '{gsub(",", "/,", $4)} in_swarm($3) || in_swarm($4) {print "  " $1 "  " $2 "  " $3}' -F'\t'
}

# Types one line into the ticket's tab. A line break could submit the first part early.
send() {
  local tab
  [[ $2 != *[$'\n\r']* ]] || fail "the text has a line break. Put it on one line."
  tab=$(tab_of "$1")
  "$driver" send "$tab" "$2"
}

forget() {
  local open_tabs id left all=""
  open_tabs=$("$driver" list) || fail "can't check which tabs are open, so nothing was deleted"
  for id in $(recorded_ids); do
    left=$(left_of "$id" "$open_tabs")
    [ -z "$left" ] || all+=$'\n'"  ticket $id still has $left"
  done
  [ -z "$all" ] || fail "nothing was deleted, because these tickets aren't torn down:$all"
  git for-each-ref --format='delete %(refname)' refs/swarm/done | git update-ref --stdin
  rm -f "$state"/*.md "$state"/*.record
  rmdir "$state" 2>/dev/null || true # gone already, or something else is in it
}

command=${1:-}
[ $# -eq 0 ] || shift
case $command in
  open) open_tab "$@" ;;
  start) [ $# -eq 1 ] || fail "usage: swarm.sh start ID"; prepare "$1"; launch "$1" ;;
  prepare) [ $# -eq 1 ] || fail "usage: swarm.sh prepare ID"; prepare "$1" ;;
  launch) [ $# -eq 1 ] || fail "usage: swarm.sh launch ID"; launch "$1" ;;
  done) [ $# -eq 1 ] || fail "usage: swarm.sh done ID"; mark_done "$1" ;;
  list) list ;;
  read) [ $# -eq 1 ] || fail "usage: swarm.sh read ID"; tab=$(tab_of "$1"); "$driver" read "$tab" ;;
  send) [ $# -eq 2 ] || fail "usage: swarm.sh send ID TEXT"; send "$@" ;;
  close) [ $# -eq 1 ] || fail "usage: swarm.sh close ID"; tab=$(tab_of "$1"); "$driver" close "$tab" ;;
  forget) forget ;;
  *) sed -n '2,18p' "$here/swarm.sh"; exit 1 ;;
esac
# tmp
