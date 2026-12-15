# Workflow Browser para Mac — Plan maestro

**Fecha:** 15 de diciembre de 2026  
**Estado:** app nativa abierta en la Mac, primera release firmada publicada y acceso Google persistente confirmado. Autocompletado de Apple Passwords no implementado; otras cuentas y mediciones de recursos pendientes.  
**Versión:** 1.4, con resultados nativos y primera release 0.2.1 (build 1.2).

## 1. Qué vamos a construir

Una aplicación personal de navegación para Mac, con una ventana principal, cuentas separadas por perfil y grupos de trabajo llamados workflows. Su objetivo es conservar muchos contextos disponibles y dar prioridad a las páginas que se están usando.

La distribución solicitada es: perfiles a la derecha, workflows a la izquierda y pestañas arriba. Cada nivel recuerda la última selección. Al cambiar de actividad, la organización permanece; el navegador decide qué páginas conservar en memoria y cuáles liberar.

El éxito depende de cuatro resultados: trabajar cómodamente con las cuentas habituales; recuperar la organización al volver a la app; reducir el impacto de los contextos inactivos; y disponer de contraseñas, herramientas de desarrollo y bloqueo de anuncios utilizables.

### Decisiones confirmadas

| Tema | Decisión del usuario |
|---|---|
| Plataforma y público inicial | Solo para uso propio en Mac |
| Equipo objetivo | MacBook Air M4 con 16 GB de RAM |
| Sistema informado | macOS 27.2.1; comprobar versión y SDK durante la prueba nativa |
| Uso habitual | Entre 25 y 35 pestañas, mayormente para consultas ocasionales |
| Organización | Perfiles → workflows → pestañas |
| Disposición | Perfiles a la derecha, workflows a la izquierda, pestañas arriba |
| Rendimiento | Equilibrado: recientes en pausa y antiguas liberadas |
| Continuidad | Conservar perfiles, workflows y pestañas al cerrar y abrir |
| Contraseñas | Conservar Contraseñas de Apple como gestor principal |
| Herramientas necesarias | DevTools básicas, bloqueador de anuncios y varias cuentas; la selección concreta queda a nuestra recomendación |
| Servicios obligatorios | Google/Gmail, ChatGPT, LinkedIn y GitHub desde la primera versión utilizable |
| Continuidad de cuentas | El usuario se refiere a sus cuentas de los servicios; no requiere sincronización de favoritos, historial o pestañas con Chrome |
| Nombre | Workflow Browser, por el repositorio workflow-browser |
| Repositorio | S-Seipel/workflow-browser |
| Equipo de publicación e identidad | La Mac del usuario, con cuenta GitHub S-Seipel y autor Santiago Seipel |
| Publicación | Cada push a main debe generar una release si supera las pruebas |
| Actualizaciones | Disponibles desde la propia aplicación |

### Propuestas que todavía no son decisiones del usuario

- Interfaz nativa con SwiftUI y AppKit; páginas mediante WebKit/WKWebView.
- Una identidad web por perfil: todos sus workflows comparten las mismas sesiones.
- Integración soportada de Contraseñas de Apple; la elección del gestor está confirmada y su viabilidad en la app propia debe demostrarse.
- Bloqueador integrado con excepciones por sitio.
- Herramientas de desarrollo recomendadas: elementos/CSS, consola, red, almacenamiento, depuración JavaScript y análisis de rendimiento.
- Una sola ventana principal, admitiendo ventanas transitorias si un flujo de autenticación lo necesita.

## 2. Experiencia de uso

### Estructura inicial editable

| Perfil | Workflow | Contenido de ejemplo |
|---|---|---|
| Personal | Relax | YouTube y juegos |
| Personal | Búsquedas de trabajo | Búsquedas, ofertas y portfolio |
| Profesional | Captación | LinkedIn y páginas de seguimiento |
| Profesional | Belavi | Landing, GitHub y desarrollo local |
| Profesional | Propulse | Aplicaciones, documentación y desarrollo local |

Propulse es una plantilla propuesta por el contexto de trabajo; se puede quitar. Ningún ejemplo obliga a usar una página o a dividir las actividades de esa manera.

### Recorrido que debe funcionar

1. Abrís la app y aparece el perfil, workflow y pestaña que estabas usando.
2. Entrás en Personal → Relax y abrís YouTube.
3. Cambiás a Búsquedas de trabajo. Relax conserva su estructura; sus páginas pasan a la política de segundo plano elegida.
4. Entrás en Profesional → Belavi. Se utiliza la sesión profesional de cada servicio.
5. Volvés a Personal. Se recupera el último workflow personal y su pestaña seleccionada.
6. Cerrás y abrís la app. Vuelve la estructura; se carga primero la pestaña seleccionada y las demás se activan cuando las necesitás.

### Reglas de identidad

El perfil es la frontera entre cuentas. Por ejemplo, un GitHub personal y uno profesional viven en perfiles diferentes. Los workflows de un mismo perfil comparten el inicio de sesión: cambiar de Belavi a Captación no crea otra identidad.

Si se requiere mantener dos sesiones independientes y aisladas del mismo sitio dentro de un workflow, habrá que ampliar el modelo con contenedores por pestaña o redefinir los perfiles. El selector de cuentas propio de un servicio puede seguir utilizándose sin ese aislamiento. Esa complejidad adicional no se incorpora silenciosamente.

La propuesta utiliza un almacén persistente WebKit identificado por UUID para cada perfil. Apple ofrece esta API específicamente para perfiles desde macOS 14. Se conservará el mismo identificador entre ejecuciones. [1]

