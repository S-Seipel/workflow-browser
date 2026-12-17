#!/bin/bash
set -euo pipefail

WORKFLOWS_SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORKFLOWS_PROJECT_ROOT="$(cd -- "$WORKFLOWS_SCRIPT_DIR/.." && pwd)"
# shellcheck source=macos-common.sh
source "$WORKFLOWS_SCRIPT_DIR/macos-common.sh"
# shellcheck source=sparkle-common.sh
source "$WORKFLOWS_SCRIPT_DIR/sparkle-common.sh"

usage() {
  cat <<'USAGE'
Uso: ./scripts/build-app.sh [debug|release] [--open]

Compila el producto WorkflowsBrowser y crea dist/Workflow Browser.app.
La configuración predeterminada es release. --open abre la app al finalizar.
Se aplica una firma ad hoc local; CODE_SIGN_IDENTITY permite una identidad propia.
No se instala ni se notariza la app.

Variables opcionales:
  WORKFLOW_VERSION          CFBundleShortVersionString (p. ej. 0.2.15)
  WORKFLOW_BUILD_NUMBER     CFBundleVersion creciente (p. ej. 15.1)
  SPARKLE_PUBLIC_KEY        Clave pública Ed25519; nunca la privada
  SPARKLE_FEED_URL          URL HTTPS del appcast
Si existe Packaging/SparklePublicKey.txt, se usa como alternativa a la variable.
Sin clave pública, el navegador compila con el actualizador desactivado.
USAGE
}

configuration="release"
configuration_set=0
open_app=0
while (( $# > 0 )); do
  case "$1" in
    debug|release)
      (( configuration_set == 0 )) || workflows_fail "Indicá una sola configuración: debug o release."
      configuration="$1"
      configuration_set=1
      ;;
    --open) open_app=1 ;;
    --help|-h) usage; exit 0 ;;
    *) workflows_fail "Opción no reconocida: $1. Usá --help para ver el uso." ;;
  esac
  shift
done

workflows_require_macos_toolchain

printf 'Comprobando las reglas de bloqueo con WebKit…\n'
xcrun swift -swift-version 5 "$WORKFLOWS_PROJECT_ROOT/scripts/verify-content-rules.swift" "$WORKFLOWS_PROJECT_ROOT/Sources/WorkflowsBrowser/Resources/StarterBlockRules.json"

info_plist="$WORKFLOWS_PROJECT_ROOT/Packaging/Info.plist"
app_icon_source="$WORKFLOWS_PROJECT_ROOT/Packaging/AppIcon.png"
dist_dir="$WORKFLOWS_PROJECT_ROOT/dist"
app_destination="$dist_dir/Workflow Browser.app"
stage_dir=""
previous_dir=""

[[ -f "$WORKFLOWS_PROJECT_ROOT/Package.swift" ]] || workflows_fail "Falta Package.swift en la raíz del proyecto."
[[ -f "$info_plist" ]] || workflows_fail "Falta Packaging/Info.plist."
[[ -f "$app_icon_source" ]] || workflows_fail "Falta Packaging/AppIcon.png; no se generará una app sin su ícono."
command -v sips >/dev/null 2>&1 || workflows_fail "Falta sips para preparar el ícono de macOS."
command -v iconutil >/dev/null 2>&1 || workflows_fail "Falta iconutil para empaquetar el ícono de macOS."
sips -g pixelWidth -g pixelHeight "$app_icon_source" >/dev/null
[[ ! -L "$dist_dir" ]] || workflows_fail "dist es un enlace simbólico. Elegí un directorio real dentro del proyecto."
plutil -lint "$info_plist"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$info_plist")" == "WorkflowsBrowser" ]] || workflows_fail "CFBundleExecutable debe ser WorkflowsBrowser."
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$info_plist")" == "local.workflows.browser" ]] || workflows_fail "CFBundleIdentifier debe ser local.workflows.browser."
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$info_plist")" == "AppIcon.icns" ]] || workflows_fail "CFBundleIconFile debe ser AppIcon.icns."

app_version="${WORKFLOW_VERSION:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$info_plist")}"
app_build="${WORKFLOW_BUILD_NUMBER:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$info_plist")}"
workflows_validate_version WORKFLOW_VERSION "$app_version"
workflows_validate_version WORKFLOW_BUILD_NUMBER "$app_build"
public_key="${SPARKLE_PUBLIC_KEY:-}"
if [[ -z "$public_key" && -f "$WORKFLOWS_PROJECT_ROOT/Packaging/SparklePublicKey.txt" ]]; then
  public_key="$(tr -d '\r\n' < "$WORKFLOWS_PROJECT_ROOT/Packaging/SparklePublicKey.txt")"
fi
if [[ -n "$public_key" ]]; then
  workflows_validate_public_key "$public_key"
