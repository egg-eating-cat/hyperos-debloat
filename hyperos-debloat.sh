#!/bin/sh
# hyperos-debloat.sh — remove bloatware from a Xiaomi / Redmi / POCO phone
# running HyperOS, over USB with adb. No root, no Mi account, no bootloader unlock.
#
# Tested on: Redmi Note 13 Pro 4G ("emerald"), HyperOS 3, Android 16, global build.
# Plain POSIX sh: runs with sh, bash or zsh (macOS, Linux, Git Bash on Windows).
#
# Start with:   sh hyperos-debloat.sh --dry-run
# Help:         sh hyperos-debloat.sh --help
#
# License: MIT. Package ratings cross-checked against UAD-ng
# (https://github.com/Universal-Debloater-Alliance/universal-android-debloater-next-generation).

# If someone runs this with zsh, behave like sh (zsh does not split words the same way).
if [ -n "${ZSH_VERSION:-}" ]; then emulate sh; fi
# Git Bash on Windows rewrites arguments that start with "/" (like /sdcard/...)
# into Windows paths. This turns that off.
export MSYS_NO_PATHCONV=1
set -u
set -f            # no filename globbing: package names are plain words

TESTED_DEVICE="emerald"
TESTED_NAME="Redmi Note 13 Pro 4G"
HERE=$(cd "$(dirname "$0")" && pwd)
LISTS="$HERE/lists"
LOG="${HYPEROS_DEBLOAT_LOG:-$HOME/.hyperos-debloat/actions.log}"

DRY=0; YES=0; DO_GOOGLE=0; DO_FEATURES=0; DO_FREEZE=0; ASK_NEW=1
MODE=clean

usage() {
  cat <<'EOF'
Usage: sh hyperos-debloat.sh [options]

What it does by default (the "safe" tier):
  1. removes the auto-install list (android.autoinstalls.config.*) so the
     Play Store stops pushing games after setup;
  2. removes every package in lists/remove-safe.txt (ads, trackers, junk);
  3. deletes leftover /sdcard/Android/data folders of packages it removed;
  4. lists store apps that are in no list and asks, one by one, whether to
     delete them (default: no).

Options:
  --dry-run        Show what would happen. Changes NOTHING. Start here.
  --google         Also remove lists/remove-google.txt (YouTube, Drive, Gemini...)
  --features       Also remove lists/remove-features.txt (read it first!)
  --freeze         Also freeze lists/freeze.txt (apps Xiaomi will not let you remove)
  --all            Same as --google --features --freeze
  --no-prompt      Do not ask about unknown store apps (just list them)
  --yes            Do not ask "continue?" on a model this was not tested on
  --restore PKG..  Bring back the given packages, then stop
  --restore-all    Bring back everything this script ever removed or froze
                   (read from the log file), then stop
  -h, --help       This text

Log of every change, with the command to undo it:
  ~/.hyperos-debloat/actions.log   (or $HYPEROS_DEBLOAT_LOG)
EOF
}