### Organización y comandos

| Acción | Comportamiento propuesto |
|---|---|
| Crear perfil | Crea un espacio de navegación independiente, inicialmente sin sesiones |
| Crear workflow | Crea un grupo vacío o basado en una plantilla |
| Renombrar o reordenar | Modifica la organización sin recargar páginas |
| Mover pestaña dentro del perfil | Cambia de workflow; conserva su vista cuando sea posible |
| Mover a otro perfil | Abre la URL bajo la identidad de destino; no transporta cookies ni formularios |
| Duplicar workflow | Copia estructura y URLs; las nuevas páginas se cargan al seleccionarlas |
| Cerrar pestaña | La retira del workflow y permite recuperarla desde cerradas recientemente |
| Fijar pestaña | Conserva su lugar y acceso; no obliga a mantenerla ejecutándose |
| Archivar workflow | Lo aparta de la lista cotidiana y conserva su estructura |
| Liberar memoria | Conserva la pestaña, pero su contenido deberá cargarse nuevamente |
| Eliminar perfil | Distingue claramente eliminar organización y eliminar sus datos de navegación |

La propuesta de atajos incluye ⌘L para dirección, ⌘T para nueva pestaña, ⌘W para cerrar y ⌘⇧T para reabrir. Así el problema original de buscar la X queda resuelto desde la primera versión. Los gestos del trackpad se definirán después de validar los conflictos con gestos de macOS.

Las barras laterales podrán contraerse para dejar espacio en una MacBook. El color del perfil, su nombre y el estado de la pestaña deberán seguir siendo visibles sin depender exclusivamente del color. El diseño contemplará modo claro/oscuro, teclado, foco y tamaños de ventana pequeños.

## 3. Qué significa “liviano”

Vamos a medir por separado el tamaño de la aplicación, la RAM del conjunto del navegador, la CPU y la respuesta de la página activa. Una aplicación pequeña puede abrir páginas pesadas; una ventana única también puede conservar demasiado contenido.

La ventaja que buscamos es controlar qué permanece cargado. En el uso declarado, conservar entre 25 y 35 pestañas disponibles no exige mantener todas sus páginas ejecutándose. La frecuencia de consulta ocasional hace razonable probar una política de recencia; el ahorro deberá medirse.

### Estados de una pestaña

| Estado | Qué se conserva | Qué sucede al volver |
|---|---|---|
| Activa | Página visible y ejecutándose | Interacción normal |
| En pausa | Vista retenida en memoria, separada de la ventana y sujeta a suspensión | Puede recuperarse rápidamente si el proceso sigue disponible |
| Guardada | URL, título, ubicación y otros metadatos; vista previa opcional | Se vuelve a cargar |

“Permitir actividad en segundo plano” será una excepción explícita, para música, llamadas u otras tareas. “Proteger de recargas” será una política diferente: intentar conservar una vista sin exigir que siga trabajando. Ninguna puede garantizar que el sistema operativo jamás termine un proceso.

WebKit dispone de una política pública para suspender tareas de vistas que no están en una ventana. Hay excepciones por reproducción, captura y otras actividades interactivas. Por eso ocultar una vista no basta como implementación de suspensión, y pausar tareas no equivale a liberar RAM. [2]

### Política equilibrada propuesta

1. Priorizar la pestaña visible.
2. Conservar un conjunto pequeño de páginas recientes en pausa, compartido por toda la app.
3. En la MacBook Air M4 de 16 GB, probar inicialmente la visible más tres recientes, además de las excepciones protegidas; ajustar según los resultados. No es una promesa de consumo ni una configuración definitiva.
4. Liberar primero las páginas antiguas no protegidas.
5. Reducir el conjunto retenido cuando aumente la presión de memoria.
6. Cargar únicamente la pestaña seleccionada al entrar en un workflow.
7. Evitar recargar automáticamente todas las páginas después de un fallo o del arranque.

El límite será global. Si cada perfil conservara su propio conjunto ilimitado, abrir más perfiles volvería a multiplicar el consumo.

El escenario de referencia tendrá aproximadamente 30 pestañas distribuidas en los perfiles y workflows reales, dentro del rango de 25–35 indicado. Conservaremos toda esa organización y mediremos cuántas vistas conviene retener. La RAM disponible también depende de las otras herramientas abiertas durante el trabajo, que deberán permanecer comparables en la prueba.

### Actividades que necesitan cuidado

Música, llamadas, pantalla compartida, subidas de archivos, descargas, formularios y juegos requieren pruebas específicas. La app ofrecerá protección manual porque no podemos conocer de forma fiable todo el estado interno de cualquier sitio.

La propuesta inicial es conservar las actividades detectadas que ya estén en curso y mostrar qué sigue activo. Se podrá pausar explícitamente un workflow; WebKit ofrece una API para suspender su reproducción multimedia. [3] Falta acordar si la música de Relax debe continuar cuando pasás a trabajar.

Las páginas guardadas no ofrecerán la misma continuidad de actualizaciones o notificaciones que una página activa. Tampoco pausaremos los servidores de Propulse, procesos de Node, Docker o tareas remotas: el alcance de esta política es el navegador.

### Fluidez sin confundir estados

La interfaz cambiará inmediatamente de contexto. Una página en pausa se volverá a presentar; una guardada podrá mostrar una vista previa con el indicador “Restaurando” mientras carga. Esa imagen no será presentada como contenido interactivo.

Las capturas serán locales, acotadas por tamaño y antigüedad, y desactivables por sitio. No necesitamos conservar imágenes de correo u otras páginas sensibles para mantener sus URLs y organización.

