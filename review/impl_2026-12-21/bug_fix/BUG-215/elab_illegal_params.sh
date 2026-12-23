#!/bin/sh
# BUG-215 (F-38) structural reproduction: REQ-PARAM-002 requires every illegal parameter value to stop the elaboration
# of m_canfd_top with $error. Each case below elaborates the top with one illegal value (Verilator --lint-only).
# Expected (HDS): every case is REJECTED (non-zero exit with an %Error whose $error text names REQ-PARAM-002). The script prints one line per case and
# "ELAB_CHECK PASS" only when all cases are rejected; an accepted illegal value is a FAIL of the check.
# Run from the IP root in WSL: sh review/impl_2026-12-21/bug_fix/BUG-215/elab_illegal_params.sh
cd rtl || exit 2
# Phase B: -Wno-fatal removed - Verilator 5.054 reports an elaboration-time $error as %Warning-USERERROR, which
# -Wno-fatal would turn into exit 0. The legal default configuration exits 0 with these options.
V=${VERILATOR:-verilator_bin}
fail=0
for g in PARA_CANFD_TXH_PIPE_STAGES=3 PARA_CANFD_TXBUF_MAX=33 PARA_CANFD_TXBUF_MAX=0 PARA_CANFD_TS_W=24 \
         PARA_CANFD_RXF_MAX=1 PARA_CANFD_RXF_MAX=65 PARA_CANFD_RXBUF_MAX=65 PARA_CANFD_TXE_MAX=33 \
         PARA_CANFD_MRAM_AW=7 PARA_CANFD_MRAM_AW=15 PARA_CANFD_DATA_MAX=40 PARA_CANFD_RXFIFO_NUM=3 \
         PARA_CANFD_SAF_LEVEL=3; do
  out=$($V --lint-only --timing -Wno-lint -Wno-style --top-module m_canfd_top -f filelist.f -G$g 2>&1)
  rc=$?
  [ "$g" = PARA_CANFD_TXH_PIPE_STAGES=3 ] && echo "$out" > ../review/impl_2026-12-21/bug_fix/BUG-215/elab_pipe3_output.log
  if [ $rc -ne 0 ] && echo "$out" | grep -q 'REQ-PARAM-002'; then
    echo "REJECTED  $g"
  else
    echo "ACCEPTED  $g   (exit $rc)  <- illegal value elaborates"
    fail=1
  fi
done
if [ $fail -eq 0 ]; then echo "ELAB_CHECK PASS"; else echo "ELAB_CHECK FAIL"; fi
exit $fail
