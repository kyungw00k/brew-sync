#!/bin/bash
# brew-sync: tests for the app adoption path.
#
# Everything happens against stubs in a temporary directory: `brew`, `sudo` and
# the app-quitting calls are all replaced, so the test touches neither
# /Applications nor Homebrew. What it checks is what --dry-run can never see:
# what is left on disk when an install fails halfway through.

# shellcheck disable=SC2034  # most globals here are consumed by the sourced brew-sync
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Source brew-sync for its functions only - the guard stops it before the
# command dispatch. It carries `set -e`, which the assertions below must not
# trip over.
BREW_SYNC_LIB_ONLY=1
# shellcheck source=../brew-sync
. "$ROOT/brew-sync"
set +e
unset BREW_SYNC_LIB_ONLY

TESTS_FAILED=0
TESTS_RUN=0

check() {
    local desc="$1" expected="$2" got="$3"
    TESTS_RUN=$((TESTS_RUN + 1))
    if [ "$expected" = "$got" ]; then
        printf '  ok   %s\n' "$desc"
    else
        TESTS_FAILED=$((TESTS_FAILED + 1))
        printf '  FAIL %s: got "%s", expected "%s"\n' "$desc" "$got" "$expected"
    fi
}

# -- stubs ----------------------------------------------------------------
# `sudo` has no business showing up here - if anything calls it, we want to know.
SUDO_CALLED=0
sudo() { SUDO_CALLED=1; printf 'test: unexpected sudo %s\n' "$*" >&2; return 1; }
adopt_quit_app() { :; }

make_app() {
    local path="$1"
    mkdir -p "$path/Contents/MacOS"
    printf 'stub\n' > "$path/Contents/Info.plist"
}

# A `brew` stub that REPRODUCES THE SIDE EFFECTS of the real command. A stub
# returning a bare 0/1 is blind to the thing these tests are about: the real
# `brew install --cask --force` DELETES whatever occupies the target before
# putting its own version there (Homebrew, cask/artifact/moved.rb -
# `delete(target)`). A stub that does not do that would let `--force` come back
# without a single red test.
#
#   --force  -> removes the target, then installs
#   --adopt  -> takes the target over in place, deletes nothing
#   neither  -> fails when the target is occupied ("It seems there is already an App...")
BREW_FAIL=""     # subcommand the stub should fail on ("install", "fetch")
BREW_LOG=""      # order of subcommands
BREW_ARGS=""     # full invocations, to check which flags were used
BREW_TARGET=""   # the .app path the real `brew` would touch
brew() {
    local sub="$1"; shift
    BREW_LOG="$BREW_LOG$sub "
    BREW_ARGS="${BREW_ARGS}[$sub $*]"

    if [ "$sub" = "install" ] && [ -n "$BREW_TARGET" ]; then
        case " $* " in
            *" --force "*)
                [ -e "$BREW_TARGET" ] && rm -rf "$BREW_TARGET" ;;
            *" --adopt "*)
                : ;;
            *)
                if [ -e "$BREW_TARGET" ]; then
                    printf 'test-brew: target occupied: %s\n' "$BREW_TARGET" >&2
                    return 1
                fi ;;
        esac
    fi

    [ "$sub" = "${BREW_FAIL:-}" ] && return 1
    [ "$sub" = "install" ] && [ -n "$BREW_TARGET" ] && make_app "$BREW_TARGET"
    return 0
}

