# Verification workspace

This directory is the home for the complete verification environment, reusable testcases, independent models, plans, and run evidence for 016_CAN_Controller.

## Standard contents

- plan/: detailed, specification-derived verification plan. Each row should cite a requirement or protocol clause, scenario, expected result, testcase, and coverage evidence.
- tests/: reusable testcase sources and testcase generators.
- models/: independent reference models and expected-value helpers.
- Other directories may contain testbenches, BFMs, scripts, setup, logs, and run records.
- A path-coupled legacy package is kept intact under sim/ when splitting it would invalidate commands or recorded evidence.

Existing historical logs and coverage reports are not new sign-off. Read each report for its run ID, configuration, tools, and limits.

## System simulation environment (HDS section 15.5)

- `env/system/can_node.sv`: one DUT `m_canfd_top` with clocks, reset, APB driver tasks and message RAM model (three instances N0 to N2).
- `env/system/can_bfm.sv`: reference node, the fourth bus port; written from ISO 11898-1:2024, contains no DUT code. Error counters, error-passive state, bus-off and TDC are not modelled.
- `env/system/can_bus.sv`: wired AND of the four transmitters, a delay per port, bus forcing (`inj_dom`, `inj_rec`) and receive-pin forcing per node (`rxd0..2`).
- `env/system/can_bus_monitor.sv`: passive ISO bus monitor, always on. It checks frame coding, edge phase, data bit rate, error flags, delimiters and the intermission. Its decoder is `env/system/can_iso_pkg.sv`.
- `env/system/sys_env.svh`: environment that the tests include, with the bus scoreboard. Every frame on the wire must match a Tx element of a node or the reference-node log.
- `env/run_system.py <test>`: runs one test. It passes only when all four hold: the test printed `TB PASS` with at least one check, no `TB FAIL` line, `BUSMON ... fail=0`, and `BUSMON-SB ... unmatched=0`.
- `env/run_busmon_qual.py [iso_pkg|iso_pkg_mutants|monitor]`: qualifies the package and the monitor without a DUT. It checks against `model/can_frame_model.py`, runs package mutants, and runs the monitor scenarios that must pass and those that must fail.
- System results recorded before 2026-12-03 had DUT nodes only and no bus monitor. They show only that the DUT nodes interoperate, not that the bus behaviour conforms to ISO (HDS 15.1, DEC-172).
