#!/bin/bash
set -euo pipefail

WORKFLOWS_SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORKFLOWS_PROJECT_ROOT="$(cd -- "$WORKFLOWS_SCRIPT_DIR/.." && pwd)"
# shellcheck source=macos-common.sh
source "$WORKFLOWS_SCRIPT_DIR/macos-common.sh"

usage() {
  cat <<'USAGE'
Uso: ./scripts/test-mac.sh [debug|release]

Ejecuta swift test y compila el producto WorkflowsBrowser con la toolchain de Apple.
La configuración predeterminada es debug. No abre ni instala la aplicación.
USAGE
}

configuration="debug"
if (( $# > 1 )); then
  workflows_fail "Indicá solo debug o release."
fi
if (( $# == 1 )); then
  case "$1" in
    debug|release) configuration="$1" ;;
    --help|-h) usage; exit 0 ;;
    *) workflows_fail "Opción no reconocida: $1. Usá --help para ver el uso." ;;
  esac
fi

workflows_require_macos_toolchain
[[ -f "$WORKFLOWS_PROJECT_ROOT/Package.swift" ]] || workflows_fail "Falta Package.swift en la raíz del proyecto."
workflows_has_xctest || workflows_fail "La toolchain seleccionada no incluye un runner XCTest ejecutable. Para ejecutar las pruebas, instalá o seleccioná Xcode completo y volvé a intentar. ./Iniciar.command permite compilar y abrir la app sin ejecutar pruebas."

printf 'Ejecutando pruebas Swift (%s)…\n' "$configuration"
xcrun swift test --build-system native --package-path "$WORKFLOWS_PROJECT_ROOT" --configuration "$configuration"
printf '\nCompilando el ejecutable nativo…\n'
xcrun swift build --build-system native --package-path "$WORKFLOWS_PROJECT_ROOT" --configuration "$configuration" --product WorkflowsBrowser
printf '\nPruebas Swift y compilación completadas. La validación gráfica y los servicios reales requieren las pruebas manuales de Docs/PRUEBAS_MACOS.md.\n'