setup() {
    TMP=$(mktemp -d)
    BREW_SYNC_CONFIG_DIR="$TMP/config"
    ADOPT_RECOVERY_BASE="$BREW_SYNC_CONFIG_DIR/recovery"
    ADOPT_SUDO_MINUTES_FILE="$BREW_SYNC_CONFIG_DIR/sudo_minutes"
    ADOPT_QUIT_WAIT_FILE="$BREW_SYNC_CONFIG_DIR/quit_wait"
    ADOPT_RECOVERY=""
    ADOPT_UNDO=()
    ADOPT_RELAUNCH=()
    BREW_LOG=""
    BREW_ARGS=""
    BREW_TARGET=""
    BREW_FAIL=""
    SUDO_CALLED=0
    mkdir -p "$TMP/Applications" "$TMP/home/Applications"
    export HOMEBREW_CASK_OPTS="--appdir=$TMP/Applications"

    # do_adopt refreshes the backup by re-executing this script. Point that at a
    # stub so the tests never write a real backup.
    printf '#!/bin/bash\nexit 0\n' > "$TMP/fake-brew-sync"
    chmod +x "$TMP/fake-brew-sync"
    SCRIPT_PATH="$TMP/fake-brew-sync"
}

teardown() { rm -rf "$TMP"; }

# Restore the real definitions after a test that shadowed one with a stub.
# `unset -f adopt_install_one` does NOT lift the stub - it deletes the function
# along with the original, because they share a name. Later tests would then get
# "command not found" (exit 127) and pass green without checking anything.
# Re-sourcing is the only reliable way back.
restore_libs() {
    BREW_SYNC_LIB_ONLY=1
    # shellcheck source=../brew-sync
    . "$ROOT/brew-sync"
    set +e
    unset BREW_SYNC_LIB_ONLY
}

# Whether $2 contains $1. A separate function because bash 3.2 (the macOS one)
# will not parse a `case` written inline in a command substitution.
contains() {
    case "$2" in
        *"$1"*) printf 'yes' ;;
        *)      printf 'no' ;;
    esac
}

# Whether the brew stub ever received a given flag.
brew_got() { contains "$1" "$BREW_ARGS"; }

stashed_count() {
    if [ -z "$ADOPT_RECOVERY" ] || [ ! -d "$ADOPT_RECOVERY" ]; then
        printf '0'
        return
    fi
    find "$ADOPT_RECOVERY" -maxdepth 1 -name '*.app' | wc -l | tr -d ' '
}

# -- App Store: the install fails after the old version was set aside -----
# This is the bug: there used to be a `sudo rm -rf` before `brew install`, so a
# failed install left the user with no app at all.
test_mas_rollback() {
    setup
    local appdir="$TMP/Applications" app="Copilot.app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"
    BREW_FAIL="install"

    adopt_install_one app-store copilot-money "$appdir/$app" "$app" >/dev/null 2>&1
    check "app-store: a failed install reports an error" "1" "$?"
    check "app-store: the app is back where it was" "yes" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    check "app-store: the recovery directory holds no copy" "0" "$(stashed_count)"
    check "app-store: nobody called sudo" "0" "$SUDO_CALLED"
    teardown
}

# -- App Store: the install succeeds --------------------------------------
test_mas_success() {
    setup
    local appdir="$TMP/Applications" app="Copilot.app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"
    BREW_FAIL=""

    adopt_install_one app-store copilot-money "$appdir/$app" "$app" >/dev/null 2>&1
    check "app-store: a successful install returns 0" "0" "$?"
    check "app-store: the old version waits in the recovery directory" "1" "$(stashed_count)"
    check "app-store: the download comes before the install" "fetch install " "$BREW_LOG"
    teardown
}

# -- App Store: the download fails, so nothing touches the app ------------
test_mas_fetch_fails_first() {
    setup
    local appdir="$TMP/Applications" app="Copilot.app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"
    BREW_FAIL="fetch"

    adopt_install_one app-store copilot-money "$appdir/$app" "$app" >/dev/null 2>&1
    check "app-store: a failed download reports an error" "1" "$?"
    check "app-store: the app is untouched" "yes" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    check "app-store: no download means no install" "fetch " "$BREW_LOG"
    teardown
}

