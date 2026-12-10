#!/bin/bash

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CLONE_PATH="$(dirname "$SCRIPT_DIR")"
REPO_bin="$CLONE_PATH/bin"
CLONE="$(basename "$CLONE_PATH")"

if [[ "$CLONE" != "MCCE4" && "$CLONE" != "MCCE4-Alpha" ]]; then
  echo ""
  echo "'$CLONE' is not recognized as a valid MCCE4 clone for this quick install script."
  exit 1
fi

echo "$CLONE 'Quick Install' Script"

if [[ "$(uname -s)" != "Linux" ]]; then
  echo ""
  echo "$CLONE only runs on Linux platforms."
  exit 1
fi

echo ""
echo "If you encounter any problems with this script, please, open an issue here:"
echo "https://github.com/GunnerLab/$CLONE/issues/new?title=quick_install.sh&template=bug_report.md"
echo ""

VENV_DIR="${MCCE4_VENV:-$CLONE_PATH/.venv}"
export MCCE4_VENV="$VENV_DIR"

# Note: legacy code block below; there used to be an option for an alternate env name.
# Use the -h switch to get help on usage.
help_msg() {
  echo ""
  echo "Usage:"
  echo "bash ./MCCE_bin/$(basename "$0")"
  echo ""
  echo "Help option:"
  echo " -h  : Display this help message & exit."
  echo "     : Creates (or reuses) a Python venv at \$MCCE4_VENV (default: $CLONE_PATH/.venv)"
  echo "     : with numpy only (requirements-min.txt); no conda. Needs python3 >= 3.10 with venv."
  echo "     : The NGPB PB solver is a native executable ('ngpb' on PATH, or \$NGPB_EXE) that is"
  echo "     : built separately with ngpb_native/build_ngpb.sh; this script only checks for it."
  echo "     : To have the venv recreated, first remove it:  rm -rf $VENV_DIR"
  echo ""
  exit 0
}
# Process options
while getopts "h" opt; do
  case $opt in
    h) help_msg ;;
    # Exit on invalid options:
    \?) printf "Invalid option: -%s\n" "$OPTARG" >&2
      exit 1
  esac
done

rc_file="$HOME/.bashrc"
if [[ ! -f "$rc_file" ]]; then
  touch "$rc_file"
fi

# export lines for the bin folders:
modified=0
export1="export PATH=\"$REPO_bin:\$PATH\""
export2="export PATH=\"$SCRIPT_DIR:\$PATH\""
export3="export PATH=\"$VENV_DIR/bin:\$PATH\""

echo ""
echo "Checking PATH variables..."
# Check if rc file needs updating; export lines with this repo path
# cannot be commented out since they're needed; if so, there added back.
if grep -q "^${export1}" "$rc_file"; then
  echo "  '$CLONE/bin' already in PATH."
else
  echo "$export1" >> "$rc_file"
  modified=1
fi
if grep -q "^${export2}" "$rc_file"; then
  echo "  '$CLONE/MCCE_bin' already in PATH."
else
  echo "$export2" >> "$rc_file"
  modified=1
fi
if grep -qF "${export3}" "$rc_file"; then
  echo "  Python venv '$VENV_DIR' already in PATH."
else
  echo "$export3" >> "$rc_file"
  modified=1
fi
if [[ "$modified" -eq 1 ]]; then
    source "$rc_file"
    cd "$CLONE_PATH"
fi

echo ""
echo "Python venv (numpy only, no conda)..."
bash "$SCRIPT_DIR/make_venv.sh"

echo ""
echo "Checking for the native NGPB solver (ngpb)..."
NGPB_BUILD_SCRIPT="$CLONE_PATH/ngpb_native/build_ngpb.sh"
if [[ -n "${NGPB_EXE:-}" ]]; then
  ngpb_fp=$(command -v "$NGPB_EXE" 2>/dev/null) || ngpb_fp=""
else
  ngpb_fp=$(command -v ngpb 2>/dev/null) || ngpb_fp=""
fi
if [[ -n "$ngpb_fp" && -x "$ngpb_fp" ]]; then
  echo "  ngpb found: $ngpb_fp"
else
  if [[ -n "${NGPB_EXE:-}" ]]; then
    echo "  WARNING: NGPB_EXE='$NGPB_EXE' is not an executable file."
  else
    echo "  WARNING: 'ngpb' was not found on PATH and NGPB_EXE is not set."
  fi
  echo "  step3.py with the default PB solver (-s ngpb) needs it. Build NextGenPB natively with:"
  echo ""
  echo "    bash $NGPB_BUILD_SCRIPT                   # installs /opt/ngpb/bin/ngpb"
  echo "    PREFIX=\$HOME/ngpb bash $NGPB_BUILD_SCRIPT  # custom install location"
  echo ""
  echo "  then add its bin directory to PATH (e.g. export PATH=/opt/ngpb/bin:\$PATH)"
  echo "  or set NGPB_EXE=/opt/ngpb/bin/ngpb."
fi

echo ""
echo "Now you can run these commands (in a new shell, or after: source $rc_file):"
echo ""
echo "  which python      # :: should be $VENV_DIR/bin/python"
echo "  run_mcce4 -h"
echo ""
