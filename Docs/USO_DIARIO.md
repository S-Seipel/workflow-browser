# Workflow Browser — de la prueba al uso diario

Base revisada: [0486679](https://github.com/S-Seipel/workflow-browser/commit/0486679f60f01aa58fb998c076c62ab60c1d0c1f), publicada como [0.2.2, build 2.1](https://github.com/S-Seipel/workflow-browser/releases/tag/build-2.1). Equipo objetivo: MacBook Air M4 con 16 GB, 25–35 pestañas distribuidas entre perfiles y workflows. Estado del 15 de diciembre de 2026.

## Qué ya está resuelto y qué significa «usable»

La base publicada compila en la Mac del usuario. GitHub pasó 39 pruebas XCTest y completó compilación, empaquetado, firma y publicación automática. Google permite iniciar sesión y conserva esa sesión después de cerrar con ⌘Q y reabrir, según la confirmación del usuario. [Evidencia de CI](https://github.com/S-Seipel/workflow-browser/actions/runs/49678143298).

Los perfiles tienen almacenes WebKit separados, los workflows de un mismo perfil comparten sus cuentas y la organización se guarda con escritura atómica y respaldo. Ya existen navegación, acciones de pestañas, selección de archivos, descargas y actualizador. La revisión no encontró un motivo para rehacer esas bases.

El criterio de uso diario es completar una jornada de tareas representativas: acceder a las cuentas, cambiar de contexto sin interrumpir trabajo protegido, volver a las páginas guardadas, abrir enlaces externos, descargar archivos y cerrar/reabrir con continuidad. Para afirmar que mejora a Chrome también hace falta medir la misma carga en la Mac. Ni el tamaño del ZIP ni el número de vistas retenidas demuestran ahorro de RAM por sí solos.

## Cambio de interfaz de esta entrega

Los laterales reservan siempre 48 puntos por lado. Al abrir un panel de workflows o perfiles, su contenido se dibuja encima del área central. La expansión no modifica el ancho asignado a `WebViewHost` ni sustituye su instancia. La nueva distribución entrega aproximadamente 200 puntos adicionales al centro respecto de los laterales anteriores de 194 y 102 puntos.

Las pestañas utilizan una barra compacta; su información ampliada aparece en una capa superpuesta. La barra de navegación conserva la dirección y sus controles. Los paneles incluyen entrada por hover con una demora breve, salida cancelable al volver a entrar, acceso mediante clic/teclado y cierre con Escape. El movimiento reducido del sistema se respeta.

Es una implementación nativa de SwiftUI/AppKit. La validación visual y de interacción sigue necesitando la Mac; un parser de Swift en Linux no acredita que el panel se dibuje o reciba eventos correctamente.

### Aceptación de la interfaz

1. Desde el proyecto, ejecutá `python3 Fixtures/server.py` y abrí `http://127.0.0.1:8765/` en Workflow Browser.
2. En la sección **Paneles superpuestos**, pulsá **Fijar medida inicial y reiniciar contador** con la ventana quieta.
3. Abrí y cerrá workflows y perfiles por hover, clic y teclado. Repetí con la información ampliada de las pestañas.
4. El ancho, el alto y el breakpoint de la página deben permanecer iguales, con **cero eventos de resize**. El ID de la página tampoco debe cambiar por abrir un panel.
5. Mové el cursor despacio desde la barra compacta hacia el panel. Debe permanecer abierto. Al salir y volver antes del cierre, no debe parpadear.
6. Abrí un menú contextual de workflow, perfil o pestaña. Desplazate por sus opciones: el panel no debe desaparecer y cancelar el menú.
7. Escribí texto ficticio en un formulario. Hacé hover sin pulsar botones, volvé al campo y seguí escribiendo: el panel no debe tomar el foco del teclado.
8. Cerrá los paneles. Los enlaces y controles web que estaban cubiertos deben volver a responder. Un panel cerrado no debe dejar una capa invisible encima de la página.
9. Comprobá una ventana pequeña y otra maximizada, modo claro/oscuro y Reducir movimiento. Cambiar el tamaño de la ventana sí debe producir resize; hacelo fuera de la medición anterior.

El fixture se ejecuta en loopback, no recoge credenciales y no envía métricas. Sus mediciones comprueban el viewport; la posición visual de los paneles y su comportamiento con WebKit se observan en la app.

### Ícono de la aplicación

Esta entrega incorpora el ícono de la W enviado por el usuario. El WebP original se conserva sin cambios y la copia PNG mantiene exactamente sus píxeles RGBA y transparencia. El empaquetado de macOS genera diez representaciones normales y Retina, de 16 a 1024 píxeles, y las incorpora como `AppIcon.icns` antes de firmar.

El plist y la sintaxis del script de empaquetado se verificaron en este entorno. La ejecución real de `sips`/`iconutil` corresponde a la compilación en macOS. Después de actualizar y reiniciar, se debe comprobar que el ícono aparezca en Finder y Dock.

### Verificación previa a la Mac

- La suite existente del núcleo pasó: **39 pruebas, cero fallos**, ejecutadas con Swift 6.0.3 en Linux sobre una copia aislada del mismo código.
- Los tres archivos Swift de interfaz pasaron el parser con target macOS ARM64, sin diagnósticos. No es una comprobación de tipos contra el SDK de Apple.
- El controlador de hover pasó siete escenarios de temporización, cancelación, fijación, cruce entre zonas, orden de eventos y seguimiento de menús en un harness aislado. Ese resultado no acredita el comportamiento visual de AppKit o WebKit.
- El fixture JavaScript pasó la comprobación de sintaxis y sus referencias a elementos HTML están presentes sin IDs duplicados.
- Las acciones de perfiles, workflows y pestañas permanecen en la revisión del código. La estructura y el tamaño asignado al WebView no dependen del estado de hover.

El build nativo y el recorrido visual del apartado anterior siguen siendo las comprobaciones pendientes de esta interfaz. La nueva release no está publicada desde este entorno.

## Pendientes priorizados

| Prioridad | Qué falta | Trabajo necesario | Criterio de cierre |
| --- | --- | --- | --- |
| Obligatoria para reemplazar Chrome | Autocompletado de Contraseñas de Apple | Confirmar una integración pública y compatible con sitios arbitrarios en macOS e implementarla. El usuario confirmó que abrir el gestor y copiar manualmente no satisface el requisito. | Elegir la cuenta guardada y completar el acceso desde el navegador, con autorización del sistema y sin exponer las credenciales a otros perfiles o sitios. |
| 1 | Accesos de trabajo y separación de cuentas | Validar ChatGPT, LinkedIn, GitHub y dos cuentas distintas en dos perfiles. Google ya fue confirmado por separado. | Completar una acción útil, cambiar de workflow y reabrir sin mezclar cuentas. |
| 1 | Protección al abandonar formularios | Unificar las rutas de navegación de documento principal iniciadas por el usuario. La barra usa confirmación propia, pero los enlaces de la página y los gestos tienen recorridos distintos. | Un formulario editado se protege tanto con un enlace como con gesto atrás o botón atrás, sin avisar por cada redirección o cambio interno de una SPA. |
| 1 | Trabajo en segundo plano y memoria | Prueba real con las 25–35 pestañas habituales. Ampliar señales de actividad en frames requiere un cambio funcional separado. | ChatGPT con «Mantener activa», audio y formularios continúan como se espera; las pestañas ordinarias se liberan; la Mac mantiene buena respuesta. |
| 1 para reemplazar el navegador principal | Apertura de enlaces desde otras apps | Registrar HTTP/HTTPS y recibir URLs en la app, con una regla explícita de perfil/workflow. | Un enlace externo abre una pestaña correcta tanto con la app cerrada como abierta. Elegir el navegador predeterminado es un paso del usuario. |
| 2 | Descargas de uso cotidiano | Validar descargas, destino existente, cambio de workflow e interrupción; añadir estado/cancelación individual y recuperación visible si falla el traslado final. | Se puede entender el progreso, cancelar la transferencia elegida y localizar un archivo terminado. |

### Prueba de una sesión representativa

Usar dos perfiles, Personal y Profesional, con cuatro workflows que reflejen el uso real: Relax, Búsquedas de trabajo, Captación y Belavi/proyectos. Abrir las mismas 25–35 páginas que se compararán en Chrome, visitarlas una vez y medir después reposo, navegación activa y cambios de contexto. Mantener condiciones comparables y registrar opciones de ahorro de memoria y pestañas protegidas.

En Monitor de Actividad se debe considerar la app y los procesos WebKit atribuibles a ella, sin sumar los de otras aplicaciones. Registrar presión de memoria, respuesta de la página activa y recargas inesperadas. No fijamos un porcentaje de ahorro antes de contar con esa medición.

Mientras se comprueba cada caso, **Mantener activa** es la opción para tareas que deban continuar. La detección automática actual observa el documento principal; no cubre todos los formularios o medios dentro de iframes. Una pestaña liberada conserva su organización y URL, pero no serializa el programa JavaScript, la posición ni la pila de historial en memoria.

La actualización real con Sparkle se confirma al instalar desde **Buscar actualizaciones…**, comprobar la versión resultante y verificar perfiles, pestañas y Google tras el reinicio. La publicación y la firma ya comprobadas no sustituyen ese paso en el equipo.

## Contraseñas de Apple

El botón actual abre el gestor. El autocompletado integrado todavía no está implementado. **El usuario confirmó que es indispensable antes de reemplazar Chrome.** Por lo tanto, el acceso manual no se considera una solución aceptada y este punto bloquea declarar al navegador listo como reemplazo principal.

Las passkeys generales conservan el requisito externo documentado por [Apple para navegadores](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.web-browser.public-key-credential.md). Agregar la declaración de HTTP/HTTPS no concede esa autorización ni incorpora por sí mismo autocompletado.

La revisión de documentación no acredita una integración pública ya comprobada para autocompletar contraseñas de sitios arbitrarios en nuestra app. [Apple documenta](https://support.apple.com/guide/security/app-access-to-saved-passwords-sec8762eb992/web) que `ASAuthorizationPasswordProvider` requiere la aprobación del desarrollador, el administrador del sitio y el usuario. Esa asociación sirve para dominios propios o colaboradores, no para habilitar por nuestra cuenta Google o LinkedIn. El entitlement de navegador antes citado cubre passkeys y llaves de seguridad; no documenta acceso general a contraseñas tradicionales.

[Apple describe extensiones para navegadores compatibles](https://support.apple.com/en-gb/120758). A su vez, [WKWebExtensionController](https://developer.apple.com/documentation/webkit/wkwebextensioncontroller.md) permite alojar extensiones en WebKit desde macOS 15.4. Esto abre una vía de investigación; **no demuestra que la extensión oficial de iCloud Passwords y su comunicación nativa funcionen en Workflow Browser**.

El siguiente paso para este requisito es una prueba de concepto aislada: cargar la extensión oficial por mecanismos admitidos, completar su autorización y comprobar autocompletado real en varios dominios dentro de nuestras pestañas. Mostrar el botón de la extensión no alcanza. Si el componente nativo de Apple no admite nuestro navegador, habrá que confirmar una integración soportada o revisar la arquitectura con el usuario antes de prometer esta función. No se cambió el motor ni se implementó acceso privado a credenciales en esta entrega.

## Orden recomendado

Primero instalar y validar esta interfaz compacta y resolver la viabilidad de Contraseñas de Apple. Después cerrar la integración de contraseñas, la protección de navegación y la recepción de enlaces externos. Finalmente ejecutar una sesión representativa con cuentas, tareas en segundo plano y descargas. Corregir lo observado y repetir solo los recorridos afectados. La app puede evaluarse como navegador principal personal cuando se cumplan esos criterios, incluido el autocompletado obligatorio.

El inspector mediante Safari y la lista inicial de bloqueo ya existen; se comprueban en las tareas de trabajo. Extensiones de Chrome, un inspector incrustado, sincronización entre Macs, una biblioteca de favoritos o una personalización extensa pueden planificarse después según necesidad. No son requisitos nuevos que se hayan agregado a esta entrega.

## Base de la revisión

- [Interfaz de la base publicada](https://github.com/S-Seipel/workflow-browser/blob/0486679f60f01aa58fb998c076c62ab60c1d0c1f/Sources/WorkflowsBrowser/Views/BrowserRootView.swift).
- [Coordinación de navegación y retención](https://github.com/S-Seipel/workflow-browser/blob/0486679f60f01aa58fb998c076c62ab60c1d0c1f/Sources/WorkflowsBrowser/BrowserStore.swift).
- [Sesión WebKit y señales de actividad](https://github.com/S-Seipel/workflow-browser/blob/0486679f60f01aa58fb998c076c62ab60c1d0c1f/Sources/WorkflowsBrowser/WebSession.swift).
- [Registro actual del bundle](https://github.com/S-Seipel/workflow-browser/blob/0486679f60f01aa58fb998c076c62ab60c1d0c1f/Packaging/Info.plist) y [entrada de la app](https://github.com/S-Seipel/workflow-browser/blob/0486679f60f01aa58fb998c076c62ab60c1d0c1f/Sources/WorkflowsBrowser/WorkflowsApp.swift).
- [Descargas](https://github.com/S-Seipel/workflow-browser/blob/0486679f60f01aa58fb998c076c62ab60c1d0c1f/Sources/WorkflowsBrowser/DownloadCoordinator.swift).
