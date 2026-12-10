#!/usr/bin/env bash
# =============================================================================
# build_ngpb.sh — build NextGenPB (ngpb) natively for MCCE4, without Apptainer.
#
# Target: Ubuntu 24.04 (plain Docker container or host). Dynamic build: system
# libraries come from apt, the rest is built from source into $PREFIX and found
# through RPATH, so "$PREFIX/bin/ngpb" runs directly with no LD_LIBRARY_PATH.
#
# Mirrors what the official NextGenPB_v1.0.0 image contains (concept-lab
# NextGenPB tag NextGenPB_v1.0.0 + NanoShaper + LIS + octave_file_io + bimpp),
# following upstream Dockerfile_ubuntu / local_settings_ubuntu.mk, with:
#   - NextGenPB from concept-lab tag NextGenPB_v1.0.0 (same as MCCE4 uses),
#   - NanoShaper pinned to the exact commit found inside the official
#     NextGenPB_v1.0.0 image (master @ 845dd022, 2025-06-13, "v0.8"; later
#     master/patch-based commits change the surface code substantially),
#   - octave version detected at build time instead of hard-coded 8.4.0,
#   - generic CPU flags (-O2 -mtune=generic), never -march=native.
#
# Sources: the source archives of NanoShaper, LIS, octave_file_io, bimpp and
# NextGenPB are kept in third_party/ next to this script (checked against
# third_party/SHA256SUMS), so no download is needed for them. Anything missing
# there is downloaded from upstream instead (unless OFFLINE=1). Only the 'deps'
# stage (apt) needs network access.
#
# Usage:
#   sudo ./build_ngpb.sh [stage ...]
# Stages (default "all" = every stage in this order):
#   deps            apt-get install the build/runtime dependencies (needs root)
#   nanoshaper      build libNanoShaper.so
#   lis             build LIS (MPI-enabled)
#   octave_file_io  build octave_file_io
#   bimpp           build bimpp (NextGenPB branch)
#   ngpb            build NextGenPB and install $PREFIX/bin/ngpb
#   check           verify libraries resolve and run a small MCCE-style test
#   clean           remove $BUILD_DIR
#
# Environment overrides:
#   PREFIX=/opt/ngpb          install prefix
#   BUILD_DIR=/tmp/ngpb-build work directory for sources and objects
#   JOBS=$(nproc)             parallel make jobs
#   OPT_FLAGS="-O2 -mtune=generic"
#   NGPB_REF=NextGenPB_v1.0.0
#   NANOSHAPER_REF=845dd02249bc12a5d631470f4009ad1f65ae8e95 (full SHA required)
#   THIRD_PARTY_DIR=<script dir>/third_party   local source archives
#   OFFLINE=1                 never download sources; fail if one is missing
#   ALLOW_ANY_OS=1            skip the Ubuntu 24.04 check
# =============================================================================
set -euo pipefail

PREFIX="${PREFIX:-/opt/ngpb}"
BUILD_DIR="${BUILD_DIR:-/tmp/ngpb-build}"
JOBS="${JOBS:-$(nproc)}"
OPT_FLAGS="${OPT_FLAGS:--O2 -mtune=generic}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THIRD_PARTY_DIR="${THIRD_PARTY_DIR:-${SCRIPT_DIR}/third_party}"
OFFLINE="${OFFLINE:-0}"

NGPB_BASE="https://github.com/concept-lab/NextGenPB"
NGPB_REF="${NGPB_REF:-NextGenPB_v1.0.0}"
# Commit of the default tag (the archive has no .git to read it from).
if [[ "$NGPB_REF" == NextGenPB_v1.0.0 ]]; then
    NGPB_COMMIT="00c5e01dc5ffb0c3a3362761fa612aceef986fa8"
else
    NGPB_COMMIT="unknown (ref ${NGPB_REF})"