# -- a move out of ~/Applications is undone when the install fails --------
test_relocate_rollback() {
    setup
    local home="$TMP/home/Applications" appdir="$TMP/Applications" app="Flux.app"
    make_app "$home/$app"
    BREW_TARGET="$appdir/$app"
    BREW_FAIL="install"

    adopt_install_one adopt flux-app "$home/$app" "$app" >/dev/null 2>&1
    check "adopt: a failed adoption reports an error" "1" "$?"
    check "adopt: the app returned to ~/Applications" "yes" \
        "$([ -d "$home/$app" ] && echo yes || echo no)"
    check "adopt: no orphan left in appdir" "no" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    teardown
}

# -- appdir already holds a different copy under the same name ------------
# The move cannot succeed, and `--adopt` would take over the wrong app, leaving
# the original in ~/Applications. The adoption has to stop.
test_adopt_name_collision() {
    setup
    local home="$TMP/home/Applications" appdir="$TMP/Applications" app="Flux.app"
    make_app "$home/$app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"

    adopt_install_one adopt flux-app "$home/$app" "$app" >/dev/null 2>&1
    check "adopt: a name collision in appdir aborts the adoption" "1" "$?"
    check "adopt: brew was not called on collision" "" "$BREW_LOG"
    check "adopt: the ~/Applications copy is untouched" "yes" \
        "$([ -d "$home/$app" ] && echo yes || echo no)"
    check "adopt: the other copy in appdir is untouched" "yes" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    teardown
}

# -- "to replace": the old version needs somewhere to return to -----------
# This was the hole: the `replace` branch went through
# `brew install --cask --force`, which deletes the target with no copy kept. A
# failed install left the user with no app, and the undo had nothing to restore.
test_newer_rollback() {
    setup
    local appdir="$TMP/Applications" app="Google Chrome.app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"
    BREW_FAIL="install"

    adopt_install_one replace google-chrome "$appdir/$app" "$app" >/dev/null 2>&1
    check "replace: a failed install reports an error" "1" "$?"
    check "replace: the app is back where it was" "yes" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    check "replace: the recovery directory holds no copy" "0" "$(stashed_count)"
    check "replace: the download comes before the install" "fetch install " "$BREW_LOG"
    check "replace: nobody called sudo" "0" "$SUDO_CALLED"
    teardown
}

test_newer_success() {
    setup
    local appdir="$TMP/Applications" app="Google Chrome.app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"

    adopt_install_one replace google-chrome "$appdir/$app" "$app" >/dev/null 2>&1
    check "replace: a successful swap returns 0" "0" "$?"
    check "replace: the new version is in appdir" "yes" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    check "replace: the old version waits in the recovery directory" "1" "$(stashed_count)"
    teardown
}

test_newer_fetch_fails_first() {
    setup
    local appdir="$TMP/Applications" app="Google Chrome.app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"
    BREW_FAIL="fetch"

    adopt_install_one replace google-chrome "$appdir/$app" "$app" >/dev/null 2>&1
    check "replace: a failed download reports an error" "1" "$?"
    check "replace: the app is untouched" "yes" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    check "replace: no download means no install" "fetch " "$BREW_LOG"
    teardown
}

# -- a vendor installer overwrites the app, so it needs a copy too --------
test_pkg_rollback() {
    setup
    local appdir="$TMP/Applications" app="zoom.us.app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"
    BREW_FAIL="install"

    adopt_install_one installer zoom "$appdir/$app" "$app" >/dev/null 2>&1
    check "installer: a failed install reports an error" "1" "$?"
    check "installer: the app is back where it was" "yes" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    check "installer: the recovery directory holds no copy" "0" "$(stashed_count)"
    check "installer: the download comes before the install" "fetch install " "$BREW_LOG"
    teardown
}

test_pkg_success() {
    setup
    local appdir="$TMP/Applications" app="zoom.us.app"
    make_app "$appdir/$app"
    BREW_TARGET="$appdir/$app"

    adopt_install_one installer zoom "$appdir/$app" "$app" >/dev/null 2>&1
    check "installer: a successful install returns 0" "0" "$?"
    check "installer: the old version waits in the recovery directory" "1" "$(stashed_count)"
    teardown
}

