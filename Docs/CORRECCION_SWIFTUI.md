# Corrección de SwiftUI para el SDK 27

15 de diciembre de 2026. Complementa la corrección anterior de XCTest.

## Qué mostró la compilación del Mac

El parche anterior se aplicó correctamente y `Configurar.command` avanzó a la compilación de la aplicación. El compilador encontró cinco declaraciones `@State` cuya implementación externa, `SwiftUIMacros.StateMacro`, no estaba disponible en sus rutas de plugins. Después informó errores de bindings y almacenamiento sintetizado, y de asignaciones a `self`.

Apple documenta el cambio de `@State` a macro en [TN3211](https://developer.apple.com/documentation/technotes/tn3211-resolving-swiftui-source-incompatibilities-for-state-and-contentbuilder). Los errores posteriores son compatibles con una cascada de la expansión fallida; el registro no prueba que todos sean problemas independientes ni que el plugin esté físicamente ausente.

## Qué cambia en el código

Las vistas principal, de edición de nombres y de Ajustes usan ahora un modelo privado de presentación por vista: `ObservableObject` con propiedades `@Published`, retenido por `@StateObject`. Los controles leen bindings a esas propiedades y los botones modifican el objeto. Se eliminan las cinco declaraciones `@State` que disparaban el error. El editor recibe su nombre inicial mediante `StateObject(wrappedValue:)` y su identidad depende de la solicitud, para conservar el borrador mientras se edita y separar solicitudes distintas. Apple describe este almacenamiento, los bindings y su ciclo de vida en [StateObject](https://developer.apple.com/documentation/swiftui/stateobject).

Se explicita además la captura débil del store en el inicio del actualizador para atender el aviso `ImplicitStrongCapture`. El layout, los datos persistidos, WebKit, los workflows de publicación y la comprobación de identidad `S-Seipel` conservan su implementación.

## Aplicar sobre la descarga existente

Guardá `Workflow-Browser-Corregir-SwiftUI.command` en Descargas y ejecutá:

```bash
cd ~/Downloads/workflow-browser
bash ~/Downloads/Workflow-Browser-Corregir-SwiftUI.command
```

Cuando informe que la corrección está aplicada, retomá:

```bash
bash Configurar.command
```

Este parche incluye las correcciones anteriores de XCTest. Acepta la entrega 0.2.0 original, la versión posterior al parche XCTest y una mezcla de archivos de esas versiones. Comprueba todos los contenidos afectados antes de escribir, guarda un respaldo e ignora los que ya están corregidos. Ante una edición propia distinta se detiene. No modifica `.git`, `.build`, `Package.resolved`, datos del navegador ni claves. No publica ni compila por sí mismo.

## Verificación y trabajo pendiente

La preparación comprueba la sintaxis Swift de los archivos modificados con el frontend dirigido a macOS, sin disponer del SDK de Apple. Esa comprobación no resuelve tipos ni demuestra una compilación nativa. También se verifica la aplicación del parche a las entregas conocidas y que las pruebas de GitHub sigan siendo obligatorias antes de la release.

La compilación completa y las interacciones de las tres vistas requieren ejecución en el Mac. Los casos de aceptación están en [PRUEBAS_MACOS.md](PRUEBAS_MACOS.md). No se ha medido un cambio de rendimiento ni se afirma que las sesiones de servicios reales estén validadas por esta corrección.
