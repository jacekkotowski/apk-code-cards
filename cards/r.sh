#!/bin/bash
# Installs the R that runs the cards (cards/r-lock.txt) into a folder and prints what to put first in PATH.   PATH=$(bash cards/r.sh ~/r):$PATH
set -e
L=$(cd "$(dirname "$0")" && pwd)/r-lock.txt; mkdir -p "$1"; cd "$1"; D=$PWD
if [ ! -x env/bin/Rscript ]; then
  curl -fsSL --retry 3 -o mm.tar.bz2 https://conda.anaconda.org/conda-forge/linux-64/micromamba-2.10.0-1.tar.bz2
  echo "ac4e93e4e20c41525042e7c789efc6a3a615a954dfed52afebe83ddafe4199ad  mm.tar.bz2" | sha256sum -c --quiet - >&2
  tar -xjf mm.tar.bz2 bin/micromamba
  MAMBA_ROOT_PREFIX="$D/root" bin/micromamba create -y -q -p "$D/env" --file "$L" >&2
  rm -rf root bin mm.tar.bz2
fi
mkdir -p bin; ln -sf ../env/bin/Rscript bin/Rscript; echo "$D/bin"
