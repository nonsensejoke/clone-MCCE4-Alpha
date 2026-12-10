#!/bin/bash
# setup.sh — MCCE4-Alpha Installer (Linux)
#
# Native install (no containers, no conda): creates/updates a Python venv with
# numpy only (MCCE_bin/make_venv.sh, requirements-min.txt), builds the MCCE4
# binaries in place, adds the venv, bin/ and MCCE_bin/ to PATH, and checks that
# the native NGPB solver ('ngpb', or $NGPB_EXE) is available.
# The venv covers step1-4 / run_mcce4 (NGPB, DELPHI, APBS); analysis tools, ZAP,
# the ML solver and the agent need the full conda env from mc4.yml.
# NGPB itself is built separately with ngpb_native/build_ngpb.sh.
#
# Usage:
#   bash setup.sh                — smart re-run, skips completed steps
#   bash setup.sh --rebuild      — force a rebuild of the MCCE4 binaries
#   MCCE4_VENV=/path bash setup.sh — put the venv elsewhere (default: <clone>/.venv)
#
# macOS users: run setup_mac.sh instead.

trap "echo ''; echo '❌ Script interrupted by user'; exit 1" SIGINT

# ── Check OS ───────────────────────────────────────────────────────────────────
if [[ "$(uname -s)" != "Linux" ]]; then
    echo "❌ This script is for Linux only."
    echo "   Detected: $(uname -s)"
    echo ""
    echo "   macOS users: run setup_mac.sh instead."
    exit 1
fi

# ── Timing ─────────────────────────────────────────────────────────────────────
SETUP_START_TIME=$(date +%s)
TIMING_NAMES=()
TIMING_DURATIONS=()

_fmt_duration() {
    local secs=$1
    if [[ "$secs" -ge 3600 ]]; then
        printf "%dh %dm %ds" $((secs/3600)) $(((secs%3600)/60)) $((secs%60))
    elif [[ "$secs" -ge 60 ]]; then
        printf "%dm %ds" $((secs/60)) $((secs%60))
    else
        printf "%ds" "$secs"
    fi
}

_step_start_time=0
step_start() { _step_start_time=$(date +%s); echo ""; echo "⏱️  $1..."; }
step_end() {
    local d=$(( $(date +%s) - _step_start_time ))
    TIMING_NAMES+=("$1"); TIMING_DURATIONS+=("$d")
    echo "   ⏱️  $1: $(_fmt_duration $d)"
}

