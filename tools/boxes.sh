# Sourced by the test runners. A sandbox is a folder made by gd.sh, with p/ and appdata/ in it, and the id of its owner in pid.
# The owner deletes it when it ends. One whose owner was killed hard is deleted by the next run that starts.

# Deletes sandboxes, and nothing that does not look like one. Windows lets go of files a moment after a process ended, hence the retries.
drop_box() {
  local b w k
  for b in "$@"; do
    [ -n "$b" ] && [ -d "$b" ] || continue
    [ -d "$b/p" ] && [ -d "$b/appdata" ] || [[ "$(basename "$b")" == .dead_* ]] || continue
    w="$(cygpath -w "$(cd "$b" && pwd)")"
    case "$w" in [A-Za-z]:\\?*\\?*) ;; *) echo "boxes.sh: not deleting $w" >&2; continue ;; esac
    for k in 1 2 3 4 5; do
      # Every word by itself: quotes inside one long string reach cmd with a backslash, and it takes the path for a wrong one.
      # And it cuts names at commas and the like, so those go the slow way.
      case "$w" in *[!A-Za-z0-9_:.\\-]*) rm -rf "$b" ;; *) MSYS2_ARG_CONV_EXCL='*' cmd /c rd /s /q "$w" >/dev/null 2>&1 ;; esac
      [ -d "$b" ] || break
      sleep 1
    done
    [ ! -d "$b" ] || echo "boxes.sh: could not delete $w" >&2
  done
}

# claim_box <sandbox> <owner's process id>: takes it, and sweeps away what dead owners left next to it.
claim_box() {
  local base lock k o d dead=()
  base="$(dirname "$1")"; lock="$base/.claim"
  for k in $(seq 1 50); do mkdir "$lock" 2>/dev/null && break; [ "$k" -lt 50 ] || break; sleep 0.2; done
  mkdir -p "$1/p" "$1/appdata"; echo "$2" >"$1/pid"
  for o in "$base"/*/pid; do
    [ -f "$o" ] || continue; d="$(dirname "$o")"; k="$(cat "$o" 2>/dev/null)"
    [ -n "$k" ] && ! kill -0 "$k" 2>/dev/null && [ -d "$d/p" ] && mv "$d" "$base/.dead_$$_${#dead[@]}" 2>/dev/null && dead+=("$base/.dead_$$_${#dead[@]}")
  done
  rmdir "$lock" 2>/dev/null
  for d in "$base"/.dead_*; do [ -d "$d" ] && dead+=("$d"); done  # Also what a sweeper did not get to finish.
  [ ${#dead[@]} -eq 0 ] || drop_box "${dead[@]}"
}

# For tests of several steps that share sandboxes: keep_boxes <sandbox>... keeps them until the calling script ends.
keep_boxes() { export KEEP=$$; KEPT=("$@"); trap 'drop_box "${KEPT[@]}"' EXIT; trap 'exit 130' INT TERM HUP; }
