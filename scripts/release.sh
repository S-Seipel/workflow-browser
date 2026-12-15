#!/bin/bash
# Disable shell tracing before expanding any secret, including with bash -x.
set +x
set +v
set -euo pipefail
umask 077

WORKFLOWS_SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORKFLOWS_PROJECT_ROOT="$(cd -- "$WORKFLOWS_SCRIPT_DIR/.." && pwd)"
source "$WORKFLOWS_SCRIPT_DIR/macos-common.sh"
source "$WORKFLOWS_SCRIPT_DIR/sparkle-common.sh"

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
  cat <<'USAGE'
Uso: ./scripts/release.sh

Empaqueta la app ya compilada en dist/Workflow Browser.app. No compila ni publica.
Requiere WORKFLOW_VERSION, WORKFLOW_BUILD_NUMBER, SPARKLE_PUBLIC_KEY,
SPARKLE_PRIVATE_KEY y RELEASE_DOWNLOAD_URL_PREFIX (HTTPS, terminado en /).
SPARKLE_FEED_URL es opcional; por defecto usa el feed del repositorio.

Resultado: dist/release/Workflow-Browser-<build>-arm64.zip, appcast.xml y SHA256SUMS.
La privada solo se escribe en un temporal privado fuera del repositorio y se borra.
USAGE
  exit 0
fi
(( $# == 0 )) || workflows_fail "release.sh no acepta argumentos; consultá --help."
workflows_require_macos_toolchain
command -v python3 >/dev/null 2>&1 || workflows_fail "Se requiere Python 3 para validar metadatos de distribución."

app_version="${WORKFLOW_VERSION:-}"
app_build="${WORKFLOW_BUILD_NUMBER:-}"
public_key="${SPARKLE_PUBLIC_KEY:-}"
feed_url="${SPARKLE_FEED_URL:-https://github.com/S-Seipel/workflow-browser/releases/latest/download/appcast.xml}"
download_prefix="${RELEASE_DOWNLOAD_URL_PREFIX:-}"
[[ -n "$app_version" && -n "$app_build" && -n "$public_key" ]] || workflows_fail "Faltan versión, build o clave pública de distribución."
[[ -n "${SPARKLE_PRIVATE_KEY:-}" ]] || workflows_fail "Falta SPARKLE_PRIVATE_KEY. Ejecutá la configuración de actualizaciones con una cuenta autorizada; no se generará una release sin firma."
workflows_validate_version WORKFLOW_VERSION "$app_version"
workflows_validate_version WORKFLOW_BUILD_NUMBER "$app_build"
workflows_validate_public_key "$public_key"
[[ "$download_prefix" == https://*/ && "$download_prefix" != *[[:space:]]* && "$download_prefix" != *@* && "$download_prefix" != *\?* && "$download_prefix" != *\#* ]] || workflows_fail "RELEASE_DOWNLOAD_URL_PREFIX debe ser HTTPS, sin credenciales/query/fragmento y terminar en /."

app="$WORKFLOWS_PROJECT_ROOT/dist/Workflow Browser.app"
[[ -d "$app" && ! -L "$app" ]] || workflows_fail "Compilá dist/Workflow Browser.app antes del paso que recibe la clave privada."
architecture="$(lipo -archs "$app/Contents/MacOS/WorkflowsBrowser")"
[[ "$architecture" == "arm64" ]] || workflows_fail "Esta distribución requiere una app arm64; el ejecutable tiene otra arquitectura."
tools_dir="$(workflows_sparkle_tools)" || exit 1
codesign --verify --deep --strict --verbose=2 "$app"
metadata_arguments=(--app "$app" --version "$app_version" --build "$app_build" --public-key "$public_key" --feed-url "$feed_url")
python3 "$WORKFLOWS_SCRIPT_DIR/validate-appcast.py" "${metadata_arguments[@]}"

archive_name="Workflow-Browser-$app_build-arm64.zip"
release_dir="$WORKFLOWS_PROJECT_ROOT/dist/release"
[[ ! -L "$release_dir" ]] || workflows_fail "El directorio release no puede ser un enlace simbólico."
[[ ! -e "$release_dir/$archive_name" ]] || workflows_fail "Ya existe un archivo para ese build. Usá un número de build nuevo; no se reemplazan archivos de una release."
stage_dir=""
secret_dir=""
cleanup() {
  local status=$?
  set +e
  [[ -z "$secret_dir" || ! -d "$secret_dir" ]] || rm -rf -- "$secret_dir"
  [[ -z "$stage_dir" || ! -d "$stage_dir" ]] || rm -rf -- "$stage_dir"
  if (( status != 0 )); then
    printf 'La distribución no se completó; no se publicó ningún archivo.\n' >&2
  fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

stage_dir="$(mktemp -d "$WORKFLOWS_PROJECT_ROOT/dist/.workflow-release.XXXXXX")"
secret_dir="$(mktemp -d /tmp/workflow-signing.XXXXXX)"
private_file="$secret_dir/ed25519.key"
printf '%s' "$SPARKLE_PRIVATE_KEY" > "$private_file"
unset SPARKLE_PRIVATE_KEY
chmod 600 "$private_file"
xcrun swift "$WORKFLOWS_SCRIPT_DIR/verify-update.swift" key "$private_file" "$public_key"

printf 'Archivando la aplicación firmada…\n'
ditto -c -k --sequesterRsrc --keepParent "$app" "$stage_dir/$archive_name"
printf 'Generando y firmando el appcast con Sparkle %s…\n' "$WORKFLOWS_SPARKLE_VERSION"
"$tools_dir/generate_appcast" \
  --ed-key-file "$private_file" \
  --download-url-prefix "$download_prefix" \
  --maximum-deltas 0 \
  --maximum-versions 1 \
  --link https://github.com/S-Seipel/workflow-browser \
  -o "$stage_dir/appcast.xml" \
  "$stage_dir"

archive_signature="$(python3 "$WORKFLOWS_SCRIPT_DIR/validate-appcast.py" "${metadata_arguments[@]}" \
  --appcast "$stage_dir/appcast.xml" --archive "$stage_dir/$archive_name" \
  --download-url "$download_prefix$archive_name")"
xcrun swift "$WORKFLOWS_SCRIPT_DIR/verify-update.swift" archive "$stage_dir/$archive_name" "$public_key" "$archive_signature"
"$tools_dir/sign_update" --ed-key-file "$private_file" --verify "$stage_dir/$archive_name" "$archive_signature"
"$tools_dir/sign_update" --ed-key-file "$private_file" --verify "$stage_dir/appcast.xml"
printf 'ZIP y feed verificados criptográficamente con el par de la pública configurada.\n'

# Do not modify appcast.xml after signing; its signature is embedded in the file.
(
  cd -- "$stage_dir"
  shasum -a 256 "$archive_name" appcast.xml > SHA256SUMS
)
chmod 644 "$stage_dir/$archive_name" "$stage_dir/appcast.xml" "$stage_dir/SHA256SUMS"
mkdir -p -- "$release_dir"
mv -- "$stage_dir/$archive_name" "$release_dir/$archive_name"
mv -- "$stage_dir/appcast.xml" "$release_dir/appcast.xml"
mv -- "$stage_dir/SHA256SUMS" "$release_dir/SHA256SUMS"
printf 'Archivos preparados en %s (sin publicar):\n  %s\n  appcast.xml\n  SHA256SUMS\n' "$release_dir" "$archive_name"
