# Resultados de Google en modo oscuro

Entrega del 17 de diciembre de 2026, preparada sobre [12042cf](https://github.com/S-Seipel/workflow-browser/commit/12042cf79f73953a2242a27216e95bd02fe769c2), que incorpora el Inicio minimalista. Esta entrega extiende la apariencia oscura a las páginas de búsqueda de Google.

## Uso

La opción **Ajustes → Navegación → Apariencia → Google en modo oscuro** viene activada. Se guarda junto con las preferencias de la app y se aplica a las pestañas de búsqueda existentes y nuevas. Al apagarla, se retiran los estilos de Workflow Browser y vuelve la apariencia que entrega Google. El cambio no recarga la página ni borra la búsqueda escrita.

Se aplican fondo oscuro, texto claro, enlaces legibles y colores oscuros para los controles. Las imágenes, los videos y los canvas conservan sus colores: no se usan filtros de inversión.

Google continúa proporcionando los resultados. El navegador no reconstruye los resultados, modifica su orden ni elimina contenido. La opción cambia su presentación local.

## Alcance

La capa de estilos actúa solamente en el documento principal de estas direcciones HTTPS:

- `google.com` y `www.google.com`.
- `google.com.ar` y `www.google.com.ar`.
- Rutas `/`, `/search` y `/webhp`.

Se excluyen otros hosts y rutas, entre ellos las páginas de cuentas, consentimiento, Gmail, Drive, pagos y las webs a las que llevan los resultados. Los perfiles conservan sus propios almacenes de cookies; la opción de apariencia es una preferencia general de la app.

## Implementación

`GoogleSearchAppearance.swift` carga dos recursos locales del bundle e instala un `WKUserScript` al comienzo del documento, solo en el marco principal y en `WKContentWorld.defaultClient`. El script comprueba el URL real antes de añadir su hoja CSS. El mundo aislado mantiene las funciones auxiliares separadas del JavaScript de Google; el DOM continúa siendo compartido, como documenta WebKit.

La vía principal utiliza una hoja construida con `CSSStyleSheet` y `adoptedStyleSheets`, disponible en el WebKit de macOS 14 o posterior, conservando las hojas del sitio. Si esa vía no acepta la operación, utiliza un elemento `style` normal; no altera la política CSP del sitio. El tema se retira eliminando solamente su propia hoja y restaurando el atributo anterior del documento.

El interruptor reemplaza únicamente el script de esta función para futuras navegaciones y actualiza la página abierta mediante una función en ese mismo mundo aislado. Los scripts de actividad y sus handlers se conservan. Las notificaciones de navegación y los cambios del URL permiten reevaluar el alcance sin alterar `history`, cookies, formularios ni solicitudes de red.

No se añaden temporizadores periódicos, solicitudes de favicons, bibliotecas externas, filtros globales, cambios del User-Agent ni parámetros de búsqueda no documentados.

La preferencia `googleSearchDarkEnabled` se agrega de forma compatible con los documentos de esquema 1: si falta solamente esa clave, se utiliza `true`. Una clave presente con un tipo incorrecto se rechaza. Las cuatro claves anteriores siguen siendo obligatorias. Se conserva el esquema y la organización de perfiles y workflows.

## Validación

- `scripts/test-google-search-appearance.mjs` pasó 42 comprobaciones en este entorno: alcance, activación, reversión, idempotencia, documento temprano, marcos secundarios, hojas construidas y alternativa `style`. Se ejecuta el recurso JavaScript real contra un fixture DOM, sin dependencias externas. GitHub lo ejecuta antes de la compilación nativa.
- Cuatro pruebas XCTest cubren documentos anteriores, persistencia del valor desactivado y rechazo de documentos con preferencias inválidas. Se añaden a las 39 pruebas existentes.
- El empaquetador exige que el JavaScript y la hoja CSS estén presentes en el bundle final antes de firmar y reemplazar el resultado de compilación.
- El parche local conserva la verificación de identidad S-Seipel, los respaldos, la comprobación de hashes y el bloqueo ante ediciones locales desconocidas.

Este entorno de preparación no incluye Swift, el SDK de macOS ni un navegador de renderizado operativo. Las pruebas de JavaScript y la revisión estática no sustituyen el typecheck nativo, la ejecución de XCTest ni la aceptación visual en WebKit. El flujo de publicación exige la compilación y la validación en macOS antes de publicar.

### Aceptación visual en la Mac

1. Abrir una búsqueda de texto desde Inicio y desde la barra superior, con la opción activada.
2. Comprobar fondo oscuro y contraste de títulos, descripciones, tarjetas de IA, sugerencias, enlaces y botones.
3. Abrir Google Imágenes y comprobar que las fotos y las miniaturas no se inviertan.
4. Apagar la opción, comprobar la reversión sin recarga y volver a activarla. La consulta escrita debe conservarse.
5. Seguir un resultado hacia una web externa y verificar que el tema local de Google deje de aplicarse.
6. Cambiar de perfil y confirmar que cada cuenta conserva su sesión; cerrar con ⌘Q y verificar la preferencia al reabrir.

Google puede modificar su HTML y sus estilos. Si una nueva tarjeta pierde contraste, el interruptor permite volver al aspecto de Google mientras se ajusta la hoja local. La cobertura visual completa requiere revisar el resultado real en la Mac del usuario; no se afirma que todos los módulos presentes o futuros de Google estén verificados.

## Fuentes técnicas

- [Google: configuración del tema de búsqueda](https://support.google.com/websearch/answer/2539428?co=GENIE.Platform%3DDesktop&hl=es-419).
- [WebKit: soporte de modo oscuro y límites de la inversión de colores](https://webkit.org/blog/8840/dark-mode-support-in-webkit/).
- [WebKit: hojas de estilo construidas y adoptadas desde Safari 16.4](https://webkit.org/blog/13966/webkit-features-in-safari-16-4/).
- [Apple: WKUserScript con mundo de contenido](https://developer.apple.com/documentation/webkit/wkuserscript/init(source:injectiontime:formainframeonly:in:)).
- [Apple: evaluación JavaScript en un mundo de contenido](https://developer.apple.com/documentation/webkit/wkwebview/evaluatejavascript(_:in:in:completionhandler:)).

El autocompletado de Contraseñas de Apple y la medición de RAM/CPU dentro de la app siguen pendientes; esta entrega se limita al tema de la búsqueda.
