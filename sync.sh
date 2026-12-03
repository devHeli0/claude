#!/usr/bin/env bash
# claude-config sync: this repo (mirror) -> ~/.claude and %APPDATA%/rtk
#
#   ./sync.sh [apply] [--dry-run] [--force] [--prune]   apply mirror to live (default)
#   ./sync.sh status [--quiet] [--prune]       show drift; exit 1 if anything differs
#   ./sync.sh capture [PATH...]                list live edits, or copy the named ones back
#   ./sync.sh restore [TIMESTAMP]              list backups, or restore one
#
# Safety model: a state file records what was last applied. A live file that
# changed since then is never overwritten silently: apply stops and reports a
# conflict (use capture to keep the live edit, or --force to discard it).
# Files removed from the mirror stay live unless --prune is given.
# Every overwrite or delete is backed up first.
set -euo pipefail

if [ "${BASH_VERSINFO[0]}" -lt 4 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -lt 4 ]; }; then
  echo "error: sync.sh needs bash 4.4 or newer (this is $BASH_VERSION)" >&2; exit 2
fi

MIRROR="$(cd "$(dirname "$0")" && pwd)"
to_unix() { if command -v cygpath >/dev/null 2>&1; then cygpath -u "$1"; else printf '%s' "$1"; fi; }
CLAUDE_DIR="$(to_unix "${CLAUDE_CONFIG_DIR:-$HOME/.claude}")"
RTK_DIR="$(to_unix "${RTK_DIR:-${APPDATA:-$HOME/.config}/rtk}")"
STATE="$CLAUDE_DIR/.sync-state"
BACKUPS="$CLAUDE_DIR/.sync-backups"
LOCK="$CLAUDE_DIR/.sync-lock"
KEEP_BACKUPS=10

CLAUDE_ITEMS=(CLAUDE.md settings.json rules skills agents commands)
RTK_ITEMS=(config.toml filters.toml)

CMD=apply; DRY=0; FORCE=0; PRUNE=0; QUIET=0; ARGS=()
for a in "$@"; do
  case "$a" in
    apply|status|capture|restore) CMD="$a" ;;
    -n|--dry-run) DRY=1 ;;
    -f|--force)   FORCE=1 ;;
    -p|--prune)   PRUNE=1 ;;
    -q|--quiet)   QUIET=1 ;;
    -h|--help)    sed -n '2,13p' "$0"; exit 0 ;;
    -*) printf 'error: unknown option %s\n' "$a" >&2; exit 2 ;;
    *) ARGS+=("$a") ;;
  esac
done

say()  { [ "$QUIET" -eq 1 ] || printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 2; }