fi
# gitlab.iit.it drops long git transfers (the repo is large), so NanoShaper is
# fetched as a GitLab archive of just src/ plus CMakeLists_so.txt at a full SHA.
NANOSHAPER_BASE="https://gitlab.iit.it/SDecherchi/nanoshaper"
NANOSHAPER_REF="${NANOSHAPER_REF:-845dd02249bc12a5d631470f4009ad1f65ae8e95}"
LIS_VERSION="2.1.6"
LIS_URL="https://www.ssisc.org/lis/dl/lis-${LIS_VERSION}.zip"
OCTAVE_FILE_IO_VERSION="1.0.91"
OCTAVE_FILE_IO_URL="https://github.com/carlodefalco/octave_file_io/archive/refs/tags/v${OCTAVE_FILE_IO_VERSION}.tar.gz"
BIMPP_TAG="NextGenPB-v0.0.01"
BIMPP_URL="https://github.com/carlodefalco/bimpp/archive/refs/tags/${BIMPP_TAG}.tar.gz"

MULTIARCH_LIB="/usr/lib/$(gcc -dumpmachine 2>/dev/null || echo x86_64-linux-gnu)"
INFO_FILE="${PREFIX}/share/ngpb/BUILD_INFO"

export CFLAGS="${OPT_FLAGS}" CXXFLAGS="${OPT_FLAGS}" FCFLAGS="${OPT_FLAGS}" FFLAGS="${OPT_FLAGS}"

fetch() {  # fetch URL OUTFILE, with retries
    curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 -o "$2" "$1"
}

# get_src NAME URL OUTFILE: copy third_party/NAME (after checking its SHA256 in
# third_party/SHA256SUMS) to OUTFILE, or download URL if it is not there.
get_src() {
    local name="$1" url="$2" out="$3" local_file="${THIRD_PARTY_DIR}/$1"
    if [[ -f "$local_file" ]]; then
        local want got
        want="$(awk -v f="$name" '$2 == f || $2 == "*"f {print $1}' "${THIRD_PARTY_DIR}/SHA256SUMS" 2>/dev/null)"
        [[ -n "$want" ]] || die "no SHA256SUMS entry for ${local_file}"
        got="$(sha256sum "$local_file" | awk '{print $1}')"
        [[ "$got" == "$want" ]] || die "checksum mismatch for ${local_file}"
        echo "using local source ${local_file}"
        cp "$local_file" "$out"
    else
        [[ "$OFFLINE" == 1 ]] && die "${local_file} missing and OFFLINE=1"
        echo "downloading ${url}"
        fetch "$url" "$out"
    fi
}

