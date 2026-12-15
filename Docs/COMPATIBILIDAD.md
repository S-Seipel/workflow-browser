# Compatibilidad: resultados y comprobaciones pendientes

Actualizado el **15 de diciembre de 2026**. La app compiló y abrió en la MacBook Air M4 con 16 GB del usuario (macOS 27.2.1 informado). El usuario confirmó el inicio de sesión de Google y su conservación tras ⌘Q y reapertura. GitHub Actions pasó las 36 pruebas, la compilación y el empaquetado nativos del commit `423e0fa`, y publicó 0.2.1 (build 1.2). Esta evidencia no acredita automáticamente las otras filas. [Ejecución](https://github.com/S-Seipel/workflow-browser/actions/runs/49589884354) · [Release](https://github.com/S-Seipel/workflow-browser/releases/tag/build-1.2).

Al realizar una prueba, registrá versión de macOS, chip, versión de la app, fecha y resultado. Usá cuentas propias o cuentas de prueba autorizadas. El registro debe describir el comportamiento sin incluir contraseñas, cookies, códigos de acceso, enlaces con tokens ni contenido privado.

## Servicios reales

| Servicio | Prueba manual | Criterio de aceptación | Estado |
| --- | --- | --- | --- |
| Google | Abrir Google e iniciar sesión dentro de un perfil | La autenticación termina en el perfil de origen | **Confirmado por el usuario** |
| Google | Agregar o cambiar cuentas dentro del mismo perfil | El selector de cuentas del propio sitio funciona; el otro perfil conserva su sesión independiente | **Pendiente** |
| Google | Cerrar con ⌘Q y reabrir la app | La sesión continúa conectada | **Confirmado por el usuario** |
| Google / Gmail | Liberar una pestaña y volver; usar Gmail | La sesión y el funcionamiento de Gmail se conservan | **Pendiente** |
| ChatGPT | Abrir el sitio e iniciar sesión con el método habitual | El flujo de autenticación regresa a la pestaña y permite abrir una conversación | **Pendiente** |
| ChatGPT | Iniciar una respuesta de prueba y cambiar de workflow con «Mantener activa» | El proceso puede continuar; volver no recarga ni interrumpe la tarea | **Pendiente** |
| ChatGPT | Adjuntar un archivo ficticio | Aparece el selector nativo y el sitio procesa el archivo elegido | **Pendiente** |
| LinkedIn | Iniciar sesión, navegar y cambiar de workflow | La navegación y los formularios funcionan sin mezclar sesiones entre perfiles | **Pendiente** |
| LinkedIn | Reabrir la app y comprobar una sesión existente | El resultado es consistente con la política de autenticación del sitio | **Pendiente** |
| GitHub | Iniciar sesión con contraseña y segundo factor cuando corresponda | Se completa el flujo sin perder el perfil ni sus pestañas | **Pendiente** |
| GitHub / OAuth | Abrir un flujo autorizado que use una ventana o pestaña nueva | El callback y la ventana de origen conservan el contexto; se puede finalizar el flujo | **Pendiente** |
| GitHub | Seleccionar un archivo ficticio y descargar un recurso de prueba | Selector y destino de descarga nativos funcionan sin transferencias no solicitadas | **Pendiente** |
| Apple Passwords | Pulsar «Abrir contraseñas de macOS» | Se abre el gestor disponible en ese Mac | **Pendiente** |
| Apple Passwords | Autocompletado de credenciales guardadas | Integración soportada dentro de las páginas | **No implementado**; el botón solo abre el gestor |
| Passkeys generales / WebAuthn | Autenticar sitios arbitrarios | Capacidad de navegador concedida por Apple e integración validada | **Requisito externo pendiente**; ver explicación debajo |
| Safari Web Inspector | Activar inspección en Workflow Browser y buscar su página en Desarrollo de Safari | Safari permite inspeccionar la página de la app | **Pendiente** |
| Actualización Sparkle | Instalar una compilación anterior y buscar una nueva release firmada | Descarga, verifica, instala y reinicia conservando organización y datos de perfiles | **Pendiente** |
| Actualización Sparkle | Usar un feed o ZIP alterado en un entorno de prueba | Rechaza el contenido y conserva la versión instalada | **Pendiente** |

Si un proveedor rechaza el flujo, registrá el mensaje y el paso en que ocurre. No des por resuelta la compatibilidad porque su página pública carga. La disponibilidad de cookies, el autocompletado de contraseñas y las passkeys son comprobaciones diferentes.

## Contraseñas de Apple y passkeys

El acceso al gestor está implementado; el autocompletado integrado no lo está. No se extraen credenciales ni cookies de Safari. Apple documenta extensiones para navegadores compatibles, lo que no acredita soporte automático en una app propia. [Apple Passwords](https://support.apple.com/en-us/120758).

Para solicitar passkeys o llaves de seguridad de **cualquier sitio**, Apple exige `com.apple.developer.web-browser.public-key-credential`. Es una capacidad administrada: la solicita el Account Holder de una organización del Apple Developer Program y Apple revisa la app. La firma ad hoc actual no la concede. La documentación de [Apple](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.web-browser.public-key-credential.md) diferencia esta capacidad de los dominios asociados de un servicio propio. Este requisito sigue abierto; no se sustituyó la elección del gestor del usuario.

## Límites del prototipo que deben quedar visibles

| Área | Alcance de la implementación |
| --- | --- |
| Sesiones | Un almacén persistente de WebKit por perfil. Los workflows del mismo perfil comparten ese almacén. |
| Organización exportada | Perfiles, workflows, pestañas y preferencias. No exporta cookies, contraseñas ni el estado JavaScript. |
| Suspensión | Política pública de planificación de WebKit y liberación selectiva de vistas; el efecto real debe medirse en macOS. |
| Formularios y multimedia | Detección conservadora de señales, sin recopilar contenidos. No demuestra actividad de todas las aplicaciones web o de todos los marcos. |
| Bloqueo de contenido | Lista inicial incluida en el proyecto, con excepciones por sitio. No es una lista exhaustiva mantenida automáticamente. |
| Herramientas de desarrollo | Inspección mediante Safari cuando la página es inspeccionable. No hay inspector incrustado. |
| Extensiones | No se implementa compatibilidad con extensiones de Chrome. |
| Firma | Firma ad hoc local. Distribución con Developer ID y notarización fuera de esta entrega. |
| Actualizaciones | Primera release firmada publicada. La instalación y el reinicio dentro de la app se validan por separado en el Mac. |

## Registro breve de un resultado

```text
Fecha:
Mac / chip / RAM:
macOS:
Versión de Swift y configuración de build:
Caso de la matriz:
Resultado: aprobado / falló / bloqueado / no ejecutado
Pasos y comportamiento observado:
Observaciones sin datos privados:
```

La guía [PRUEBAS_MACOS.md](PRUEBAS_MACOS.md) permite comprobar primero el funcionamiento local sin iniciar sesión en ningún servicio.
