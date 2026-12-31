#!/bin/bash
# Opens the tabs of a swarm and starts each agent once its blockers are done.
#   open --id ID --title TITLE --branch BRANCH [--after ID,ID] < prompt
#   done ID     mark a merged ticket as done, which starts the ones waiting for it
#   list        show the swarm's worktrees, done marks, tabs, programs and containers
#   forget      delete all done marks
# A done mark is a local git ref, refs/swarm/done/ID. Git doesn't push it.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
fail() { echo "swarm: $*" >&2; exit 1; }

git_dir=$(git rev-parse --path-format=absolute --git-common-dir) || fail "not in a git repository"
repo=$(dirname "$git_dir")
state=$git_dir/swarm
worktrees=$repo/.claude/worktrees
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
  local id="" title="" branch="" after="" base blocker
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

  rex window new "swarm $id $title" -c "$repo" --focus=false --keep-open --json -- \
    "$here/swarm.sh" start "$id" "$branch" "$base" "$after"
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
  tabs || echo "  tabs not checked: rex failed"
  echo "Programs running in a worktree (pid, port, command, folder):"
  programs
  echo "Containers started from a worktree:"
  containers
}

# Swarm tabs in every Rex session, each with its session's name.
tabs() {
  local sessions session windows
  sessions=$(rex session ls -q) || return 1
  for session in $sessions; do
    windows=$(rex window ls -s "$session" --json) || return 1
    jq -r '(.label // .session_id) as $session | .windows[]? | select((.label // "") | startswith("swarm ")) |
      "  \(.label)  \(.window_id)  in session \($session)"' <<<"$windows" || return 1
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
  rm -rf "$state"
}

command=${1:-}
[ $# -eq 0 ] || shift
case $command in
  open) open_tab "$@" ;;
  start) start "$@" ;;
  done) [ $# -eq 1 ] || fail "usage: swarm.sh done ID"; mark_done "$1" ;;
  list) list ;;
  forget) forget ;;
  *) sed -n '2,7p' "${BASH_SOURCE[0]}"; exit 1 ;;
esac
