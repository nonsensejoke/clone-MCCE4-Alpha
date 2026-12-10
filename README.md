# Multi-Conformation Continuum Electrostatics

<p align="center">
  <img src="docs/images/mcce_logo1.png" alt="MCCE Logo" style="max-width: 100%; height: auto;">
</p>

# Welcome to MCCE4-Alpha!  
Please see our CHANGELOG at the bottom for the latest updates!

# [__📖 MCCE4-Alpha Tutorial__](https://gunnerlab.github.io/mcce4_tutorial/)

Comprehensive documentation covering:
- Installation
- Guide: Detailed explanations of all settings
- Example Projects

## __Installation__

> **NGPB is now a native executable (no Apptainer).**
> Earlier versions ran the default PB solver, NGPB (NextGenPB), from an Apptainer image
> (`NextGenPB_MCCE4.sif`) and could wrap all of MCCE4 in a `mcce4-alpha.sif` container.
> That approach has been replaced: `step3.py -s ngpb` now calls a natively compiled `ngpb`
> executable directly, so MCCE4 also runs inside unprivileged Docker containers or on
> clusters where Apptainer is not available. Apptainer and `.sif` images are no longer used.

> **This branch (`native-ngpb-min`) installs no conda.** On Linux, `setup.sh` and
> `MCCE_bin/quick_install.sh` create a Python venv with **numpy only**
> (`requirements-min.txt`, via `MCCE_bin/make_venv.sh`). See *Minimal Python environment* below
> for what that covers. macOS (`setup_mac.sh`, Lima VM) still uses the `mc4` conda env.

MCCE4 needs:
  * Python >= 3.10 with numpy, in a venv (`.venv` in the clone by default; `MCCE4_VENV` to override);
  * the compiled MCCE4 binaries (`make` builds `bin/mcce`);
  * for the default PB solver (`step3.py -s ngpb`): a native `ngpb` executable from
    NextGenPB_v1.0.0. DELPHI, ZAP and APBS do not need it.

#### Native NGPB (`ngpb`)
`ngpb` is built with the script `ngpb_native/build_ngpb.sh` in this repository
(Ubuntu 24.04, needs root for apt; see `ngpb_native/README.md`). By default it installs
`/opt/ngpb/bin/ngpb`; set `PREFIX` to install elsewhere:
```bash
bash ngpb_native/build_ngpb.sh                    # -> /opt/ngpb/bin/ngpb
PREFIX=$HOME/ngpb bash ngpb_native/build_ngpb.sh  # -> $HOME/ngpb/bin/ngpb
```
MCCE4 looks for the executable in this order:
  1. the `NGPB_EXE` environment variable (full path to the `ngpb` binary);
  2. `ngpb` on your `PATH`.
```bash
export PATH=/opt/ngpb/bin:$PATH        # or:
export NGPB_EXE=/opt/ngpb/bin/ngpb
```
`step3.py -s ngpb` stops at the start with a clear error if neither is available.
Each ngpb run is a single process (no `mpirun`) and single-threaded (`OMP_NUM_THREADS=1`
and `OPENBLAS_NUM_THREADS=1` are set unless you set them yourself); parallelism comes from
step3's `-p` option, which runs that many conformers at once.
`make ngpb` only checks that `ngpb` can be found.

#### Minimal Python environment (numpy only)
```bash
sudo apt-get install python3 python3-venv     # Debian/Ubuntu, if not installed yet
bash MCCE_bin/make_venv.sh                    # -> .venv with numpy (setup.sh runs this for you)
export PATH="$PWD/.venv/bin:$PATH"            # 'python' must be the venv's (setup.sh adds this to ~/.bashrc)
```
Covered: `step1.py`–`step4.py` and `run_mcce4` with the NGPB, DELPHI and APBS solvers, and
the tools that only need numpy or the standard library.
Not covered (they import packages that are only in `mc4.yml`; checked by running each tool with `-h` in the venv):

| Tool | Missing package |
|---|---|
| `step5.py`, `fitpka.py`, `vdw` | scipy |
| `getpdb`, `protinfo`, `p_batch` | requests |
| `pro_batch`, `read_pkl.py` | pandas |
| `interaction_graph.py`, `symmetry_stat.py` | networkx / matplotlib |
| `vmd_interface.py` | vtk |
| ZAP solver (`step3.py -s zap`), `oe_*.py` | openeye-toolkits |
| `cif2pdb_PyMOL`, the agent, the GUI | pymol / agent packages |

For those, install the full conda environment instead (`conda env create -f mc4.yml`).
To fetch a PDB file without `getpdb`, download it directly, e.g.
`curl -O https://files.rcsb.org/download/4LZT.pdb`.

#### If you have sudo access or would like a system-wide installation of the needed softwares:
The file `MCCE_bin/sudo_install.txt` has the necessary information for you or your sys admin to install the packages. To display the file, run this command:
```
 cat ./MCCE_bin/sudo_install.txt
```

