#!/bin/bash
# Shared Sparkle packaging helpers. Source after macos-common.sh.
# Sparkle's SwiftPM checksum covers the framework and these signing tools.
WORKFLOWS_SPARKLE_VERSION="2.11.0"

workflows_sparkle_artifact_root() {
  local artifact="$WORKFLOWS_PROJECT_ROOT/.build/artifacts/sparkle/Sparkle"
  [[ -d "$artifact/Sparkle.xcframework" ]] || workflows_fail "Falta el artefacto oficial de Sparkle. Ejecutá xcrun swift package resolve o build-app.sh primero."
  printf '%s\n' "$artifact"
}

workflows_sparkle_framework() {
  local artifact
  local framework
  local version
  artifact="$(workflows_sparkle_artifact_root)" || return 1
  framework="$artifact/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
  [[ -d "$framework/Versions/B" ]] || workflows_fail "La distribución de Sparkle no contiene el framework macOS esperado."
  version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$framework/Versions/B/Resources/Info.plist")"
  [[ "$version" == "$WORKFLOWS_SPARKLE_VERSION" ]] || workflows_fail "La versión de Sparkle no coincide con la fijada para los scripts ($WORKFLOWS_SPARKLE_VERSION)."
  printf '%s\n' "$framework"
}

workflows_sparkle_tools() {
  local artifact
  artifact="$(workflows_sparkle_artifact_root)" || return 1
  workflows_sparkle_framework >/dev/null || return 1
  local tool
  for tool in generate_keys generate_appcast sign_update; do
    [[ -x "$artifact/bin/$tool" ]] || workflows_fail "Falta la herramienta oficial Sparkle bin/$tool."
  done
  printf '%s\n' "$artifact/bin"
}

workflows_validate_public_key() {
  local key="$1"
  local canonical
  [[ "$key" =~ ^[A-Za-z0-9+/]{43}=$ ]] || workflows_fail "SPARKLE_PUBLIC_KEY debe ser una clave pública Ed25519 en base64 (32 bytes)."
  canonical="$(printf '%s' "$key" | /usr/bin/base64 -D | /usr/bin/base64 | tr -d '\r\n')" || workflows_fail "La clave pública de Sparkle no se pudo decodificar."
  [[ "$canonical" == "$key" ]] || workflows_fail "La clave pública de Sparkle no está en base64 canónico."
}

workflows_validate_version() {
  [[ "$2" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] || workflows_fail "$1 debe contener uno, dos o tres componentes numéricos separados por puntos."
}

workflows_codesign_object() {
  local object="$1"
  local preserve_entitlements="${2:-false}"
  local identity="${CODE_SIGN_IDENTITY:--}"
  local args=(--force --sign "$identity")
  if [[ "$identity" == "-" ]]; then
    # No hardened runtime/library validation for the personal ad-hoc build.
    args+=(--timestamp=none)
  else
    args+=(--options runtime --timestamp)
  fi
  if [[ "$preserve_entitlements" == "true" ]]; then
    args+=(--preserve-metadata=entitlements)
  fi
  codesign "${args[@]}" "$object"
}

workflows_sign_sparkle() {
  local framework="$1"
  local current="$framework/Versions/B"
  [[ -f "$current/Autoupdate" && -d "$current/Updater.app" ]] || workflows_fail "Faltan los helpers de Sparkle en la app."
  # Sign inside-out. Never use --deep when signing: Downloader can have its
  # own entitlements. --deep remains appropriate for verification afterwards.
  if [[ -d "$current/XPCServices/Installer.xpc" ]]; then
    workflows_codesign_object "$current/XPCServices/Installer.xpc"
  fi
  if [[ -d "$current/XPCServices/Downloader.xpc" ]]; then
    workflows_codesign_object "$current/XPCServices/Downloader.xpc" true
  fi
  workflows_codesign_object "$current/Autoupdate"
  workflows_codesign_object "$current/Updater.app"
  workflows_codesign_object "$framework"
}