# -- hard rule: no rollback point ABORTS, it does not warn ----------------
# When the recovery directory cannot be created, the adoption has to stop BEFORE
# the install. Printing a warning is not a safeguard.
test_no_copy_aborts() {
    local st
    for st in replace installer app-store; do
        setup
        local appdir="$TMP/Applications" app="Something.app"
        make_app "$appdir/$app"
        BREW_TARGET="$appdir/$app"
        # The recovery directory must NOT be creatable. Rather than stubbing
        # adopt_recovery_dir, block it at the filesystem level - that way we test
        # the real path instead of our idea of it.
        printf 'this is a file, not a directory\n' > "$TMP/blocker"
        ADOPT_RECOVERY_BASE="$TMP/blocker/recovery"

        adopt_install_one "$st" something "$appdir/$app" "$app" >/dev/null 2>&1
        check "$st: no recovery directory aborts the adoption" "1" "$?"
        check "$st: no copy means no install" "fetch " "$BREW_LOG"
        check "$st: the app is untouched" "yes" \
            "$([ -d "$appdir/$app" ] && echo yes || echo no)"

        teardown
    done
}

# -- --force has no business appearing here -------------------------------
# `brew install --cask --force` deletes the target with no copy kept. No status
# may use it - not even if it once "worked faster".
test_no_force() {
    local st
    for st in adopt replace installer app-store; do
        setup
        local appdir="$TMP/Applications" app="Something.app"
        make_app "$appdir/$app"
        BREW_TARGET="$appdir/$app"

        adopt_install_one "$st" something "$appdir/$app" "$app" >/dev/null 2>&1
        check "$st: brew did not get --force" "no" "$(brew_got --force)"
        teardown
    done
}

# -- an unknown status does nothing ---------------------------------------
test_unknown_status() {
    setup
    local appdir="$TMP/Applications" app="Something.app"
    make_app "$appdir/$app"

    adopt_install_one unsure something "$appdir/$app" "$app" >/dev/null 2>&1
    check "unsure: an unhandled status reports an error" "1" "$?"
    check "unsure: the app is untouched" "yes" \
        "$([ -d "$appdir/$app" ] && echo yes || echo no)"
    check "unsure: brew was not called" "" "$BREW_LOG"
    teardown
}

# -- do_adopt's exit code -------------------------------------------------
# This used to end with the backup call, whose exit code went out as the
# command's, so `brew-sync adopt -y || exit 1` saw not a single failed install.
adopt_with() {
    local install_rc="$1" row
    setup
    row=$(printf 'adopt\t%s/Flux.app\tFlux.app\t42.2\tflux-app\t42.2\tapp\t100' "$TMP/Applications")
    # shellcheck disable=SC2317
    python3() { printf '%s\n' "$row"; }
    # shellcheck disable=SC2317
    find_cask_index() { printf '%s' "$TMP/matcher"; }
    # shellcheck disable=SC2317
    adopt_install_one() { return "$install_rc"; }
    # shellcheck disable=SC2317
    adopt_app_running() { return 1; }
    do_adopt -y >/dev/null 2>&1
    local rc=$?
    unset -f python3
    restore_libs
    teardown
    return "$rc"
}

test_adopt_exit_code() {
    adopt_with 1
    check "do_adopt: a failed install gives exit code 1" "1" "$?"
    adopt_with 0
    check "do_adopt: all successes give exit code 0" "0" "$?"
}