# ---------- helpers ----------
dest_of() { case "$1" in rtk/*) printf '%s/%s' "$RTK_DIR" "${1#rtk/}" ;; *) printf '%s/%s' "$CLAUDE_DIR" "$1" ;; esac; }
hash_of() { if [ -f "$1" ]; then sha256sum "$1" | cut -d' ' -f1; fi; }

list_keys() { # $1 = mirror|live -> one key (mirror-relative path) per line
  local base item
  if [ "$1" = mirror ]; then base="$MIRROR"; else base="$CLAUDE_DIR"; fi
  for item in "${CLAUDE_ITEMS[@]}"; do
    if [ -d "$base/$item" ]; then (cd "$base" && find "$item" -type f ! -name '*.sync-tmp')
    elif [ -f "$base/$item" ]; then echo "$item"; fi
  done
  for item in "${RTK_ITEMS[@]}"; do
    if [ "$1" = mirror ]; then [ -f "$MIRROR/rtk/$item" ] && echo "rtk/$item"
    else [ -f "$RTK_DIR/$item" ] && echo "rtk/$item"; fi
  done
  return 0
}

json_ok() {
  if command -v node >/dev/null 2>&1; then node -e 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))' "$1" 2>/dev/null
  elif command -v python >/dev/null 2>&1; then python -c 'import json,sys; json.load(open(sys.argv[1], encoding="utf-8"))' "$1" 2>/dev/null
  else warn "no node/python found, skipping JSON check of $1"; return 0; fi
}

lock() {
  mkdir -p "$CLAUDE_DIR"
  mkdir "$LOCK" 2>/dev/null || die "another sync is running (or a stale lock: remove $LOCK)"
  trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT
}

git_info() {
  [ "$QUIET" -eq 1 ] && return 0
  git -C "$MIRROR" rev-parse --git-dir >/dev/null 2>&1 || return 0
  [ -n "$(git -C "$MIRROR" status --porcelain)" ] && warn "mirror has uncommitted changes"
  local ab behind ahead
  ab="$(git -C "$MIRROR" rev-list --left-right --count '@{u}...HEAD' 2>/dev/null)" || return 0
  read -r behind ahead <<< "$ab"
  [ "$behind" -gt 0 ] && warn "mirror is $behind commit(s) behind upstream (as of last fetch): git pull"
  [ "$ahead" -gt 0 ] && warn "mirror has $ahead unpushed commit(s)"
  return 0
}

# ---------- planning ----------
declare -A S=()
load_state() {
  S=()
  [ -f "$STATE" ] || return 0
  local h k
  while read -r h k; do [ -n "$k" ] && S["$k"]="$h"; done < "$STATE"
  return 0
}

write_state() {
  local k tmp="$STATE.sync-tmp"
  : > "$tmp"
  for k in "${!S[@]}"; do
    if [ -f "$MIRROR/$k" ] || [ -f "$(dest_of "$k")" ]; then printf '%s %s\n' "${S[$k]}" "$k" >> "$tmp"; fi
  done
  sort -k2 -o "$tmp" "$tmp"
  mv -f "$tmp" "$STATE"
}

OPS=(); CONFLICTS=(); LOCAL_ONLY=(); KEPT=(); IN_SYNC=0
plan() {
  load_state
  OPS=(); CONFLICTS=(); LOCAL_ONLY=(); KEPT=(); IN_SYNC=0
  local k m l s
  while IFS= read -r k; do
    [ -z "$k" ] && continue
    m="$(hash_of "$MIRROR/$k")"; l="$(hash_of "$(dest_of "$k")")"; s="${S[$k]:-}"
    if [ -z "$m" ]; then                                   # not in mirror
      if [ -z "$s" ]; then [ -n "$l" ] && LOCAL_ONLY+=("$k")
      elif [ -z "$l" ]; then :                             # already gone
      elif [ "$PRUNE" -eq 0 ]; then KEPT+=("$k")
      elif [ "$l" = "$s" ]; then OPS+=("delete|$k")
      else CONFLICTS+=("$k|removed from mirror but edited live"); fi
    elif [ "$m" = "$l" ]; then IN_SYNC=$((IN_SYNC + 1))
    elif [ -z "$l" ]; then OPS+=("create|$k")
    elif [ -n "$s" ] && [ "$l" = "$s" ]; then OPS+=("update|$k")
    elif [ -n "$s" ] && [ "$m" = "$s" ]; then CONFLICTS+=("$k|edited live since last sync (keep it: ./sync.sh capture $k)")
    elif [ -z "$s" ]; then CONFLICTS+=("$k|differs, no sync history to tell which side is newer")
    else CONFLICTS+=("$k|changed in both mirror and live"); fi
  done < <({ list_keys mirror; list_keys live; for k in "${!S[@]}"; do echo "$k"; done; } | sort -u)
}

report() {
  local o c k
  for o in "${OPS[@]}"; do say "  ${o%%|*}	${o#*|}"; done
  for c in "${CONFLICTS[@]}"; do k="${c%%|*}"; printf '  CONFLICT	%s: %s\n' "$k" "${c#*|}"; done
  for k in "${LOCAL_ONLY[@]}"; do say "  live-only	$k (not in mirror, left alone)"; done
  for k in "${KEPT[@]}"; do say "  kept	$k (removed from mirror; --prune deletes it)"; done
  local drift=$(( ${#OPS[@]} + ${#CONFLICTS[@]} ))
  if [ "$drift" -eq 0 ]; then say "In sync: $IN_SYNC file(s)."
  else printf 'Drift: %d pending, %d conflict(s), %d in sync.\n' "${#OPS[@]}" "${#CONFLICTS[@]}" "$IN_SYNC"; fi
}

backup_file() { # $1 dir, $2 key
  local src; src="$(dest_of "$2")"
  [ -f "$src" ] || return 0
  mkdir -p "$1/$(dirname "$2")" && cp -p "$src" "$1/$2"
}

rotate_backups() {
  [ -d "$BACKUPS" ] || return 0
  ls -1 "$BACKUPS" | sort | head -n "-$KEEP_BACKUPS" | while read -r d; do rm -rf "${BACKUPS:?}/$d"; done
}

# ---------- commands ----------
cmd_status() {
  git_info; plan; report
  [ $(( ${#OPS[@]} + ${#CONFLICTS[@]} )) -eq 0 ]
}

cmd_apply() {
  local use_rtk=0
  grep -q 'rtk hook claude' "$MIRROR/settings.json" 2>/dev/null && use_rtk=1
  if [ "$use_rtk" -eq 1 ] && [ "$DRY" -eq 0 ] && ! command -v rtk >/dev/null; then
    die "install rtk first (https://github.com/rtk-ai/rtk), or remove the hooks block from settings.json"
  fi
  lock; git_info; plan; report
  local c k o op

  if [ "${#CONFLICTS[@]}" -gt 0 ]; then
    [ "$FORCE" -eq 1 ] || die "stopped, nothing changed. Resolve the conflicts above, or rerun with --force (live versions are backed up first)."
    for c in "${CONFLICTS[@]}"; do
      k="${c%%|*}"
      if [ -f "$MIRROR/$k" ]; then OPS+=("update|$k"); else OPS+=("delete|$k"); fi
    done
  fi
  if [ "$DRY" -eq 1 ]; then say "(dry run: nothing changed)"; return 0; fi

  while IFS= read -r k; do
    case "$k" in *.json) json_ok "$MIRROR/$k" || die "$k in the mirror is not valid JSON, nothing changed" ;; esac
  done < <(list_keys mirror)

  if [ "${#OPS[@]}" -gt 0 ]; then
    local ts dir i=1; ts="$(date +%Y%m%d-%H%M%S)"; dir="$BACKUPS/$ts"
    while [ -e "$dir" ]; do i=$((i + 1)); dir="$BACKUPS/$ts-$i"; done
    mkdir -p "$dir"
    [ -f "$STATE" ] && cp -p "$STATE" "$dir/.sync-state"
    for o in "${OPS[@]}"; do op="${o%%|*}"; k="${o#*|}"; [ "$op" = create ] || backup_file "$dir" "$k"; done

    local dest
    for o in "${OPS[@]}"; do
      op="${o%%|*}"; k="${o#*|}"; dest="$(dest_of "$k")"
      if [ "$op" = delete ]; then rm -f "$dest"; unset 'S[$k]'
      else
        mkdir -p "$(dirname "$dest")"
        cp "$MIRROR/$k" "$dest.sync-tmp" && mv -f "$dest.sync-tmp" "$dest"   # atomic replace
      fi
    done
    rotate_backups
    say "Applied ${#OPS[@]} change(s). Backup: $dir"
  fi

  # record what is now applied
  while IFS= read -r k; do [ -n "$k" ] && S["$k"]="$(hash_of "$MIRROR/$k")"; done < <(list_keys mirror)
  write_state

  if [ "${#OPS[@]}" -gt 0 ]; then
    if [ "$use_rtk" -eq 1 ]; then rtk init -g --auto-patch >/dev/null; fi   # regenerates RTK.md; hook stays as is
    plan                                  # verify nothing was rewritten after apply
    if [ $(( ${#OPS[@]} + ${#CONFLICTS[@]} )) -gt 0 ]; then
      warn "live files changed after apply (probably rtk init):"; report
      warn "if that change should be kept, run ./sync.sh capture PATH and commit it"
    fi
  fi
  say "synced"
}

cmd_capture() {
  local c k a hit n; local -a found=() picked=()
  if [ "${#ARGS[@]}" -gt 0 ]; then lock; fi
  plan
  for c in "${CONFLICTS[@]}" "${LOCAL_ONLY[@]}"; do
    k="${c%%|*}"
    if [ -f "$(dest_of "$k")" ]; then found+=("$k"); fi
  done

  if [ "${#ARGS[@]}" -eq 0 ]; then   # list only: live files may be private, so nothing is copied unnamed
    if [ "${#found[@]}" -eq 0 ]; then say "Nothing to capture."; return 0; fi
    say "Can be captured (nothing copied yet):"
    for k in "${found[@]}"; do say "  $k"; done
    say "Copy with: ./sync.sh capture PATH...   (a file or a folder)"
    return 0
  fi

  # check every name before copying anything
  for a in "${ARGS[@]}"; do
    a="${a%/}"; hit=0
    for k in "${found[@]}"; do
      case "$k" in "$a"|"$a"/*) picked+=("$k"); hit=1 ;; esac
    done
    [ "$hit" -eq 1 ] || die "nothing to capture at $a, nothing copied (run ./sync.sh capture to list candidates)"
  done
  for k in "${picked[@]}"; do
    if [ -f "$MIRROR/$k" ] && [ -n "$(git -C "$MIRROR" status --porcelain -- "$k" 2>/dev/null)" ]; then
      die "$k has uncommitted changes in the mirror, nothing copied (commit or discard them first)"
    fi
  done

  n=0
  for k in "${picked[@]}"; do
    mkdir -p "$MIRROR/$(dirname "$k")"
    cp "$(dest_of "$k")" "$MIRROR/$k"
    S["$k"]="$(hash_of "$MIRROR/$k")"
    say "  captured	$k"; n=$((n + 1))
  done
  write_state
  say "Captured $n file(s). Review with git diff before committing:"
  git -C "$MIRROR" status --short 2>/dev/null || true
}

cmd_restore() {
  local ts="${ARGS[0]:-}"
  if [ -z "$ts" ]; then
    if [ -d "$BACKUPS" ] && [ -n "$(ls -A "$BACKUPS")" ]; then ls -1 "$BACKUPS" | sort -r; else say "No backups."; fi
    return 0
  fi
  local dir="$BACKUPS/$ts" f k dest
  [ -d "$dir" ] || die "no backup named $ts (run ./sync.sh restore to list them)"
  lock
  while IFS= read -r f; do
    k="${f#./}"; dest="$(dest_of "$k")"
    mkdir -p "$(dirname "$dest")"; cp -p "$dir/$k" "$dest"; say "  restored	$k"
  done < <(cd "$dir" && find . -type f ! -name .sync-state)
  [ -f "$dir/.sync-state" ] && cp -p "$dir/.sync-state" "$STATE"
  say "Restored backup $ts. Files that apply created are not removed. Check with ./sync.sh status."
}

"cmd_$CMD"