## 4. Guardado, sesiones y recuperación

El guardado se hará durante el uso, con escrituras transaccionales de los cambios estructurales. Renombrar, mover, crear y cerrar no dependerá de que la app alcance a ejecutar una rutina al salir.

| Información | Compromiso propuesto |
|---|---|
| Perfiles, workflows, pestañas y orden | Guardado persistente |
| Última selección de cada nivel | Guardado persistente |
| URL, título, pestañas fijadas y preferencias | Guardado persistente |
| Cookies y datos web | Gestión de WebKit por perfil; continuidad según el sitio |
| Zoom y posición de lectura | Restauración cuando sea fiable para esa página |
| Texto sin guardar, partida o estado de JavaScript | Sin promesa universal después de liberar o cerrar |
| Historial Atrás/Adelante de una vista liberada | Alcance limitado inicialmente; conservar URL y contexto organizativo |
| Llamadas y reproducción tras terminar la app | No se mantienen en ejecución |

Habrá tres almacenes distintos: base de organización, datos de sitios administrados por WebKit y caché de vistas previas. Liberar una página o borrar una captura no borrará sus cookies.

Restaurar una página no debe reenviar automáticamente formularios POST ni reproducir una operación de compra o envío. Las URLs transitorias de autenticación y los secretos no deben terminar en registros de diagnóstico o exportaciones.

Para recuperación se propone una base versionada, migraciones verificadas y una copia de metadatos previa a cambios de formato. Si falla un proceso web, se mantiene la pestaña y se recupera su contenido cuando corresponda, sin borrar el workflow.

La exportación inicial contendrá organización y preferencias en un formato legible. No incluirá contraseñas, cookies o una copia opaca de los almacenes WebKit. Exportar organización y mantener todas las sesiones son objetivos distintos.

Falta elegir el comportamiento del botón rojo: propuesta de cerrar la última ventana y terminar la app después de guardar, mostrando una advertencia solo si hay una actividad real que se interrumpiría. ⌘Q siempre será la salida explícita.

## 5. Compatibilidad obligatoria antes de construir todo

La elección de WebKit queda sujeta a una prueba nativa en la Mac. Poder mostrar la portada de un sitio no demuestra que su acceso, archivos y autenticación funcionen.

| Servicio o función | Prueba necesaria |
|---|---|
| Google y Gmail | Método real de acceso, varias cuentas, redirecciones y persistencia permitida |
| ChatGPT | Acceso utilizado por el usuario, conversación, adjuntos y retorno tras pausa |
| LinkedIn | Acceso, navegación, borradores y cambio de contexto |
| GitHub | Acceso, MFA/passkeys si se usan, repositorios y cargas/descargas |
| YouTube | Sesión, reproducción, audio y política al abandonar Relax |
| Juegos concretos | Controles, gráficos, sonido y comportamiento tras pausa/reconexión |
| Propulse y Belavi | Localhost, recarga de desarrollo, WebSocket, WebGL/Three.js y tareas reales de depuración |

Los juegos específicos todavía no están identificados. Se podrán agregar al conjunto de prueba conforme aparezcan.

### Autenticación

Google restringe el uso de determinados agentes embebidos para sus flujos OAuth. Esto obliga a probar el recorrido de autenticación concreto; no implica que toda página de Google falle automáticamente. [4]

Abrir un acceso en Safari no demuestra que la sesión vaya a aparecer en nuestra WKWebView. Una alternativa externa solo contará como solución si el usuario acepta ese comportamiento. Tampoco se dará por resuelto el problema copiando cookies o falseando la identidad del navegador.

Si un servicio obligatorio falla, se revisará la arquitectura antes del acabado visual. Cambiar a un contenedor Chromium tampoco se considerará una garantía sin repetir las pruebas.

### Contraseñas

El usuario confirmó que usa principalmente **Contraseñas de Apple y quiere conservarlo**. Este requisito tiene prioridad en la prueba nativa.

La integración elegida tiene que completar un acceso real, seleccionar la cuenta correcta y reconocer el sitio. Copiar contraseñas manualmente no satisface por sí solo el requisito de gestor integrado.

La prueba debe demostrar:

1. Desbloquear o autorizar el uso del gestor con el flujo soportado.
2. Seleccionar y rellenar credenciales existentes para el origen correcto.
3. Elegir entre cuentas del mismo servicio sin confundir los perfiles.
4. Probar el guardado o actualización de credenciales en una cuenta de prueba, si se incluye esa función.
5. Repetir el acceso después de reiniciar y actualizar la app.

Apple describe autocompletado en navegadores de terceros compatibles mediante extensiones; eso no garantiza integración automática en cualquier WKWebView. [5][16] La investigación todavía no confirmó una ruta pública soportada que complete este flujo en nuestra aplicación propia. Cargar una extensión o disponer de APIs de Keychain no demuestra por sí solo acceso a la bóveda de Contraseñas de Apple.

Por tanto, la elección definitiva de WebKit queda condicionada a esta prueba. Si falla, se presentarán opciones concretas que conserven el requisito, incluida una organización de workflows sobre un navegador compatible si fuera necesario. Un cambio de gestor o un flujo manual necesitarían que el usuario acepte expresamente ese cambio de alcance.

Las passkeys y llaves de seguridad requieren otra comprobación: el permiso de Apple para navegadores que solicitan credenciales para cualquier dominio exige revisión y una cuenta de organización del Apple Developer Program. Si se necesitan desde el primer día, esta condición puede cambiar la viabilidad de una app personal. [7]

No construiremos una bóveda propia como atajo dentro de la primera versión. Si se quisiera una más adelante, necesitaría un alcance y revisión independientes.

