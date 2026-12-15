# Workflow Browser 0.2 — GitHub y actualizaciones

Fecha: 15 de diciembre de 2026.

## Alcance solicitado

- Nombre de la app: **Workflow Browser**.
- Repositorio: **S-Seipel/workflow-browser**.
- Archivos y subidas desde la Mac del usuario.
- Cuenta de GitHub: **S-Seipel**, con autor de commits **Santiago Seipel**.
- Cada push a `main` inicia pruebas y una release si termina correctamente.
- Actualización disponible dentro de la aplicación.

## Estado real de esta entrega

El código, los scripts y los workflows están preparados. Las 36 pruebas del núcleo pasaron en Linux, el código nativo pasó el análisis de sintaxis y los scripts/YAML fueron revisados. No se ejecutó la aplicación en macOS ni se configuró una clave privada durante esta sesión.

**No se realizó ninguna escritura remota exitosa ni se publicó una release.** La cuenta del conector de esta sesión era otra; el usuario pidió que la publicación se realice localmente como S-Seipel. Se entrega el proyecto para descargarlo en la Mac y usar esa identidad mediante GitHub CLI. El entorno de esta sesión no tiene acceso directo al disco de la Mac.

## Configuración local

Después de descomprimir el ZIP, desde la carpeta `workflow-browser`:

```bash
bash Configurar.command
```

Requisitos: herramientas de desarrollo de Apple con Swift 5.9 y SDK macOS 14 o posteriores, y GitHub CLI autenticado como S-Seipel. La guía de actualizaciones detalla el inicio de sesión y el permiso `workflow` para subir `.github/workflows`.

El comando:

1. Comprueba la cuenta efectiva **S-Seipel** y el ID **143755544**. Si no coinciden, se detiene.
2. Configura `origin` hacia el repositorio solicitado y la identidad Git **Santiago Seipel** con su dirección noreply de GitHub. Los ajustes son locales a este repositorio.
3. Comprueba que pueda integrar la subida sin sobrescribir trabajo remoto.
4. Ejecuta pruebas y compilación nativas.
5. Configura las claves de actualización en el Llavero y GitHub Actions.
6. Empaqueta la app con su clave pública.
7. Crea el commit, sube `main` mediante la cuenta comprobada y abre la app local.

El script no cambia automáticamente a otra cuenta, no usa force push y no modifica la identidad Git global. Nunca coloca la clave privada en el código o en la app.

## Publicación y actualización

La integración usa Sparkle 2.11.0. El menú de la app y Ajustes tienen «Buscar actualizaciones…». La búsqueda automática está habilitada de forma predeterminada; la instalación automática queda a elección del usuario.

El workflow de `main` compila y prueba en macOS ARM64. La publicación requiere la clave privada guardada como secret y la pública configurada como variable. Genera un ZIP de la app, un feed firmado y checksums. Publica primero un borrador y lo convierte en release cuando los archivos están completos. Cada publicación usa un build creciente; una ejecución antigua no puede desplazar a otra posterior.

La app exige feed firmado, identidad de bundle y verificación Ed25519 antes de extraer la actualización. Conserva el identificador de la primera versión y su carpeta de datos. La firma del ZIP/feed es distinta de Developer ID y notarización de Apple; la app del prototipo se firma ad hoc.

## Validación pendiente

- Compilación e interfaz nativas en la Mac.
- Ejecución real del pipeline de GitHub Actions.
- Firma y publicación de la primera release.
- Instalación de una actualización desde la app, incluyendo cancelación de cierre y recuperación de perfiles/workflows.
- Accesos a Google/Gmail, ChatGPT, LinkedIn y GitHub, Contraseñas de Apple y rendimiento con 25–35 pestañas.

Los logs del núcleo están en `Docs/VALIDACION_0_2_LINUX.txt`. La guía operativa completa es `Docs/ACTUALIZACIONES.md`.
