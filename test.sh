#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/UCX-lsalab/test/mpi"
export LD_LIBRARY_PATH="$HOME/ucx-pp/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
for proto in y n; do
    for tls in self self,tcp '^sysv,posix,tcp,cma'; do
        output=$(UCX_TLS="$tls" UCX_PROTO_ENABLE="$proto" mpirun --mca pml ucx \
            --mca pml_ucx_tls any --mca pml_ucx_devices any -np 1 ./mpi_hello.out)
        printf '%s\n' "$output"
        awk -v expected="UCX_TLS=$tls" '
            /^UCX_TLS=/ { if ($0 != expected || pending) exit 1
                          pending=1; count++; next }
            pending { if ($0 !~ /self cfg#0 tag\(self\/memory[^)]*\)/) exit 1
                      pending=0 }
            /Hello world/ { hello=1 }
            END { if (pending || count != 1 || !hello) exit 1 }
        ' <<< "$output"
    done
done
