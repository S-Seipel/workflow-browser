#!/bin/bash
# This script is run by the repository owner on a Mac; never in pull-request CI.
set +x
set +v
set -euo pipefail
export GH_HOST=github.com
umask 077
unset SPARKLE_PRIVATE_KEY

WORKFLOWS_SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORKFLOWS_PROJECT_ROOT="$(cd -- "$WORKFLOWS_SCRIPT_DIR/.." && pwd)"
source "$WORKFLOWS_SCRIPT_DIR/macos-common.sh"
source "$WORKFLOWS_SCRIPT_DIR/sparkle-common.sh"

repository="S-Seipel/workflow-browser"
while (( $# > 0 )); do
  case "$1" in
    --repo)
      (( $# >= 2 )) || workflows_fail "Falta owner/repo después de --repo."
      repository="$2"
      shift 2
      ;;
    --help|-h)
      cat <<'USAGE'
Uso: ./scripts/configure-updates.sh [--repo S-Seipel/workflow-browser]

Requiere macOS, la toolchain de Apple y GitHub CLI (gh) autenticado con permiso
para configurar variables y secretos de Actions en el repositorio, usando
S-Seipel (SantiagoSeipel, ID 143755544). No cambia la sesión automáticamente.

Genera o reutiliza una clave en Keychain con una cuenta específica del repo.
Guarda SPARKLE_PUBLIC_KEY como variable y SPARKLE_PRIVATE_KEY como secreto.
La privada se transfiere por stdin desde un temporal 0600 fuera del repo.
No publica releases, no ejecuta git y no reemplaza secretos ya existentes.
Una clave pública existente distinta detiene la configuración.
USAGE
      exit 0
      ;;
    *) workflows_fail "Opción desconocida. Consultá --help." ;;
  esac
done

[[ "$repository" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || workflows_fail "El repositorio debe tener formato owner/repo."
workflows_require_macos_toolchain
command -v gh >/dev/null 2>&1 || workflows_fail "Falta GitHub CLI (gh). Instalalo y autenticá una cuenta autorizada antes de continuar."
github_identity="$(gh api user --jq '[.login, (.id | tostring)] | @tsv')" \
  || workflows_fail "No se pudo comprobar la identidad efectiva de GitHub CLI. No se modificó ninguna configuración."
[[ "$github_identity" == $'S-Seipel\t143755544' ]] \
  || workflows_fail "GitHub CLI debe usar S-Seipel (SantiagoSeipel, ID 143755544). Cambiá la sesión vos mismo y volvé a ejecutar el script; no se modificó Keychain, variables ni secretos."

read_remote_public_key() {
  gh variable list --repo "$repository" --json name,value \
    --jq '.[] | select(.name == "SPARKLE_PUBLIC_KEY") | .value'
}

read_remote_secret_count() {
  gh secret list --repo "$repository" --json name \
    --jq '[.[] | select(.name == "SPARKLE_PRIVATE_KEY")] | length'
}

remote_public="$(read_remote_public_key)" || workflows_fail "No se pudieron leer las variables de Actions. Revisá el acceso de gh al repositorio."
secret_count="$(read_remote_secret_count)" || workflows_fail "No se pudo consultar si el secreto ya existe. No se generarán ni reemplazarán claves."
[[ "$secret_count" == "0" || "$secret_count" == "1" ]] || workflows_fail "La consulta de secretos no devolvió un estado inequívoco."
if [[ -n "$remote_public" ]]; then
  workflows_validate_public_key "$remote_public"
elif [[ "$secret_count" == "1" ]]; then
  workflows_fail "Ya existe SPARKLE_PRIVATE_KEY pero falta la pública. Recuperá la pública original; no se generará un par nuevo."
fi

known_public="$remote_public"
if [[ -f "$WORKFLOWS_PROJECT_ROOT/Packaging/SparklePublicKey.txt" ]]; then
  file_public="$(tr -d '\r\n' < "$WORKFLOWS_PROJECT_ROOT/Packaging/SparklePublicKey.txt")"
  workflows_validate_public_key "$file_public"
  [[ -z "$known_public" || "$known_public" == "$file_public" ]] || workflows_fail "La clave pública del proyecto y la de GitHub son distintas. No se cambiará ninguna."
  known_public="$file_public"
fi

if [[ ! -x "$WORKFLOWS_PROJECT_ROOT/.build/artifacts/sparkle/Sparkle/bin/generate_keys" ]]; then
  printf 'Resolviendo el artefacto público y verificado de Sparkle…\n'
  xcrun swift package --package-path "$WORKFLOWS_PROJECT_ROOT" resolve
fi
tools_dir="$(workflows_sparkle_tools)" || exit 1
keychain_account="local.workflows.browser.${repository//\//.}"

if local_public="$("$tools_dir/generate_keys" --account "$keychain_account" -p 2>&1)"; then
  workflows_validate_public_key "$local_public"
else
  if [[ "$local_public" != *"No existing signing key found!"* ]]; then
    workflows_fail "No se pudo leer la clave de Keychain. Revisá su autorización; no se intentará generar otra."
  fi
  [[ -z "$known_public" && "$secret_count" == "0" ]] || workflows_fail "Este Mac no tiene la clave privada original. Usá el Mac que la conserva o importá su respaldo; crear otra rompería las actualizaciones existentes."
  printf 'Creando la primera clave de actualizaciones en Keychain, cuenta %s…\n' "$keychain_account"
  "$tools_dir/generate_keys" --account "$keychain_account"
  local_public="$("$tools_dir/generate_keys" --account "$keychain_account" -p)"
  workflows_validate_public_key "$local_public"
fi
[[ -z "$known_public" || "$local_public" == "$known_public" ]] || workflows_fail "La pública de Keychain no coincide con la configurada. No se reemplazará la variable ni el secreto; recuperá la clave original."

# Re-read before any remote write. Existing private secrets are never updated by
# this bootstrap; their content cannot be read back from GitHub.
remote_public="$(read_remote_public_key)" || workflows_fail "No se pudo reconfirmar la pública remota."
[[ -z "$remote_public" || "$remote_public" == "$local_public" ]] || workflows_fail "La clave pública remota cambió durante la configuración. No se modificó."
secret_count="$(read_remote_secret_count)" || workflows_fail "No se pudo reconfirmar el estado del secreto."
[[ "$secret_count" == "0" || "$secret_count" == "1" ]] || workflows_fail "Estado de secreto inesperado."
if [[ "$secret_count" == "1" && -z "$remote_public" ]]; then
  workflows_fail "Apareció un secreto sin pública durante la configuración. Revisá el estado remoto antes de continuar."
fi

if [[ -z "$remote_public" ]]; then
  gh variable set SPARKLE_PUBLIC_KEY --repo "$repository" --body "$local_public" \
    || workflows_fail "No se pudo guardar la pública. La clave privada permanece en Keychain."
fi

secret_dir=""
cleanup() {
  local status=$?
  set +e
  [[ -z "$secret_dir" || ! -d "$secret_dir" ]] || rm -rf -- "$secret_dir"
  if (( status != 0 )); then
    printf 'Configuración incompleta. La clave original sigue en Keychain; revisá el estado de Actions antes de volver a ejecutarlo.\n' >&2
  fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ "$secret_count" == "0" ]]; then
  secret_dir="$(mktemp -d /tmp/workflow-key-setup.XXXXXX)"
  private_file="$secret_dir/ed25519.key"
  "$tools_dir/generate_keys" --account "$keychain_account" -x "$private_file"
  chmod 600 "$private_file"
  xcrun swift "$WORKFLOWS_SCRIPT_DIR/verify-update.swift" key "$private_file" "$local_public"
  printf 'Workflow Browser: comprobación local de la clave de actualizaciones.\n' > "$secret_dir/challenge.txt"
  signature="$("$tools_dir/sign_update" --ed-key-file "$private_file" -p "$secret_dir/challenge.txt")"
  xcrun swift "$WORKFLOWS_SCRIPT_DIR/verify-update.swift" archive "$secret_dir/challenge.txt" "$local_public" "$signature"

  # An existing secret is immutable to this script, including on a repeated run.
  secret_count="$(read_remote_secret_count)" || workflows_fail "No se pudo comprobar el secreto antes de crearlo."
  [[ "$secret_count" == "0" ]] || workflows_fail "El secreto apareció durante la configuración. No se reemplazó."
  gh secret set SPARKLE_PRIVATE_KEY --repo "$repository" < "$private_file" \
    || workflows_fail "No se pudo crear el secreto. La pública puede haberse guardado; la privada original sigue en Keychain."
  printf 'Se creó el secreto de Actions por stdin, sin mostrar su contenido.\n'
else
  printf 'El secreto ya existía y no se modificó. La pública coincide con Keychain; CI comprobará la firma al crear una release.\n'
fi

printf '\nClave pública de esta aplicación: %s\n' "$local_public"
printf 'Cuenta de Keychain: %s\n' "$keychain_account"
printf 'Para compilar localmente podés usar:\n  export SPARKLE_PUBLIC_KEY=%q\n  ./scripts/build-app.sh release\n' "$local_public"
printf 'Conservá un respaldo privado de la clave original fuera del repositorio. Ninguna release se publicó desde este script.\n'
