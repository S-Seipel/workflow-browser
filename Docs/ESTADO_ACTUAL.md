# Workflow Browser — estado de la entrega

Actualizado el 15 de diciembre de 2026. Equipo objetivo: MacBook Air M4, 16 GB, macOS 27.2.1 informado por el usuario.

## Ya comprobado

| Resultado | Evidencia |
| --- | --- |
| La app compila y abre en la Mac del usuario | Log de `Configurar.command` y confirmación del usuario |
| Google inicia sesión y la conserva tras ⌘Q y reapertura | Confirmación directa del usuario el 15 de diciembre |
| El código está en GitHub con la identidad solicitada | [Commit 423e0fa](https://github.com/S-Seipel/workflow-browser/commit/423e0fa7b491b696d7b604e9b9b01b2f86bf85e3), autor y committer Santiago Seipel, cuenta S-Seipel |
| La validación nativa pasó | [Actions](https://github.com/S-Seipel/workflow-browser/actions/runs/49589884354): 36 pruebas XCTest, compilación, empaquetado y verificación de firma ad hoc en macOS ARM64 |
| La primera actualización está publicada | [Workflow Browser 0.2.1, build 1.2](https://github.com/S-Seipel/workflow-browser/releases/tag/build-1.2), reintento iniciado por S-Seipel |
| Feed y descarga corresponden a esa app | Feed público HTTP 200; bundle `local.workflows.browser`; clave pública coincidente; firma Ed25519 y SHA-256 del ZIP verificados |

GitHub publica las releases mediante `github-actions[bot]`. El código y el reintento proceden de S-Seipel; no se utilizó Fabu48 para escribir en el repositorio.

El ZIP de la primera release tiene 1.573.822 bytes. Ese tamaño comprimido no es una medición de consumo de RAM ni demuestra una ventaja frente a Chrome. No hay todavía una comparación de recursos con las 25–35 pestañas reales del usuario.

## Correcciones posteriores incluidas en este código

1. **Guardado y retención sin aplazamiento indefinido.** Antes, cada cambio de título podía reiniciar el plazo de 0,4 segundos del guardado y el de 0,8 segundos de la liberación de vistas. Una página suficientemente activa podía impedir ambos. El planificador ahora conserva el primer plazo pendiente y procesa el estado más reciente. Cancelar explícitamente invalida el trabajo anterior; un trabajo ejecutado permite programar el siguiente.
2. **Protección coherente al liberar páginas.** La retención automática y las acciones manuales comparten el criterio de actividad, que incluye carga de página y vínculo con una ventana de acceso. La liberación manual de esos casos pide confirmación; la pestaña activa nunca se libera por esa acción.
3. **Las pestañas independientes vuelven al presupuesto de retención.** Cuando termina una carga, se consulta si existe `window.opener`. Solo un resultado explícitamente falso permite quitar la relación provisional entre las dos vistas. Un error o un vínculo existente conserva la protección. El resultado se descarta si cambió la navegación o se destruyó la sesión.
4. **Publicación desde la Mac.** `Publicar.command` verifica la cuenta S-Seipel, configura el autor Santiago Seipel en este repositorio, compila y ejecuta XCTest cuando está disponible. Luego crea el commit y sube `main`, sin reemplazar el bundle abierto ni volver a configurar las claves.
5. **Información de capacidades.** Ajustes y diagnóstico aclaran que el botón de Contraseñas abre el gestor y que el autocompletado integrado no está implementado.

Estas correcciones no forman parte de la primera release `build-1.2`. Llegan a la app después de aplicar el parche, publicar desde la Mac y superar la nueva ejecución de CI.

## Verificación de las correcciones

| Comprobación | Resultado y alcance |
| --- | --- |
| Swift 6.0.3 en Linux | **39 pruebas XCTest, 0 fallos**. Incluye tres regresiones del planificador: eventos continuos, cancelación seguida de una nueva solicitud y programación desde el propio trabajo. [Salida íntegra](VALIDACION_39_TESTS.txt). |
| Análisis de sintaxis Swift con destino macOS | Correcto. No reemplaza el chequeo de tipos con el SDK de Apple. |
| Publicación local | Ocho escenarios con Git real local y comandos nativos/red simulados: cuenta incorrecta, éxito, fallo de compilación, remoto adelantado, índice preparado, cambio de cuenta durante el proceso, reintento tras push fallido y ausencia de cambios nuevos. No se hicieron pushes reales en estas pruebas. |
| Fixture | Sintaxis JavaScript correcta; 26 referencias DOM del fixture y 6 del destino presentes, sin IDs duplicados. Incluye título cada 100 ms y ventanas con/sin opener. |
| Compilación nativa del parche | La ejecuta `Publicar.command` antes del commit. GitHub vuelve a ejecutar la suite completa antes de crear una release. Todavía no se atribuye al parche el resultado nativo de la versión anterior. |
| Comportamiento real de WebKit | Protocolo acotado en [PRUEBAS_MACOS.md](PRUEBAS_MACOS.md), sección 4. Requiere observación en la Mac. |

## Un paso local para publicar estas correcciones

Descargá `Workflow-Browser-Finalizar.command` en Descargas y ejecutá:

```bash
cd ~/Downloads/workflow-browser
bash ~/Downloads/Workflow-Browser-Finalizar.command
```

El archivo comprueba la cuenta antes de publicar, reconoce las versiones entregadas, valida todos los archivos del parche antes de reemplazar alguno y guarda un respaldo junto al proyecto. Si encuentra una edición propia incompatible, se detiene para conservarla. Mantiene `.git`, `.build`, `Package.resolved`, datos de navegación y claves. Después ejecuta `Publicar.command`. Si la compilación falla, conserva los cambios y no hace commit ni push; si falla solo el push, conserva el commit para reintentar con `bash Publicar.command`.

El parámetro `--solo-aplicar` permite aplicar únicamente los archivos. No compila ni publica. La carpeta del proyecto puede indicarse como argumento si está en otra ubicación.

Para publicaciones posteriores:

```bash
bash Publicar.command "descripción del cambio"
```

Una vez que [Actions](https://github.com/S-Seipel/workflow-browser/actions) termine, usá **Workflow Browser → Buscar actualizaciones…**. La primera comprobación debe ofrecer 0.2.1 (1.2) a la app local 0.2.0 (1). Después de la publicación de este parche aparecerá la versión siguiente. La instalación y el relanzamiento mediante Sparkle se comprueban por separado; la firma correcta del archivo no demuestra que ya se haya instalado.

## Requisitos que continúan abiertos

- **Apple Passwords integrado:** no está implementado. El acceso al gestor no equivale al autocompletado solicitado. No se cambió silenciosamente el gestor elegido.
- **Passkeys generales:** Apple exige una capacidad administrada para navegadores y una solicitud del Account Holder de una organización del Apple Developer Program. La firma ad hoc no la concede. [Requisito oficial](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.web-browser.public-key-credential.md).
- **ChatGPT, LinkedIn, GitHub y varias cuentas:** necesitan prueba con el método real de acceso del usuario. El resultado de Google no acredita esos servicios.
- **Recursos:** falta medir reposo, navegación y cambios de workflow con las pestañas reales. La protección de trabajo puede conservar más vistas que el objetivo de tres inactivas ordinarias.
- **Herramientas:** la inspección utiliza Safari Web Inspector; el bloqueador contiene una lista inicial. No se implementó compatibilidad general con extensiones de Chrome.

La matriz detallada está en [COMPATIBILIDAD.md](COMPATIBILIDAD.md). La entrega cierra la primera publicación y aporta las correcciones comprobables de esta revisión; no declara cumplidos los requisitos que todavía dependen de integración externa o de pruebas reales.
