#!/bin/bash
# Run this on Santiago's Mac, inside the downloaded project.
set +x
set +v
set -euo pipefail
export GH_HOST=github.com

WORKFLOW_SETUP_ROOT="$(cd -- "$(dirname -- "$0")" && pwd -P)"
source "$WORKFLOW_SETUP_ROOT/scripts/macos-common.sh"
WORKFLOW_REPOSITORY="S-Seipel/workflow-browser"
WORKFLOW_REMOTE="https://github.com/S-Seipel/workflow-browser.git"

workflows_require_macos_toolchain
command -v gh >/dev/null 2>&1 || workflows_fail "Falta GitHub CLI. Instalalo desde https://cli.github.com y conectá la cuenta S-Seipel antes de volver a ejecutar Configurar.command."

require_santiago() {
  local workflow_identity
  workflow_identity="$(gh api user --jq '[.login, (.id | tostring)] | @tsv')" \
    || workflows_fail "Conectá S-Seipel con: gh auth login --hostname github.com --git-protocol https --scopes workflow. Luego volvé a ejecutar este archivo."
  [[ "$workflow_identity" == $'S-Seipel\t143755544' ]] \
    || workflows_fail "La cuenta efectiva de GitHub no es S-Seipel. Usá gh auth switch --hostname github.com --user S-Seipel (o iniciá sesión con esa cuenta) y volvé a ejecutar. No se publicará con otra identidad."
}

require_santiago
repository_permission="$(gh api "repos/$WORKFLOW_REPOSITORY" --jq '[.full_name, (.permissions.push | tostring)] | @tsv')" \
  || workflows_fail "S-Seipel no pudo consultar el repositorio esperado."
[[ "$repository_permission" == $'S-Seipel/workflow-browser\ttrue' ]] \
  || workflows_fail "La cuenta S-Seipel necesita acceso de escritura al repositorio esperado."

cd -- "$WORKFLOW_SETUP_ROOT"
if [[ ! -e .git ]]; then
  # Do not accidentally add the download to a parent repository.
  if git rev-parse --show-toplevel >/dev/null 2>&1; then
    workflows_fail "Esta carpeta está dentro de otro repositorio. Mové workflow-browser a una carpeta independiente antes de configurarlo."
  fi
  git init --initial-branch=main
fi
[[ "$(git rev-parse --show-toplevel)" == "$WORKFLOW_SETUP_ROOT" ]] \
  || workflows_fail "La raíz Git no coincide con esta carpeta. No se modificó otro repositorio."
[[ "$(git symbolic-ref --quiet --short HEAD)" == "main" ]] \
  || workflows_fail "Este comando configura la rama main. Conservá tus cambios y seleccioná esa rama antes de volver a ejecutarlo."
git diff --cached --quiet \
  || workflows_fail "Ya hay cambios preparados para un commit en esta carpeta. Revisalos y resolvé ese commit antes de usar la configuración inicial."

if existing_remote="$(git remote get-url origin 2>/dev/null)"; then
  case "$existing_remote" in
    https://github.com/S-Seipel/workflow-browser.git|https://github.com/S-Seipel/workflow-browser|git@github.com:S-Seipel/workflow-browser.git)
      git remote set-url origin "$WORKFLOW_REMOTE" ;;
    *) workflows_fail "origin apunta a otro destino. No se reemplazó ni se publicó nada." ;;
  esac
else
  git remote add origin "$WORKFLOW_REMOTE"
fi
[[ "$(git remote get-url --push --all origin)" == "$WORKFLOW_REMOTE" ]] \
  || workflows_fail "La configuración Git transforma el destino de push. Revisala antes de publicar; se requiere HTTPS al repositorio indicado."

# Only this repository uses this identity and credential helper. The current
# gh account is verified again immediately before committing and pushing.
git config --local user.name "Santiago Seipel"
git config --local user.email "143755544+S-Seipel@users.noreply.github.com"
git config --local user.useConfigOnly true
git config --local --replace-all credential.https://github.com.helper ""
git config --local --add credential.https://github.com.helper '!gh auth git-credential'
git config --local credential.https://github.com.username "S-Seipel"
git config --local --replace-all http.https://github.com/.extraheader ""

git fetch --no-tags origin
if git rev-parse --verify refs/remotes/origin/main >/dev/null 2>&1; then
  git rev-parse --verify HEAD >/dev/null 2>&1 \
    || workflows_fail "GitHub ya tiene una rama main con trabajo previo. Conservé los archivos locales; hay que integrarlos con ese historial antes de subirlos."
  git merge-base --is-ancestor origin/main HEAD \
    || workflows_fail "main remoto contiene cambios que este checkout no incluye. Integralos antes de publicar; no se hará force push."
fi

printf '\nComprobando la aplicación nativa en esta Mac…\n'
if workflows_has_xctest; then
  bash scripts/test-mac.sh release
else
  printf 'La toolchain seleccionada no incluye XCTest. No se ejecutaron pruebas locales.\n'
  printf 'Se compilará la app con las herramientas disponibles; GitHub exigirá las pruebas antes de publicar una release.\n'
  bash scripts/build-app.sh release
fi
xcrun swiftc -typecheck scripts/verify-update.swift

printf '\nConfigurando una vez la firma de las actualizaciones…\n'
bash scripts/configure-updates.sh --repo "$WORKFLOW_REPOSITORY"
SPARKLE_PUBLIC_KEY="$(gh variable get SPARKLE_PUBLIC_KEY --repo "$WORKFLOW_REPOSITORY" --json value --jq '.value')"
export SPARKLE_PUBLIC_KEY
bash scripts/build-app.sh release

require_santiago
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_AUTHOR_DATE
unset GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL GIT_COMMITTER_DATE
git add -- .gitignore README.md Package.swift Packaging Sources Tests scripts .github Fixtures Docs Iniciar.command Configurar.command Publicar.command
if [[ -f Package.resolved ]]; then
  git add -- Package.resolved
fi
if ! git diff --cached --quiet; then
  git commit -m "feat: configure Workflow Browser with signed releases and in-app updates"
fi
require_santiago
printf '\nPublicando main como S-Seipel…\n'
git push --set-upstream origin main

printf '\nProyecto local: %s\n' "$WORKFLOW_SETUP_ROOT"
printf 'Cuenta de publicación comprobada: S-Seipel.\n'
printf 'App local: %s/dist/Workflow Browser.app\n' "$WORKFLOW_SETUP_ROOT"
printf 'Seguí la release automática en https://github.com/S-Seipel/workflow-browser/actions\n'
open "$WORKFLOW_SETUP_ROOT/dist/Workflow Browser.app"
