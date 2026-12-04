# TBD-076 / DEC-173: system regression before and after the RTL change (2026-12-03)

After the change: 62 builds of verification/env/system_tests.txt, 44 pass, 18 fail (suites system_suite_20261203T150007_*).
Before the change (m_canfd_bsp.sv and m_canfd_stuf.sv of this folder, temporary copy of the IP, same environment): the 18 failing builds rerun.
Comparison of the FAIL lines with numbers removed (script `compare_fail_lines.py` in this folder: `python compare_fail_lines.py <IP copy before> <IP after>`):

```
tb_sys_dcls +define+SAF_MASK_N=4096 FAIL lines pre 1 post 1 same kinds
tb_sys_dcls +define+SAF_MASK_N=4096 +define+DCLS_HELD_N=1 FAIL lines pre 1 post 1 same kinds
tb_sys_dmad +define+SAF_MASK_N=3072 FAIL lines pre 5 post 5 same kinds
tb_sys_e2e +define+SAF_MASK_N=128 FAIL lines pre 3 post 3 same kinds
tb_sys_initx  FAIL lines pre 2 post 2 same kinds
tb_sys_rvstop +define+SAF_MASK_N=4096 FAIL lines pre 3 post 3 same kinds
tb_sys_san +define+TT_EN_N=1 +define+SAF_MASK_N=10240 FAIL lines pre 5 post 5 same kinds
tb_sys_sand +define+TT_EN_N=1 +define+SAF_MASK_N=10240 FAIL lines pre 6 post 6 same kinds
tb_sys_trgp +define+TT_EN_N=1 +define+SAF_MASK_N=2560 FAIL lines pre 10 post 10 same kinds
tb_sys_tt +define+TT_EN_N=1 FAIL lines pre 27 post 27 same kinds
tb_sys_ttb +define+TT_EN_N=1 FAIL lines pre 13 post 13 same kinds
tb_sys_ttg +define+TT_EN_N=1 FAIL lines pre 15 post 15 same kinds
tb_sys_ttm +define+TT_EN_N=1 FAIL lines pre 8 post 8 same kinds
tb_sys_ttn +define+TT_EN_N=1 FAIL lines pre 13 post 13 same kinds
tb_sys_ttr +define+TT_EN_N=1 FAIL lines pre 12 post 12 same kinds
tb_sys_ttw +define+TT_EN_N=1 FAIL lines pre 7 post 7 same kinds
tb_sys_ttx0 +define+TT_EN_N=1 FAIL lines pre 16 post 16 same kinds
tb_sys_txcd +define+SAF_MASK_N=2304 FAIL lines pre 4 post 4 same kinds
```

Every failing build fails in the same way before the change: the change adds no failure. The failures are pre-existing (see HDS 15.5.6).

Pre-change suites (deleted with the temporary copy; their summaries follow):

```json
[
  {
    "test": "tb_sys_rvstop",
    "defines": [
      "+define+SAF_MASK_N=4096"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_rvstop",
      "+define+SAF_MASK_N=4096"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 18,
    "run_id": "tb_sys_rvstop_20261203T164911_676537Z",
    "elapsed_s": 293.828
  },
  {
    "test": "tb_sys_tt",
    "defines": [
      "+define+TT_EN_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_tt",
      "+define+TT_EN_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 21,
    "run_id": "tb_sys_tt_20261203T165405_112600Z",
    "elapsed_s": 913.687
  },
  {
    "test": "tb_sys_sand",
    "defines": [
      "+define+TT_EN_N=1",
      "+define+SAF_MASK_N=10240"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_sand",
      "+define+TT_EN_N=1",
      "+define+SAF_MASK_N=10240"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": null,
    "run_id": "tb_sys_sand_20261203T170919_026341Z",
    "elapsed_s": 400.875
  },
  {
    "test": "tb_sys_ttx0",
    "defines": [
      "+define+TT_EN_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_ttx0",
      "+define+TT_EN_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": null,
    "run_id": "tb_sys_ttx0_20261203T171600_099150Z",
    "elapsed_s": 383.984
  },
  {
    "test": "tb_sys_dmad",
    "defines": [
      "+define+SAF_MASK_N=3072"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_dmad",
      "+define+SAF_MASK_N=3072"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": null,
    "run_id": "tb_sys_dmad_20261203T172223_545468Z",
    "elapsed_s": 145.516
  },
  {
    "test": "tb_sys_san",
    "defines": [
      "+define+TT_EN_N=1",
      "+define+SAF_MASK_N=10240"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_san",
      "+define+TT_EN_N=1",
      "+define+SAF_MASK_N=10240"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 8,
    "run_id": "tb_sys_san_20261203T172449_032888Z",
    "elapsed_s": 462.953
  }
]```

