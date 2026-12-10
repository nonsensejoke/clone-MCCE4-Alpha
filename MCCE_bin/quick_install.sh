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

ENV_NAME="mc4"   # single env, mc4dev was removed
YML="mc4.yml"

# Note: legacy code block below; there used to be an option for an alternate env name.
# Use the -h switch to get help on usage.
help_msg() {
  echo ""
  echo "Usage:"
  echo "bash ./MCCE_bin/$(basename "$0")"
  echo ""
  echo "Help option:"
  echo " -h  : Display this help message & exit."
  echo "     : Note: If you already have a conda environment named '$ENV_NAME', it is reused as is;"
  echo "     : yet, the '$ENV_NAME' env will need to comply with the requirements in $CLONE_PATH/$YML."
  echo "     : The NGPB PB solver is a native executable ('ngpb' on PATH, or \$NGPB_EXE) that is"
  echo "     : built separately with ngpb_native/build_ngpb.sh; this script only checks for it."
  echo "     : To have it recreated, first remove it by running this command (conda required):"
  echo "     :  conda env remove -n $ENV_NAME"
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

echo ""
echo "Checking for conda..."
CONDA_FOUND=0
DO_CONDA=0
if command -v conda >/dev/null 2>&1; then
  echo "  Conda found."
  CONDA_FOUND=1
else
  echo "STOP: conda is required, but not found on your system."
  echo "TODO: Please, install miniconda with the following commands (with lines 2-4 obtained "
  echo "      from this site: https://www.anaconda.com/docs/getting-started/miniconda/install), "
  echo "      then re-run this quick install script:"
  echo ""
  # Note: in the third line below, -b :: batch mode: yes to all questions
  echo "  cd ~; "
  echo "  curl -OL https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh; "
  echo "  bash ~/Miniconda3-latest-Linux-x86_64.sh -b; "
  echo "  ~/miniconda3/bin/conda init bash; "
  echo "  source ~/.bashrc; "
  echo "  cd $CLONE_PATH "
  echo ""
  exit 1
fi

rc_file="$HOME/.bashrc"
if [[ ! -f "$rc_file" ]]; then
  touch "$rc_file"
fi

# export lines for the bin folders:
modified=0
export1="export PATH=\"$REPO_bin:\$PATH\""
export2="export PATH=\"$SCRIPT_DIR:\$PATH\""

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
if grep -q "^{$export2}" "$rc_file"; then
  echo "  '$CLONE/MCCE_bin' already in PATH."
else
  echo "$export2" >> "$rc_file"
  modified=1
fi
if [[ "$modified" -eq 1 ]]; then
    source "$rc_file"
    cd "$CLONE_PATH"
fi

if [[ "$CONDA_FOUND" -eq 1 ]]; then
  echo ""
  echo "Conda environment checks..."
  ENVS="$(conda env list)"
  # check if env with default ENV_NAME already exists:
  if echo "$ENVS" | grep -q "^${ENV_NAME}\s\+"; then
    echo "  OK: conda env '$ENV_NAME' already exists."
    DO_CONDA=1
  else
    echo "  Creating a dedicated conda env with default name: $ENV_NAME"
    conda env create -f "$CLONE_PATH/$YML"
    DO_CONDA=1
  fi
fi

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

if [[ "$DO_CONDA" -eq 1 ]]; then
  echo ""
  echo "Now you can run these commands:"
  echo ""
  echo "  conda activate $ENV_NAME"
  echo "  which getpdb      # :: check tool is found via PATH"
  echo "  getpdb -h         # :: check several python requirements"
  echo ""
fi
