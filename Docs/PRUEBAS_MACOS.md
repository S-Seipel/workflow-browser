# Validación de Workflow Browser en macOS

**Estado inicial:** los pasos de aplicación nativa de esta guía están pendientes. En Linux se ejecutaron realmente **36 pruebas XCTest del núcleo con Swift 6.0.3, con cero fallos**, además de las comprobaciones de scripts y del servidor estático. No se simularon pruebas Swift con Python. El código dentro de `#if os(macOS)` se excluyó y no se comprobó contra el SDK de Apple.

## 1. Compilar y abrir

Registrá modelo del Mac, chip, RAM, versión de macOS y versión de Swift. Para ejecutar XCTest se necesita Xcode completo seleccionado. Con ese entorno:

```bash
./scripts/test-mac.sh release
./scripts/build-app.sh release --open
```

Si sólo tenés Command Line Tools, podés compilar y abrir con `bash Iniciar.command`. En ese caso registrá las pruebas locales como **no ejecutadas**, no como aprobadas; GitHub Actions debe ejecutar la suite antes de publicar. La [guía de compilación](BUILD.md) describe la diferencia.

- [ ] Las pruebas de `WorkflowsCoreTests` pasan y el ejecutable compila.
- [ ] La firma local se verifica y se crea `dist/Workflow Browser.app`.
- [ ] La ventana muestra workflows a la izquierda, pestañas en el centro y perfiles a la derecha.
- [ ] Una copia de la app funciona sin acceso al `.build` que la produjo, incluidos sus recursos de bloqueo.

Después de la corrección para SwiftUI del SDK 27, verificá también el estado de presentación:

- [ ] Crear y renombrar un perfil o workflow mantiene el texto escrito mientras llegan actualizaciones del navegador. Al cerrar y abrir otra solicitud, muestra su valor inicial correcto.
- [ ] Cancelar o confirmar el diálogo de eliminación limpia la solicitud; abrir otro diálogo muestra el elemento correspondiente.
- [ ] Expandir los workflows archivados y cambiar de sección de Ajustes conserva la selección mientras esa vista sigue abierta.

Cerrá la app antes de reemplazar una compilación en uso. No hace falta instalarla en Aplicaciones para estas pruebas.

## 2. Fixture local y separación de perfiles

En otra terminal, desde la raíz del proyecto:

```bash
python3 Fixtures/server.py
```

Abrí **http://127.0.0.1:8765/** en Workflow Browser. El servidor se limita a `127.0.0.1`; termina con `Ctrl+C`. Un puerto alternativo se selecciona con `--port`, pero usá el mismo en todos los perfiles de una comparación. `localhost` y `127.0.0.1` son orígenes distintos: alternarlos invalidaría esta prueba.

1. En un perfil de prueba, guardá la marca ficticia `Personal`.
2. Abrí la misma URL en otra pestaña y en otro workflow de ese perfil. Ambos deben mostrar `Personal`.
3. En otro perfil, abrí exactamente la misma URL. Debe empezar sin esa marca; guardá `Trabajo`.
4. Volvé al primer perfil. Debe seguir mostrando `Personal`.
5. Cerrá y reabrí Workflows normalmente. Volvé a cargar ambas páginas y repetí la comparación.

- [ ] Las pestañas y workflows de un perfil comparten la marca.
- [ ] Los perfiles mantienen marcas distintas en el mismo origen.
- [ ] Las marcas sobreviven a un reinicio normal de la app.
- [ ] La organización y la selección de perfil/workflow se restauran.

El fixture guarda únicamente dos claves propias de `localStorage`, una marca y un contador. No usa cookies. Esta prueba comprueba almacenamiento local por perfil; la persistencia de autenticación real se evalúa por separado.

## 3. Pestañas, ventanas solicitadas y archivos

- [ ] `⌘L`, `⌘T`, `⌘W`, `⌘⇧T` y `⌘R` funcionan sin activar comandos de otra ventana.
- [ ] «Abrir enlace con target="_blank"» crea una pestaña en el mismo perfil.
- [ ] «Solicitar ventana con window.open» crea una pestaña en el mismo perfil.
- [ ] Las dos páginas de destino muestran la misma marca ficticia que su origen.
- [ ] «Ir al destino en esta pestaña», Atrás y Adelante funcionan mientras la vista se conserva.
- [ ] El selector permite elegir `Fixtures/upload-example.txt` y cancelar sin errores.
- [ ] La selección múltiple muestra los nombres y tamaños de los archivos elegidos.
- [ ] «Descargar una copia del archivo de ejemplo» presenta el flujo nativo de destino; cancelar no deja una descarga completada.

La página del fixture solo observa metadatos de la selección; no lee contenidos ni envía archivos. Probar el selector local no demuestra que un servicio remoto acepte una subida.

## 4. Retención, timers y protección de trabajo

### Vistas ordinarias

1. Después de guardar las marcas, **recargá el fixture**. Cualquier edición de un campo puede activar la protección de formulario hasta la siguiente navegación.
2. En Ajustes → Navegación, elegí un objetivo de retención pequeño, por ejemplo una pestaña inactiva.
3. Visitá varias pestañas de prueba repartidas entre workflows y perfiles. No edites formularios en ellas, no las protejas y no actives «Mantener activa».
4. Usá «Activar animación JavaScript leve» si necesitás actividad visible. Es un botón, no un campo de formulario.
5. Cambiá de workflow y revisá los estados y el diagnóstico local. Volvé a una pestaña que haya quedado guardada.