say()  { printf '%s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# Run a command on the phone. "</dev/null" matters: without it, adb swallows
# the rest of any list we are reading in a loop. "tr" removes Windows-style
# line endings that adb adds.
sh_phone() { adb shell "$@" </dev/null 2>&1 | tr -d '\r'; }

# Every command that CHANGES the phone goes through here, so --dry-run is safe.
change() {
  if [ "$DRY" = 1 ]; then
    say "  [dry-run] would run: adb shell $*"
    return 0
  fi
  sh_phone "$@"
}

# Ask a yes/no question on the terminal. Default is "no".
ask() {
  if [ ! -r /dev/tty ]; then return 1; fi
  printf '%s [y/N] ' "$1" >/dev/tty
  read -r answer </dev/tty || return 1
  case "$answer" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}

# Print the package names in a list file (drop comments and blank lines).
read_list() {
  [ -f "$LISTS/$1" ] || die "missing list file: lists/$1"
  sed -e 's/#.*//' "$LISTS/$1" | awk 'NF { print $1 }'
}

in_text() { printf '%s\n' "$2" | grep -qxF "$1"; }   # is word $1 a line of $2?

log_action() {   # action package result restore-command
  [ "$DRY" = 1 ] && return 0
  mkdir -p "$(dirname "$LOG")"
  printf '%s | %s | %s | %s | undo: %s\n' "$(date '+%Y-%m-%d %H:%M')" "$1" "$2" "$3" "$4" >>"$LOG"
}

# Read the phone's app lists. If the list looks wrong (adb dropped, phone
# locked...), stop at once: later steps decide what to delete from this list.
refresh() {
  INSTALLED=$(sh_phone pm list packages --user 0 | sed -n 's/^package://p')
  DISABLED=$(sh_phone pm list packages -d --user 0 | sed -n 's/^package://p')
  count=$(printf '%s\n' "$INSTALLED" | grep -c .)
  if ! in_text android "$INSTALLED" || [ "$count" -lt 50 ]; then
    die "the phone's package list looks wrong ($count packages). Is the cable still connected? Stopping here."
  fi
}
is_installed() { sh_phone pm list packages --user 0 "$1" | grep -qxF "package:$1"; }

# ---------------------------------------------------------------- restore ---
restore_pkg() {
  p=$1
  if [ "$DRY" = 1 ]; then
    say "would restore $p"
    change cmd package install-existing --user 0 "$p"
    change pm enable --user 0 "$p"
    return
  fi
  out=$(change cmd package install-existing --user 0 "$p")
  case $out in
    *"installed for user"*) ;;
    *"doesn't exist"*|*NameNotFound*)
      say "cannot restore $p: it is not on the phone at all (it came from a store and was fully deleted). Reinstall it from the Play Store."
      return ;;
    *) warn "install-existing $p said: $(printf '%s' "$out" | head -1)" ;;
  esac
  out=$(change pm enable --user 0 "$p")
  case $out in
    *"new state: enabled"*) say "restored $p" ;;
    *) warn "pm enable $p said: $(printf '%s' "$out" | head -1)" ;;
  esac
  log_action restore "$p" "done" "n/a"
}

# ----------------------------------------------------------------- remove ---
freeze_pkg() {
  p=$1
  if in_text "$p" "$NEVER"; then warn "$p is in never-touch.txt; not freezing it."; return; fi
  if in_text "$p" "$DISABLED"; then return; fi
  if [ "$DRY" = 1 ]; then change pm disable-user --user 0 "$p"; FROZEN=$((FROZEN+1)); return; fi
  out=$(change pm disable-user --user 0 "$p")
  case $out in
    *disabled*) ;;
    *) warn "could not freeze $p: $(printf '%s' "$out" | head -1)"; FAILED=$((FAILED+1)); return ;;
  esac
  say "froze    $p"
  log_action freeze "$p" "$out" "adb shell pm enable --user 0 $p"
  FROZEN=$((FROZEN+1))
}

remove_pkg() {
  p=$1
  if in_text "$p" "$NEVER"; then warn "$p is in never-touch.txt; not removing it."; return; fi
  in_text "$p" "$INSTALLED" || return 0
  if [ "$DRY" = 1 ]; then
    say "would remove  $p"
    change pm uninstall "$p"
    say "  [dry-run] ...and if still there: adb shell pm uninstall --user 0 $p (or freeze it on Failure [-1000])"
    REMOVED=$((REMOVED+1)); return
  fi
  # Step 1: full uninstall, data included (no "-k"). For apps from a store
  # this deletes them completely. For a built-in app that the Play Store has
  # UPDATED, it deletes the update and leaves the factory copy.
  out=$(change pm uninstall "$p")
  case $out in
    Success*) is_installed "$p" && out="" ;;   # still there: it was an update of a built-in app
    *) out="" ;;                               # refused: it is a built-in app
  esac
  if [ -z "$out" ]; then
    # Step 2: built-in app. Remove it for user 0 (you). The factory copy
    # stays hidden in the system partition, so it can be restored later.
    out=$(change pm uninstall --user 0 "$p")
    case $out in
      Success*) ;;
      *-1000*) say "cannot remove $p ($out); freezing it instead"; freeze_pkg "$p"; return ;;
      *) warn "could not remove $p: $(printf '%s' "$out" | head -1)"; FAILED=$((FAILED+1)); return ;;
    esac
  fi
  say "removed  $p"
  log_action remove "$p" "$out" "adb shell cmd package install-existing --user 0 $p"
  REMOVED=$((REMOVED+1))
}

