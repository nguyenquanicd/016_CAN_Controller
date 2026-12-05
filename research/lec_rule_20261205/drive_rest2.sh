#!/bin/bash
IP=/c/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/016_CAN_Controller; R=$IP/research/lec_rule_20261205
export PATH="/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH"
freegb(){ powershell -NoProfile -Command "[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,2)" | tr -d '\r'; }
waitram(){ while :; do f=$(freegb); awk -v f="$f" -v t="$1" 'BEGIN{exit !(f>=t)}' && return; sleep 30; done; }
log(){ echo "$(date +%H:%M:%S) $*" >> $R/drive_rest.log; }
for c in notrtx_noevt pipe1 pipe2_txc; do waitram 1.6; log "equiv $c start free=$(freegb)"; (cd $R; python equiv_txh.py $c >> $R/drive_rest.log 2>&1); done
for n in full min full_pipe2; do waitram 1.8; log "synth $n start free=$(freegb)"; (cd $IP/research/config_area_20261205; python synth_cfg.py $n >> $R/drive_rest.log 2>&1); done
log "ALL DONE 2"
