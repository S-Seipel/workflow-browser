# Workflows 0.1.0 — Primera implementación

**Fecha:** 15 de diciembre de 2026.  
**Equipo objetivo:** MacBook Air M4, 16 GB; macOS 27.2.1 informado por el usuario.  
**Entrega:** código fuente de una aplicación nativa para Mac, scripts de compilación, pruebas y documentación.  
**Estado:** núcleo compilado y probado en Linux; interfaz e integración con macOS pendientes de compilar y ejecutar en un Mac. El ZIP no contiene una aplicación Mac ya compilada.

## 1. Qué se implementó

La aplicación usa SwiftUI/AppKit para la interfaz y WKWebView para las páginas. Tiene una ventana principal con workflows a la izquierda, perfiles a la derecha, pestañas arriba y el contenido web en el centro. El nombre provisional es **Workflows**.

### Organización y cuentas

- Perfiles con identificadores persistentes y un almacén de sitios de WebKit separado para cada uno.
- Creación, renombrado y eliminación de perfiles.
- Workflows con creación, renombrado, duplicación, archivo, restauración y eliminación.
- Pestañas con apertura, cierre, reapertura, duplicación y movimiento entre workflows de un mismo perfil.
- Recuperación de la selección de perfil, workflow y pestaña.
- Dos perfiles iniciales: Personal y Profesional, con ejemplos para Relax, Búsquedas de trabajo, Belavi y Captación.

La aclaración sobre las cuentas ya está incorporada: se pretende usar las mismas cuentas de Google y otros servicios dentro del navegador nuevo. No se implementó sincronización con Chrome ni importación de sus cookies. El primer inicio de sesión se hace dentro de Workflows. Los workflows del mismo perfil comparten sus sesiones; los perfiles distintos las separan. La persistencia real de cada inicio de sesión todavía requiere comprobación con el servicio y puede depender de sus políticas de expiración.

### Navegación

El código incluye dirección/búsqueda, atrás, adelante, recarga, detención de carga y apertura de páginas reales. Las ventanas solicitadas por sitios se encaminan a pestañas del perfil de origen. El manejo inicial de popups conserva la configuración de WebKit y mantiene el contexto padre durante el flujo; los accesos OAuth siguen pendientes de probar.

Se incorporaron selector nativo de archivos, diálogos de JavaScript y descargas con elección de destino. Las descargas se escriben primero en un archivo temporal y reemplazan el destino elegido al completarse.

Los atajos incluyen `⌘L`, `⌘T`, `⌘W`, `⌘⇧T`, `⌘R`, `⌘[`/`⌘]`, `⌘⇧N` y `⌘,`.

### Gestión de recursos

Las direcciones y la organización pueden existir sin que cada pestaña tenga una vista web cargada. La política inicial retiene hasta **tres pestañas inactivas ordinarias en todo el navegador**, además de la visible y las excepciones. Se crean vistas cuando hacen falta y se liberan las más antiguas al superar ese objetivo o recibir presión de memoria.

| Estado u opción | Comportamiento implementado |
|---|---|
| Visible | Su vista web se conecta a la ventana. |
| En pausa | Conserva su vista; se solicita suspensión a WebKit cuando está inactiva. |
| Guardada | Conserva organización y dirección; su vista se libera y se vuelve a cargar al seleccionarla. |
| Proteger contra recarga | Evita la liberación automática de la vista. |
| Mantener activa | Conserva la vista y solicita continuidad en segundo plano. |
| Presión de memoria | Reduce el objetivo de retención de pestañas inactivas ordinarias. |

Este objetivo no equivale a un límite fijo de RAM ni a un máximo de procesos. Las excepciones pueden conservar más páginas. El detector inicial observa señales de formularios y multimedia sin copiar los valores de los campos; no detecta todas las tareas posibles. Para una respuesta de ChatGPT, una llamada o una carga que deba continuar, se debe usar «Mantener activa» y validar su comportamiento.

Liberar una vista no guarda su programa JavaScript, formularios, historial de navegación en memoria, desplazamiento ni estado de un juego. Tampoco se generan capturas de las pestañas en esta versión.

No se midió consumo de RAM, CPU o batería frente a Chrome. Esa comparación debe hacerse en la Mac del usuario, con las mismas páginas y un ajuste de ahorro de memoria de Chrome documentado.

### Persistencia y recuperación

La organización se guarda en `~/Library/Application Support/WorkflowsBrowser/workspace.json`, con escritura atómica, formato versionado y respaldo del documento válido anterior. Si hay corrupción o una versión incompatible, la aplicación no continúa guardando encima del archivo: ofrece recuperación explícita. Un bloqueo de proceso evita que dos instancias escriban simultáneamente.

Se incluyeron exportación e importación de organización, restauración del respaldo y diagnóstico local. El JSON guarda nombres, URLs y preferencias; no exporta cookies, contraseñas ni los almacenes de WebKit. Algunos parámetros de autenticación conocidos se excluyen de las URLs persistidas; esto no es un detector universal de secretos arbitrarios.

Se eligió JSON para esta base, en lugar de Core Data/SQLite como se planteaba en el plan. El volumen inicial de metadatos es pequeño y la implementación permite probar recuperación sin el SDK de Apple. La capa `SnapshotStore` concentra el cambio si luego se necesita otro almacenamiento.