fi
feed_url="${SPARKLE_FEED_URL:-$(/usr/libexec/PlistBuddy -c 'Print :SUFeedURL' "$info_plist")}"
[[ "$feed_url" == https://* && "$feed_url" != *[[:space:]]* && "$feed_url" != *@* ]] || workflows_fail "SPARKLE_FEED_URL debe ser una URL HTTPS sin credenciales ni espacios."

if [[ -e "$app_destination" || -L "$app_destination" ]]; then
  [[ -d "$app_destination" && ! -L "$app_destination" && -f "$app_destination/Contents/Info.plist" ]] || workflows_fail "dist/Workflow Browser.app ya existe y no es una app generada válida. No se reemplazó."
  existing_identifier="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app_destination/Contents/Info.plist" 2>/dev/null || true)"
  [[ "$existing_identifier" == "local.workflows.browser" ]] || workflows_fail "dist/Workflow Browser.app pertenece a otra aplicación. No se reemplazó."
fi

cleanup() {
  local workflows_exit_status=$?
  set +e
  if [[ -n "$stage_dir" && -d "$stage_dir" ]]; then
    rm -rf -- "$stage_dir"
  fi
  if [[ -n "$previous_dir" && -d "$previous_dir/Workflow Browser.app" ]]; then
    if [[ ! -e "$app_destination" && ! -L "$app_destination" ]]; then
      if mv -- "$previous_dir/Workflow Browser.app" "$app_destination"; then
        rmdir -- "$previous_dir" || true
      else
        printf 'La app anterior sigue disponible en %s\n' "$previous_dir/Workflow Browser.app" >&2
      fi
    else
      printf 'La app anterior se conservó en %s\n' "$previous_dir/Workflow Browser.app" >&2
    fi
  fi
  if (( workflows_exit_status != 0 )); then
    printf 'La compilación o el empaquetado no se completaron. Revisá el error mostrado arriba.\n' >&2
  fi
  exit "$workflows_exit_status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

printf 'Compilando WorkflowsBrowser (%s)…\n' "$configuration"
xcrun swift build --build-system native --package-path "$WORKFLOWS_PROJECT_ROOT" --configuration "$configuration" --product WorkflowsBrowser
bin_path="$(xcrun swift build --build-system native --package-path "$WORKFLOWS_PROJECT_ROOT" --configuration "$configuration" --show-bin-path)"
[[ -x "$bin_path/WorkflowsBrowser" ]] || workflows_fail "SwiftPM no produjo el ejecutable esperado."
[[ -d "$bin_path/WorkflowsBrowser_WorkflowsBrowser.bundle" ]] || workflows_fail "Falta el bundle de recursos WorkflowsBrowser_WorkflowsBrowser.bundle; no se generará una app incompleta."
sparkle_framework="$(workflows_sparkle_framework)" || exit 1
linked_libraries="$(otool -L "$bin_path/WorkflowsBrowser")"
if [[ "$linked_libraries" != *'@rpath/Sparkle.framework/'* ]]; then
  workflows_fail "El ejecutable no enlaza Sparkle mediante @rpath; no se generará una app con actualizador incompleto."
fi
load_commands="$(otool -l "$bin_path/WorkflowsBrowser")"
if [[ "$load_commands" != *'@executable_path/../Frameworks'* ]]; then
  workflows_fail "Falta el rpath @executable_path/../Frameworks en el ejecutable."
fi

mkdir -p -- "$dist_dir"
stage_dir="$(mktemp -d "$dist_dir/.workflows-stage.XXXXXX")"
staged_app="$stage_dir/Workflow Browser.app"
contents_dir="$staged_app/Contents"
mkdir -p -- "$contents_dir/MacOS" "$contents_dir/Resources" "$contents_dir/Frameworks"

# The supplied artwork is preserved in Packaging/AppIcon.webp. Its lossless PNG
# copy is used here so the build needs only Apple's built-in image tools. Generate
# all standard and Retina representations, preserving the source transparency.
printf 'Preparando el ícono de Workflow Browser…\n'
app_iconset_dir="$stage_dir/AppIcon.iconset"
mkdir -p -- "$app_iconset_dir"
for app_icon_size in 16 32 128 256 512; do
  sips -z "$app_icon_size" "$app_icon_size" "$app_icon_source" \
    --out "$app_iconset_dir/icon_${app_icon_size}x${app_icon_size}.png" >/dev/null
  app_icon_retina_size=$((app_icon_size * 2))
  sips -z "$app_icon_retina_size" "$app_icon_retina_size" "$app_icon_source" \
    --out "$app_iconset_dir/icon_${app_icon_size}x${app_icon_size}@2x.png" >/dev/null
done
iconutil --convert icns --output "$contents_dir/Resources/AppIcon.icns" "$app_iconset_dir"
[[ -s "$contents_dir/Resources/AppIcon.icns" ]] || workflows_fail "No se generó AppIcon.icns."

cp -- "$info_plist" "$contents_dir/Info.plist"
plutil -replace CFBundleShortVersionString -string "$app_version" "$contents_dir/Info.plist"
plutil -replace CFBundleVersion -string "$app_build" "$contents_dir/Info.plist"
plutil -replace SUFeedURL -string "$feed_url" "$contents_dir/Info.plist"
if [[ -n "$public_key" ]]; then
  if /usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$contents_dir/Info.plist" >/dev/null 2>&1; then
    plutil -replace SUPublicEDKey -string "$public_key" "$contents_dir/Info.plist"
  else
    plutil -insert SUPublicEDKey -string "$public_key" "$contents_dir/Info.plist"
  fi
else
  plutil -replace SUEnableAutomaticChecks -bool false "$contents_dir/Info.plist"
  printf 'Sin clave pública configurada: el actualizador permanecerá desactivado en esta compilación.\n'
fi
install -m 755 "$bin_path/WorkflowsBrowser" "$contents_dir/MacOS/WorkflowsBrowser"
ditto "$sparkle_framework" "$contents_dir/Frameworks/Sparkle.framework"
[[ -L "$contents_dir/Frameworks/Sparkle.framework/Versions/Current" && -L "$contents_dir/Frameworks/Sparkle.framework/Sparkle" ]] || workflows_fail "No se conservaron los enlaces del framework Sparkle."
sparkle_artifact="$(workflows_sparkle_artifact_root)" || exit 1
[[ -f "$sparkle_artifact/LICENSE" ]] || workflows_fail "Falta la licencia incluida por Sparkle en su distribución."
cp -- "$sparkle_artifact/LICENSE" "$contents_dir/Resources/Sparkle-LICENSE.txt"

resource_count=0
for resource_bundle in "$bin_path"/*.bundle; do
  [[ -d "$resource_bundle" ]] || continue
  resource_name="${resource_bundle##*/}"
  ditto "$resource_bundle" "$contents_dir/Resources/$resource_name"
  resource_count=$((resource_count + 1))
done

# Both files are part of the SwiftPM resource bundle and must travel with the
# installed app, including after Sparkle replaces the old version.
appearance_resources="$contents_dir/Resources/WorkflowsBrowser_WorkflowsBrowser.bundle"
[[ -s "$appearance_resources/GoogleSearchAppearance.js" && -s "$appearance_resources/GoogleSearchDark.css" ]] \
  || workflows_fail "Faltan los recursos del tema de Google en la app empaquetada."

# SwiftPM can generate a Bundle.module accessor that checks Bundle.main.bundleURL
# and an absolute .build path. AppResources.bundle first resolves the standard
# Contents/Resources copy. Do not put bundles at the .app root: keep the normal
# macOS bundle layout so the app can be signed and moved away from the checkout.
root_accessor_found=0
while IFS= read -r -d '' accessor; do
  if grep -Fq 'Bundle.main.bundleURL' "$accessor"; then
    root_accessor_found=1
  fi
done < <(find "$bin_path" -type f -name resource_bundle_accessor.swift -print0)
if (( root_accessor_found == 1 )); then
  printf 'Accessor SwiftPM revisado: usa bundleURL. AppResources resolverá la copia en Contents/Resources.\n'
fi
printf 'Bundles de recursos copiados: %s.\n' "$resource_count"

printf 'Firmando Sparkle, sus helpers y la aplicación…\n'
workflows_sign_sparkle "$contents_dir/Frameworks/Sparkle.framework"
workflows_codesign_object "$staged_app"
codesign --verify --deep --strict --verbose=2 "$staged_app"

# Replace only this project's own output, and only after the new app is ready.
# If the final rename fails, the EXIT trap restores the previous app.
if [[ -d "$app_destination" ]]; then
  previous_dir="$(mktemp -d "$dist_dir/.workflows-previous.XXXXXX")"
  mv -- "$app_destination" "$previous_dir/Workflow Browser.app"
fi
mv -- "$staged_app" "$app_destination"
if [[ -n "$previous_dir" ]]; then
  rm -rf -- "$previous_dir"
  previous_dir=""
fi

printf '\nApp creada: %s\n' "$app_destination"
printf 'Versión %s; build %s.\n' "$app_version" "$app_build"
if [[ "${CODE_SIGN_IDENTITY:--}" == "-" ]]; then
  printf 'La firma es ad hoc local; no es Developer ID ni notarización.\n'
else
  printf 'Firma aplicada con CODE_SIGN_IDENTITY. La notarización es un paso separado.\n'
fi
printf 'Para abrirla: open "%s"\n' "$app_destination"
if (( open_app == 1 )); then
  open "$app_destination"
fi
