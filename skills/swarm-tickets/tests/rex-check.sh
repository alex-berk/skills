#!/bin/bash
# Prepares and checks a run of the skill in real Rex. You start the swarm and approve its tickets yourself.
#   setup DIR   create a throwaway repo with three tickets in DIR, and print the next steps
#   verify DIR  after the swarm: name everything left over and run the repo's tests. Changes nothing.
# verify exits 1 if something is left or fails. It can't find a tab whose record is already deleted.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
fail() { echo "rex-check: $*" >&2; exit 1; }

# ticket ID NAME TITLE BLOCKERS < text
ticket() {
  { printf '# %s\n\nStatus: ready-for-agent\n\nBlocked by: %s\n\n' "$3" "$4"; cat; } >"tickets/$1-$2.md"
}

setup() {
  local dir plugin
  mkdir "$1" || fail "setup needs a folder that doesn't exist yet"
  cd "$1"
  dir=$(pwd -P)
  plugin=$(cd "$here/../../.." && pwd -P)
  git init -q -b main
  mkdir tests tickets

  cat >test.sh <<'TEXT'
#!/bin/bash
# Runs every test in tests/.
set -eu
cd "$(dirname "$0")"
for test in tests/*.sh; do /bin/bash "$test"; done
echo "All passed"
TEXT
  cat >add.sh <<'TEXT'
#!/bin/bash
# Prints the sum of two numbers.
echo $(($1 + $2))
TEXT
  cat >tests/add.sh <<'TEXT'
[ "$(./add.sh 2 3)" = 5 ] || { echo "add.sh is wrong"; exit 1; }
TEXT
  chmod +x test.sh add.sh

  cat >CLAUDE.md <<'TEXT'
# Throwaway repo for a test swarm

- Tickets are in `tickets/NN-*.md`. `Status:` is `ready-for-agent` or `resolved`. `Blocked by:` names other tickets.
- To mark a ticket finished, change its status to `resolved`.
- Check: `./test.sh`. It runs every script in `tests/`, so a new test is a new file there.
- There is no remote.
TEXT
  ticket 01 subtract "Subtract two numbers" nothing <<'TEXT'
Add `subtract.sh A B`, which prints A minus B, and a test for it. Follow `add.sh`.
TEXT
  ticket 02 multiply "Multiply two numbers" nothing <<'TEXT'
Add `multiply.sh A B`, which prints A times B, and a test for it. Follow `add.sh`.
TEXT
  ticket 03 subtract-three "Вычесть три числа" 01 <<'TEXT'
Add `subtract-three.sh A B C`, which prints A minus B minus C, and a test for it. It calls `subtract.sh` twice.
TEXT

  git add .
  git commit -q -m "Start with add.sh and three tickets"

  cat <<TEXT
The repo is ready: $dir

1. In a Rex tab, start Claude with the skill from this worktree:
     cd $(printf %q "$dir") && claude --plugin-dir $(printf %q "$plugin")
   Then type: /alex-berk:swarm-tickets 01 02 03
   Watch for: the tabs open in the background, in the same Rex session. 01 and 02 start, and 03 waits for 01.
2. Approve 01 in its own tab.
   Watch for: 03 starts within 15 seconds after 01 is merged, in the folder 03-vycest-tri-cisla.
3. In the Lead, ask for a change to 02, in words that span two lines. Then approve 02 in the Lead.
   Watch for: the change and the approval each arrive in the tab of 02 as one message.
4. Approve 03 in the Lead.
   Watch for: each ticket's tab, worktree and branch go away after its approval, without a teardown command.
5. When the Lead says that everything is torn down, run:
     $(printf '%q verify %q' "$here/rex-check.sh" "$dir")
TEXT
}

# report WHAT LINES: names what is left. Does nothing if LINES is empty.
report() {
  [ -n "$2" ] || return 0
  echo "Left over: $1"
  echo "  ${2//$'\n'/$'\n'  }"
  failed=1
}

# The recorded tabs that are still open.
open_tabs() {
  local all record tab
  all=$("${SWARM_DRIVER:-$here/../drivers/rex.sh}" list) || return 1
  for record in .git/swarm/*.record; do
    tab=$(sed -n 's/^tab=//p' "$record")
    if [ -n "$tab" ] && grep -qxF -- "$tab" <<<"$all"; then echo "$(basename "$record" .record)  $tab"; fi
  done
}

# Programs that run in a worktree, also in one that is already deleted.
programs() {
  local pid folder
  { lsof -a -u "$(id -u)" -d cwd -Fpn 2>/dev/null || true; } |
    ROOT=$1 awk '/^p/ {pid = substr($0, 2)} /^n/ && index($0, "n" ENVIRON["ROOT"]) == 1 {print pid, substr($0, 2)}' |
    while read -r pid folder; do
      echo "$pid  $(ps -o command= -p "$pid" | head -1 | cut -c1-80)  $folder"
    done
}

# Containers with a worktree as their compose folder or mount. Docker can put /host_mnt before the path.
containers() {
  docker ps -a --no-trunc --format '{{.Names}}\t{{.Status}}\t{{.Label "com.docker.compose.project.working_dir"}}\t{{.Mounts}}' |
    ROOT=$1 awk -F'\t' 'index($3 "/", ENVIRON["ROOT"]) || index($4, ENVIRON["ROOT"]) {print $1 "  " $2}'
}

verify() {
  local dir root found
  failed=0
  cd "$1" || fail "no folder $1"
  [ -d .git ] || fail "$1 isn't the main folder of a git repo"
  dir=$(pwd -P)
  root=$dir/.claude/worktrees/

  if compgen -G '.git/swarm/*.record' >/dev/null; then
    if found=$(open_tabs); then
      report "tabs" "$found"
    else
      echo "Not checked: tabs, because the driver failed"
      failed=1
    fi
  fi
  found=$(git worktree list | tail -n +2)
  report "worktrees" "$found"
  found=$(ls -A "$root" 2>/dev/null || true)
  report "folders in .claude/worktrees" "$found"
  found=$(git for-each-ref --format='%(refname:short)' refs/heads | grep -vx main || true)
  report "branches" "$found"
  found=$(git for-each-ref --format='%(refname:lstrip=3)' refs/swarm/done)
  report "done marks" "$found"
  if [ -e .git/swarm ]; then report "records and prompts" "$(find .git/swarm)"; fi
  found=$(programs "$root")
  report "programs" "$found"
  if docker info >/dev/null 2>&1; then
    found=$(containers "$root")
    report "containers" "$found"
  else
    echo "Not checked: containers, because Docker isn't running"
  fi

  if found=$(./test.sh 2>&1); then
    echo "The repo's tests pass."
  else
    echo "The repo's tests fail:"
    echo "$found"
    failed=1
  fi
  [ "$failed" -eq 0 ] || fail "something is left over or failed"
  echo "Nothing is left over."
}

[ $# -eq 2 ] || { sed -n '2,5p' "${BASH_SOURCE[0]}"; exit 1; }
case $1 in
  setup) setup "$2" ;;
  verify) verify "$2" ;;
  *) sed -n '2,5p' "${BASH_SOURCE[0]}"; exit 1 ;;
esac
