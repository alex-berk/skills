#!/bin/bash
# Opens the tabs of a swarm and starts each agent once its blockers are done.
#   open --id ID --title TITLE --branch BRANCH [--after ID,ID] < prompt
#   done ID     mark a merged ticket as done, which starts the ones waiting for it
#   list        show the swarm's worktrees, done marks, tabs, programs and containers
#   read ID     print the recent text of the ticket's tab
#   send ID TEXT  type the text into the ticket's tab and press Return
#   close ID    close the ticket's tab, which ends its agent's session
#   forget      delete all done marks and prompts. The records of the tabs stay.
# A done mark is a local git ref, refs/swarm/done/ID. Git doesn't push it.
# A ticket's record is .git/swarm/ID.record. It holds the ID of its tab.
# The tabs are controlled by drivers/rex.sh, or by the script whose full path is in SWARM_DRIVER.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
fail() { echo "swarm: $*" >&2; exit 1; }

git_dir=$(git rev-parse --path-format=absolute --git-common-dir) || fail "not in a git repository"
repo=$(dirname "$git_dir")
state=$git_dir/swarm
worktrees=$repo/.claude/worktrees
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

open_tab() {
  local id="" title="" branch="" after="" base blocker tab
  while [ $# -gt 0 ]; do
    [ $# -ge 2 ] || fail "$1 needs a value"
    case $1 in
      --id) id=$2 ;;
      --title) title=$2 ;;
      --branch) branch=$2 ;;
      --after) after=$2 ;;
      *) fail "unknown option $1" ;;
    esac
    shift 2
  done
  check_id "$id"
  [ -n "$title" ] || fail "--title is missing"
  git check-ref-format --branch "$branch" >/dev/null || fail "not a branch name: '$branch'"
  ! git show-ref -q --verify "refs/heads/$branch" || fail "branch $branch already exists"
  [ ! -e "$worktrees/swarm-$id" ] || fail "ticket $id already has a worktree"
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
Worktree: $worktrees/swarm-$id
Branch: $branch
Base: $base
Main folder: $repo
Done command: $here/swarm.sh done $id

TEXT
    cat
  } >"$state/$id.md"

  tab=$("$driver" open "swarm $id $title" "$repo" -- "$here/swarm.sh" start "$id" "$branch" "$base" "$after")
  echo "tab=$tab" >"$state/$id.record"
  echo "Ticket $id is open in its own tab."
}

# The tab ID in a ticket's record.
tab_of() {
  check_id "$1"
  [ -e "$state/$1.record" ] || fail "ticket $1 has no recorded tab"
  sed -n 's/^tab=//p' "$state/$1.record"
}

# Runs inside the ticket's tab.
start() {
  local id=$1 branch=$2 base=$3 after=$4 blocker
  for blocker in ${after//,/ }; do
    is_done "$blocker" ||
      echo "Ticket $id is waiting for ticket $blocker to be approved and merged. Ctrl-C stops waiting."
    until is_done "$blocker"; do sleep 15; done
  done
  if [[ $base == origin/* ]]; then git fetch origin; fi
  git worktree add --no-track -b "$branch" "$worktrees/swarm-$id" "$base"
  cd "$worktrees/swarm-$id"
  exec claude "$(cat "$state/$id.md")"
}

mark_done() {
  local id=$1 base tip
  check_id "$id"
  [ -d "$worktrees/swarm-$id" ] || fail "ticket $id has no worktree"
  base=$(base_branch)
  if [[ $base == origin/* ]]; then git fetch -q origin; fi
  tip=$(git -C "$worktrees/swarm-$id" rev-parse HEAD)
  [ "$tip" != "$(git merge-base "$tip" "$base")" ] &&
    fail "ticket $id isn't merged into $base yet, or was squashed. After a squash merge, run: git update-ref refs/swarm/done/$id $base"
  git update-ref "refs/swarm/done/$id" "$tip"
  echo "Ticket $id is done. Tickets waiting for it start within 15 seconds."
}

list() {
  echo "Worktrees:"
  git worktree list | grep '/swarm-' || echo "  none"
  echo "Done:"
  git for-each-ref --format='  %(refname:lstrip=3) %(objectname:short)' refs/swarm/done
  echo "Tabs:"
  tabs || echo "  tabs not checked: the driver failed"
  echo "Programs running in a worktree (pid, port, command, folder):"
  programs
  echo "Containers started from a worktree:"
  containers
}

# The recorded tickets whose tab is still open.
tabs() {
  local open_tabs record id tab
  open_tabs=$("$driver" list) || return 1
  for record in "$state"/*.record; do
    [ -e "$record" ] || continue
    id=$(basename "$record" .record)
    tab=$(tab_of "$id")
    if grep -qxF -- "$tab" <<<"$open_tabs"; then echo "  $id  $tab"; fi
  done
}

# Agents, dev servers, watchers and shells, found by the folder they run in.
programs() {
  local pid dir ports
  { lsof -a -u "$(id -u)" -d cwd -Fpn 2>/dev/null || true; } |
    awk -v root="$worktrees/swarm-" '/^p/ {pid = substr($0, 2)} /^n/ && index($0, root) == 2 {print pid, substr($0, 2)}' |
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
    awk -F'\t' -v root="$worktrees/swarm-" 'index($3, root) == 1 || index($4, root) {print "  " $1 "  " $2 "  " $3}'
}

forget() {
  git for-each-ref --format='delete %(refname)' refs/swarm/done | git update-ref --stdin
  rm -f "$state"/*.md
}

command=${1:-}
[ $# -eq 0 ] || shift
case $command in
  open) open_tab "$@" ;;
  start) start "$@" ;;
  done) [ $# -eq 1 ] || fail "usage: swarm.sh done ID"; mark_done "$1" ;;
  list) list ;;
  read) [ $# -eq 1 ] || fail "usage: swarm.sh read ID"; tab=$(tab_of "$1"); "$driver" read "$tab" ;;
  send) [ $# -eq 2 ] || fail "usage: swarm.sh send ID TEXT"; tab=$(tab_of "$1"); "$driver" send "$tab" "$2" ;;
  close) [ $# -eq 1 ] || fail "usage: swarm.sh close ID"; tab=$(tab_of "$1"); "$driver" close "$tab" ;;
  forget) forget ;;
  *) sed -n '2,12p' "${BASH_SOURCE[0]}"; exit 1 ;;
esac
