#!/bin/sh
# Compatibility entry point. Prefer make system TOP=tb_sys_smoke from the IP root.
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec python "$SCRIPT_DIR/../run_system.py" "$@"
