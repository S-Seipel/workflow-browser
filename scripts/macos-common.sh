#!/bin/bash
# Shared checks for the macOS build scripts. Compatible with Apple's Bash 3.2.

workflows_fail() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

workflows_has_xctest() {
  local workflows_xctest_runner
  workflows_xctest_runner="$(xcrun --sdk macosx --find xctest 2>/dev/null)" || return 1
  [[ -x "$workflows_xctest_runner" ]]
}

workflows_require_macos_toolchain() {
  if [[ "$(uname -s)" != "Darwin" ]]; then
    workflows_fail "Este proyecto necesita macOS 14 o posterior y el SDK de macOS. No se puede compilar ni ejecutar WebKit/AppKit en este host."
  fi

  local workflows_macos_version
  local workflows_macos_major
  workflows_macos_version="$(sw_vers -productVersion)"
  workflows_macos_major="${workflows_macos_version%%.*}"
  if [[ ! "$workflows_macos_major" =~ ^[0-9]+$ ]] || (( workflows_macos_major < 14 )); then
    workflows_fail "Se requiere macOS 14 o posterior; versión detectada: $workflows_macos_version."
  fi

  if ! command -v xcrun >/dev/null 2>&1 || ! xcode-select -p >/dev/null 2>&1; then
    workflows_fail "Configurá Xcode 15 o posterior, o sus Command Line Tools, antes de ejecutar este script. No se instala ninguna herramienta automáticamente."
  fi
  if ! xcrun --find swift >/dev/null 2>&1; then
    workflows_fail "La toolchain seleccionada no contiene Swift. Seleccioná una toolchain de Apple con Swift 5.9 o posterior."
  fi

  local workflows_sdk_version
  local workflows_sdk_major
  workflows_sdk_version="$(xcrun --sdk macosx --show-sdk-version)" || workflows_fail "No se encontró el SDK de macOS."
  workflows_sdk_major="${workflows_sdk_version%%.*}"
  if [[ ! "$workflows_sdk_major" =~ ^[0-9]+$ ]] || (( workflows_sdk_major < 14 )); then
    workflows_fail "Se necesita el SDK de macOS 14 o posterior; SDK seleccionado: $workflows_sdk_version."
  fi
}