# -- the adoption list must not lose rows to stdin ------------------------
# `brew install` reads stdin. When the loop in do_adopt was fed by `<<<`, the
# install ate the next line of the list and every other app silently dropped out
# of the run: it landed in neither the successes, the failures, nor the
# deferrals, and the exit code was 0.
test_adopt_keeps_every_row() {
    setup
    local rows a
    rows=""
    for a in alfa beta gamma; do
        rows="$rows$(printf 'adopt\t%s/%s.app\t%s.app\t1\tcask-%s\t1\tapp\t100' \
            "$TMP/Applications" "$a" "$a" "$a")
"
    done
    printf 'some\ninput\nfrom outside\n' > "$TMP/stdin.txt"
    SEEN=""
    # shellcheck disable=SC2317
    python3() { printf '%s' "$rows"; }
    # shellcheck disable=SC2317
    find_cask_index() { printf '%s' "$TMP/matcher"; }
    # the install stub behaves like `brew install`: it reads stdin
    # shellcheck disable=SC2317
    adopt_install_one() { SEEN="$SEEN$2 "; head -1 >/dev/null; return 0; }
    # shellcheck disable=SC2317
    adopt_app_running() { return 1; }
    do_adopt -y >/dev/null 2>&1 < "$TMP/stdin.txt"
    unset -f python3
    restore_libs
    check "do_adopt: an install reading stdin does not lose list rows" \
        "cask-alfa cask-beta cask-gamma " "$SEEN"
    teardown
}

# -- no terminal: the refusal must land BEFORE anything moves -------------
# Subprocesses, because the refusal exits the process - in the test's main shell
# that would take the rest of the run with it.
test_adopt_without_terminal() {
    setup
    local row out rc
    row=$(printf 'adopt\t%s/Flux.app\tFlux.app\t42.2\tflux-app\t42.2\tapp\t100' "$TMP/Applications")
    make_app "$TMP/Applications/Flux.app"

    out=$(
        # shellcheck disable=SC2317
        python3() { printf '%s\n' "$row"; }
        # shellcheck disable=SC2317
        find_cask_index() { printf '%s' "$TMP/matcher"; }
        # shellcheck disable=SC2317
        adopt_install_one() { printf 'MOVED\n'; return 0; }
        # shellcheck disable=SC2317
        adopt_app_running() { return 1; }
        do_adopt </dev/null 2>&1
    )
    rc=$?
    check "do_adopt: no terminal and no --yes refuses" "1" "$rc"
    check "do_adopt: the refusal lands before the install" "no" "$(contains MOVED "$out")"
    check "do_adopt: the app is untouched" "yes" \
        "$([ -d "$TMP/Applications/Flux.app" ] && echo yes || echo no)"
    teardown
}

# -- without a sudo ticket a pkg cask is deferred, not started ------------
test_adopt_defers_without_sudo() {
    setup
    local row out rc
    row=$(printf 'installer\t%s/zoom.us.app\tzoom.us.app\t7.1\tzoom\t7.2\tpkg,uninstall\t100' \
        "$TMP/Applications")
    make_app "$TMP/Applications/zoom.us.app"

    out=$(
        # shellcheck disable=SC2317
        python3() { printf '%s\n' "$row"; }
        # shellcheck disable=SC2317
        find_cask_index() { printf '%s' "$TMP/matcher"; }
        # shellcheck disable=SC2317
        adopt_install_one() { printf 'MOVED\n'; return 0; }
        # shellcheck disable=SC2317
        adopt_app_running() { return 1; }
        # no ticket available and no terminal to ask at
        # shellcheck disable=SC2317
        adopt_ensure_sudo() { return 1; }
        do_adopt -y </dev/null 2>&1
    )
    rc=$?
    check "do_adopt: a deferred cask gives exit code 1" "1" "$rc"
    check "do_adopt: without a sudo ticket nothing is installed" "no" "$(contains MOVED "$out")"
    check "do_adopt: the deferral is reported" "yes" "$(contains 'Needs sudo' "$out")"
    check "do_adopt: the app is untouched" "yes" \
        "$([ -d "$TMP/Applications/zoom.us.app" ] && echo yes || echo no)"
    teardown
}