# ------------------------------------------------------------------ main ----
while [ $# -gt 0 ]; do
  case $1 in
    --dry-run)     DRY=1 ;;
    --google)      DO_GOOGLE=1 ;;
    --features)    DO_FEATURES=1 ;;
    --freeze)      DO_FREEZE=1 ;;
    --all)         DO_GOOGLE=1; DO_FEATURES=1; DO_FREEZE=1 ;;
    --no-prompt)   ASK_NEW=0 ;;
    --yes)         YES=1 ;;
    --restore)     MODE=restore; shift; break ;;
    --restore-all) MODE=restore-all ;;
    -h|--help)     usage; exit 0 ;;
    *)             usage; die "unknown option: $1" ;;
  esac
  shift
done

command -v adb >/dev/null 2>&1 || die "adb not found. Install it first (see README, 'Install adb')."

state=$(adb get-state 2>&1 | tr -d '\r')
case $state in
  device) ;;
  *"more than one"*) die "more than one phone/emulator is connected. Unplug the others, or set ANDROID_SERIAL." ;;
  *unauthorized*)    die "the phone has not allowed this computer yet. Unlock it and tap 'Allow' on the USB debugging prompt." ;;
  *) die "no phone found. Plug it in, unlock it, turn on USB debugging (see README) and allow this computer." ;;
esac

NEVER=$(read_list never-touch.txt)

if [ "$MODE" = restore ]; then
  [ $# -gt 0 ] || die "--restore needs at least one package name"
  for p in "$@"; do restore_pkg "$p"; done
  exit 0
fi
if [ "$MODE" = restore-all ]; then
  [ -f "$LOG" ] || die "no log file at $LOG; nothing to restore."
  for p in $(awk -F' [|] ' '$2=="remove" || $2=="freeze" { print $3 }' "$LOG" | sort -u); do
    restore_pkg "$p"
  done
  say "Done. Reboot the phone: adb reboot"
  exit 0
fi

[ "$DRY" = 1 ] && say "=== DRY RUN: nothing on the phone will change ==="

# Which phone is this?
device=$(sh_phone getprop ro.product.device)
model=$(sh_phone getprop ro.product.model)
brand=$(sh_phone getprop ro.product.brand)
osver=$(sh_phone getprop ro.mi.os.version.name)
android=$(sh_phone getprop ro.build.version.release)
say "Phone: $brand $model ($device), HyperOS ${osver:-unknown}, Android $android"
case $brand in
  [Xx]iaomi|[Rr]edmi|[Pp][Oo][Cc][Oo]) ;;
  *) warn "this does not look like a Xiaomi/Redmi/POCO phone ($brand)."
     [ "$DRY" = 1 ] || ask "Continue anyway?" || die "stopped." ;;
esac
if [ "$device" != "$TESTED_DEVICE" ]; then
  warn "these lists were tested only on the $TESTED_NAME ($TESTED_DEVICE)."
  warn "Most packages are shared across HyperOS phones, but run --dry-run first and read the output."
  if [ "$DRY" = 0 ] && [ "$YES" = 0 ]; then ask "Continue on $model ($device)?" || die "stopped."; fi
fi

refresh     # also stops here if the package list looks wrong
say "$count packages installed for the main user."

REMOVED=0; FROZEN=0; FAILED=0

