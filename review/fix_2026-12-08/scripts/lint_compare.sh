#!/bin/sh
# Verilator lint (-Wall, synthesis branch) of m_canfd_top in several builds, for one RTL folder.
# usage: lint_compare.sh <rtl dir> <out dir>
# Prints per build: exit code, %Error count, unique %Warning count (code file line message).
rtl=$1; out=$2
mkdir -p "$out"
export PATH="/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH"
cells=$(ls /c/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/000_Common/rtl_cells/VLSIT_CELL_*.sv)
cd "$rtl" || exit 2
while read -r name g; do
  [ -z "$name" ] && continue
  verilator_bin --lint-only -Wall -Wno-fatal -DVLSIT_SYNTHESIS $cells -f filelist.f --top-module m_canfd_top $g \
    > "$out/$name.txt" 2>&1
  rc=$?
  e=$(grep -c "^%Error" "$out/$name.txt")
  w=$(grep "^%Warning-" "$out/$name.txt" | sed 's/:[0-9]*:[0-9]*:/:/' | sed 's#^\(%Warning-[A-Z0-9_]*\): .*[\\/]#\1: #' | sort -u | wc -l)
  echo "$name rc=$rc errors=$e unique_warnings=$w"
done <<EOF
full
tt -GPARA_CANFD_TT_EN=1 -GPARA_CANFD_TT_L2_EN=1 -GPARA_CANFD_TRIG_NUM=32
saf2_dcls -GPARA_CANFD_SAF_LEVEL=2 -GPARA_CANFD_SAF_DUP_EN=1
tsx16 -GPARA_CANFD_TS_EXT_EN=1 -GPARA_CANFD_TS_W=16
min -GPARA_CANFD_FD_EN=0 -GPARA_CANFD_NISO_EN=0 -GPARA_CANFD_RTR_EN=0 -GPARA_CANFD_TDC_EN=0 -GPARA_CANFD_TXEVT_EN=0 -GPARA_CANFD_TRTX_EN=0 -GPARA_CANFD_TS_EN=0 -GPARA_CANFD_TOUT_EN=0 -GPARA_CANFD_DMA_EN=0 -GPARA_CANFD_PN_EN=0 -GPARA_CANFD_RED_EN=0 -GPARA_CANFD_IRQ_INJ_EN=0 -GPARA_CANFD_RXFIFO_NUM=1 -GPARA_CANFD_RXBUF_MAX=0 -GPARA_CANFD_TXBUF_MAX=4 -GPARA_CANFD_MRAM_AW=10 -GPARA_CANFD_RXHOLD_DEPTH=2 -GPARA_CANFD_DATA_MAX=8
EOF