- [ ] La política se aplica globalmente, no reinicia un cupo independiente para cada workflow.
- [ ] La pestaña activa no se libera por aplicar el objetivo de retención.
- [ ] Las vistas ordinarias más antiguas que exceden el objetivo pueden quedar «Guardadas».
- [ ] Al volver a una vista liberada, cambia el ID de carga del fixture y se reinician sus timers; la marca del perfil permanece.
- [ ] Una vista conservada no cambia su ID por el mero cambio de workflow.

El contador de timers y el tiempo de reloj muestran cosas diferentes. WebKit puede limitar o suspender timers de páginas inactivas. No exijas un incremento por segundo ni deduzcas RAM liberada a partir de un único contador. La liberación de una vista recarga su URL al volver; no restaura su estado JavaScript ni la pila de historial anterior.

### Excepciones explícitas y formularios

1. En una pestaña, elegí «Proteger contra recarga». Comprobá que no se libera al exceder el objetivo.
2. En otra, elegí «Mantener activa» y activá la animación del fixture. Cambiá de workflow y medí su comportamiento al volver.
3. En una tercera, escribí un borrador ficticio en el formulario. Cambiá de workflow y generá presión de retención abriendo otras pestañas ordinarias.
4. Volvé al borrador y comprobá que sigue presente. Recargar o cerrar voluntariamente la página puede perderlo.

- [ ] Las pestañas protegidas y las que se mantienen activas quedan fuera de la liberación automática.
- [ ] El formulario editado activa la protección conservadora del documento.
- [ ] El objetivo de retención puede superarse por estas excepciones; el diagnóstico permite reconocerlo.
- [ ] «Guardar y liberar memoria» no libera la pestaña activa o una pestaña protegida.

El detector se basa en señales observables. Los trabajos de JavaScript, las respuestas en streaming o los formularios en marcos ajenos requieren comprobaciones específicas. Elegí «Mantener activa» para un trabajo que deba continuar y validá su caso real. El fixture no contiene campos de contraseña.

### Medición de recursos

Con una compilación `release`, observá Workflows y los procesos WebKit relacionados en Monitor de Actividad. Registrá al menos un período de reposo, navegación activa, cambio de workflow y regreso a una página liberada. Indicá cantidad de páginas y excepciones activas.

No hay un consumo de RAM/CPU aprobado en esta entrega. Un objetivo de cantidad de vistas no establece un techo de RAM y no demuestra una mejora respecto de otro navegador.

## 5. Organización, copia y recuperación

- [ ] Crear y renombrar perfiles/workflows no mueve datos de sitios entre perfiles.
- [ ] Duplicar un workflow conserva una organización útil con identificadores propios de sus pestañas.
- [ ] Archivar y restaurar conserva las pestañas guardadas del workflow.
- [ ] Mover una pestaña a otro workflow del mismo perfil conserva su perfil.
- [ ] Exportar e importar organización funciona con un documento válido.
- [ ] Un documento malformado o de versión incompatible no reemplaza silenciosamente una organización válida.
- [ ] «Restaurar copia de seguridad…» requiere su confirmación y recupera la última organización válida disponible.

En Ajustes → Datos y diagnóstico, «Mostrar carpeta de datos» abre `~/Library/Application Support/WorkflowsBrowser`. La organización está en `workspace.json` y su copia en `workspace.backup.json`. Una recuperación explícita preserva el original afectado con un nombre `workspace.preserved-<UUID>.json`. Los datos de sitios se administran con WebKit: exportar o copiar el JSON no exporta sesiones autenticadas, contraseñas, formularios ni estado de JavaScript.

La prueba de corrupción debe hacerse solo con datos de prueba y con la app cerrada. Conservá una copia del directorio de organización antes de modificar el archivo. El arranque debe informar el problema y permitir una recuperación explícita, preservando el original afectado.

## 6. Servicios, contraseñas e inspector

Ejecutá cada fila de [COMPATIBILIDAD.md](COMPATIBILIDAD.md) y registrá su resultado. Google, ChatGPT, LinkedIn y GitHub deben probarse tanto en la primera autenticación como después de reabrir la app y cambiar de workflow.

Para Apple Passwords, separá dos resultados: que el botón abra el gestor y que el sistema ofrezca autocompletado dentro de esta app. Las passkeys requieren otra prueba. Ninguno está demostrado por la firma ad hoc ni por cargar un formulario.

Para desarrollo, activá «Permitir inspección web» y usá la ayuda del inspector para localizar la página en Desarrollo de Safari. La implementación permite inspección externa; no incorpora un panel propio.

## Comprobaciones ya realizadas en Linux

| Comprobación | Resultado |
| --- | --- |
| Sintaxis de los tres scripts Bash | Correcta |
| Ayuda de build/pruebas y rechazo de host no macOS | Correcto; no se creó `dist` |
| Sintaxis de ambos archivos JavaScript | Correcta con `node --check` |
| Sintaxis Python y correspondencia de IDs HTML/JS | Correctas |
| Servidor real: siete recursos públicos | Respuestas 200 con CSP, sin cookies y sin caché |
| Servidor real: cuatro rutas fuera del fixture | Rechazadas con 404 |
| Servidor real: POST, PUT y DELETE | Rechazados con 405 |
| Núcleo en Swift 6.0.3 Linux | **36 pruebas XCTest reales, 0 fallos**: 14 de estado, 6 de retención, 9 de persistencia y 7 de URLs |
| Compilación con SDK de macOS, firma, UI y servicios reales | **No ejecutados; requieren macOS** |

El comando real fue `swift test --jobs 2` usando la toolchain oficial instalada en scratch. [VALIDACION_CORE_LINUX.txt](VALIDACION_CORE_LINUX.txt) incluye la salida íntegra, versión y fingerprint de la firma PGP verificada. La rama de Linux del producto no comprueba las APIs de los bloques exclusivos de macOS.
