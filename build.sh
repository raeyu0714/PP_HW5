#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
root=$PWD
base=84e459e73df4f02aecd044c44e4584d88f4b9b0e
if [[ ! -d UCX-lsalab ]]; then
    git clone --single-branch -b pp2024 https://github.com/NTHU-LSALAB/UCX-lsalab.git UCX-lsalab
    git -C UCX-lsalab checkout --detach "$base"
fi
cd UCX-lsalab
if [[ $(git rev-parse HEAD) != "$base" ]]; then
    echo "Unexpected UCX revision. Check local changes before switching to $base." >&2
    exit 1
fi
if ! git apply --reverse --check "$root/hw5.diff" 2>/dev/null; then
    git apply --check "$root/hw5.diff"
    git apply "$root/hw5.diff"
fi
mkdir -p build
cd build
if [[ ! -f Makefile ]]; then
    ../configure --prefix="$HOME/ucx-pp" --libdir="$HOME/ucx-pp/lib" --with-go=no
fi
if command -v srun >/dev/null; then
    srun -n 1 -c 8 make -j8 install
else
    make -j8 install
fi
for lib in ucp uct ucm ucs; do
    test -r "$HOME/ucx-pp/lib/lib$lib.so.0"
done
