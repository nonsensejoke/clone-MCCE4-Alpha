#!/bin/bash
# make_venv.sh — create/update the minimal Python environment for MCCE4 (no conda).
#
# Creates a Python venv (default: <clone>/.venv, override with MCCE4_VENV) and
# pip-installs requirements-min.txt (numpy only). This is enough for
# step1.py–step4.py / run_mcce4 with the NGPB, DELPHI and APBS solvers.
# Analysis tools, ZAP, the ML solver and the agent need the full conda env (mc4.yml).
#
# Usage: bash MCCE_bin/make_venv.sh
# Needs python3 >= 3.10 with the venv module (Debian/Ubuntu: apt-get install python3-venv).

set -euo pipefail

CLONE_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENV_DIR="${MCCE4_VENV:-$CLONE_PATH/.venv}"
REQS="$CLONE_PATH/requirements-min.txt"
PYTHON="${PYTHON:-python3}"

if ! command -v "$PYTHON" >/dev/null 2>&1; then
    echo "   ❌ '$PYTHON' not found. Install Python 3.10 or newer (e.g. apt-get install python3 python3-venv)."
    exit 1
fi
if ! "$PYTHON" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)'; then
    echo "   ❌ $("$PYTHON" -V 2>&1) is too old; MCCE4 needs Python 3.10 or newer."
    exit 1
fi

if [[ ! -x "$VENV_DIR/bin/python" ]]; then
    echo "   Creating venv $VENV_DIR ($("$PYTHON" -V 2>&1))"
    if ! "$PYTHON" -m venv "$VENV_DIR"; then
        echo "   ❌ Could not create the venv. On Debian/Ubuntu install the venv module:"
        echo "      sudo apt-get install python3-venv"
        echo "      (then remove the incomplete $VENV_DIR and re-run)"
        exit 1
    fi
else
    echo "   Reusing venv $VENV_DIR"
fi

"$VENV_DIR/bin/python" -m pip install --quiet --disable-pip-version-check -r "$REQS"
echo "   ✅ $("$VENV_DIR/bin/python" -c 'import sys, numpy; print(f"Python {sys.version.split()[0]}, numpy {numpy.__version__}")')"
