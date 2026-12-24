# Shared helpers for scripts/*. Sourced, not run. Bash 3.2 compatible (macOS /bin/bash).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME=BartendersDeal
SCHEME=BartendersDeal
BUNDLE_ID=com.hugodelahousse.BartendersDeal
PROJECT="$ROOT/$APP_NAME.xcodeproj"
DERIVED="$ROOT/DerivedData"   # per worktree, gitignored
ARTIFACTS="$ROOT/artifacts"   # per worktree, gitignored
# Pinned simulator: snapshot references are only valid for this device + runtime.
DEFAULT_DEVICE="${BD_DEVICE:-iPhone 17 Pro}"
SIM_RUNTIME="${BD_RUNTIME:-com.apple.CoreSimulator.SimRuntime.iOS-27-2}"
SHARED_CACHE="$HOME/Library/Caches/bartenders-deal"   # machine-wide locks
# Simulator locale: snapshots format numbers and units, so every clone is pinned to this.
SIM_LOCALE="en_US"; SIM_LANGUAGE="en-US"
# Packages tested with `swift test` on macOS (pure logic). Missing ones are skipped.
SWIFT_TEST_PACKAGES="RecipeKit CatalogKit CocktailPlates"

# Route ids registered in Routes.all (one `Route("id")` per line there).
list_routes() {
  sed -n -E 's/^ *Route\("([^"]+)".*/\1/p' "$ROOT/Packages/AppFeatures/Sources/AppFeatures/Routes.swift"
}

die() { echo "error: $*" >&2; exit 1; }
info() { echo "▸ $*" >&2; }

# ---- timing ---------------------------------------------------------------------------------
now() { perl -MTime::HiRes=time -e 'printf "%.3f", time'; }
_T0="$(now)"; _TL="$_T0"; _LAPS=""
lap() { # lap <label> [note]: record time since the previous lap
  local t; t="$(now)"
  _LAPS="${_LAPS}$1 $(awk -v a="$_TL" -v b="$t" 'BEGIN{printf "%.1fs", b-a}')${2:+ ($2)} · "
  _TL="$t"
}
report() { echo "⏱  ${_LAPS}total $(awk -v a="$_T0" -v b="$(now)" 'BEGIN{printf "%.1fs", b-a}')"; }

# ---- locks (shlock reclaims locks whose owner pid died) ---------------------------------------
_LOCKS=""
lock() {
  local file="$1" waited=""
  mkdir -p "$(dirname "$file")"
  until shlock -f "$file" -p $$ 2>/dev/null; do
    [ -n "$waited" ] || info "waiting for $(basename "$file") (another script holds it)"
    waited=1; sleep 0.2
  done
  _LOCKS="$_LOCKS $file"
}
unlock() { rm -f "$1"; _LOCKS="${_LOCKS/ $1/}"; }
_release_locks() { local f; for f in $_LOCKS; do rm -f "$f"; done; }
trap _release_locks EXIT

# ---- simulators -----------------------------------------------------------------------------
# Every worktree gets its own clone named bd/<branch>/<device>, cloned from a pre-booted template
# (bd-template/<device>/<runtime>) so boots are fast. Commands always target the UDID.
branch_key() {
  local b
  b="$(git -C "$ROOT" symbolic-ref --short -q HEAD || basename "$ROOT")"
  printf '%s' "$b" | tr -c 'A-Za-z0-9._-' '-'
}
# iPhone Duo has a runtime build of its own; every other device uses SIM_RUNTIME.
use_runtime_for() { case "$1" in "iPhone Duo") SIM_RUNTIME="${BD_DUO_RUNTIME:-com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4}" ;; esac; }
sim_name() { echo "bd/$(branch_key)/${1:-$DEFAULT_DEVICE}"; }
template_name() { echo "bd-template/$1/${SIM_RUNTIME##*.}"; }

sim_lookup() { # <exact name> -> "UDID State" (empty if none)
  xcrun simctl list devices | awk -v n="    $1 (" \
    'index($0, n) == 1 { split(substr($0, length(n) + 1), a, /[()]/); print a[1], a[3]; exit }'
}