### Herramientas de desarrollo

El usuario acepta las herramientas básicas y delega la recomendación. Proponemos HTML/CSS, consola, red, almacenamiento, depuración de JavaScript y análisis de rendimiento. Este último es especialmente útil para investigar cargas, animaciones y escenas 3D de Belavi. La prueba será resolver un problema real de Propulse o Belavi; Web Inspector documenta herramientas de elementos, red, fuentes y líneas de tiempo de ejecución. [15]

La ruta pública documentada para inspeccionar WKWebView utiliza Safari Web Inspector y la propiedad isInspectable. Es necesario comprobar si esta experiencia satisface el requisito de “una app”; no se promete de entrada un inspector integrado idéntico a Chrome. [8]

React DevTools y Redux DevTools no han sido exigidos para la primera versión. Se evaluarán si una tarea real los necesita. El inspector incrustado sigue siendo una decisión de experiencia de uso. WebKit ofrece infraestructura pública de extensiones desde macOS 15.4, pero hay trabajo de integración y compatibilidad por extensión. [9] La integración de Contraseñas de Apple podría requerir investigar esa infraestructura aunque no se necesiten extensiones de desarrollo.

### Bloqueador de anuncios

La primera implementación propuesta utiliza listas de reglas compiladas de WebKit. Apple proporciona WKContentRuleListStore para filtrar recursos dentro de la aplicación. [10]

Incluiremos activación por perfil, excepción por sitio, actualización controlada y retorno a la última lista válida si una actualización falla. Se escogerán listas mantenidas, con licencia compatible y alcance documentado.

Las pruebas cubrirán anuncios y rastreadores representativos, pero también que Gmail, ChatGPT y los accesos sigan funcionando. No se promete eliminar permanentemente toda publicidad de YouTube ni equivalencia completa con cualquier extensión de Chrome.

### Continuidad con Google y Chrome

El usuario confirmó que se refiere a **sus cuentas de los servicios**, además de conservar la app al cerrarla y abrirla. Queda resuelta la ambigüedad: no se requiere sincronización continua con los datos propios del navegador Chrome ni entre varias Macs.

| Necesidad | Tratamiento y estado |
|---|---|
| Cerrar y abrir en la misma Mac | Confirmado; parte obligatoria del guardado local |
| Usar Gmail, YouTube, Drive y otros datos de la cuenta | Mantener acceso a los servicios con las cuentas habituales; validar autenticación y persistencia, sin trasladar las cookies de Chrome |
| Llevar los favoritos actuales | Posible mejora posterior; no es un requisito de esta implementación inicial |
| Actualizar continuamente favoritos, historial y pestañas entre Chrome y nuestra app | Fuera del alcance confirmado |
| Llevar workflows a otra Mac | No solicitado en esta etapa; evolución posible |

Chromium documenta restricciones de acceso a servicios y APIs privadas de Chrome, incluida su sincronización. Utilizar Chromium no resuelve automáticamente ese objetivo. [11]

Chrome permite exportar favoritos en HTML; podemos implementar una importación revisable para conservar carpetas y evitar duplicados. [14] Esto es una migración inicial, distinta de mantener cambios sincronizados continuamente.

Los perfiles nuevos requieren iniciar sesión dentro de Workflows. El objetivo es conservar esas sesiones con los almacenes WebKit persistentes; no trasladamos cookies del navegador anterior. La prueba verificará el método de acceso real de cada servicio y su comportamiento tras reiniciar.

Si más adelante se requieren varias Macs, se definirán transporte, identidad, datos sincronizados, funcionamiento sin conexión y conflictos. Propuesta: sincronizar estructura y preferencias, mantener selección activa por dispositivo y resolver conflictos sin borrar silenciosamente cambios. Cookies y contraseñas no viajarán dentro de ese módulo.

## 6. Arquitectura propuesta

WebKit será el motor de páginas; Google u otro buscador será una preferencia independiente.

| Componente | Propuesta |
|---|---|
| Interfaz | SwiftUI con integración AppKit |
| Contenido web | WKWebView, creado y retenido por un coordinador |
| Metadatos | Core Data con almacenamiento SQLite local, sujeto a validación del prototipo |
| Sesiones web | WKWebsiteDataStore persistente por perfil |
| Bloqueo | Reglas compiladas de contenido |
| Recursos | Coordinador global de vistas activas, retenidas y liberadas |
| Restauración | Metadatos versionados y carga diferida |
| Diagnóstico | Eventos locales acotados, sin credenciales ni contenido privado |

La base de perfiles y suspensión requiere macOS 14 o superior. Si la integración de extensiones es necesaria, la API citada requiere macOS 15.4 o superior. [1][2][9] El equipo objetivo declarado usa macOS 27.2.1: verificaremos la versión y el SDK al preparar la prueba en la Mac, sin ampliar inicialmente el esfuerzo a versiones antiguas.

### Módulos y límites

1. **Modelo de dominio:** perfiles, workflows, pestañas, selección y comandos.
2. **Persistencia:** transacciones, migraciones, importación/exportación y recuperación.
3. **Registro de perfiles:** resolver el identificador estable de cada almacén web.
4. **Coordinador de pestañas:** creación de vistas, navegación, progreso, errores y ventanas emergentes.
5. **Gestión de recursos:** decisiones globales de pausa, conservación y liberación.
6. **Integraciones:** gestor de contraseñas, inspector y bloqueo de contenido.
7. **Permisos y descargas:** cámara, micrófono, archivos, destinos, progreso y fallos.
8. **Interfaz:** presentación, teclado, accesibilidad, barras y ajustes.

