#!/bin/bash
#SBATCH --job-name=ucx-hw5
#SBATCH --partition=mixed
#SBATCH --nodes=2
#SBATCH --ntasks-per-node=1
#SBATCH --time=00:10:00
set -eo pipefail
cd "$SLURM_SUBMIT_DIR"
if ! type module >/dev/null 2>&1; then source /etc/profile; fi
module load mpi/openmpi/ucx-pp
set -u
out=$1
mode=$2
mpi=$PWD/UCX-lsalab/test/mpi
osu=$mpi/osu/pt2pt
unset UCX_TLS UCX_NET_DEVICES UCX_PROTO_ENABLE
export UCX_LOG_LEVEL=error
echo "$SLURM_JOB_ID $SLURM_JOB_NODELIST"
srun -n 2 hostname
"$HOME/ucx-pp/bin/ucx_info" -v
"$HOME/ucx-pp/bin/ucx_info" -d > "$out/$mode-devices.log"
ldd "$mpi/send_recv.out"
failed=0
run() {
    local file=$out/$1.log
    shift
    printf '%q ' "$@" ; echo
    if ! "$@" > "$file" 2>&1; then
        echo "FAILED $file"
        tail -20 "$file"
        failed=1
        return 0
    fi
    touch "$file.ok"
}
if [[ $mode == single ]]; then
    if cc -I"$HOME/ucx-pp/include" trace_ep.c -L"$HOME/ucx-pp/lib" -lucp -lucs -o "$out/trace_ep"; then
        run trace srun -n 1 env UCX_TLS=self "$out/trace_ep"
    else
        failed=1
    fi
    run hello mpiucx -np 1 -x UCX_TLS=tcp "$mpi/mpi_hello.out"
    run local mpiucx -n 2 -x UCX_TLS=all "$mpi/send_recv.out"
    run info mpiucx -np 2 -x UCX_LOG_LEVEL=info "$mpi/mpi_hello.out"
    cases=(default tcp sm,self)
else
    run remote mpiucx -n 2 "$mpi/send_recv.out"
    cases=(tcp)
fi
for ((i=1;i<=REPEATS;i++)); do
    for ((j=0;j<${#cases[@]};j++)); do
        tls=${cases[(i+j-1)%${#cases[@]}]}
        flags=()
        if [[ $tls != default ]]; then flags=(-x "UCX_TLS=$tls"); fi
        for test in latency bw; do
            run "$mode-$tls-$test-$i" mpiucx -n 2 "${flags[@]}" "$osu/osu_$test"
        done
    done
done
exit "$failed"