_ensure_template() { # <device> -> template UDID on stdout. Caller holds sim.lock.
  local dev="$1" name found udid
  name="$(template_name "$dev")"
  found="$(sim_lookup "$name")"
  if [ -z "$found" ]; then
    xcrun simctl list runtimes | grep -q "$SIM_RUNTIME" ||
      die "runtime $SIM_RUNTIME not installed (xcodebuild -downloadPlatform iOS, or set BD_RUNTIME)"
    info "creating template simulator '$name' (one-time, ~30s)"
    udid="$(xcrun simctl create "$name" "$dev" "$SIM_RUNTIME")"
    xcrun simctl bootstatus "$udid" -b >/dev/null
    xcrun simctl shutdown "$udid"
    pin_locale "$udid" Shutdown
  else
    udid="${found%% *}"
    [ "${found#* }" = "Shutdown" ] || xcrun simctl shutdown "$udid" 2>/dev/null || true
    pin_locale "$udid" Shutdown
  fi
  echo "$udid"
}

# ensure_sim [device] [--async] -> sets SIM_UDID, SIM_NAME; clones + boots on first use.
# --async boots in the background (overlapping the build); call wait_sim before using the device.
ensure_sim() {
  use_runtime_for "${1:-$DEFAULT_DEVICE}"
  SIM_NAME="$(sim_name "${1:-}")"
  local found
  found="$(sim_lookup "$SIM_NAME")"
  if [ -z "$found" ]; then
    lock "$SHARED_CACHE/sim.lock"
    found="$(sim_lookup "$SIM_NAME")"
    if [ -z "$found" ]; then
      local tpl; tpl="$(_ensure_template "${1:-$DEFAULT_DEVICE}")"
      info "cloning simulator '$SIM_NAME'"
      xcrun simctl clone "$tpl" "$SIM_NAME" >/dev/null
      found="$(sim_lookup "$SIM_NAME")"
    fi
    unlock "$SHARED_CACHE/sim.lock"
  fi
  SIM_UDID="${found%% *}"
  [ -n "$SIM_UDID" ] || die "could not create simulator $SIM_NAME"
  pin_locale "$SIM_UDID" "${found#* }"  # also fixes clones made before locale pinning
  if [ "${found#* }" != "Booted" ]; then
    info "booting '$SIM_NAME'"
    if [ "${2:-}" = --async ]; then
      # listapps wakes installd, so the first install after the build isn't slow.
      { xcrun simctl bootstatus "$SIM_UDID" -b && xcrun simctl listapps "$SIM_UDID"; } >/dev/null 2>&1 &
      SIM_BOOT_PID=$!
    else
      xcrun simctl bootstatus "$SIM_UDID" -b >/dev/null
    fi
  fi
}

wait_sim() { # finish a boot started by `ensure_sim ... --async` (no-op otherwise)
  [ -n "${SIM_BOOT_PID:-}" ] || return 0
  wait "$SIM_BOOT_PID" || die "simulator '$SIM_NAME' failed to boot"
  SIM_BOOT_PID=""
  lap "boot wait"
}

# sim_bool <domain> <key> <true|false>: set a boolean default on this worktree's (booted) sim.
# Reads the plist first, so it's ~free when already set.
sim_bool() {
  local plist="$HOME/Library/Developer/CoreSimulator/Devices/$SIM_UDID/data/Library/Preferences/$1.plist"
  [ "$(plutil -extract "$2" raw -o - "$plist" 2>/dev/null)" = "$3" ] && return 0
  xcrun simctl spawn "$SIM_UDID" defaults write "$1" "$2" -bool "$3"
}

# UI driving (scripts/shot --do) needs SwiftUI's accessibility tree, which the app only builds
# when an accessibility client is on; keyboard onboarding would cover typed screenshots.
# scripts/perf turns accessibility back off: building the tree costs CPU.
sim_accessibility() { # on|off
  local v=false; [ "$1" = on ] && v=true
  sim_bool com.apple.Accessibility ApplicationAccessibilityEnabled "$v"
}
sim_quiet_keyboard() {
  sim_bool com.apple.keyboard.preferences DidShowContinuousPathIntroduction true
  sim_bool com.apple.keyboard.preferences KeyboardDidShowProductivityTutorial true
}

