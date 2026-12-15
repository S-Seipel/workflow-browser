#!/bin/bash
set -euo pipefail
WORKFLOWS_LAUNCH_ROOT="$(cd -- "$(dirname -- "$0")" && pwd)"
bash "$WORKFLOWS_LAUNCH_ROOT/scripts/build-app.sh" release --open