log()  { printf '\n==> %s\n' "$*"; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

record() {  # record "key" "value" into BUILD_INFO
    mkdir -p "$(dirname "$INFO_FILE")"
    touch "$INFO_FILE"
    grep -v "^$1=" "$INFO_FILE" > "${INFO_FILE}.tmp" || true
    printf '%s=%s\n' "$1" "$2" >> "${INFO_FILE}.tmp"
    mv "${INFO_FILE}.tmp" "$INFO_FILE"
}

check_os() {
    [[ "${ALLOW_ANY_OS:-0}" == 1 ]] && return 0
    # shellcheck disable=SC1091
    . /etc/os-release
    if [[ "${ID:-}" != "ubuntu" || "${VERSION_ID:-}" != "24.04" ]]; then
        die "tested on Ubuntu 24.04 only (found ${PRETTY_NAME:-unknown}); set ALLOW_ANY_OS=1 to try anyway"
    fi
}

octave_vars() {
    command -v mkoctfile >/dev/null || die "mkoctfile not found (run the 'deps' stage first)"
    OCT_VERSION="$(mkoctfile -v 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
    OCT_LIBDIR="$(mkoctfile -p OCTLIBDIR)"
    OCT_INCFLAGS="$(mkoctfile --link-stand-alone -p INCFLAGS)"
    OCT_LIBS="$(mkoctfile --link-stand-alone -p OCTAVE_LIBS)"
    OCT_LDFLAGS="$(mkoctfile --link-stand-alone -p LDFLAGS)"
    OCT_RDYNAMIC="$(mkoctfile --link-stand-alone -p RDYNAMIC_FLAG)"
}

# ----------------------------------------------------------------------------
stage_deps() {
    log "Installing apt dependencies"
    [[ $(id -u) -eq 0 ]] || die "the 'deps' stage needs root (apt-get)"
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y --no-install-recommends \
        build-essential gfortran cmake make pkg-config git wget curl ca-certificates \
        unzip bzip2 xz-utils patch file autoconf automake libtool texinfo bison \
        openmpi-bin libopenmpi-dev \
        libopenblas-dev libblas-dev liblapack-dev \
        libmumps-dev libscotch-dev libp4est-dev \
        libcgal-dev libgmp-dev libmpfr-dev libtbb-dev libboost-all-dev \
        octave octave-dev libqhull-dev libarpack2-dev \
        zlib1g-dev libbz2-dev libjson-c-dev libjansson-dev libssl-dev
    apt-get clean
    rm -rf /var/lib/apt/lists/*
}

stage_nanoshaper() {
    log "Building NanoShaper (${NANOSHAPER_REF})"
    [[ "$NANOSHAPER_REF" =~ ^[0-9a-f]{40}$ ]] || die "NANOSHAPER_REF must be a full 40-character commit SHA"
    local src="${BUILD_DIR}/nanoshaper"
    rm -rf "$src"
    mkdir -p "$src"
    get_src "nanoshaper-${NANOSHAPER_REF}-src.tar.gz" \
        "${NANOSHAPER_BASE}/-/archive/${NANOSHAPER_REF}/nanoshaper-${NANOSHAPER_REF}.tar.gz?path=src" \
        "${BUILD_DIR}/nanoshaper-src.tar.gz"
    tar -xzf "${BUILD_DIR}/nanoshaper-src.tar.gz" -C "$src" --strip-components=1
    get_src "nanoshaper-${NANOSHAPER_REF}-CMakeLists_so.txt" \
        "${NANOSHAPER_BASE}/-/raw/${NANOSHAPER_REF}/CMakeLists_so.txt" "$src/CMakeLists.txt"
    [[ -f "$src/src/nanoshaper.h" ]] || die "NanoShaper sources incomplete"
    record nanoshaper_commit "$NANOSHAPER_REF"
    mkdir -p "$src/build_lib"
    (cd "$src/build_lib" && cmake .. -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_C_FLAGS="${OPT_FLAGS}" -DCMAKE_CXX_FLAGS="${OPT_FLAGS}" \
        && make -j"$JOBS")
    mkdir -p "${PREFIX}/lib"
    cp -a "$src"/build_lib/libNanoShaper.so* "${PREFIX}/lib/"
}

stage_lis() {
    log "Building LIS ${LIS_VERSION}"
    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"
    rm -rf "lis-${LIS_VERSION}"
    get_src "lis-${LIS_VERSION}.zip" "$LIS_URL" "lis-${LIS_VERSION}.zip"
    unzip -q -o "lis-${LIS_VERSION}.zip"
    cd "lis-${LIS_VERSION}"
    chmod 755 configure config/install-sh
    ./configure --prefix="$PREFIX" --enable-mpi --enable-shared --disable-static
    make -j"$JOBS"
    make install
    record lis_version "$LIS_VERSION"
}

stage_octave_file_io() {
    log "Building octave_file_io ${OCTAVE_FILE_IO_VERSION}"
    octave_vars
    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"
    rm -rf "octave_file_io-${OCTAVE_FILE_IO_VERSION}"
    get_src "octave_file_io-${OCTAVE_FILE_IO_VERSION}.tar.gz" "$OCTAVE_FILE_IO_URL" \
        "octave_file_io-${OCTAVE_FILE_IO_VERSION}.tar.gz"
    tar -xzf "octave_file_io-${OCTAVE_FILE_IO_VERSION}.tar.gz"
    cd "octave_file_io-${OCTAVE_FILE_IO_VERSION}"
    ./autogen.sh
    mkdir -p build && cd build
    ../configure --prefix="$PREFIX" \
        --with-octave-home=/usr/bin \
        LDFLAGS="-L${OCT_LIBDIR} -Wl,-rpath,${OCT_LIBDIR}" \
        CC=mpicc CXX=mpicxx
    make -j"$JOBS"
    make install
    record octave_version "$OCT_VERSION"
    record octave_file_io_version "$OCTAVE_FILE_IO_VERSION"
}

stage_bimpp() {
    log "Building bimpp ${BIMPP_TAG}"
    octave_vars
    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"
    rm -rf "bimpp-${BIMPP_TAG}"
    get_src "bimpp-${BIMPP_TAG}.tar.gz" "$BIMPP_URL" "bimpp-${BIMPP_TAG}.tar.gz"
    tar -xzf "bimpp-${BIMPP_TAG}.tar.gz"
    cd "bimpp-${BIMPP_TAG}"
    ./autogen.sh
    mkdir -p build && cd build
    ../configure --prefix="$PREFIX" \
        CPPFLAGS="-I/usr/include ${OCT_INCFLAGS} -DOMPI_SKIP_MPICXX -DHAVE_OCTAVE_44 -DBIM_TIMING" \
        LDFLAGS="-L${MULTIARCH_LIB} -L${OCT_LIBDIR} -Wl,-rpath,${OCT_LIBDIR} -L${PREFIX}/lib -Wl,-rpath,${PREFIX}/lib" \
        --with-blas-lapack="-lopenblas" \
        --with-octave_file_io-home="$PREFIX" \
        --with-octave-home=/usr/bin \
        --with-p4est-home="$MULTIARCH_LIB" \
        --with-lis-home="$PREFIX" \
        --with-mumps-home="$MULTIARCH_LIB" \
        F77=mpif90 CXX=mpicxx MPICC=mpicc CC=mpicc \
        --with-mumps-extra-libs="-L${MULTIARCH_LIB} -lscotch -lmpi -lmpi_usempif08 -lmpi_usempi_ignore_tkr -lmpi_mpifh -lmpi -lopenblas -lgfortran"
    make -j"$JOBS"
    make install
    record bimpp_tag "$BIMPP_TAG"
}

stage_ngpb() {
    log "Building NextGenPB (${NGPB_REF})"
    octave_vars
    local src="${BUILD_DIR}/nextgenPB"
    rm -rf "$src"
    mkdir -p "$src"
    get_src "NextGenPB-${NGPB_REF}.tar.gz" "${NGPB_BASE}/archive/${NGPB_REF}.tar.gz" \
        "${BUILD_DIR}/NextGenPB-${NGPB_REF}.tar.gz"
    tar -xzf "${BUILD_DIR}/NextGenPB-${NGPB_REF}.tar.gz" -C "$src" --strip-components=1
    record ngpb_ref "$NGPB_REF"
    record ngpb_commit "$NGPB_COMMIT"
    cat > "$src/src/local_settings.mk" <<EOF
# Generated by build_ngpb.sh
CXX=mpicxx
CXXFLAGS=${OPT_FLAGS}
CPPFLAGS=-I${PREFIX}/include \\
 -I${BUILD_DIR}/nanoshaper/src \\
 -I../include -I../addons \\
 ${OCT_INCFLAGS} \\
 -DHAVE_OCTAVE_44 -DOMPI_SKIP_MPICXX -DBIM_TIMING -DUSE_MPI
LDFLAGS=-L${PREFIX}/lib -L${MULTIARCH_LIB} -L${OCT_LIBDIR} \\
 ${OCT_RDYNAMIC} ${OCT_LDFLAGS} \\
 -Wl,-rpath,${PREFIX}/lib -Wl,-rpath,${OCT_LIBDIR}
LIBS=-lNanoShaper -lbim -lbimmumps -lbimlis -lbimp4est \\
 -lbimlinalg -loctave_file_io ${OCT_LIBS} \\
 -llis -ldmumps -lmumps_common \\
 -lscotcherr -lbz2 -lmpi_usempif08 \\
 -lmpi_usempi_ignore_tkr -lmpi_mpifh -lmpi -lp4est -lsc
EOF
    (cd "$src/src" && make clean && make -j"$JOBS" all)
    mkdir -p "${PREFIX}/bin"
    install -m 755 "$src/src/ngpb" "${PREFIX}/bin/ngpb"
    record opt_flags "$OPT_FLAGS"
    record built_on "$(. /etc/os-release && echo "$PRETTY_NAME")"
    record built_at "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}

stage_check() {
    log "Checking ${PREFIX}/bin/ngpb"
    local exe="${PREFIX}/bin/ngpb"
    [[ -x "$exe" ]] || die "$exe not found"
    if ldd "$exe" | grep -q "not found"; then
        ldd "$exe" | grep "not found"
        die "unresolved shared libraries"
    fi
    echo "all shared libraries resolve"

    # Small MCCE-style run: same option layout PBS_NGPB.write_option_file()
    # writes, single process, no mpirun.
    local pqr="${BUILD_DIR}/nextgenPB/data/1CCM.pqr"
    [[ -f "$pqr" ]] || die "test input $pqr missing (run the 'ngpb' stage first)"
    local work
    work="$(mktemp -d)"
    cp "$pqr" "$work/test.pqr"
    cat > "$work/options.pot" <<'EOF'
#Parameters file
[mesh]
mesh_shape=3
scale=1.50
perfil1=0.98
perfil2=0.95
cx_foc=0.00
cy_foc=0.00
cz_foc=0.00
n_grid=20.00
outlevel=1
[../]
[model]
linearized=1
bc_type=2
molecular_dielectric_constant=4.0
solvent_dielectric_constant=80.0
ionic_strength=0.15
T=298.15
calc_energy=1
atoms_write=1
[../]
[surface]
surface_type=0
surface_parameter=1.400
stern_layer_surf=1
stern_layer_thickness=2.000
[../]
[algorithm]
linear_solver = lis
solver_options = -p\ ssor\ -ssor_omega\ 0.51\ -i\ cgs\ -tol\ 1.e-4\ -print\ 2\ -conv_cond\ 2\ -tol_w\ 0
[../]
EOF
    (cd "$work" && OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
        OMPI_ALLOW_RUN_AS_ROOT=1 OMPI_ALLOW_RUN_AS_ROOT_CONFIRM=1 \
        "$exe" --potfile options.pot --pqrfile test.pqr > ngpb.log 2>&1) \
        || { cat "$work/ngpb.log"; die "ngpb test run failed"; }
    grep -i "Polarization energy" "$work/ngpb.log" \
        || { cat "$work/ngpb.log"; die "no 'Polarization energy' line in output"; }
    [[ -s "$work/phi_on_atoms.txt" ]] || die "phi_on_atoms.txt not written"
    echo "test run OK (output in $work)"
    echo
    cat "$INFO_FILE"
}

stage_clean() {
    log "Removing ${BUILD_DIR}"
    rm -rf "$BUILD_DIR"
}

# ----------------------------------------------------------------------------
main() {
    local stages=("$@")
    [[ ${#stages[@]} -eq 0 ]] && stages=(all)
    [[ "${stages[0]}" == all ]] && stages=(deps nanoshaper lis octave_file_io bimpp ngpb check)
    check_os
    mkdir -p "$BUILD_DIR" "$PREFIX"
    for s in "${stages[@]}"; do
        case "$s" in
            deps|nanoshaper|lis|octave_file_io|bimpp|ngpb|check|clean) "stage_$s" ;;
            -h|--help) sed -n '2,47p' "$0"; exit 0 ;;
            *) die "unknown stage: $s" ;;
        esac
    done
}

main "$@"