## __Quick Installation__
#### "Quick Install" script `MCCE_bin/quick_install.sh`:
__Note: The quick install script reuses an existing venv (`.venv` in the clone, or `$MCCE4_VENV`) and only makes sure numpy is installed.__
If you need to re-create it, to troubleshoot an installation issue, for example, run this command before running the script:
```
 rm -rf .venv
```

  1. Clone this repo, then cd into it with this command:
  ```
   git clone https://github.com/GunnerLab/MCCE4-Alpha.git; cd MCCE4-Alpha;
  ```

  2. Run the `quick_install.sh` script to create the Python venv for MCCE4 and check for the native NGPB solver (needs `python3` >= 3.10 with the `venv` module, e.g. `apt-get install python3-venv`):
  ```
   bash ./MCCE_bin/quick_install.sh
  ``` 

### What this script does:
  - Creates a Python venv (`.venv`, or `$MCCE4_VENV`) and pip-installs `requirements-min.txt` (numpy) into it; no conda.
  - Checks for the native `ngpb` executable (`NGPB_EXE` or `ngpb` on PATH); if missing, prints how to build it with `ngpb_native/build_ngpb.sh`.
  - Adds export commands to the PATH variable in ~/.bashrc for 'MCCE4-Alpha/bin', 'MCCE4-Alpha/MCCE_bin' and the venv's `bin/`.

## OPTIONAL: MCCE4-Alpha CLI (`mc4`) 

The `mc4` command-line tool runs MCCE4-Alpha commands with the Python venv (`.venv` or `$MCCE4_VENV`) and the MCCE4 `bin/` and `MCCE_bin/` folders on the PATH (on macOS, inside a Lima Linux VM, with the `mc4` conda env there). No `sudo` required.

#### Linux

```bash
# 1. Clone the repository
git clone https://github.com/GunnerLab/MCCE4-Alpha.git
cd MCCE4-Alpha

# 2. Run the setup script
bash setup.sh

# 3. Build/install the native NGPB solver if setup.sh reports it missing (see above)

# 4. Source your shell config (or open a new terminal)
source ~/.bashrc

# 5. You're ready
mc4 step1.py prot.pdb
```

#### macOS

```bash
# 1. Clone the repository
git clone https://github.com/GunnerLab/MCCE4-Alpha.git
cd MCCE4-Alpha

# 2. Run the macOS setup script
bash setup_mac.sh

# 3. Source your shell config (or open a new terminal)
source ~/.zshrc    # or ~/.bashrc

# 4. You're ready
mc4 step1.py prot.pdb
```

---

### What the Setup Scripts Do

#### `setup.sh` (Linux)

1. **Creates/updates the Python venv** (`.venv`, or `$MCCE4_VENV`) with numpy only (`MCCE_bin/make_venv.sh`, `requirements-min.txt`). No conda.
2. **Builds the MCCE4 binaries** natively with `make` (requires `gcc`/`g++`, e.g. `build-essential`), and links `bin/delphi` to `bin/delphi_precompiled` if needed.
3. **Updates your PATH** — adds the venv's `bin/`, `bin/` and `MCCE_bin/` to your `~/.bashrc` so `mc4` and the MCCE tools are available in new terminals.
4. **Checks for the native NGPB solver** (`NGPB_EXE` or `ngpb` on PATH) and, if it is missing, prints how to build it with `ngpb_native/build_ngpb.sh`.

| Flag | Effect |
|------|--------|
| *(none)* | Smart re-run — skips steps that are already complete |
| `--rebuild` | Force a rebuild of the MCCE4 binaries |

#### `setup_mac.sh` (macOS)

