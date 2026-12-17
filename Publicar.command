#!/bin/bash
# Subsequent publications run on Santiago's Mac, using his verified gh account.
set +x
set +v
set -euo pipefail
export GH_HOST=github.com

WORKFLOW_PUBLISH_ROOT="$(cd -- "$(dirname -- "$0")" && pwd -P)"
source "$WORKFLOW_PUBLISH_ROOT/scripts/macos-common.sh"
WORKFLOW_PUBLISH_REPO="S-Seipel/workflow-browser"
WORKFLOW_PUBLISH_REMOTE="https://github.com/S-Seipel/workflow-browser.git"

if (( $# > 1 )); then
  workflows_fail 'Uso: bash Publicar.command ["mensaje del commit"]'
fi
if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
  cat <<'USAGE'
Uso: bash Publicar.command ["mensaje del commit"]

Comprueba S-Seipel, la rama main y el destino; ejecuta las pruebas disponibles
y compila sin reemplazar la app abierta. Crea el commit y sube main.
GitHub valida, firma y publica la actualización. La instalás desde la app.
La configuración inicial de claves se realiza una sola vez con Configurar.command.
USAGE
  exit 0
fi
WORKFLOW_PUBLISH_MESSAGE="${1:-fix: stabilize tab retention and workspace persistence}"
[[ -n "$WORKFLOW_PUBLISH_MESSAGE" ]] || workflows_fail 'El mensaje del commit está vacío.'

workflows_require_macos_toolchain
command -v gh >/dev/null 2>&1 || workflows_fail 'Falta GitHub CLI. Instalalo desde https://cli.github.com.'

workflow_require_santiago() {
  local workflow_identity
  workflow_identity="$(gh api user --jq '[.login, (.id | tostring)] | @tsv')" \
    || workflows_fail 'No se pudo verificar la cuenta. Conectá GitHub CLI como S-Seipel.'
  [[ "$workflow_identity" == $'S-Seipel\t143755544' ]] \
    || workflows_fail 'La cuenta efectiva no es S-Seipel. Usá gh auth switch --hostname github.com --user S-Seipel y repetí el comando. No se publicó con otra cuenta.'
}

workflow_require_santiago
cd -- "$WORKFLOW_PUBLISH_ROOT"
[[ "$(git rev-parse --show-toplevel 2>/dev/null)" == "$WORKFLOW_PUBLISH_ROOT" ]] \
  || workflows_fail 'Esta carpeta no es la raíz del repositorio configurado. Ejecutá primero Configurar.command.'
[[ "$(git symbolic-ref --quiet --short HEAD)" == "main" ]] \
  || workflows_fail 'El comando publica main. Conservá tus cambios antes de seleccionar esa rama.'
git rev-parse --verify HEAD >/dev/null 2>&1 \
  || workflows_fail 'Falta el commit inicial. Ejecutá primero Configurar.command.'
git diff --cached --quiet \
  || workflows_fail 'Hay cambios preparados en el índice. Revisá ese commit antes de usar Publicar.command.'
[[ "$(git remote get-url origin)" == "$WORKFLOW_PUBLISH_REMOTE" ]] \
  || workflows_fail 'origin debe apuntar por HTTPS a S-Seipel/workflow-browser. No se cambió el destino.'
[[ "$(git remote get-url --push --all origin)" == "$WORKFLOW_PUBLISH_REMOTE" ]] \
  || workflows_fail 'El destino de push no coincide con S-Seipel/workflow-browser. No se publicó.'
[[ ! -e "$(git rev-parse --git-path MERGE_HEAD)" && ! -d "$(git rev-parse --git-path rebase-merge)" && ! -d "$(git rev-parse --git-path rebase-apply)" ]] \
  || workflows_fail 'Hay una integración de Git en curso. Resolvela antes de publicar.'

workflow_permission="$(gh api "repos/$WORKFLOW_PUBLISH_REPO" --jq '[.full_name, (.permissions.push | tostring)] | @tsv')" \
  || workflows_fail 'No se pudo comprobar el acceso al repositorio.'
[[ "$workflow_permission" == $'S-Seipel/workflow-browser\ttrue' ]] \
  || workflows_fail 'S-Seipel necesita permiso para subir a este repositorio.'

# Limit both the commit identity and the HTTPS credential helper to this repo.
git config --local user.name 'Santiago Seipel'
git config --local user.email '143755544+S-Seipel@users.noreply.github.com'
git config --local user.useConfigOnly true
git config --local --replace-all credential.https://github.com.helper ''
git config --local --add credential.https://github.com.helper '!gh auth git-credential'
git config --local credential.https://github.com.username 'S-Seipel'
git config --local --replace-all http.https://github.com/.extraheader ''

git fetch --no-tags origin main
git merge-base --is-ancestor origin/main HEAD \
  || workflows_fail 'main remoto tiene cambios que faltan aquí. Integralos antes de publicar; no se hará force push.'

printf '\nValidando el código en tu Mac…\n'
printf 'Comprobando las reglas de bloqueo con WebKit…\n'
xcrun swift -swift-version 5 "$WORKFLOW_PUBLISH_ROOT/scripts/verify-content-rules.swift" "$WORKFLOW_PUBLISH_ROOT/Sources/WorkflowsBrowser/Resources/StarterBlockRules.json"
if workflows_has_xctest; then
  bash scripts/test-mac.sh release
else
  printf 'XCTest no está disponible en esta toolchain; GitHub ejecutará la suite obligatoria.\n'
  xcrun swift build --build-system native --package-path "$WORKFLOW_PUBLISH_ROOT" --configuration release --product WorkflowsBrowser
fi
xcrun swiftc -typecheck scripts/verify-update.swift

workflow_require_santiago
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_AUTHOR_DATE
unset GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL GIT_COMMITTER_DATE
git add -- .gitignore README.md Package.swift Packaging Sources Tests scripts .github Fixtures Docs Iniciar.command Configurar.command Publicar.command
if [[ -f Package.resolved ]]; then
  git add -- Package.resolved
fi
if ! git diff --cached --quiet; then
  git diff --cached --stat
  git commit -m "$WORKFLOW_PUBLISH_MESSAGE"
fi
workflow_require_santiago
if [[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]]; then
  printf '\nNo hay commits nuevos para publicar; main ya está sincronizado.\n'
  printf 'Versiones disponibles: https://github.com/S-Seipel/workflow-browser/releases\n'
  exit 0
fi
printf '\nPublicando main como S-Seipel…\n'
git push --set-upstream origin main
printf '\nCódigo publicado. La app abierta y sus datos se conservan.\n'
printf 'GitHub valida y publica en https://github.com/S-Seipel/workflow-browser/actions\n'
printf 'Cuando finalice, elegí Workflow Browser → Buscar actualizaciones…\n'