Las vistas WebKit no se recrearán cada vez que cambie el renderizado de la interfaz. La pestaña persistida tendrá una identidad independiente de su vista, para sobrevivir a su liberación.

### Modelo de datos mínimo

| Entidad | Datos principales |
|---|---|
| Perfil | ID, nombre, color, orden, identificador de almacén, último workflow |
| Workflow | ID, perfil, nombre, orden, archivo, última pestaña |
| Pestaña | ID, workflow, URL, título, orden, fijada, última actividad y políticas |
| Preferencias | Buscador, apariencia, ahorro, atajos y comportamiento de cierre |
| Permiso o excepción | Perfil, origen, tipo de permiso y decisión |
| Recuperación | Versión de esquema, cerradas recientemente y referencia a copia válida |

La instancia WKWebView, la ejecución JavaScript y los objetos de descarga en curso no se serializarán como si fueran datos ordinarios de la base.

## 7. Funciones de la primera versión utilizable

### Incluidas

- Estructura completa de perfiles, workflows y pestañas.
- Aislamiento de cuentas, guardado continuo y restauración.
- Dirección/búsqueda, atrás, adelante, recarga, detener, buscar texto y zoom.
- Apertura de enlaces, pestañas nuevas y ventanas de autenticación correctamente asociadas al perfil.
- Descargas, cargas de archivos y permisos necesarios para los sitios probados.
- Contraseñas de Apple y las herramientas de desarrollo básicas acordadas, sujetos a superar la prueba de integración.
- Bloqueador integrado y excepciones persistentes.
- Política equilibrada, protección manual e indicadores de actividad.
- Atajos, pestañas fijadas, recuperación de cerradas y búsqueda de pestañas/workflows.
- Exportación de organización y restauración desde una copia.
- Apariencia clara/oscura y barras contraíbles.

WKDownload proporciona APIs para gestionar descargas y sus errores; habrá que integrar destino, progreso y cancelación en nuestra interfaz. La continuidad de cada descarga se probará expresamente al cambiar de workflow. [12]

### Condicionadas a comprobación o aclaración

- Compatibilidad real de los métodos de acceso a las cuentas de los servicios y conservación de sus sesiones.
- Integración de extensiones que pueda necesitar Contraseñas de Apple y métodos de acceso con passkeys.
- Inspector dentro de la propia ventana.
- Continuidad de música, llamadas y notificaciones en segundo plano.
- Importación desde Chrome más allá de URLs y favoritos mediante formatos exportados.

### Para una evolución posterior

Windows, sincronización entre Macs, colaboración con el equipo, una tienda general de extensiones, una bóveda propia de contraseñas, paneles conectados de GitHub y automatizaciones de servicios.

Los paneles para programar podrían añadirse cuando la base esté estable: accesos a proyectos, URLs locales y enlaces a repositorios. Su actualización se diseñaría para no introducir procesos permanentes innecesarios.

## 8. Fases de desarrollo y condiciones de avance

Las duraciones siguientes son estimaciones de trabajo propias, no resultados medidos. Se expresan en jornadas de trabajo concentrado; la dedicación parcial aumenta el calendario.

| Fase | Trabajo principal | Entrega revisable | Condición de avance | Esfuerzo orientativo |
|---|---|---|---|---|
| 0. Definición y referencia | Equipo, gestor, herramientas y alcance de cuentas ya definidos; completar métodos de acceso y medición de referencia | Requisitos y protocolo de comparación | Saber qué capacidades no se pueden sacrificar | 1–2 jornadas |
| 1. Prueba nativa | Priorizar Contraseñas de Apple y accesos; después dos perfiles, inspector, reglas, pausa y liberación | Aplicación de prueba y matriz de compatibilidad | Integración soportada de Apple Passwords y servicios esenciales demostrados | 3–7 jornadas; los bloqueos externos pueden extenderla |
| 2. Organización persistente | Interfaz funcional, modelo, comandos y guardado | Perfiles/workflows/pestañas que se recuperan | Sin mezcla de sesiones ni pérdida estructural tras cierre inesperado | 5–8 jornadas |
| 3. Uso cotidiano | Navegación completa, permisos, archivos e integraciones definitivas | Primera versión para tareas acotadas | Poder completar tareas reales de trabajo | 5–8 jornadas |
| 4. Rendimiento equilibrado | Política global, recencia, presión, protección y vistas previas | Navegador con estados comprobables | Ahorro medido y continuidad aceptable | 5–8 jornadas |
| 5. Comodidad y mantenimiento | Atajos, archivo, búsqueda, importación/exportación y pulido | Versión cómoda para sesiones prolongadas | Organización y recuperación sin fricción | 3–5 jornadas |
| 6. Prueba personal y entrega | Uso real, mediciones, correcciones y paquete instalable | Versión personal estable y reporte de límites | Superar criterios de aceptación | 5–10 jornadas |

Con integraciones compatibles y persistencia local, la previsión inicial es del orden de **6–10 semanas de trabajo sostenido**, con margen adicional según lo que aparezca en la prueba. Extensiones difíciles, sincronización propia o mayor equivalencia con Chrome pueden llevarlo a **10–16 semanas o más**. La fase 1 permite reemplazar estas estimaciones por otras fundadas.

Si aparece un impedimento en autenticación o credenciales, la siguiente entrega será una comparación concreta de opciones y sus consecuencias. No se seguirá invirtiendo en una interfaz cuya base no cumple los requisitos.