Eliminar un perfil quita su organización. Esta versión no borra automáticamente los datos de sitios que WebKit conserve en disco.

### Bloqueador, desarrollo y contraseñas

Hay una lista original pequeña de reglas para dominios publicitarios, con interruptor y excepciones por sitio. No es un bloqueador completo ni demuestra que desaparezcan los anuncios de YouTube; tampoco incorpora actualización automática de listas.

Las páginas pueden habilitar inspección de WebKit y se incluye una guía para acceder mediante el menú Desarrollo de Safari. No hay inspector incrustado ni soporte de extensiones de Chrome en esta entrega.

**Contraseñas de Apple continúa siendo un requisito pendiente.** El botón implementado abre el gestor del sistema. No demuestra autocompletado dentro de Workflows; no se configuró soporte específico para passkeys de un navegador. La compatibilidad debe resolverse antes de considerar la app sustituta del navegador habitual.

## 2. Qué se verificó de verdad

| Comprobación | Resultado y alcance |
|---|---|
| Núcleo Swift | Compilado con Swift 6.0.3 en Linux. |
| XCTest | **36 pruebas, 0 fallos**: modelos/acciones, selección y organización, persistencia/recuperación, URLs y política de retención. |
| Sintaxis nativa | Analizada con el frontend de Swift dirigido a `arm64-apple-macosx14.0`; no comprueba tipos ni vincula el SDK de Apple. |
| Scripts y fixtures | Sintaxis de Bash, JavaScript y Python validada; 14 comprobaciones HTTP del servidor local. |
| Recursos | JSON de reglas e Info.plist válidos; comprobaciones de expresiones de bloqueo. |
| Compilación con SDK macOS | Pendiente. Los bloques `#if os(macOS)` no se compilaron en Linux. |
| Interfaz en una Mac | Pendiente; no hay capturas nativas verificadas. |
| Google/Gmail, ChatGPT, LinkedIn y GitHub | Accesos, OAuth y permanencia de sesión pendientes. |
| Apple Passwords y passkeys | Pendientes. |
| Comparación de rendimiento | Pendiente de una prueba controlada en la MacBook Air M4. |

Los logs completos del núcleo y del análisis de sintaxis están incluidos en `Docs/VALIDACION_CORE_LINUX.txt` y `Docs/VALIDACION_SINTAXIS_SWIFT.txt`. La matriz `Docs/COMPATIBILIDAD.md` deja los casos de servicios reales como pendientes.

## 3. Cómo abrir esta entrega en la Mac

1. Descomprimir `Workflows-0.1.0-Codigo.zip`.
2. Abrir Terminal en la carpeta `WorkflowsBrowser` que contiene `Package.swift`.
3. Ejecutar:

```bash
bash Iniciar.command
```

Se necesita macOS 14 o posterior y una toolchain de Apple con Swift 5.9 o posterior y SDK de macOS 14 o posterior. Xcode 15 o posterior proporciona ese entorno; se debe usar una versión compatible con el sistema instalado. Los scripts comprueban el entorno y explican si falta una herramienta.

El comando ejecuta las pruebas, compila en configuración release, prepara `dist/Workflows.app`, aplica y verifica una firma ad hoc local y abre la app si todo termina correctamente. No instala en Aplicaciones, no cambia Gatekeeper y no descarga un motor Chromium. El código de interfaz puede necesitar correcciones al compilar por primera vez contra el SDK de macOS.

Para volver a abrir una compilación existente:

```bash
open dist/Workflows.app
```

El ZIP contiene el código y los recursos necesarios, sin la toolchain usada en Linux ni su caché de compilación.

## 4. Próxima comprobación concreta

El siguiente paso es obtener el primer resultado de `Iniciar.command` en la Mac. Si aparece un error de compilación, ese registro permite corregirlo. Cuando abra, se prueba primero la separación entre perfiles con el fixture local y después los accesos reales y Contraseñas de Apple.

El fixture se inicia con `python3 Fixtures/server.py` y se abre en `http://127.0.0.1:8765/`. Sirve páginas locales para comprobar almacenamiento, temporizadores, formularios ficticios, ventanas nuevas, selección de archivos y descargas. No recibe contraseñas ni envíos de formularios.

La guía `Docs/PRUEBAS_MACOS.md` ordena las pruebas: aislamiento y reinicio, navegación y ventanas, tareas activas, descarga/carga, recuperación, cuentas y medición de recursos. La fase técnica se cierra solo después de comprobar los requisitos esenciales en macOS. La automatización del arranque está preparada; la ejecución nativa no puede realizarse desde el entorno Linux de esta sesión.

## 5. Archivos incluidos

- `Sources/WorkflowsCore/`: modelos, acciones, URLs, persistencia y retención.
- `Sources/WorkflowsBrowser/`: interfaz, app, WebKit, descargas, reglas y coordinación.
- `Tests/WorkflowsCoreTests/`: las 36 pruebas del núcleo.
- `Packaging/Info.plist`: identidad y configuración de la app.
- `Iniciar.command` y `scripts/`: pruebas, compilación y empaquetado nativo.
- `Fixtures/`: páginas y servidor local de comprobación.
- `Docs/`: plan actualizado, entrega, guía de construcción, pruebas, matriz y logs.

El trabajo quedó en un proyecto local propio. No se publicaron repositorios remotos ni se modificaron los proyectos de Belavi o Propulse.
