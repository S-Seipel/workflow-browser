# Corrección de la configuración con Command Line Tools

15 de diciembre de 2026. Corrección del código fuente entregado como Workflow Browser 0.2.0.

## Error observado

`Configurar.command` inició Git y llegó a la suite local. La toolchain seleccionada era `/Library/Developer/CommandLineTools`, y Swift no pudo importar `XCTest`. El script se detuvo antes de la configuración de claves, el commit y el push.

En macOS, XCTest se distribuye con Xcode completo; no forma parte de las Command Line Tools. Lo confirma el [equipo de SwiftPM](https://github.com/swiftlang/swift-package-manager/issues/4396). Además, algunas versiones de `swiftbuild` buscan frameworks en rutas de Xcode inexistentes dentro de Command Line Tools: [reporte](https://github.com/swiftlang/swift-package-manager/issues/10557), [corrección upstream](https://github.com/swiftlang/swift-build/pull/1890).

## Cambios

- `Configurar.command` comprueba la disponibilidad del runner XCTest. Si está disponible, ejecuta la suite y cualquier fallo detiene el proceso. Si falta, indica expresamente que no se ejecutaron pruebas locales y compila la app antes de configurar las actualizaciones.
- `test-mac.sh` conserva su validación estricta: requiere XCTest y falla si las pruebas o la compilación fallan.
- Los workflows de GitHub siguen exigiendo las pruebas, compilación y empaquetado antes de publicar. No se cambiaron los workflows ni sus permisos.
- Las operaciones SwiftPM de compilación, pruebas y consulta del directorio de productos usan `--build-system native`. El flag evita mezclar backends y sus rutas de recursos; no proporciona XCTest.
- `Iniciar.command` compila y abre la app, sin exigir pruebas unitarias para cada inicio.
- Se conserva la configuración local de Git como Santiago Seipel y la comprobación de la cuenta `S-Seipel` antes de publicar.

## Aplicar sobre la carpeta ya configurada

Descargá `Workflow-Browser-Corregir-XCTest.command` a Descargas. Desde Terminal:

```bash
cd ~/Downloads/workflow-browser
bash ~/Downloads/Workflow-Browser-Corregir-XCTest.command
bash Configurar.command
```

La corrección comprueba los hashes de todos los archivos afectados antes de escribir. Acepta los archivos originales de la entrega 0.2.0 o su versión ya corregida. Si detecta una edición distinta, se detiene para no sobrescribirla. Guarda una copia de los archivos reemplazados en una carpeta oculta junto al proyecto e informa su ubicación. No modifica `.git`, `.build`, `Package.resolved`, los datos del navegador ni las claves. Es idempotente: repetirla sobre los archivos corregidos no los vuelve a escribir ni crea otro respaldo.

El instalador de la corrección usa Python 3 disponible en la máquina; no descarga herramientas ni publica código. `Configurar.command` retoma luego el flujo de compilación, configuración de actualizaciones y publicación previamente solicitado.

## Validación y límites

La corrección se verifica mediante sintaxis Bash y pruebas de aplicación del parche sobre copias temporales. El host de preparación es Linux: no puede demostrar que AppKit, WebKit o Sparkle compilen y se ejecuten correctamente en el Mac. Esa comprobación continúa con la ejecución local y luego con GitHub Actions. Las pruebas previas del núcleo, 36 XCTest sin fallos, no sustituyen la compilación nativa.