# -- the shell hook edits the user's startup files, so it gets a round trip ---
# What matters is that `auto off` gives the file back exactly as it was: a hook
# left behind keeps calling a binary that uninstall just removed, and a botched
# removal can take unrelated lines with it. The file deliberately has content
# BOTH SIDES of the block - an awk that starts skipping and never stops would
# otherwise pass, because the block is appended at the end.
test_hook_round_trip() {
    setup
    local real_home="$HOME" rc after
    HOME="$TMP/home"
    mkdir -p "$HOME"
    rc="$HOME/.zshrc"
    printf 'export EDITOR=vim\nalias ll="ls -la"\n' > "$rc"

    auto_hook_install >/dev/null 2>&1
    check "hook: install adds the marker" "yes" "$(contains "$AUTO_HOOK_MARK" "$(cat "$rc")")"
    check "hook: install adds the brew wrapper" "yes" "$(contains 'command brew "$@"' "$(cat "$rc")")"
    check "hook: existing lines survive the install" "yes" \
        "$(contains 'alias ll="ls -la"' "$(cat "$rc")")"
    check "hook: status reports it enabled" "yes" "$(contains enabled "$(auto_hook_status)")"

    # Installing twice must not append a second copy.
    auto_hook_install >/dev/null 2>&1
    check "hook: a second install does not duplicate the block" "1" \
        "$(grep -cF "$AUTO_HOOK_MARK" "$rc" | tr -d ' ')"

    # Something the user added after the hook. Removal must give it back.
    printf 'export AFTER_THE_HOOK=1\n' >> "$rc"

    auto_hook_uninstall >/dev/null 2>&1
    after=$(cat "$rc")
    check "hook: uninstall removes the start marker" "no" "$(contains "$AUTO_HOOK_MARK" "$after")"
    check "hook: uninstall removes the end marker" "no" "$(contains "$AUTO_HOOK_END" "$after")"
    check "hook: uninstall leaves no stray wrapper" "no" "$(contains 'command brew' "$after")"
    check "hook: lines before the block survive" "yes" "$(contains 'alias ll="ls -la"' "$after")"
    check "hook: lines AFTER the block survive" "yes" "$(contains 'AFTER_THE_HOOK=1' "$after")"
    check "hook: status reports it disabled again" "disabled" "$(auto_hook_status)"

    HOME="$real_home"
    teardown
}

# -- the hook must fire on exactly the mutating verbs, no more, no less ---
# `brew list`, `brew search`, `brew info` change nothing; backing up after them
# spins the disk and the network for no reason. Asserted as an exact match on
# the case pattern, because a "does it contain X" check happily passes when an
# extra verb has been prepended to the list.
test_hook_trigger_set() {
    setup
    local real_home="$HOME" pattern expected
    HOME="$TMP/home"
    mkdir -p "$HOME"
    printf '' > "$HOME/.zshrc"
    auto_hook_install >/dev/null 2>&1

    # The single `case` label inside the generated wrapper.
    pattern=$(grep -oE '^ *[a-z|]+\)$' "$HOME/.zshrc" | tr -d ' )')
    expected="install|uninstall|remove|rm|upgrade|reinstall|tap|untap|link|unlink|pin|unpin"
    check "hook: the trigger set is exactly the mutating verbs" "$expected" "$pattern"
    check "hook: the wrapper preserves brew's exit code" "yes" \
        "$(contains 'return $__bs_rc' "$(cat "$HOME/.zshrc")")"
    check "hook: the backup only runs when brew succeeded" "yes" \
        "$(contains 'if [ $__bs_rc -eq 0 ]' "$(cat "$HOME/.zshrc")")"

    auto_hook_uninstall >/dev/null 2>&1
    HOME="$real_home"
    teardown
}

test_mas_rollback
test_mas_success
test_mas_fetch_fails_first
test_newer_rollback
test_newer_success
test_newer_fetch_fails_first
test_pkg_rollback
test_pkg_success
test_no_copy_aborts
test_no_force
test_relocate_rollback
test_adopt_name_collision
test_unknown_status
test_adopt_exit_code
test_adopt_keeps_every_row
test_adopt_without_terminal
test_adopt_defers_without_sudo
test_hook_round_trip
test_hook_trigger_set

printf '\nadopt: %s/%s passed\n' "$((TESTS_RUN - TESTS_FAILED))" "$TESTS_RUN"
[ "$TESTS_FAILED" -eq 0 ]
