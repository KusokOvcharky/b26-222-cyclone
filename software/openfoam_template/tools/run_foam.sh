#!/usr/bin/env bash
# OpenFOAM runs in /tmp because a Windows project path can contain spaces.
dst=$(pwd -P)
if ! command -v pimpleFoam >/dev/null; then
    setup=${FOAM_BASHRC:-/usr/lib/openfoam/openfoam2606/etc/bashrc}
    if [[ ! -r "$setup" ]]; then
        echo 'OpenFOAM setup not found. Set FOAM_BASHRC to the OpenFOAM etc/bashrc file.' >&2
        exit 1
    fi
    source "$setup" || exit 1
fi
set -e
run=$(mktemp -d "${TMPDIR:-/tmp}/cn15.XXXXXXXX")
trap 'rm -rf -- "$run"' EXIT
cp -R -- "$dst/0" "$dst/constant" "$dst/system" "$run/"
cd "$run"

if ! checkMesh > "$dst/log.checkMesh" 2>&1 || ! grep -q 'Mesh OK' "$dst/log.checkMesh"; then
    tail -20 "$dst/log.checkMesh" >&2
    exit 1
fi
for dict in system/controlDict system/fvSchemes system/fvSolution constant/transportProperties constant/turbulenceProperties 0/{p,U,k,omega,nut}; do
    foamDictionary "$dict" -keywords > /dev/null
done
if [[ ${1:-} == --check-only ]]; then
    tail -5 "$dst/log.checkMesh"
    exit 0
fi
set -o pipefail
if ! pimpleFoam 2>&1 | dd bs=256K iflag=fullblock status=none > "$dst/log.pimpleFoam"; then
    tail -20 "$dst/log.pimpleFoam" >&2
    exit 1
fi
last=$(foamListTimes -latestTime)
for field in U p phi magU vorticity; do
    [[ -s "$last/$field" ]] || { echo "Missing $last/$field" >&2; exit 1; }
done
awk '
    /^Time = / {steps++}
    /^Courant Number mean:/ {if ($NF > peak+0) peak=$NF+0}
    /^PIMPLE: not converged within/ {miss++}
    END {
        if (!steps) exit 1
        print "steps,outerLimitSteps,maxCourant"
        printf "%d,%d,%.10g\n", steps,miss,peak
    }
' "$dst/log.pimpleFoam" > "$dst/solver_stats.csv"

for dir in [0-9]* postProcessing; do
    if [[ -d "$dir" && "$dir" != 0 ]]; then
        cp -R -- "$dir" "$dst/"
    fi
done
