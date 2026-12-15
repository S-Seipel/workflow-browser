# Compilar y empaquetar Workflow Browser

## Entorno requerido

Usá macOS 14 o posterior con Swift 5.9 o posterior de Apple y el SDK de macOS 14 o posterior. Xcode 15 o posterior es una opción; sus Command Line Tools sirven si incluyen la toolchain y el SDK requeridos. Swift Package Manager resuelve Sparkle 2.11.0 para el actualizador en macOS; el paquete oficial fija el checksum de su framework binario. El manifiesto excluye esa dependencia al ejecutar las pruebas portables del núcleo en Linux.

**Para compilar y abrir la app alcanzan las Command Line Tools. Para ejecutar las pruebas XCTest en macOS se necesita Xcode completo.** XCTest no se distribuye con las Command Line Tools, según la [aclaración del equipo de SwiftPM](https://github.com/swiftlang/swift-package-manager/issues/4396). `test-mac.sh` comprueba que `xcrun --sdk macosx --find xctest` devuelva un ejecutable antes de iniciar la suite. Una herramienta ausente o un fallo real de las pruebas hacen que ese script termine con error.

Los scripts comprueban el sistema, `xcode-select`, `xcrun` y la versión del SDK. Una toolchain sin acceso al SDK de macOS no puede compilar AppKit/WebKit. El requisito de Swift también lo expresa `Package.swift`.

```bash
xcrun swift --version
xcrun --sdk macosx --show-sdk-version
./scripts/build-app.sh release
open "dist/Workflow Browser.app"
```

Con Xcode completo seleccionado, ejecutá además:

```bash
./scripts/test-mac.sh release
```

`Configurar.command` ejecuta esa suite cuando XCTest está disponible. Si falta, informa que no corrió pruebas locales y comprueba la compilación antes de configurar claves o publicar el código. `Iniciar.command` sólo compila y abre. Los workflows de GitHub siguen ejecutando `test-mac.sh` como requisito obligatorio: ninguna release se publica si falla la validación.

Para iterar durante desarrollo, ambos scripts aceptan `debug`. `build-app.sh` usa `release` de forma predeterminada y `test-mac.sh` usa `debug`. `--open` es una opción del script de empaquetado; sin ella no abre la aplicación.

## Qué hace cada script

| Script | Operaciones |
| --- | --- |
| `test-mac.sh` | Exige XCTest, ejecuta `xcrun swift test` y luego `xcrun swift build --product WorkflowsBrowser`. Los errores de pruebas o compilación detienen el script. |
| `build-app.sh` | Compila, prepara `Workflow Browser.app`, copia Info.plist, recursos y Sparkle.framework, aplica firma ad hoc y verifica el bundle. |
| `macos-common.sh` | Comparte las comprobaciones de plataforma y toolchain; no se ejecuta como paso separado. |

La app se prepara en un directorio temporal dentro de `dist`. Solo después de compilar y firmar se reemplaza `dist/Workflow Browser.app`. Si ya existe una app con otro identificador, el script se detiene. No modifica ninguna app de `/Applications` ni instala herramientas.

Los comandos SwiftPM de compilación, pruebas y consulta de `--show-bin-path` fijan `--build-system native`. Así usan un backend coherente con el empaquetado de recursos y evitan las rutas de frameworks de Xcode que ciertas versiones de `swiftbuild` buscan erróneamente dentro de Command Line Tools. Véanse el [reporte de SwiftPM](https://github.com/swiftlang/swift-package-manager/issues/10557) y la [corrección de swift-build](https://github.com/swiftlang/swift-build/pull/1890). Este ajuste no instala XCTest ni reemplaza Xcode para las pruebas. No requiere borrar `.build` ni cambiar globalmente `xcode-select`.

## SwiftUI con el SDK 27

Apple cambió `@State` a una macro en la generación de herramientas 27: [TN3211](https://developer.apple.com/documentation/technotes/tn3211-resolving-swiftui-source-incompatibilities-for-state-and-contentbuilder). La compilación local reportó que no encontraba su implementación `SwiftUIMacros.StateMacro`. Ese mensaje no permite determinar si el plugin está ausente de la instalación o fuera de sus rutas de búsqueda.

Las vistas del navegador ya no declaran `@State`. Conservan el estado temporal de presentación mediante tres objetos privados con `ObservableObject` y `@Published`, alojados en `@StateObject`. Es el patrón público descrito por Apple en [StateObject](https://developer.apple.com/documentation/swiftui/stateobject). Evita esas invocaciones a la macro sin cambiar el SDK ni buscar plugins en rutas privadas. No modifica el modelo persistido, los perfiles ni las sesiones WebKit.

El aviso de obsolescencia de `--build-system native` se mantiene: es una compatibilidad temporal del empaquetado. El registro no establece si el backend influyó en las rutas de plugins; esta corrección elimina las invocaciones al plugin que no se encontró. La compilación completa contra el SDK y el uso real de las vistas todavía deben verificarse en macOS.

Los mensajes de compilación se muestran en la terminal. Los scripts no imprimen variables de entorno ni leen cookies, contraseñas o datos de perfiles. Si reportás un fallo, incluí el error de compilación y las versiones de Swift/macOS; revisá rutas personales antes de compartir registros.

## Recursos de SwiftPM

El producto contiene el bundle `WorkflowsBrowser_WorkflowsBrowser.bundle`. El script copia ese bundle y los demás bundles de recursos de la compilación a:

```text
dist/Workflow Browser.app/Contents/Resources/
```

El acceso generado por algunas versiones de SwiftPM prueba `Bundle.main.bundleURL` y una ruta absoluta del directorio de compilación. El script inspecciona los archivos `resource_bundle_accessor.swift` generados y señala esa variante cuando la encuentra.

La aplicación usa `AppResources.bundle`, definido en `Sources/WorkflowsBrowser/BrowserRuntime.swift`: primero busca el bundle bajo `Bundle.main.resourceURL`, que corresponde al empaquetado de la app, y solo después recurre a `Bundle.module` para el uso desde SwiftPM. No se copian recursos en la raíz de la `.app` ni se modifica el código generado de SwiftPM.

**Comprobación de entrega pendiente:** ejecutar una copia de la app sin acceso al directorio `.build` original. La lista de bloqueo debe poder cargarse y el diagnóstico no debe mostrar un error de recursos. Una ejecución que aún pueda leer los recursos desde `.build` no demuestra que el empaquetado sea transportable.

## Firma y distribución

El identificador del bundle es `local.workflows.browser`; su nombre visible es Workflow Browser y su ejecutable es WorkflowsBrowser. Se firma con identidad ad hoc mediante `codesign --sign -` y se comprueba su firma.

Esa firma sirve para el prototipo local. No es una firma Developer ID, una notarización ni una validación de passkeys o de Apple Passwords. El script no añade entitlements privados, no borra cuarentenas y no cambia Gatekeeper. Una distribución a otros usuarios requiere su propio proceso de firma y validación.

Sparkle.framework se incluye en `Contents/Frameworks`, conservando sus enlaces simbólicos y permisos. El ejecutable tiene un rpath a `@executable_path/../Frameworks`, para que funcione fuera del directorio de compilación. La firma Ed25519 del ZIP y del feed de actualización se genera por separado durante la publicación; la clave privada no se incluye en la app.

La configuración y los secretos necesarios para publicar están descritos en [ACTUALIZACIONES.md](ACTUALIZACIONES.md). Una compilación local sin clave pública válida abre la aplicación con el actualizador deshabilitado.

## Estado de validación

En el host Linux se comprobó la sintaxis Bash y que los scripts rechazan explícitamente un entorno no compatible antes de crear `dist`. Además, se descargó y verificó mediante PGP la toolchain oficial Swift 6.0.3 para Debian 12, instalada solo en un directorio temporal de trabajo. Con ella, `swift test --jobs 2` compiló el núcleo y ejecutó 36 pruebas XCTest, con cero fallos. La [salida completa](VALIDACION_CORE_LINUX.txt) conserva la evidencia.

El build de Linux excluye los bloques `#if os(macOS)`. Que su grafo de compilación termine correctamente **no comprueba los tipos ni las APIs de AppKit, SwiftUI o WebKit contra el SDK de Apple**. No se han ejecutado `codesign`, la creación de la `.app` ni su interfaz gráfica. La aceptación nativa se documenta en [PRUEBAS_MACOS.md](PRUEBAS_MACOS.md).