The script sets up a lightweight Linux VM via [Lima](https://lima-vm.io/):

1. **Installs Lima & QEMU** via Homebrew.
2. **Creates an Ubuntu 24.04 VM** (`mcce4`) with compilers and conda, and your home directory mounted read-write.
3. **Builds MCCE4** inside the VM.
4. **Checks for the native NGPB solver** inside the VM; if missing, prints how to build it there with `ngpb_native/build_ngpb.sh`.
5. **Updates your PATH** — adds `bin/` to your `~/.zshrc` (or `~/.bashrc`).

Your local code edits on macOS are instantly visible inside the VM — no rebuild needed.

| Flag | Effect |
|------|--------|
| *(none)* | Smart re-run — skips completed steps |
| `--rebuild` | Delete the VM and start fresh |

---

### Usage

```bash
mc4 <command> [args...]
```

**Examples:**

```bash
mc4 step1.py <pdbfile>         # Run step 1
mc4 step2.py                   # Run step 2
mc4 step3.py                   # Run step 3 (PB solver; default ngpb)
mc4 step4.py                   # Run step 4
mc4 getpdb 4pti                # Fetch a PDB file
mc4 which python               # Check which Python is used
mc4 --shell                    # Open an interactive shell with the venv on PATH
```

---

### How `mc4` Auto-Detects Its Mode

| Platform | Condition | Mode |
|----------|-----------|------|
| macOS | Lima VM `mcce4` exists | **Lima** — routes through `limactl shell` |
| Linux, or macOS without the VM | — | **Native** — runs commands directly with the Python venv (`.venv` or `$MCCE4_VENV`) |

> All solvers, including NGPB, work in native mode once `ngpb` is on PATH (or `NGPB_EXE` is set).
> The `-d` (dev mode) flag is accepted for backward compatibility but is no longer needed: local code is always used.

---

### Troubleshooting

#### `NGPB executable not found` / `'ngpb' was not found on PATH`

`step3.py -s ngpb` could not find the native solver. Build it (see *Native NGPB* above) and either add its
`bin` directory to `PATH` or set `NGPB_EXE`:

```bash
export NGPB_EXE=/opt/ngpb/bin/ngpb
```

DELPHI and APBS will still work even if NGPB is unavailable (`step3.py -s delphi`).

#### Lima VM issues (macOS)

```bash
# Check VM status
limactl list

# Restart the VM
limactl stop mcce4 && limactl start mcce4

# Full reset
bash setup_mac.sh --rebuild
```

## Environment update (01-08-2026):
If your 'mc4' environment predates 01-08-2026, run these commands to update it:
  ```bash
  CLONE=$(dirname $(dirname "$(python3 -c "import os, sys; print(os.path.realpath(sys.argv[1]))" "$(which ms_protonation)")"));
  conda env update -n mc4 -f "$CLONE/mc4.yml
  ```

## CHANGELOG:
<!--- NOTE TO EDITOR: Use tis line to indicate that the user must/should update their clone"
  - __Apply changes: cd to your clone, then run `git pull`__
-->
_This section will reflect important changes and will provide you with information on how to apply them; For example, if new python packages are added to the environment file (mc4.yml), then the entry pertaining to that change will list the command(s) to update your environment._ 

* Native NGPB (branch `native-ngpb`):
  - NGPB is now called as a native `ngpb` executable (`NGPB_EXE` or `ngpb` on PATH); Apptainer and the `.sif` images are no longer used.
  - `setup.sh`, `MCCE_bin/quick_install.sh` and `setup_mac.sh` check for `ngpb` instead of installing Apptainer or downloading/building `.sif` images; build `ngpb` with `ngpb_native/build_ngpb.sh`.
  - `mc4` no longer has a Linux container mode.

* 2026-04-15:
  - Feature Merge: MCCE4 Topology Agent
  - __Apply changes: cd to your clone, then run `git pull`__
  
* 2026-04-09:
  - Feature Merge: MCCE4 GUI
  - Feature Merge: Protein Dipole Vectors and Visualization
  - __Apply changes: cd to your clone, then run `git pull`__
 
* 2026-02-20:
  - Feature Merge: Integrated Apptainer/Singularity containerization for the MCCE4-Alpha CLI tool.
  - Automated environment setup and image building via setup.sh to ensure cross-platform portability.
  - __Apply changes: cd to your clone, then run `git pull`__
  - __Apply changes: run `./setup.sh` to build the new container image__

* 2026-01-30:
  - Updated submit_mcce4.sh and driver_mcce4.sh to pass environment
  - __Apply changes: cd to your clone, then run `git pull`__

* 2026-01-26:
  - Added `numba` in env file:
  - __Apply changes: cd to your clone, then run `git pull`__
  - __Apply changes: run these commands:__
  ```
  CLONE=$(dirname $(dirname "$(python3 -c "import os, sys; print(os.path.realpath(sys.argv[1]))" "$(which mcce)")"));
  conda env update -n mc4 -f $CLONE/mc4.yml
  ```

* 2026-01-20:
  - Comprehensive update of the tutorial site
  - Minimized README file


* 2026-01-08:
  - Updated python dependencies in mc4.yml
  - __Apply changes: run these commands:__
  ``` 
  CLONE=$(dirname $(dirname "$(python3 -c "import os, sys; print(os.path.realpath(sys.argv[1]))" "$(which mcce)")"));
  conda env update -n mc4 -f "$CLONE/mc4.yml
  ```

* 2025-11-25:
  - step1.py: Added error trapping on atom.loadline call
  - mfe.py: Updated & moved to MCCE_bin
  - __Apply changes: cd to your clone, then run `git pull`__

* 2025-11-11:
  - Fixed deleterious typo in bin/pdbs_interfaces.py
  - __Apply changes: cd to your clone, then run `git pull`__

* 2025-10-30:
  - Updated README: Added CHANGELOG, link to sudo_install.txt
  - Added topologies for SO4 and PO4 in param/.
  - Updated bin/step3.py with longer timeout value
  - Updated MCCE_bin/quick_install.sh
  - __Apply changes: cd to your clone, then run `git pull`__

---

## Help us improve MCCE4
This is a testing version of MCCE4 development. 
Please let us know about questions, comments or report any issues you encounter [here](https://github.com/GunnerLab/MCCE4-Alpha/issues).
Thank You and we hope you enjoy using MCCE4!  

## MCCE Wiki
[Learn about MCCE, installation, available tools, and research done with MCCE.](https://mccewiki.levich.net) (under construction)

---

Copyright (C) 2024 GunnerLab
This software is distributed under the terms the terms of the MIT licence