say ""
say "--- 1. Auto-install list (stops Play Store pushing games and shopping apps) ---"
AUTO=$(printf '%s\n' "$INSTALLED" | grep '^android\.autoinstalls\.config\.' || true)
if [ -z "$AUTO" ]; then say "already gone."; fi
for p in $AUTO; do remove_pkg "$p"; done

TIERS="remove-safe.txt"
[ "$DO_GOOGLE" = 1 ]   && TIERS="$TIERS remove-google.txt"
[ "$DO_FEATURES" = 1 ] && TIERS="$TIERS remove-features.txt"
for t in $TIERS; do
  say ""
  say "--- 2. $t ---"
  before=$REMOVED
  for p in $(read_list "$t"); do remove_pkg "$p"; done
  [ "$REMOVED" = "$before" ] && say "nothing to do: all already gone."
done

if [ "$DO_FREEZE" = 1 ]; then
  say ""
  say "--- 3. freeze.txt ---"
  refresh
  before=$FROZEN
  for p in $(read_list freeze.txt); do
    in_text "$p" "$INSTALLED" && freeze_pkg "$p"
  done
  [ "$FROZEN" = "$before" ] && say "nothing to do: all already frozen or gone."
fi

say ""
say "--- 4. Leftover folders in /sdcard/Android/data ---"
refresh
LISTED=$( { for f in remove-safe.txt remove-google.txt remove-features.txt freeze.txt; do read_list "$f"; done; printf '%s\n' "$AUTO"; } | sort -u)
DATA=$(sh_phone ls /sdcard/Android/data)
left=0
for d in $DATA; do
  case $d in *[!A-Za-z0-9._]*|.*|"") continue ;; esac     # only plain package names
  in_text "$d" "$LISTED" || continue                     # only packages from our lists
  in_text "$d" "$INSTALLED" && continue                  # still installed: keep its data
  if [ "$DRY" = 1 ]; then
    say "would delete leftover folder Android/data/$d"
  else
    change rm -rf "/sdcard/Android/data/$d" >/dev/null
    say "deleted leftover folder Android/data/$d"
  fi
  left=$((left+1))
done
[ "$left" = 0 ] && say "none."
[ "$DRY" = 1 ] && say "(In a real run, the folders of the apps removed above are deleted here too.)"
if sh_phone ls -d /sdcard/MIUI | grep -qx /sdcard/MIUI; then
  say "There is a /sdcard/MIUI folder (old Xiaomi app data; it can hold call recordings or backups)."
  say "  Look first:  adb shell ls -R /sdcard/MIUI     Delete it yourself if you do not need it."
fi

say ""
say "--- 5. Store apps that are in no list ---"
KEEP=$(read_list keep.txt)
THIRD=$(sh_phone pm list packages -3 --user 0 | sed -n 's/^package://p' | sort)
new=0
for p in $THIRD; do
  in_text "$p" "$KEEP" && continue
  in_text "$p" "$LISTED" && continue
  in_text "$p" "$NEVER" && continue
  new=$((new+1))
  if [ "$DRY" = 1 ] || [ "$ASK_NEW" = 0 ]; then
    say "unknown store app: $p   (add it to lists/keep.txt to stop seeing it)"
    continue
  fi
  if ask "Unknown store app: $p  -- delete it?"; then
    out=$(change pm uninstall "$p")
    case $out in
      Success*) say "  removed $p"; log_action remove "$p" "$out" "reinstall from the Play Store"; REMOVED=$((REMOVED+1)) ;;
      *) warn "could not remove $p: $(printf '%s' "$out" | head -1)"; FAILED=$((FAILED+1)) ;;
    esac
  fi
done
[ "$new" = 0 ] && say "none."

say ""
if [ "$DRY" = 1 ]; then
  say "DRY RUN finished: $REMOVED would be removed, $FROZEN would be frozen. Nothing changed."
else
  say "Finished: $REMOVED removed, $FROZEN frozen, $FAILED failed."
  say "Log (with undo commands): $LOG"
  say "Now reboot and check the phone starts normally:  adb reboot"
fi
