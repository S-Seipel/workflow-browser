# Inicio minimalista de Workflow Browser

Entrega preparada sobre el commit publicado [2e6c822](https://github.com/S-Seipel/workflow-browser/commit/2e6c82269c1d971d6f8e2f001933d94aaa7000a8), versión 0.2.3 (build 3.1). Fecha: 17 de diciembre de 2026. Esta documentación describe código preparado; la nueva compilación y su aceptación visual requieren la Mac.

## Diseño

La pantalla de Inicio es una vista nativa de SwiftUI. Usa fondo negro `#0b0c0f`, el ícono de la aplicación, un buscador central de 56 puntos de alto y un máximo de 620 puntos de ancho. Los accesos rápidos son GitHub, ChatGPT, Gmail, LinkedIn y YouTube. Los íconos de esos accesos son locales; no se consultan servidores de favicons.

El campo permite buscar texto o abrir una dirección con Enter o con el botón de flecha. Reutiliza la misma política de navegación de la barra de direcciones. Google sigue siendo el buscador; esta entrega personaliza Inicio, no las páginas de resultados ni el diseño de los sitios externos.

La vista no crea un WKWebView para mostrar Inicio, no carga una página de Google y no realiza peticiones de red antes de activar una búsqueda o un acceso. No se establece una cifra de ahorro de RAM sin medir el conjunto de la app en el equipo.

## Apertura y conservación del trabajo

- **Nueva pestaña (⌘T)** abre la nueva pantalla.
- El botón de casa y **Navegación → Inicio (⇧⌘H)** reutilizan una pestaña de Inicio del workflow actual, o crean una si hace falta.
- Una pestaña web existente no se convierte en Inicio: mantiene su página, datos y relación con su workflow.
- Sólo se reutiliza una pestaña con URL nula que tampoco tenga una sesión WebKit. Esto excluye popups de inicio de sesión que todavía no tienen URL persistible.
- El borrador del buscador pertenece a la instancia de la pestaña de Inicio; no se comparte entre perfiles. No se promete conservar ese borrador al abandonar la vista.
- Las instalaciones nuevas comienzan con Inicio. Una organización ya guardada se restaura sin migrar ni reemplazar sus pestañas de Google.
- La identidad de `WebViewHost`, las barras compactas y sus paneles superpuestos conservan su funcionamiento.

## Corrección del aviso de bloqueo

La captura del usuario mostraba «No se pudieron compilar las reglas de bloqueo». El JSON anterior combinaba dominios mediante alternancias `|`; el parser de reglas de WebKit rechaza ese operador. Se reemplazó por siete reglas simples, una por dominio, conservando el alcance sobre recursos de terceros y las excepciones por sitio.

Fuentes primarias: [parser de filtros de WebKit](https://raw.githubusercontent.com/WebKit/WebKit/main/Source/WebCore/contentextensions/URLFilterParser.cpp), [patrón de dominios documentado por WebKit](https://webkit.org/blog/4062/targeting-domains-with-content-blockers/) y [compilador de reglas de Apple](https://developer.apple.com/documentation/webkit/wkcontentruleliststore/compilecontentrulelist(foridentifier:encodedcontentrulelist:completionhandler:)).

`scripts/verify-content-rules.swift` compila el JSON real con `WKContentRuleListStore` en un almacén temporal separado de la app. Elimina la lista al terminar y limita la espera a 20 segundos. `Publicar.command` y `scripts/build-app.sh` lo ejecutan antes de publicar o empaquetar; GitHub Actions ya invoca ese script de empaquetado en la validación y en la release.

Si WebKit rechaza una lista en la aplicación, el banner sigue avisándolo. Ajustes → Datos conserva el dominio, código y descripción del error en el diagnóstico. No se ocultó el fallo ni se desactivó el bloqueo como solución.

El aspecto básico de Google de la captura no se atribuye a este error: el código tiene JavaScript habilitado y no establece un User-Agent personalizado. No se modificó la identificación del navegador en esta entrega.

## Comprobaciones para cerrar esta entrega

1. Ejecutar el parche y exigir que el comprobador indique **Reglas de bloqueo compiladas y verificadas por WebKit**, seguido de un build correcto. La publicación debe detenerse ante cualquier fallo.
2. Instalar la release desde **Buscar actualizaciones…** y comprobar que desaparezca el banner de compilación de reglas al iniciar la nueva versión.
3. Abrir Inicio desde la casa o con ⌘T: fondo negro, ícono, buscador y cinco accesos. Revisar una ventana reducida y una ampliada, con macOS en apariencia clara y oscura.
4. Buscar un texto con espacios y acentos; después abrir una dirección. Confirmar que usan el perfil seleccionado. Una entrada vacía no debe navegar.
5. Pulsar Inicio varias veces: debe reutilizar una sola pestaña nativa dentro del workflow actual. Probar otro workflow y comprobar que no cambie de contexto.
6. Escribir en un formulario web, abrir Inicio y volver a la pestaña anterior: su contenido debe conservarse. Un popup OAuth vivo con URL nula no debe reutilizarse.
7. Escribir un borrador en el buscador, seleccionar otra pestaña vacía o perfil y comprobar que el texto no aparezca allí.
8. Abrir los paneles laterales sobre Inicio y sobre una web; el ancho de la página debe permanecer fijo.

Este entorno de preparación no dispone del SDK de macOS ni de Swift. La inspección del código, las comprobaciones JSON y los casos de URLs no sustituyen la compilación real de SwiftUI y WebKit. El gate local y el de GitHub son obligatorios antes de declarar publicada esta entrega.

La integración de autocompletado de Contraseñas de Apple sigue pendiente y es un requisito obligatorio del usuario para reemplazar Chrome. Esta entrega no cambia ese estado.
