# Publicación y actualizaciones de Workflow Browser

Cada push a `main` inicia la validación nativa y, cuando está configurada la firma, prepara una nueva versión para Apple silicon. La app consulta un feed público de Sparkle y permite instalar las actualizaciones desde su propia interfaz.

- Repositorio: <https://github.com/S-Seipel/workflow-browser>
- Releases: <https://github.com/S-Seipel/workflow-browser/releases>
- Feed estable: <https://github.com/S-Seipel/workflow-browser/releases/latest/download/appcast.xml>
- Framework: Sparkle **2.11.0**, fijado en `Package.swift`.

La primera instalación de esta versión con Sparkle se hace con `Configurar.command` en tu Mac o descargando una release publicada. Una app anterior sin actualizador o sin clave pública no puede incorporar el actualizador por sí sola.

## 1. Configurar la firma una sola vez

Este paso se ejecuta en tu Mac, desde la raíz del proyecto. Necesitás la toolchain de Apple que describe [BUILD.md](BUILD.md), GitHub CLI y la cuenta **S-Seipel**, con permiso para administrar los secrets y las variables de Actions de `S-Seipel/workflow-browser`. La configuración y el push local deben hacerse con esa cuenta. Tener acceso para hacer push no garantiza permiso para administrar secrets.

Después de descargar y extraer el proyecto en tu Mac, podés usar [Configurar.command](../Configurar.command). Ese flujo comprueba el login `S-Seipel` y el ID `143755544`, prepara Git con la identidad local **Santiago Seipel** y comprueba la compilación nativa. Si XCTest está disponible, ejecuta las pruebas locales; si falta, lo informa y continúa con la compilación, manteniendo las pruebas obligatorias en GitHub Actions. Después configura las claves, empaqueta la app con su clave pública, crea el commit del proyecto, sube `main` al repositorio indicado y abre `dist/Workflow Browser.app`. No cambia la identidad Git global. Si falla una compilación o una prueba ejecutada, se detiene antes de continuar con los siguientes pasos.

Los comandos siguientes permiten realizar o revisar por separado el inicio de sesión y la configuración de actualizaciones. `configure-updates.sh` sólo administra las claves; la compilación, el commit, el push y la apertura pertenecen al flujo completo de `Configurar.command`.

