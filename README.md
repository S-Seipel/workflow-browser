# Workflow Browser

Prototipo de navegador nativo para macOS, escrito en SwiftUI/AppKit y WebKit. Organiza perfiles a la derecha, workflows a la izquierda, pestañas arriba y la página seleccionada en el centro.

Repositorio: [S-Seipel/workflow-browser](https://github.com/S-Seipel/workflow-browser). La app conserva el identificador `local.workflows.browser` y la carpeta de datos de la primera entrega para mantener la continuidad entre versiones.

## Primera configuración en la Mac de Santiago

Descomprimí el proyecto en una carpeta propia. Con GitHub CLI conectado como **S-Seipel**, ejecutá desde esa carpeta:

```bash
bash Configurar.command
```

El comando comprueba la identidad efectiva `S-Seipel` y su ID de GitHub antes de configurar nada; si encuentra otra cuenta, se detiene. Prepara `origin`, la identidad Git local **Santiago Seipel**, comprueba la compilación nativa, configura la firma de actualizaciones, crea el commit y sube `main`. La autenticación de Git utiliza esa sesión comprobada de GitHub CLI. Los ajustes se aplican a este repositorio, sin cambiar la identidad Git global.

Si la toolchain incluye XCTest, también ejecuta las pruebas locales y se detiene ante cualquier fallo. Con las Command Line Tools, que no distribuyen XCTest, informa que las pruebas locales no se ejecutaron y continúa con la compilación. **GitHub Actions siempre exige las pruebas antes de publicar una release.** La corrección del error `unable to resolve module dependency: 'XCTest'` se explica en [CORRECCION_XCTEST.md](Docs/CORRECCION_XCTEST.md).

La corrección adicional para el SDK 27 elimina las cinco declaraciones `@State` que requerían el plugin `SwiftUIMacros` no encontrado en la compilación local. Las tres vistas afectadas usan ahora modelos de presentación con `@StateObject` y `@Published`. El detalle y los límites de validación están en [CORRECCION_SWIFTUI.md](Docs/CORRECCION_SWIFTUI.md).

Después de la subida abre `dist/Workflow Browser.app`. El push inicia la publicación automática en GitHub Actions. La configuración de la firma se hace una sola vez; los cambios siguientes se publican con los commits y pushes habituales. La guía [ACTUALIZACIONES.md](Docs/ACTUALIZACIONES.md) explica el primer inicio de sesión de GitHub CLI y la instalación inicial.

Si el repositorio ya contiene trabajo que esta carpeta no tiene, el comando se detiene para integrarlo; nunca fuerza ni borra el historial remoto.

**Estado comprobado al 15 de diciembre de 2026:** la app compiló y abrió en la Mac del usuario. La [ejecución de GitHub Actions](https://github.com/S-Seipel/workflow-browser/actions/runs/49678143298) pasó **39 pruebas XCTest en macOS ARM64, compilación y empaquetado**, y publicó [0.2.2, build 2.1](https://github.com/S-Seipel/workflow-browser/releases/tag/build-2.1), incluidas las correcciones de memoria y guardado. El usuario confirmó que Google inicia sesión y la conserva después de cerrar con ⌘Q y volver a abrir. La interfaz compacta y el ícono de esta entrega todavía requieren su nueva compilación y validación en macOS. La [matriz de compatibilidad](Docs/COMPATIBILIDAD.md) conserva los casos pendientes y [USO_DIARIO.md](Docs/USO_DIARIO.md) registra el autocompletado de Contraseñas de Apple como requisito obligatorio para reemplazar Chrome.

## Arranque en un Mac

Requisitos para compilar y abrir: **macOS 14 o posterior**, una toolchain de Apple con **Swift 5.9 o posterior** y el **SDK de macOS 14 o posterior**, disponibles con Xcode o sus Command Line Tools. Para ejecutar la suite XCTest local se necesita Xcode completo seleccionado. Python 3 es opcional y se usa para el fixture local.

Desde la carpeta del proyecto:

```bash
bash Iniciar.command
```

`Iniciar.command` compila y abre la app; no ejecuta la suite de pruebas. El resultado es `dist/Workflow Browser.app`. El ejecutable interno se llama `WorkflowsBrowser`. Para abrir una compilación existente:

```bash
open "dist/Workflow Browser.app"
```

El script no instala la app en Aplicaciones. Aplica y verifica una firma ad hoc para uso local; no incluye certificado Developer ID ni notarización. No modifica Gatekeeper. Los detalles de empaquetado están en [BUILD.md](Docs/BUILD.md).

## Releases y actualización desde la app

La automatización incluida ejecuta pruebas y compilación en macOS para cada push a `main`. Si pasan y está configurada la firma, publica una release con un ZIP de la app y un feed de actualizaciones firmado. La versión y el número de compilación se asignan automáticamente.

La app integra **Sparkle 2.11.0** y ofrece **Buscar actualizaciones…** en el menú de la aplicación y en Ajustes. El usuario puede descargar e instalar una versión desde esa interfaz. La comprobación de novedades es automática; la instalación automática no se habilita de forma predeterminada.

Una única configuración inicial registra la clave de firma privada como secret de GitHub Actions y la pública en la configuración de compilación. Sin esa configuración, el actualizador permanece deshabilitado y el trabajo de publicación se detiene. La validación de macOS puede ejecutarse sin secretos. Seguí [ACTUALIZACIONES.md](Docs/ACTUALIZACIONES.md) para el alta y la prueba entre dos versiones.

El feed usa HTTPS, firmas Ed25519 y verificación antes de extraer la descarga. La firma de Sparkle autentica las actualizaciones; la firma ad hoc de la app sigue siendo distinta de Developer ID y de la notarización de Apple. La instalación y el reinicio reales aún requieren prueba en macOS.

## Publicar los próximos cambios desde tu Mac

```bash
bash Publicar.command "fix: stabilize tab retention and workspace persistence"
```

El comando verifica **S-Seipel**, configura el autor local **Santiago Seipel**, comprueba la compilación y ejecuta XCTest si está disponible. Después crea el commit y hace push a `main`. Compila el ejecutable sin reemplazar el bundle abierto, por lo que podés seguir usando la app. No vuelve a crear las claves. Una vez que GitHub publique, elegí **Workflow Browser → Buscar actualizaciones…**. Podés cambiar el mensaje del commit en publicaciones futuras.

## Interfaz compacta

Esta entrega incorpora barras laterales de 48 puntos, con paneles de workflows y perfiles superpuestos al contenido al pasar el mouse o abrirlos mediante clic/teclado. El espacio de la página permanece fijo al expandirlos. Las pestañas usan una barra compacta con información ampliada superpuesta.

El fixture permite comprobar ancho, alto, breakpoint y eventos `resize` durante el hover. El procedimiento y los pendientes para uso diario están en [USO_DIARIO.md](Docs/USO_DIARIO.md). La interfaz necesita la compilación y la prueba visual en la Mac; no se atribuye a este cambio el resultado de CI de la versión anterior.

El ícono proporcionado por el usuario se conserva en `Packaging/AppIcon.webp`, junto con una copia PNG sin pérdida. El empaquetado genera las variantes normales y Retina de `AppIcon.icns` con las herramientas incluidas en macOS, antes de firmar la app. Su aparición en Dock y Finder se comprueba al instalar esta entrega.

## Cómo se organiza

La pantalla de **Inicio** es nativa, con fondo negro, el ícono de la app, un buscador y accesos a GitHub, ChatGPT, Gmail, LinkedIn y YouTube. Se abre con **Nueva pestaña**, el botón de casa o **Navegación → Inicio (⇧⌘H)**. El botón reutiliza una pestaña de inicio del workflow actual cuando existe; las páginas web abiertas mantienen su contenido. Las búsquedas siguen usando Google y las cuentas permanecen en el perfil elegido.

**Google en modo oscuro** también aplica un tema local a la portada y los resultados de Google, con texto claro y fotos sin inversión. Viene activado y se puede cambiar desde **Ajustes → Navegación → Apariencia**. La preferencia se guarda al cerrar y volver a abrir; el interruptor actualiza las páginas abiertas sin recargarlas. El tema se limita a Google Search y mantiene las sesiones de cada perfil. Alcance, pruebas y límites visuales: [GOOGLE_OSCURO.md](Docs/GOOGLE_OSCURO.md).

La lista inicial de bloqueo usa reglas separadas compatibles con la sintaxis de WebKit. Antes de publicar o empaquetar se compila el JSON real mediante `WKContentRuleListStore`; un fallo detiene esa operación. El detalle y los recorridos de aceptación de esta entrega están en [INICIO_MINIMALISTA.md](Docs/INICIO_MINIMALISTA.md).

| Elemento | Comportamiento previsto en el código |
| --- | --- |
| Perfil | Contiene sus propios workflows y utiliza un almacén persistente de WebKit separado, identificado por UUID. |
| Workflow | Agrupa pestañas dentro de un perfil. Los workflows del mismo perfil comparten las sesiones de sus sitios. |
| Pestaña | Guarda su dirección y opciones. La vista web se crea cuando hace falta y puede liberarse para reducir las vistas retenidas. |
| Archivo | Conserva workflows que se apartaron de la lista principal. Se pueden restaurar desde la barra lateral. |

La estructura inicial incluye los perfiles Personal y Profesional con workflows de ejemplo. Podés crear, renombrar o eliminar perfiles; crear, renombrar, duplicar, archivar o eliminar workflows; y mover pestañas entre workflows del mismo perfil.

## Qué incluye el prototipo

- Navegación real con `WKWebView`: dirección o búsqueda, atrás, adelante, recarga, pestañas nuevas y reapertura de la última pestaña cerrada.
- Sesiones de sitios por perfil; solicitudes de nuevas ventanas encaminadas a pestañas del perfil de origen.
- Selector nativo de archivos y flujo nativo de descarga con destino elegido por el usuario.
- Retención global de vistas web y opciones por pestaña para conservarla en memoria o mantener su actividad.
- Lista local inicial de bloqueo de contenido, interruptor general y excepciones por sitio. La cobertura y compatibilidad se tienen que comprobar.
- Organización persistida en JSON versionado, escritura atómica, copia de seguridad y recuperación explícita. La exportación contiene organización y preferencias.
- Diagnóstico local, acceso a la inspección de WebKit mediante Safari y un botón para abrir el gestor de contraseñas del sistema.
- Integración de actualizaciones con Sparkle y automatización de releases desde `main`.

La app ya abrió en macOS; las comprobaciones específicas de cuentas, formularios, ventanas y recursos se registran en la matriz de compatibilidad.

## Memoria y tareas en segundo plano

El ajuste de retención cuenta **pestañas inactivas ordinarias en todo el navegador**, no por workflow. Su valor inicial es tres. La pestaña activa y las excepciones protegidas quedan fuera de ese objetivo; no es un límite absoluto de RAM.

| Opción o estado | Significado |
| --- | --- |
| En pausa | La vista sigue en memoria. WebKit recibe una política de suspensión cuando está inactiva. La planificación efectiva se valida en el Mac. |
| Guardada | Se liberó la vista web. Al volver se carga su dirección guardada. |
| Proteger contra recarga | Excluye la pestaña de la liberación automática de su vista. |
| Mantener activa | Conserva la vista y solicita actividad en segundo plano; usalo para tareas que deban continuar. |
| Fijar pestaña | Organiza la pestaña dentro del workflow; la política de memoria tiene sus propias opciones. |

El detector de actividad observa señales de formularios y multimedia, pero no puede demostrar que todas las aplicaciones web terminaron su trabajo. Para una tarea de ChatGPT, una llamada o un proceso que deba continuar, elegí **Mantener activa** y comprobá su comportamiento. Guardar una pestaña conserva su organización y URL; no serializa el programa JavaScript, los formularios, la posición de la página ni su historial de navegación en memoria.

## Contraseñas, cuentas e inspector

**Apple Passwords:** el botón abre el gestor del sistema. Esta versión no incorpora autocompletado integrado. Las passkeys generales de sitios ajenos requieren una capacidad administrada de Apple; no se habilitan agregando un archivo a una app con firma ad hoc. La [matriz de compatibilidad](Docs/COMPATIBILIDAD.md) incluye el requisito y su fuente oficial.

**Cuentas:** Google ya fue confirmado por el usuario, incluido un cierre completo y reapertura. ChatGPT, LinkedIn, GitHub, múltiples cuentas y los flujos OAuth en ventanas vinculadas siguen pendientes de prueba con sus métodos de acceso reales. El detalle figura en [COMPATIBILIDAD.md](Docs/COMPATIBILIDAD.md).

**Inspector:** activá «Permitir inspección web» en Ajustes y seguí la ayuda para abrir la página desde el menú Desarrollo de Safari. No hay un panel de inspector incrustado ni soporte implementado para extensiones de Chrome.

## Atajos

| Atajo | Acción |
| --- | --- |
| `⌘L` | Enfocar dirección o búsqueda |
| `⌘T` | Nueva pestaña |
| `⌘W` | Cerrar pestaña |
| `⌘⇧T` | Reabrir la última pestaña cerrada |
| `⌘R` | Recargar |
| `⌘[` / `⌘]` | Atrás / adelante |
| `⌘⇧N` | Nuevo workflow |
| `⌘,` | Ajustes |
| `⌘⌥I` | Ayuda para abrir el inspector mediante Safari |
| `⌘⇧W` | Cerrar ventana |

## Prueba local sin cuentas

```bash
python3 Fixtures/server.py
```

Abrí **http://127.0.0.1:8765/** en Workflow Browser. Usá exactamente el mismo origen en ambos perfiles para probar su separación. El fixture permite comprobar `localStorage`, timers, formularios ficticios, `target="_blank"`, `window.open`, selección local de archivos y una descarga de ejemplo. Se sirve solo en loopback y no acepta envíos de formularios ni archivos.

La [guía de pruebas de macOS](Docs/PRUEBAS_MACOS.md) incluye el procedimiento, la validación de memoria y la recuperación de datos. En Linux se verificaron la sintaxis de los scripts Bash, JavaScript y Python, la correspondencia HTML/JS y 14 comprobaciones HTTP reales del servidor del fixture. Las 36 pruebas del núcleo volvieron a pasar tras integrar la versión 0.2 con Swift 6.0.3; la [salida de esa ejecución](Docs/VALIDACION_0_2_LINUX.txt) conserva el resultado. Ninguna de estas comprobaciones sustituye la compilación y las pruebas de la aplicación con el SDK de macOS.

## Datos locales

La organización se guarda en `~/Library/Application Support/WorkflowsBrowser/workspace.json`, con copia en `workspace.backup.json`. Una recuperación explícita puede preservar el original como `workspace.preserved-<UUID>.json`. El menú Ajustes → Datos y diagnóstico permite mostrar la carpeta, exportar/importar organización y restaurar la copia disponible.

Los almacenes de sitios los administra WebKit por perfil. El JSON contiene nombres, URLs y preferencias; no incluye cookies, contraseñas ni el estado de una página en ejecución. La persistencia de una sesión depende también del sitio y se debe comprobar después de reiniciar.

La app toma un bloqueo exclusivo de la carpeta de datos para evitar que dos procesos modifiquen el mismo documento a la vez. Eliminar un perfil quita su organización; en este prototipo no borra los datos de sitios que WebKit conserve en disco.

## Estructura del proyecto

| Ruta | Contenido |
| --- | --- |
| `Sources/WorkflowsCore/` | Modelos, acciones, persistencia, política de URLs y retención de vistas. |
| `Sources/WorkflowsBrowser/` | Aplicación, interfaz nativa y coordinación de WebKit. |
| `Tests/WorkflowsCoreTests/` | Pruebas del núcleo, ejecutables con Swift en el entorno compatible. |
| `Packaging/Info.plist` | Identidad de la app y configuración del bundle. |
| `scripts/` | Comprobación de toolchain, pruebas, creación de la app y configuración de releases firmadas. |
| `.github/workflows/` | Validación de cambios y publicación desde `main`. |
| `Fixtures/` | Página y servidor local de validación. |
| `Docs/` | Construcción, pruebas y estado de compatibilidad. |