```json
[
  {
    "test": "tb_sys_initx",
    "defines": [],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_initx"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 12,
    "run_id": "tb_sys_initx_20261203T164911_489613Z",
    "elapsed_s": 285.969
  },
  {
    "test": "tb_sys_e2e",
    "defines": [
      "+define+SAF_MASK_N=128"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_e2e",
      "+define+SAF_MASK_N=128"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 110,
    "run_id": "tb_sys_e2e_20261203T165357_259014Z",
    "elapsed_s": 557.657
  },
  {
    "test": "tb_sys_ttm",
    "defines": [
      "+define+TT_EN_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_ttm",
      "+define+TT_EN_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 3,
    "run_id": "tb_sys_ttm_20261203T170321_624131Z",
    "elapsed_s": 458.328
  },
  {
    "test": "tb_sys_ttb",
    "defines": [
      "+define+TT_EN_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_ttb",
      "+define+TT_EN_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 9,
    "run_id": "tb_sys_ttb_20261203T171053_185299Z",
    "elapsed_s": 409.829
  },
  {
    "test": "tb_sys_trgp",
    "defines": [
      "+define+TT_EN_N=1",
      "+define+SAF_MASK_N=2560"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_trgp",
      "+define+TT_EN_N=1",
      "+define+SAF_MASK_N=2560"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 7,
    "run_id": "tb_sys_trgp_20261203T171743_035818Z",
    "elapsed_s": 316.171
  },
  {
    "test": "tb_sys_ttg",
    "defines": [
      "+define+TT_EN_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_ttg",
      "+define+TT_EN_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 16,
    "run_id": "tb_sys_ttg_20261203T172259_369300Z",
    "elapsed_s": 484.079
  }
]```

```json
[
  {
    "test": "tb_sys_dcls",
    "defines": [
      "+define+SAF_MASK_N=4096",
      "+define+DCLS_HELD_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_dcls",
      "+define+SAF_MASK_N=4096",
      "+define+DCLS_HELD_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 177,
    "run_id": "tb_sys_dcls_20261203T164911_908260Z",
    "elapsed_s": 379.562
  },
  {
    "test": "tb_sys_txcd",
    "defines": [
      "+define+SAF_MASK_N=2304"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_txcd",
      "+define+SAF_MASK_N=2304"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": null,
    "run_id": "tb_sys_txcd_20261203T165532_568770Z",
    "elapsed_s": 398.906
  },
  {
    "test": "tb_sys_ttw",
    "defines": [
      "+define+TT_EN_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_ttw",
      "+define+TT_EN_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 6,
    "run_id": "tb_sys_ttw_20261203T170210_953438Z",
    "elapsed_s": 509.406
  },
  {
    "test": "tb_sys_ttn",
    "defines": [
      "+define+TT_EN_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_ttn",
      "+define+TT_EN_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 9,
    "run_id": "tb_sys_ttn_20261203T171039_685980Z",
    "elapsed_s": 430.094
  },
  {
    "test": "tb_sys_dcls",
    "defines": [
      "+define+SAF_MASK_N=4096"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_dcls",
      "+define+SAF_MASK_N=4096"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 177,
    "run_id": "tb_sys_dcls_20261203T171749_886174Z",
    "elapsed_s": 238.344
  },
  {
    "test": "tb_sys_ttr",
    "defines": [
      "+define+TT_EN_N=1"
    ],
    "argv": [
      "C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe",
      "C:\\HQuan\\102_MyGithub\\VLSIT_OPEN_IP_CORE\\016_tbd076_prefix_tmp\\verification\\env\\run_system.py",
      "tb_sys_ttr",
      "+define+TT_EN_N=1"
    ],
    "exit_code": 1,
    "status": "simulation_failed",
    "checks": 8,
    "run_id": "tb_sys_ttr_20261203T172148_053658Z",
    "elapsed_s": 378.968
  }
]```
