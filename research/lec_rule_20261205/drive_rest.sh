#!/bin/bash
# Launch the remaining DEC-178 checks when RAM allows: regression groups 1 and 2, equiv configs, re-synthesis.
IP=/c/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/016_CAN_Controller; R=$IP/research/lec_rule_20261205
export PATH="/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH"
freegb(){ powershell -NoProfile -Command "[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,2)" | tr -d '\r'; }
waitram(){ while :; do f=$(freegb); awk -v f="$f" -v t="$1" 'BEGIN{exit !(f>=t)}' && return; sleep 60; done; }
log(){ echo "$(date +%H:%M:%S) $*" | tee -a $R/drive_rest.log; }
while tasklist | grep -q "yosys.exe.*27280\|^yosys.exe *27280"; do sleep 30; done
log "mutant done"
waitram 2.0; log "start g1 free=$(freegb)"; (cd $IP; python verification/env/run_system_suite.py @$R/reg_g1.txt > $R/regress59_g1.log 2>&1; echo "$(date +%H:%M:%S) g1 exit $?" >> $R/drive_rest.log) &
sleep 300
waitram 2.0; log "start g2 free=$(freegb)"; (cd $IP; python verification/env/run_system_suite.py @$R/reg_g2.txt > $R/regress59_g2.log 2>&1; echo "$(date +%H:%M:%S) g2 exit $?" >> $R/drive_rest.log) &
for c in default pipe1 pipe2 txbuf24 txbuf1 txc txbuf24_pipe2_txc notrtx_noevt; do
  waitram 2.5; log "equiv $c start free=$(freegb)"; (cd $R; python equiv_txh.py $c >> $R/drive_rest.log 2>&1)
done
for n in full min full_pipe2; do
  waitram 2.5; log "synth $n start"; (cd $IP/research/config_area_20261205; python synth_cfg.py $n >> $R/drive_rest.log 2>&1)
done
wait; log "ALL DONE"