Si se confirma sincronización entre Macs, se agrega una fase explícita con pruebas en dos equipos y recuperación de conflictos antes de declarar completa esa necesidad.

## 9. Pruebas y medición

### Comparación con Chrome

La comparación se hará en la MacBook Air M4 de 16 GB, usando una sesión representativa de unas 30 pestañas dentro del rango habitual de 25–35. Se conservarán las mismas páginas, acciones, cuentas, extensiones necesarias, estado de energía y otras aplicaciones. Chrome tendrá habilitado su ahorro de memoria; esa función ya descarga pestañas inactivas y contempla excepciones de actividad. [13]

Separaremos arranque con páginas por cargar, uso estabilizado y regreso a contextos antiguos. Mediremos la aplicación compilada para uso normal. Repetiremos cada escenario unas pocas veces y registraremos la variación; no basaremos la conclusión en una captura aislada.

| Medida | Pregunta que responde |
|---|---|
| Memoria del conjunto de procesos atribuibles | ¿Se redujo el coste total del navegador? |
| Presión de memoria y swap | ¿La Mac tiene más margen durante el trabajo? |
| CPU inactiva y activa | ¿Los contextos abandonados siguen trabajando? |
| Respuesta de la página activa | ¿Editar, desplazarse y usar el 3D sigue siendo fluido? |
| Tiempo de cambio a una vista retenida | ¿Volver a un contexto reciente se siente inmediato? |
| Tiempo hasta poder usar una página liberada | ¿El coste de recarga es aceptable? |
| Recargas durante la jornada | ¿El ahorro interrumpe demasiado el trabajo? |
| Disco y crecimiento de caché | ¿El uso acumulado se mantiene acotado? |

No se sumarán indiscriminadamente métricas que contabilicen memoria compartida varias veces ni se mostrará una cifra inventada de RAM por pestaña.

El modelo y la RAM ya están definidos; falta medir la sesión de referencia antes de fijar un porcentaje objetivo. La condición de éxito será una mejora repetible en el escenario real, sin empeorar de forma relevante las tareas activas. Si no hay mejora, se ajusta la política o se reconsidera el enfoque.

### Escenarios de aceptación

1. **Cuentas:** el mismo sitio con cuentas distintas en Personal y Profesional no mezcla sesiones.
2. **Contextos:** Personal/Relax → Profesional/Belavi → Personal recupera cada selección.
3. **Persistencia:** crear, mover, archivar y cerrar; reabrir y recuperar estructura.
4. **Interrupción:** terminar inesperadamente la app durante el uso no corrompe la organización.
5. **Límites:** cerrar la última pestaña o eliminar el workflow seleccionado deja una interfaz válida.
6. **Recursos:** una página de prueba permite verificar ejecución, pausa y posterior liberación.
7. **Contenido en curso:** audio, llamadas, archivos y editores protegidos siguen la política acordada.
8. **Contraseñas:** Contraseñas de Apple completa los accesos mediante una integración soportada, selecciona correctamente entre cuentas y sigue funcionando tras reiniciar.
9. **Desarrollo:** depurar una tarea de Propulse/Belavi con las herramientas requeridas.
10. **Bloqueo:** comprobar bloqueo, excepciones y ausencia de roturas en acciones esenciales.
11. **Recuperación web:** un fallo de contenido permite restaurar la pestaña sin perder su workflow.
12. **Evolución:** actualizar la app y migrar metadatos conserva organización y perfiles.
13. **Exportación:** recuperar una copia de organización sin importar secretos.
14. **Sincronización, si corresponde:** dos Macs convergen tras edición y trabajo sin conexión según la política definida.

Se automatizarán las reglas de dominio, migraciones y decisiones de recursos donde aporten protección real. Los accesos personales, MFA y compatibilidad externa requieren validación en Mac. No se pedirá introducir secretos en este documento o en los mensajes del proyecto.

## 10. Seguridad y mantenimiento vinculados al alcance

Las páginas remotas no tendrán un puente genérico para ejecutar comandos, leer archivos o acceder a las credenciales de la app. Los permisos se asociarán al origen y al perfil.

Los errores de certificado no se resolverán desactivando verificaciones globalmente. Si el desarrollo local necesita excepciones, serán explícitas y acotadas.

Las reglas de bloqueo, vistas previas y registros tendrán límites de tamaño. Los diagnósticos registrarán estados y errores, evitando contenido de páginas y datos de acceso.

Cada actualización de la app probará aislamiento y restauración. Los cambios de macOS/WebKit exigirán revisar los sitios esenciales. Si se distribuye a otras personas, habrá un trabajo adicional de firma, notarización, actualizaciones y soporte.

El identificador de la app y los de sus perfiles deben permanecer estables entre versiones. El formato de datos se versionará desde el inicio para que mejorar el navegador no implique perder los workflows.

## 11. Cómo trabajaríamos juntos

Cada fase termina con algo observable: una app que abre los sitios, una estructura que se recupera, una política que libera recursos o un reporte de comparación. El avance se evaluará sobre esas entregas.

Yo puedo preparar arquitectura, código, pruebas y correcciones. La compilación y comprobación nativas de WebKit requieren una Mac con Xcode; el entorno de trabajo actual es Linux y no sustituye esa validación.

Se preparó un repositorio separado para este navegador, con destino https://github.com/S-Seipel/workflow-browser.git. El usuario indicó que los archivos y las subidas deben realizarse desde su Mac como S-Seipel, con autor Santiago Seipel. Configurar.command verifica esa identidad real mediante GitHub CLI antes de preparar claves o publicar. La identidad Git se configura solo en este repositorio. El entorno de esta sesión es Linux y no tiene acceso directo al disco de la Mac; se entrega la carpeta para descargar y ejecutar allí. Los proyectos de Propulse y Belavi son independientes de este repositorio.