# locale_region <lang>: the region a --locale language runs in (fr -> fr_FR).
locale_region() {
  case "$1" in
    *_*) echo "$1" ;;
    fr) echo fr_FR ;;
    en) echo en_US ;;
    *) echo "${1}_$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')" ;;
  esac
}

# pin_locale <udid> <state>: AppleLocale/AppleLanguages = en_US, whatever the host's region.
# A no-op (one plist read) when already pinned. Shutdown devices get their plist edited directly;
# booted ones go through the simulator's cfprefsd so running processes see the change.
pin_locale() {
  local prefs="$HOME/Library/Developer/CoreSimulator/Devices/$1/data/Library/Preferences/.GlobalPreferences.plist"
  [ "$(plutil -extract AppleLocale raw -o - "$prefs" 2>/dev/null)" = "$SIM_LOCALE" ] && return 0
  if [ "$2" = Booted ]; then
    xcrun simctl spawn "$1" defaults write -g AppleLocale -string "$SIM_LOCALE"
    xcrun simctl spawn "$1" defaults write -g AppleLanguages -array "$SIM_LANGUAGE"
  else
    [ -f "$prefs" ] || { mkdir -p "$(dirname "$prefs")"; plutil -create xml1 "$prefs"; }
    plutil -replace AppleLocale -string "$SIM_LOCALE" "$prefs"
    plutil -replace AppleLanguages -json "[\"$SIM_LANGUAGE\"]" "$prefs"
  fi
}

# ---- swift-format -----------------------------------------------------------------------------
# swift_sources: every Swift file in the repo (tracked + untracked, minus .gitignored), one per
# line. scripts/format and scripts/check both use it, so they always cover the same files.
swift_sources() {
  git -C "$ROOT" ls-files --cached --others --exclude-standard -- '*.swift' |
    while IFS= read -r f; do [ -f "$ROOT/$f" ] && printf '%s\n' "$f"; done
}

# ---- build ----------------------------------------------------------------------------------
generate_project() { # regenerate the .xcodeproj only when project.yml or the App/ file list changed
  local stamp="$DERIVED/.xcodegen-stamp" sum
  sum="$(cd "$ROOT" && { cat project.yml; find App -type f | sort; } | shasum | cut -c1-40)"
  if [ -d "$PROJECT" ] && [ "$(cat "$stamp" 2>/dev/null)" = "$sum" ]; then return 0; fi
  (cd "$ROOT" && xcodegen generate --quiet >/dev/null) || die "xcodegen failed"
  mkdir -p "$DERIVED"; echo "$sum" >"$stamp"
}

# xcb <log-name> <xcodebuild args...>: run xcodebuild against this worktree's DerivedData and
# simulator, full log in artifacts/logs/<log-name>.log, only errors printed on failure.
# Holds the worktree build lock (parallel xcodebuilds on one DerivedData corrupt each other).
# Every build here sets the AUTOMATION condition: routes, fixtures and the shot/perf harness
# (`#if DEBUG || AUTOMATION`) compile into the Release build scripts/perf measures too. Only
# scripts/testflight builds without it, so the App Store archive has none of them.
xcb() {
  local name="$1"; shift
  local log="$ARTIFACTS/logs/$name.log" status=0
  mkdir -p "$ARTIFACTS/logs"
  lock "$ARTIFACTS/.build.lock"
  xcodebuild -project "$PROJECT" -scheme "$SCHEME" -derivedDataPath "$DERIVED" \
    -destination "id=$SIM_UDID" -skipPackagePluginValidation -skipMacroValidation \
    COMPILER_INDEX_STORE_ENABLE=NO 'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) AUTOMATION' \
    "$@" >"$log" 2>&1 || status=$?
  unlock "$ARTIFACTS/.build.lock"
  if [ $status -ne 0 ]; then
    local errors
    errors="$(grep -E "error:|\*\* .* FAILED \*\*" "$log" | awk '!seen[$0]++' | head -40 || true)"
    if [ -n "$errors" ]; then echo "$errors" >&2; else tail -30 "$log" >&2; fi
    echo "full log: $log" >&2
  fi
  return $status
}