print_timing_summary() {
    local total=$(( $(date +%s) - SETUP_START_TIME ))
    echo ""; echo "⏱️  Timing Breakdown"
    echo "   ─────────────────────────────────────"
    local ml=0
    for n in "${TIMING_NAMES[@]}"; do [[ ${#n} -gt $ml ]] && ml=${#n}; done
    for i in "${!TIMING_NAMES[@]}"; do
        printf "   %-${ml}s  %s\n" "${TIMING_NAMES[$i]}" "$(_fmt_duration ${TIMING_DURATIONS[$i]})"
    done
    echo "   ─────────────────────────────────────"
    printf "   %-${ml}s  %s\n" "Total" "$(_fmt_duration $total)"
}

# ── Arguments ──────────────────────────────────────────────────────────────────
FORCE_REBUILD=0
for arg in "$@"; do
    [[ "$arg" == "--rebuild" ]] && FORCE_REBUILD=1
    if [[ "$arg" == "--build-ngpb" ]]; then
        echo "ℹ️  --build-ngpb is no longer supported: NGPB is now a native executable."
        echo "   Build it with ngpb_native/build_ngpb.sh (see README)."
    fi
done

# ── Paths ──────────────────────────────────────────────────────────────────────
PROJECT_ROOT_DIR=$(dirname "$(readlink -f "$0")")
cd "$PROJECT_ROOT_DIR" || exit 1

BIN_DIR="$PROJECT_ROOT_DIR/bin"
VENV_DIR="${MCCE4_VENV:-$PROJECT_ROOT_DIR/.venv}"
export MCCE4_VENV="$VENV_DIR"

SHELL_CONFIG="$HOME/.bashrc"
[[ "${SHELL:-}" == *"zsh"* ]] && SHELL_CONFIG="$HOME/.zshrc"

# ── Shell Config Helper ───────────────────────────────────────────────────────
update_shell_config() {
    local dir_path="$1" tool_name="$2"
    local export_line="export PATH=\"$dir_path:\$PATH\""
    local marker="# $tool_name"

    if grep -qF "$marker" "$SHELL_CONFIG" 2>/dev/null; then
        sed -i "/$marker/,+1d" "$SHELL_CONFIG"
    fi

    if grep -qF "$dir_path" "$SHELL_CONFIG" 2>/dev/null; then
        echo "   ✅ PATH already contains $dir_path"
    else
        echo "" >> "$SHELL_CONFIG"
        echo "$marker" >> "$SHELL_CONFIG"
        echo "$export_line" >> "$SHELL_CONFIG"
        export PATH="$dir_path:$PATH"
        echo "   ✅ Added $dir_path to PATH"
    fi
}

# ── Python venv (numpy only, no conda) ────────────────────────────────────────
setup_python_venv() {
    echo "🐍 Setting up the Python venv (numpy only)..."
    bash "$PROJECT_ROOT_DIR/MCCE_bin/make_venv.sh"
}

# ── MCCE4 Build (native) ──────────────────────────────────────────────────────
build_mcce() {
    echo "🔧 Building MCCE4 binaries (native)..."

    if ! command -v make >/dev/null 2>&1 || ! command -v g++ >/dev/null 2>&1; then
        echo "   ❌ 'make' and 'g++' are required (e.g. apt-get install build-essential gfortran)."
        return 1
    fi

    if [[ -x "$BIN_DIR/mcce" && "$FORCE_REBUILD" -eq 0 ]]; then
        echo "   ✅ bin/mcce exists. Use --rebuild to force a rebuild."
    else
        [[ "$FORCE_REBUILD" -eq 1 ]] && rm -f "$BIN_DIR/mcce" lib/*.o lib/*.a 2>/dev/null
        if ! make; then
            echo "   ❌ make failed."
            return 1
        fi
        [[ -x "$BIN_DIR/mcce" ]] || { echo "   ❌ bin/mcce not produced."; return 1; }
        echo "   ✅ mcce built: $(file -b "$BIN_DIR/mcce" 2>/dev/null)"
    fi

    # Ensure delphi is available
    if [[ ! -e "$BIN_DIR/delphi" && -f "$BIN_DIR/delphi_precompiled" ]]; then
        ln -sf delphi_precompiled "$BIN_DIR/delphi"
        echo "   Linked delphi_precompiled → delphi"
    fi
    return 0
}


# ═══════════════════════════════════════════════════════════════════════════════
#  NGPB SOLVER (native executable; built from this repository's ngpb_native/)
# ═══════════════════════════════════════════════════════════════════════════════

# Build script for a native NextGenPB_v1.0.0 'ngpb' (in this repository).
NGPB_BUILD_SCRIPT="$PROJECT_ROOT_DIR/ngpb_native/build_ngpb.sh"

# Prints the ngpb path (NGPB_EXE if set, else 'ngpb' on PATH); returns 1 if not found.
find_ngpb() {
    local exe
    if [[ -n "${NGPB_EXE:-}" ]]; then
        exe=$(command -v "$NGPB_EXE" 2>/dev/null) || return 1
    else
        exe=$(command -v ngpb 2>/dev/null) || return 1
    fi
    [[ -x "$exe" ]] || return 1
    echo "$exe"
}

NGPB_STATUS="❌"
check_ngpb() {
    echo "🧪 Checking for the native NGPB solver (ngpb)..."
    local exe
    if exe=$(find_ngpb); then
        echo "   ✅ ngpb found: $exe"
        NGPB_STATUS="✅"
        return 0
    fi

    if [[ -n "${NGPB_EXE:-}" ]]; then
        echo "   ⚠️  NGPB_EXE='$NGPB_EXE' is not an executable file."
    else
        echo "   ⚠️  'ngpb' not found on PATH and NGPB_EXE is not set."
    fi
    echo "      step3.py -s ngpb (the default PB solver) will not run until ngpb is available;"
    echo "      DELPHI/APBS still work."
    echo "      Build NextGenPB natively with the build script in this repository:"
    echo "         bash $NGPB_BUILD_SCRIPT                 # installs /opt/ngpb/bin/ngpb"
    echo "         PREFIX=\$HOME/ngpb bash $NGPB_BUILD_SCRIPT  # custom install location"
    [[ -f "$NGPB_BUILD_SCRIPT" ]] || echo "      (script not found at that path; get ngpb_native/build_ngpb.sh)"
    echo "      Then either add its bin directory to PATH, e.g. export PATH=/opt/ngpb/bin:\$PATH,"
    echo "      or set NGPB_EXE=/opt/ngpb/bin/ngpb."
    return 1
}


# ═══════════════════════════════════════════════════════════════════════════════
#  MAIN
# ═══════════════════════════════════════════════════════════════════════════════

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔧 MCCE4-Alpha Setup (Linux, native)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "   Clone root : $PROJECT_ROOT_DIR"
echo "   Platform   : Linux / $(uname -m)"
[[ "$FORCE_REBUILD" -eq 1 ]] && echo "   Mode       : full rebuild (--rebuild)"
echo ""

step_start "Python venv"
if ! setup_python_venv; then
    echo ""
    echo "⛔ Could not set up the Python venv ($VENV_DIR). Cannot proceed."
    exit 1
fi
step_end "Python venv"

step_start "MCCE4 build"
if ! build_mcce; then
    echo ""
    echo "⛔ MCCE4 build failed. Cannot proceed."
    exit 1
fi
step_end "MCCE4 build"

update_shell_config "$BIN_DIR" "MCCE4-Alpha CLI"
update_shell_config "$PROJECT_ROOT_DIR/MCCE_bin" "MCCE4-Alpha tools"
# Last, so it ends up first on PATH: 'python'/'python3' must be the venv's.
update_shell_config "$VENV_DIR/bin" "MCCE4-Alpha python venv"

step_start "NGPB solver check"
check_ngpb
step_end "NGPB solver check"

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🚀 MCCE4-Alpha Setup Complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "   Restart your shell or run: source $SHELL_CONFIG"
echo ""
echo "   Mode    : Native (Python venv $VENV_DIR, numpy only)"
echo "   Solvers : DELPHI ✅  APBS ✅  NGPB $NGPB_STATUS"
echo ""
echo "   Usage:"
echo "     mc4 step1.py <pdbfile>"
echo "     mc4 step2.py"
echo "     mc4 step3.py"
echo "     mc4 step4.py"
echo "     mc4 --shell"

print_timing_summary

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
