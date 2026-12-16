#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
[[ -z ${SLURM_JOB_ID:-} ]] || { echo "Run on the Nova login node outside an allocation"; exit 1; }
if ! type module >/dev/null 2>&1; then source /etc/profile; fi
module load mpi/openmpi/ucx-pp
set -u
export REPEATS=${REPEATS:-3}
[[ $REPEATS =~ ^[1-9][0-9]*$ ]] || exit 2
for cmd in sbatch python3 mpiucx ucx-judge; do command -v "$cmd"; done
mkdir -p results
out=$(mktemp -d "$PWD/results/$(date +%Y%m%d-%H%M%S)-XXXX")
echo "Results: $out"
git rev-parse HEAD > "$out/revision.txt"
./build.sh > "$out/build.log" 2>&1 || { tail -40 "$out/build.log"; exit 1; }
unset UCX_TLS UCX_NET_DEVICES UCX_PROTO_ENABLE
rc=0
for mode in single multi; do
    nodes=1
    if [[ $mode == multi ]]; then nodes=2; fi
    echo "Waiting for $mode ($nodes nodes)"
    sbatch --wait --nodes="$nodes" --ntasks=2 --ntasks-per-node="$((2/nodes))" \
        --output="$out/$mode-%j.log" multinode.sbatch "$out" "$mode" || rc=1
done
python3 summarize.py "$out" "$REPEATS" || rc=1
echo "Running ucx-judge. Check the official verdict below."
ucx-judge 2>&1 | tee "$out/judge.log" || rc=1
echo "Results: $out"
exit "$rc"