Para el producto local propuesto no se necesita un servidor propio. Si luego se elige sincronización o integraciones conectadas, se definirán sus servicios, costes y mantenimiento por separado.

## 12. Respuestas incorporadas y decisiones pendientes

### Confirmado en la segunda tanda de respuestas

- MacBook Air M4, 16 GB, macOS 27.2.1 informado por el usuario.
- Entre 25 y 35 pestañas, en su mayoría conservadas para consultar ocasionalmente.
- Continuar usando Contraseñas de Apple.
- Incluir las herramientas básicas de desarrollo y seguir nuestra recomendación para completarlas.
- Recuperar todo al cerrar y abrir, y conservar las cuentas de los servicios.

### Aclaración resuelta

El usuario confirmó: se refiere a las cuentas. La implementación se centra en acceso y sesiones por perfil, sin sincronización continua de datos del navegador Chrome.

### Valores iniciales aplicados al prototipo, ajustables con el uso

- Los workflows de un perfil comparten cuentas; perfiles diferentes tienen almacenes separados.
- Las páginas inactivas pueden pausarse o liberarse. «Mantener activa» solicita continuidad para música, llamadas o tareas que deban continuar; se debe comprobar cada caso en macOS.
- Cerrar una pestaña la retira del workflow y permite reabrirla. Fijarla organiza su posición; protegerla contra recarga es una opción separada.
- Cerrar la ventana principal termina la app. Antes se comprueba la actividad conocida y se solicita confirmación si corresponde.

Queda por identificar qué sitios utilizan passkeys o llaves de seguridad y qué juegos adicionales deben incorporarse a las pruebas. No bloquea preparar el prototipo; sí afecta su compatibilidad final.

El nombre, los colores finales, los gestos adicionales y los paneles personalizados pueden decidirse más adelante. No bloquean la prueba técnica.

## 13. Primera entrega de implementación propuesta

La primera prueba nativa debe priorizar Contraseñas de Apple y los accesos requeridos. Una vez superada, se completa una app mínima con dos perfiles persistentes, dos workflows por perfil y pestañas reales. Permitirá comprobar inspección, reglas de bloqueo y tres acciones de recursos: presentar, pausar y liberar una página.

La acompañará una matriz con resultados reales: funciona, funciona con una condición aceptada o bloquea el proyecto. Solo después de esa comprobación se cerrará la arquitectura y se desarrollará la interfaz completa.

## 14. Registro inicial de implementación — Workflows 0.1

Se creó un proyecto Swift Package autónomo con interfaz SwiftUI/AppKit y motor WKWebView. Contiene el núcleo de perfiles/workflows/pestañas, organización persistente, retención global, navegación, manejo inicial de ventanas de acceso, archivos, reglas iniciales de bloqueo, ajustes y herramientas de validación.

El almacenamiento inicial se implementó como JSON versionado con escritura atómica y respaldo, en lugar de Core Data/SQLite. Para este primer conjunto de metadatos mantiene pocas dependencias y permite probar recuperación de forma portable. La evolución del almacenamiento queda aislada en SnapshotStore. El formato contiene organización y preferencias; WebKit administra aparte los datos de los sitios.

**Comprobado:** 36 pruebas XCTest del núcleo, compiladas y ejecutadas con Swift 6.0.3 en Linux, sin fallos. Los archivos nativos también pasaron análisis de sintaxis con el frontend de Swift dirigido a arm64-apple-macosx14.0. Se validaron scripts y el servidor de pruebas local.

**Pendiente:** chequeo de tipos con el SDK de macOS, ejecución de la interfaz, los accesos reales, autocompletado de Contraseñas de Apple y comparación de recursos con Chrome. Abrir la app Contraseñas no se considera integración automática.

Este avance inicia la fase 1 y prepara parte de la base de la fase 2. No cierra la prueba de viabilidad nativa ni convierte los requisitos pendientes en capacidades verificadas.

El paquete contiene README, Iniciar.command, scripts para construir dist/Workflows.app, fixtures locales y una matriz de compatibilidad marcada con los casos todavía no ejecutados. El siguiente paso operativo es compilar y correr ese paquete en la MacBook Air M4.

## 15. Preparación de Workflow Browser 0.2 — GitHub y actualizaciones

El usuario pidió el nombre Workflow Browser y conectar el proyecto con `S-Seipel/workflow-browser`. También pidió que cada push a `main` publique una nueva release y permita actualizar desde la aplicación. Aclaró que las subidas deben hacerse desde su Mac como S-Seipel, con autor Santiago Seipel. No se realizó ninguna escritura remota exitosa durante esta preparación.

La implementación usa Sparkle 2.11.0, fijado a esa versión estable, para la comprobación, descarga, verificación e instalación. El menú de la app y Ajustes incluyen «Buscar actualizaciones…». Las comprobaciones se habilitan por defecto; instalar automáticamente es una preferencia opcional del usuario.

El pipeline separa la validación nativa de la publicación: compila y prueba en un runner macOS ARM64 sin necesitar secretos; solo el trabajo de publicación utiliza la clave privada de firma. El ZIP y el feed se generan firmados, se comprueban y se suben a una release en borrador; la release pasa a publicada y latest cuando los archivos esperados están presentes. Un fallo conserva la publicación anterior.