Si `gh` no está instalado, seguí la [instalación oficial de GitHub CLI](https://cli.github.com/). Después comprobá la cuenta que usarás:

```bash
gh --version
gh auth login --hostname github.com --scopes workflow
gh auth switch --hostname github.com --user S-Seipel
gh auth status
gh api user --jq '.login'
```

El último comando debe mostrar `S-Seipel`. Si muestra otra cuenta, detené la configuración y elegí la correcta. El script también comprueba esa identidad antes de enviar secrets o variables. Configurá las claves con el script del proyecto:

```bash
bash scripts/configure-updates.sh --repo S-Seipel/workflow-browser
```

El permiso OAuth `workflow` permite subir los archivos de Actions incluidos en el proyecto, según [Scopes for OAuth apps](https://docs.github.com/en/apps/oauth-apps/building-oauth-apps/scopes-for-oauth-apps). Si ya tenías una sesión de `S-Seipel` y el push rechaza los archivos de `.github/workflows`, podés ampliar esa autorización con `gh auth refresh --hostname github.com --scopes workflow`; comprobá primero que la cuenta activa sea la correcta. [GitHub CLI](https://cli.github.com/manual/gh_auth_refresh) documenta esta renovación.

El script utiliza `generate_keys` de la distribución oficial de Sparkle. Conserva la clave privada en el Keychain de macOS, la exporta a un archivo temporal con permisos restringidos y la envía a GitHub por la entrada estándar de `gh secret set`. El temporal se elimina al terminar. La clave pública se guarda como variable del repositorio. No se escribe la privada en archivos versionados ni se incorpora a la app. Sparkle documenta su herramienta de claves en [Basic Setup](https://sparkle-project.org/documentation/); GitHub CLI documenta la entrada estándar y el cifrado local de secrets en [gh secret set](https://cli.github.com/manual/gh_secret_set).

El resultado esperado en **Settings → Secrets and variables → Actions** es:

| Nombre | Tipo en GitHub | Uso |
| --- | --- | --- |
| `SPARKLE_PRIVATE_KEY` | Repository secret | Firma el ZIP y el feed en el job de publicación. |
| `SPARKLE_PUBLIC_KEY` | Repository variable | Se incorpora como `SUPublicEDKey` en la app. Es una clave pública Ed25519 codificada en base64. |

`GITHUB_TOKEN` lo proporciona Actions durante la ejecución; no hace falta crear un token personal para que el workflow publique. Su permiso `contents: write` se concede únicamente al job `release`. Si una política del repositorio u organización impide ese permiso, un administrador deberá habilitar la publicación.

Conservá una copia segura de la clave original o del Keychain que la contiene. Cambiar de Mac no implica generar una identidad de firma nueva. El script se niega a reemplazar una clave pública ya configurada por otra distinta: las apps instaladas confían en la anterior. La rotación de claves requiere una migración deliberada y tiene restricciones adicionales con `SUVerifyUpdateBeforeExtraction`, descritas por [Sparkle](https://sparkle-project.org/documentation/).

## 2. Lanzar la primera publicación

Podés configurar las claves antes del primer push. Si el código ya está en `main`, iniciá una ejecución nueva sobre la rama actual:

```bash
gh workflow run release.yml --ref main --repo S-Seipel/workflow-browser
```

También podés hacerlo desde **Actions → Release Workflow Browser → Run workflow → main**.

Si el primer push llegó antes de configurar las claves, el job **Validate macOS ARM64** igualmente ejecuta las pruebas, compila y comprueba el empaquetado. El job **Sign and publish** falla con un mensaje específico sobre la configuración pendiente. No se publica una actualización sin firma para resolver ese error.

Cuando exista una release publicada, descargá su ZIP desde la página de Releases, descomprimí `Workflow Browser.app` y movela a Aplicaciones. Cerrá cualquier copia anterior del navegador antes de abrir la nueva.

La app de esta distribución tiene firma **ad hoc** para uso personal. El pipeline no configura Developer ID ni notarización, por lo que macOS puede requerir autorización para la primera apertura. Apple explica los controles y las opciones del sistema en [Safely open apps on your Mac](https://support.apple.com/en-us/102445). La firma EdDSA de Sparkle autentica las actualizaciones y cumple una función distinta de la notarización de Apple.

### Publicaciones siguientes

Con la configuración inicial ya hecha, ejecutá desde el proyecto en tu Mac:

```bash
bash Publicar.command "fix: stabilize tab retention and workspace persistence"
```

`Publicar.command` valida el login y el ID de S-Seipel, el destino exacto, la rama y el historial remoto. Utiliza la identidad de commit Santiago Seipel solo en este repo. Ejecuta las pruebas cuando hay XCTest y compila sin reemplazar el bundle que estés usando; CI siempre exige la suite completa. Después crea el commit y hace un push normal, sin forzar el historial. Las claves existentes permanecen como estaban y el bundle se instala mediante Sparkle.

El **15 de diciembre de 2026** se publicó correctamente la primera release: [0.2.1, build 1.2](https://github.com/S-Seipel/workflow-browser/releases/tag/build-1.2), desde el commit `423e0fa7b491b696d7b604e9b9b01b2f86bf85e3` de Santiago Seipel. El primer job de publicación se canceló antes de obtener un runner; el reintento iniciado por S-Seipel completó todos los pasos. [Evidencia de Actions](https://github.com/S-Seipel/workflow-browser/actions/runs/49589884354). La publicación automática la realiza `github-actions[bot]`, sin usar la cuenta Fabu48 del conector del chat.

## 3. Qué hace cada workflow

`.github/workflows/release.yml` se ejecuta al hacer push a `main` o al lanzarlo manualmente.

1. **validate:** ejecuta `test-mac.sh release` y `build-app.sh release` en macOS ARM64, sin secrets. Un error de compilación, pruebas o empaquetado impide pasar al siguiente job.
2. **release:** comprueba la configuración, calcula la versión y vuelve a compilar la app con la clave pública y los metadatos definitivos. La privada todavía no está disponible para este paso de compilación.
3. **Firma:** `release.sh` recibe la app ya creada, comprueba sus metadatos y firma el ZIP y el feed. Verifica que la privada corresponda a la pública configurada y utiliza las herramientas oficiales de Sparkle para comprobar las firmas. No compila ni resuelve paquetes dentro de este paso.
4. **Publicación:** comprueba que el build sea posterior a los publicados, crea un borrador de release y sube tres archivos explícitos. Verifica nombres y tamaños de los archivos remotos; finalmente publica el borrador y lo marca como `Latest`.

Un fallo antes del último paso no cambia el feed de la última versión publicada. Si una subida falla, puede quedar un borrador incompleto para revisión. El workflow no reemplaza archivos de releases anteriores ni usa `--clobber`. GitHub describe las operaciones separadas de creación, subida y publicación en [gh release create](https://cli.github.com/manual/gh_release_create) y [gh release edit](https://cli.github.com/manual/gh_release_edit).

`.github/workflows/check.yml` valida los pull requests con permisos de lectura. No referencia secrets de firma y puede comprobar contribuciones desde forks. Las actualizaciones se firman únicamente después de que el código llegue a `main` del repositorio indicado.

Ambos workflows fijan `actions/checkout` al commit `d23441a48e516b6c34aea4fa41551a30e30af803`, correspondiente a [v6.1.0](https://github.com/actions/checkout/releases/tag/v6.1.0), y no conservan sus credenciales en el checkout. El runner `macos-15` figura como ARM64 en la [tabla oficial de GitHub](https://docs.github.com/en/actions/reference/runners/github-hosted-runners); cada ejecución comprueba además la arquitectura real.

## 4. Numeración de versiones

La versión visible usa `major.minor` de `Packaging/Info.plist` y el número de ejecución de este workflow como tercer componente. Con base `0.2.0`:

| Ejecución | Intento | Versión visible | Build de Sparkle | Tag |
| --- | --- | --- | --- | --- |
| 7 | 1 | `0.2.7` | `7.1` | `build-7.1` |
| 7 | 2 | `0.2.7` | `7.2` | `build-7.2` |
| 8 | 1 | `0.2.8` | `8.1` | `build-8.1` |

El número de build se incorpora como `CFBundleVersion`; Sparkle lo usa para decidir si hay una actualización. El intento adicional identifica un reintento del mismo commit. GitHub documenta la diferencia entre `GITHUB_RUN_NUMBER` y `GITHUB_RUN_ATTEMPT` en [Variables reference](https://docs.github.com/en/actions/reference/workflows-and-actions/variables).

El workflow de `main` conserva las ejecuciones en una cola y no cancela una publicación en curso. GitHub permite hasta 100 pendientes con `queue: max`; el orden depende de cuándo cada ejecución entra en la cola. Por eso también se comprueba el máximo build publicado inmediatamente antes de publicar. Un reintento antiguo nunca desplaza a una versión mayor. Véase [Control workflow concurrency](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency).

Si una ejecución antigua ya quedó por detrás de otra publicada, iniciá una ejecución nueva sobre `main` actual. No reinicies el contador ni cambies el workflow de identidad sin preparar una migración de versiones. Las releases estables con tags ajenos al formato `build-N.M` requieren revisión antes de cambiar `Latest`.

## 5. Archivos publicados y verificación en la app

Cada release contiene únicamente estos tres assets del proyecto:

| Archivo | Contenido |
| --- | --- |
| `Workflow-Browser-<build>-arm64.zip` | La app con Sparkle, recursos y clave pública. |
| `appcast.xml` | Versión, URL exacta del ZIP, tamaño, identidad de la app y firmas de Sparkle. |
| `SHA256SUMS` | Checksums para comprobar los archivos descargados. No reemplazan las firmas EdDSA. |

La URL estable del feed redirige al `appcast.xml` de la release marcada `Latest`. Cada feed apunta al ZIP de su propio tag; no depende de un ZIP mutable compartido por varias versiones. El XML se firma después de generarlo y no se modifica después de esa firma.

La app exige estas opciones de Sparkle:

- `SUVerifyUpdateBeforeExtraction`: verificar la actualización antes de extraerla.
- `SURequireSignedFeed`: verificar el feed firmado.
- `SURequireFeedBundleIdentifier`: comprobar que el feed pertenezca a la aplicación esperada.

Estas opciones están descritas en [Customizing Sparkle](https://sparkle-project.org/documentation/customization/). El generador y la publicación de archivos firmados se documentan en [Publishing an update](https://sparkle-project.org/documentation/publishing/).

Las comprobaciones automáticas están habilitadas por defecto. La instalación se elige desde la app; la descarga e instalación automática adicional es una preferencia opcional. Sin `SUPublicEDKey` válida, el navegador sigue funcionando y muestra que las actualizaciones no están configuradas.

Este esquema requiere que el repositorio de releases siga siendo público. La app no lleva un token de GitHub. Si el repositorio pasa a ser privado, hay que preparar otro alojamiento público del feed y sus ZIP, o diseñar una autenticación independiente; cambiar solamente la visibilidad rompe el acceso anónimo. El workflow comprueba la visibilidad antes de publicar.

## 6. Compilar localmente con el actualizador configurado

Una compilación local sólo necesita la clave pública. Este bloque consulta la variable y aborta si no puede obtenerla:

```bash
(
  set -e
  WORKFLOW_LOCAL_PUBLIC_KEY="$(gh variable get SPARKLE_PUBLIC_KEY --repo S-Seipel/workflow-browser --json value --jq '.value')"
  SPARKLE_PUBLIC_KEY="$WORKFLOW_LOCAL_PUBLIC_KEY" bash scripts/build-app.sh release --open
)
```

No necesitás exportar la privada ni ejecutar `release.sh` para desarrollar o abrir el navegador. El build local sin clave pública también es válido; simplemente no inicia Sparkle.

## 7. Comprobación final y diagnóstico

La aceptación funcional necesita dos versiones reales en el Mac: instalar una primera release y, tras publicar otra, usar **Buscar actualizaciones…** dentro del navegador. Comprobá la versión ofrecida, la instalación y el relanzamiento. Después verificá los perfiles, workflows y sesiones que usabas. La compilación y la firma en CI no sustituyen esta prueba con la app instalada.

| Resultado | Siguiente paso |
| --- | --- |
| Falla `validate` | Revisar el primer error de Swift, XCTest o empaquetado en Actions. La release queda bloqueada. |
| Faltan secret o variable | Ejecutar `configure-updates.sh` con la cuenta que administra el repositorio y volver a lanzar el workflow sobre `main`. |
| Cuenta incorrecta o error 403 al configurar GitHub | Comprobar que `gh api user --jq '.login'` devuelva `S-Seipel` y que esa cuenta tenga permisos de secrets/variables. Seleccionar esa identidad antes de continuar. |
| Feed devuelve 404 | Confirmar que exista una release publicada y marcada `Latest`, con `appcast.xml`, y que el repositorio sea público. |
| Hay una versión igual o posterior | Lanzar una ejecución nueva de `main`; no publicar manualmente un borrador antiguo por encima de ella. |
| Sparkle rechaza la firma | Comprobar que se conservó el mismo par de claves y que los archivos no fueron editados después de firmarlos. |
| Quedó un borrador incompleto | Dejarlo sin publicar y repetir la ejecución; el nuevo intento tendrá otro build y tag. |
| El menú indica que no está configurado | Instalar una release con la clave pública o reconstruir localmente con el bloque anterior. |