app_path() { echo "$DERIVED/Build/Products/${1:-Debug}-iphonesimulator/$APP_NAME.app"; }

# build_install [Debug|Release]: incremental build, then install unless the installed copy is
# already current. Requires ensure_sim.
build_install() {
  local config="${1:-Debug}" app stamp
  generate_project; lap generate
  xcb "build-$config" build -configuration "$config" || die "build failed"
  lap build
  wait_sim
  app="$(app_path "$config")"
  stamp="$DERIVED/.installed-$SIM_UDID"
  if [ "$(cat "$stamp" 2>/dev/null)" = "$config" ] && [ -z "$(find "$app" -newer "$stamp" -print -quit)" ]; then
    lap install skipped
  else
    xcrun simctl install "$SIM_UDID" "$app"
    echo "$config" >"$stamp"; lap install
  fi
}

# launch_app [simctl launch args...] -- [app args...]
launch_app() {
  xcrun simctl launch --terminate-running-process "$SIM_UDID" "$BUNDLE_ID" "$@" >/dev/null
}

wait_for_file() { # <path> <timeout seconds>
  local deadline; deadline=$(( $(date +%s) + $2 ))
  until [ -s "$1" ]; do
    [ "$(date +%s)" -lt "$deadline" ] || return 1
    sleep 0.05
  done
}

# changelog_section <CHANGELOG.md> [version|Unreleased] -> the section's text, plain (#186).
# Sections are `## <version> (<date>)` or `## Unreleased`; no version means the newest released.
# A bullet wrapped over several lines comes out as one line. Returns 1 when there's no such
# section or it has no text.
changelog_section() {
  awk -v want="${2#v}" '
    function flush() { if (line != "") { print line; printed = 1 }; line = "" }
    /^## / {
      if (inside) exit
      if (want == "" ? $2 != "Unreleased" : $2 == want) inside = 1
      next
    }
    !inside { next }
    /^$/ { flush(); next }
    /^  +[^ ]/ && line != "" { sub(/^ +/, ""); line = line " " $0; next }
    { flush(); line = $0 }
    END { flush(); exit printed ? 0 : 1 }
  ' "$1"
}

# ---- simless (scripts/peek, scripts/test --fast) ----------------------------------------------
# Runs the app natively on the Mac, without a simulator: https://github.com/abacusai/simless
# Pinned to a commit we've tried. To update: change it, then run scripts/peek --all.
SIMLESS_COMMIT=b930130eb5326f247dfafa999af5db92e44e8163

ensure_simless() { # sets SIMLESS to the pinned binary; clones and builds it on first use per machine
  local dir="$SHARED_CACHE/simless-$SIMLESS_COMMIT"
  SIMLESS="$dir/.build/release/simless"
  [ -f "$dir/.ready" ] && return 0
  lock "$SHARED_CACHE/simless.lock"
  if [ ! -f "$dir/.ready" ]; then
    info "installing simless ${SIMLESS_COMMIT:0:7} (once per machine, a minute or more)"
    rm -rf "$dir"; mkdir -p "$dir" "$ARTIFACTS/logs"
    { git -C "$dir" init -q &&
      git -C "$dir" fetch -q --depth 1 https://github.com/abacusai/simless "$SIMLESS_COMMIT" &&
      git -C "$dir" checkout -q FETCH_HEAD &&
      swift build -c release --package-path "$dir"; } >"$ARTIFACTS/logs/simless-install.log" 2>&1 ||
      die "installing simless failed; full log: $ARTIFACTS/logs/simless-install.log"
    touch "$dir/.ready"
  fi
  unlock "$SHARED_CACHE/simless.lock"
}