La configuración inicial completa se ejecuta con `bash Configurar.command` desde la carpeta descargada en la Mac. Verifica S-Seipel y su ID, prepara Git local, compila y prueba, configura la firma, crea el commit, hace push a main y abre la app. La firma está documentada en `Docs/ACTUALIZACIONES.md` y se configura internamente mediante `scripts/configure-updates.sh`. La clave privada se conserva en el Llavero y se configura como secret de GitHub Actions; la pública se incorpora a la app al compilar. Ninguna clave privada se incluye en el repositorio o en la descarga de la app.

La app mantiene el identificador `local.workflows.browser`, la carpeta de datos y los identificadores de perfiles de la primera versión. El cambio de nombre y la sustitución del bundle no deben crear perfiles nuevos ni borrar sesiones.

La firma de actualizaciones de Sparkle no equivale a Developer ID ni a notarización de Apple. El prototipo continúa con firma ad hoc. La prueba de instalar una versión nueva, cancelar un cierre con actividad y recuperar la organización requiere ejecutar las dos versiones en macOS. Agregar el pipeline y el actualizador no sustituye esa comprobación.

## 16. Resultado de la primera publicación y correcciones posteriores

El 15 de diciembre de 2026, el usuario compiló y abrió la app en su Mac. El commit [423e0fa](https://github.com/S-Seipel/workflow-browser/commit/423e0fa7b491b696d7b604e9b9b01b2f86bf85e3) tiene autor y committer Santiago Seipel. GitHub Actions pasó 36 pruebas XCTest, compilación y empaquetado en macOS ARM64. El reintento iniciado por S-Seipel terminó con la [release 0.2.1, build 1.2](https://github.com/S-Seipel/workflow-browser/releases/tag/build-1.2) publicada. Los pendientes nativos de las secciones históricas 14 y 15 quedan actualizados por este resultado.

El usuario confirmó Google conectado después de cerrar con ⌘Q y reabrir. ChatGPT, LinkedIn, GitHub, separación de varias cuentas y medición con 25–35 pestañas siguen como pruebas distintas. No se adjudica una mejora de RAM frente a Chrome sin medirla.

La revisión posterior detectó que los cambios continuos de título podían aplazar indefinidamente el guardado y la liberación de vistas. La corrección mantiene el primer plazo pendiente. También unifica la protección de cargas y ventanas vinculadas para las acciones manuales, y permite liberar pestañas abiertas sin opener cuando se confirma que no conservan relación con la ventana de origen. Los resultados y sus límites están en [ESTADO_ACTUAL.md](ESTADO_ACTUAL.md).

`Publicar.command` simplifica las publicaciones desde la Mac como S-Seipel, sin volver a configurar claves ni reemplazar la app en ejecución. Cada push vuelve a pasar la validación nativa antes de publicar. La instalación desde la app requiere su comprobación real en la Mac.

El autocompletado integrado de Contraseñas de Apple continúa **no implementado**; abrir el gestor no satisface ese requisito. Las passkeys generales requieren la capacidad administrada de Apple y una organización del Apple Developer Program [7]. No se cambió el gestor solicitado ni se afirma que el plan completo esté cerrado mientras subsista esta limitación.

## Fuentes primarias

Documentación consultada el 15 de diciembre de 2026. Los requisitos, propuestas de producto y estimaciones son decisiones de planificación; las referencias sustentan las capacidades y restricciones externas.

1. [Apple — Almacenes persistentes para perfiles por UUID](https://developer.apple.com/documentation/webkit/wkwebsitedatastore/init(foridentifier:).md)
2. [Apple — Política de tareas para vistas inactivas](https://developer.apple.com/documentation/webkit/wkpreferences/inactiveschedulingpolicy-swift.property.md)
3. [Apple — Suspensión de reproducción multimedia](https://developer.apple.com/documentation/webkit/wkwebview/setallmediaplaybacksuspended(_:completionhandler:).md)
4. [Google — Políticas de OAuth 2.0](https://developers.google.com/identity/protocols/oauth2/policies)
5. [Apple — Contraseñas y autocompletado en navegadores compatibles](https://support.apple.com/en-us/120758)
6. [1Password — Universal Autofill en Mac](https://support.1password.com/mac-universal-autofill/)
7. [Apple — Permiso de passkeys para navegadores de macOS](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.web-browser.public-key-credential.md)
8. [Apple — Inspección de WKWebView con Safari Web Inspector](https://developer.apple.com/documentation/webkit/wkwebview/isinspectable.md)
9. [Apple — WKWebExtensionController](https://developer.apple.com/documentation/webkit/wkwebextensioncontroller.md)
10. [Apple — Reglas de bloqueo de contenido](https://developer.apple.com/documentation/webkit/wkcontentruleliststore.md)
11. [Chromium — API keys y restricciones de servicios de Chrome](https://www.chromium.org/developers/how-tos/api-keys/)
12. [Apple — WKDownload](https://developer.apple.com/documentation/webkit/wkdownload.md)
13. [Google — Ahorro de memoria y rendimiento de Chrome](https://support.google.com/chrome/answer/12929150?hl=es)
14. [Google — Exportación de favoritos de Chrome](https://support.google.com/chrome/answer/96816?hl=es)
15. [WebKit — Referencia de herramientas de Web Inspector](https://webkit.org/web-inspector/)
16. [Apple — Extensiones para utilizar Contraseñas en navegadores compatibles](https://support.apple.com/guide/passwords/get-extensions-mchlf7ac261e/mac)

17. [Sparkle — Integración, firma y publicación](https://sparkle-project.org/documentation/)
18. [Sparkle — Configuración del canal firmado](https://sparkle-project.org/documentation/customization/)
19. [GitHub — Eventos que disparan workflows](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows)
