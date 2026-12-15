# Compatibilidad: estado pendiente de pruebas nativas

Esta matriz registra trabajo de validación. **No se han iniciado sesiones en servicios reales ni se ha ejecutado esta app en un Mac durante la preparación del código.** Una URL de ejemplo o una implementación de `WKWebView` no demuestra compatibilidad con la autenticación de un servicio.

Al realizar una prueba, registrá versión de macOS, chip, versión de la app, fecha y resultado. Usá cuentas propias o cuentas de prueba autorizadas. El registro debe describir el comportamiento sin incluir contraseñas, cookies, códigos de acceso, enlaces con tokens ni contenido privado.

## Servicios reales

| Servicio | Prueba manual | Criterio de aceptación | Estado |
| --- | --- | --- | --- |
| Google | Abrir Google e iniciar sesión dentro de un perfil | La autenticación termina en el perfil de origen y se puede navegar normalmente | **Pendiente** |
| Google | Agregar o cambiar cuentas dentro del mismo perfil | El selector de cuentas del propio sitio funciona; el otro perfil conserva su sesión independiente | **Pendiente** |
| Google / Gmail | Cerrar y reabrir la app; liberar una pestaña y volver | Se restaura una URL útil; la sesión permanece si el servicio y WebKit la conservan | **Pendiente** |
| ChatGPT | Abrir el sitio e iniciar sesión con el método habitual | El flujo de autenticación regresa a la pestaña y permite abrir una conversación | **Pendiente** |
| ChatGPT | Iniciar una respuesta de prueba y cambiar de workflow con «Mantener activa» | El proceso puede continuar; volver no recarga ni interrumpe la tarea | **Pendiente** |
| ChatGPT | Adjuntar un archivo ficticio | Aparece el selector nativo y el sitio procesa el archivo elegido | **Pendiente** |
| LinkedIn | Iniciar sesión, navegar y cambiar de workflow | La navegación y los formularios funcionan sin mezclar sesiones entre perfiles | **Pendiente** |
| LinkedIn | Reabrir la app y comprobar una sesión existente | El resultado es consistente con la política de autenticación del sitio | **Pendiente** |
| GitHub | Iniciar sesión con contraseña y segundo factor cuando corresponda | Se completa el flujo sin perder el perfil ni sus pestañas | **Pendiente** |
| GitHub / OAuth | Abrir un flujo autorizado que use una ventana o pestaña nueva | El callback y la ventana de origen conservan el contexto; se puede finalizar el flujo | **Pendiente** |
| GitHub | Seleccionar un archivo ficticio y descargar un recurso de prueba | Selector y destino de descarga nativos funcionan sin transferencias no solicitadas | **Pendiente** |
| Apple Passwords | Pulsar «Abrir contraseñas de macOS» | Se abre el gestor disponible en ese Mac | **Pendiente** |
| Apple Passwords | Intentar autocompletar credenciales guardadas en un sitio de prueba | El sistema ofrece y completa credenciales en esta app; debe observarse directamente | **Pendiente** |
| Passkeys / WebAuthn | Autenticar una cuenta de prueba y repetir tras reiniciar | El flujo de autenticación funciona en esta app y configuración de firma | **Pendiente** |
| Safari Web Inspector | Activar inspección en Workflow Browser y buscar su página en Desarrollo de Safari | Safari permite inspeccionar la página de la app | **Pendiente** |
| Actualización Sparkle | Instalar una compilación anterior y buscar una nueva release firmada | Descarga, verifica, instala y reinicia conservando organización y datos de perfiles | **Pendiente** |
| Actualización Sparkle | Usar un feed o ZIP alterado en un entorno de prueba | Rechaza el contenido y conserva la versión instalada | **Pendiente** |

Si un proveedor rechaza el flujo, registrá el mensaje y el paso en que ocurre. No des por resuelta la compatibilidad porque su página pública carga. La disponibilidad de cookies, el autocompletado de contraseñas y las passkeys son comprobaciones diferentes.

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
| Actualizaciones | Integración con Sparkle y pipeline de release; requiere configuración inicial de firma y prueba de instalación en macOS. |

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
