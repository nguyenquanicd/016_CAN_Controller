# 016_CAN_Controller - RTL lint, rule check, elaboration checks and regression.
# Run GNU make from the IP root (MSYS2/Git Bash on Windows). OSS CAD Suite provides Verilator, yosys-slang and iverilog.
PY       ?= C:/Users/PC/AppData/Local/Programs/Python/Python312/python.exe
SKILL    ?= C:/Users/PC/.dsh/skills/vlsit-rtl-generator/scripts
OSSCAD   ?= C:/Tools/oss-cad-suite
SLANG    ?= $(OSSCAD)/bin/slang.exe

# Put OSS CAD Suite bin/ and lib/ on PATH so iverilog/vvp find their DLLs.
ifneq ($(strip $(OSSCAD)),)
  ifneq ($(wildcard $(OSSCAD)/bin),)
    OSSCAD_P := $(or $(shell cygpath -u "$(OSSCAD)" 2>/dev/null),$(OSSCAD))
    PATHSEP  := $(if $(findstring ;,$(PATH)),;,:)
    export PATH := $(OSSCAD_P)/bin$(PATHSEP)$(OSSCAD_P)/lib$(PATHSEP)$(PATH)
  endif
endif

FLIST        := rtl/filelist.f
TOP          := m_canfd_top
TESTS        ?=
TB           ?= tb_sys_smoke
SYSTEM_TESTS ?= tb_sys_smoke tb_sys_arb tb_sys_fd tb_sys_irq

.PHONY: help lint rule elaborate dead-reg verify system system-suite system-all probe probe-shell \
        txh-baseline txh-pipeline txh-negative txh-functions txh-system

help:
	@echo "make lint          - Verilator lint of $(FLIST)"
	@echo "make rule          - VLSIT RTL rule check (v2)"
	@echo "make elaborate     - elaborate $(TOP) with slang"
	@echo "make dead-reg      - registers without a load path in every binary-enable configuration (ELAB-395)"
	@echo "make verify        - unit and frame regression; TESTS selects names"
	@echo "make system        - build and run one system test; TB selects the testbench"
	@echo "make system-suite  - serial system tests; SYSTEM_TESTS selects names (name[,DEFINE=value...])"
	@echo "make system-all    - every system build of verification/env/system_tests.txt"
	@echo "make txh-pipeline  - Tx handler pipeline test for stages 0, 1 and 2"
	@echo "make txh-baseline  - the same test on the Tx handler before the merge (stage 0)"
	@echo "make txh-negative  - the pipeline test with its checks inverted (every case must fail)"
	@echo "make txh-functions - selection functions compared with the Tx handler before the merge"
	@echo "make txh-system TB=tb_sys_fd - three nodes with pipeline stages 0, 1 and 2"

lint:
	$(PY) $(SKILL)/vlsit_lint_rtl.py lint $(FLIST) --top $(TOP) --tool verilator

rule:
	$(PY) $(SKILL)/vlsit_rtl_check.py check rtl

elaborate:
	$(PY) verification/env/elaborate.py "$(SLANG)"

dead-reg:
	cd rtl && $(PY) ../verification/env/tools/dead_reg_check.py --out ../verification/sim/dead_reg

verify:
	$(PY) verification/env/run_regression.py $(TESTS)

system:
	$(PY) verification/env/run_system.py $(TB)

system-suite:
	$(PY) verification/env/run_system_suite.py $(SYSTEM_TESTS)

system-all:
	$(PY) verification/env/run_system_suite.py @verification/env/system_tests.txt

probe:
	$(PY) verification/env/probe_toolchain.py

probe-shell:
	$(PY) verification/env/probe_make_shell.py

txh-baseline:
	$(PY) verification/env/run_txh_pipeline.py --baseline

txh-pipeline:
	$(PY) verification/env/run_txh_pipeline.py

txh-negative:
	$(PY) verification/env/run_txh_pipeline.py --mode 2 --negative

txh-functions:
	$(PY) verification/env/run_txh_functions.py

txh-system:
	$(PY) verification/env/run_system.py $(TB) +define+TXH_PIPE_N0=0 +define+TXH_PIPE_N1=1 +define+TXH_PIPE_N2=2
