#!/bin/sh
# usage: build_sys.sh TOPMODULE [extra verilator args]; run from the rtl folder
TOP=$1; shift
export PATH="/c/Users/PC/Tools/msys64/ucrt64/bin:/c/Users/PC/Tools/msys64/usr/bin:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH"
export VERILATOR_ROOT=C:/Tools/oss-cad-suite/share/verilator
rm -rf ../verification/build/$TOP
verilator_bin.exe --binary --timing -Wno-fatal -Wno-lint -Wno-style -j 0 --top-module $TOP --Mdir ../verification/build/$TOP \
  -MAKEFLAGS PYTHON3=C:/Users/PC/AppData/Local/Programs/Python/Python312/python.exe -CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0 \
  -f filelist.f -I../verification/sys ../verification/sys/can_node.sv ../verification/sys/can_bus.sv ../verification/sys/$TOP.sv "$@" \
  > ../verification/build/$TOP.log 2>&1
tail -1 ../verification/build/$TOP.log | cut -c1-160
