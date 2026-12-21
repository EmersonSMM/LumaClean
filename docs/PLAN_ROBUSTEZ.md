# LumaClean: análisis y plan de robustez

Fecha: 21 de diciembre de 2026. Base revisada: commit `c64005e` (v1.2.0).

## Alcance y cómo leer la evidencia

- Revisado: `LumaCleanCore`, `LumaCleanApp` (lógica; del historial y de algunas cabeceras solo una parte) y los scripts de compilación e instalación.
- No revisado: el código antiguo `BuhoCloner*`; el tema visual; los tests solo por encima.
- **[P]** = comprobado con una sonda o comando en esta Mac. **[C]** = deducido leyendo el código, sin ejecutarlo.
- No se abrió la interfaz ni se hizo ninguna limpieza real.

Estado de partida:

- El núcleo compila y `./scripts/test.sh` pasa. **[P]**
- La interfaz **no compila en esta Mac**: solo hay Command Line Tools y faltan los plugins de macros de SwiftUI (`SwiftUIMacros`). **[P]**
- La app de `/Applications` está firmada ad-hoc, sin Team ID. **[P]**

## 1. Hallazgos críticos (pérdida de datos o daño al sistema)

| ID | Qué pasa | Dónde | Ev. |
|---|---|---|---|
| C1 | "Purgar RAM (1 clic)" cierra sin confirmar todo lo que no sea app con ventana: 80 de 94 procesos en la prueba, entre ellos Centro de control, Google Drive, OneDrive y agentes de Siri, Wi-Fi y AirPlay. Los "críticos" se comparan por nombre en inglés, así que en español no coinciden. Si `terminate()` falla envía SIGTERM. Ignora el modo simulación. | `RAMOptimizerEngine.swift:161-190, 234` | **[P]** lista de objetivos; **[C]** resto |
| C2 | Duplicados preselecciona **todas** las copias en toda la unidad (incluye `~/Library`, `/Library`, `/opt`). Un clic y confirmar puede llevarse archivos que las apps necesitan. | `DuplicateEngine.swift:132-136, 208` | **[C]** |
| C3 | Si falta una clave en `settings.json` (p. ej. al añadir un ajuste en una versión nueva) o el archivo está dañado, se restaura todo por defecto **y se sobrescribe**: se pierde la lista blanca. | `SettingsManager.swift:98-102` | **[P]** |
| C4 | `SecurityGuard` es una lista negra y permite borrar carpetas enteras: `~/Library/Application Support`, `Preferences`, `Containers`, `Group Containers`, `Mail`, `Safari`, `~/.aws`, `~/.config`. El Analizador de Disco las ofrece con un botón de papelera. | `SecurityGuard.swift:59-80` | **[P]** |
| C5 | Smart Scan trata como "elemento" carpetas raíz completas (`~/Library/Logs`, cachés de Safari, Descargas de Mail): al limpiar mueve la carpeta, no su contenido. | `SmartScanEngine.swift:202-211` | **[C]** |
| C6 | El diálogo de vaciar Papelera afirma que solo toca `~/.Trash`, pero también borra permanentemente las papeleras de discos externos. | `EmptyTrashModalView.swift:65`, `SystemMetrics.emptyTrash` | **[C]** |

## 2. Hallazgos altos (funciones rotas o que informan éxito falso)

| ID | Qué pasa | Ev. |
|---|---|---|
| A1 | Una carpeta que contenga un enlace simbólico hacia el sistema se rechaza entera: se valida el destino antes de saltar el enlace (`FileOperations.swift:70-75`). Frecuente en cachés y entornos de desarrollo. | **[P]** |
| A2 | Un enlace simbólico en la Papelera nunca se puede vaciar: queda "Vaciado incompleto" para siempre. | **[P]** rechazo; **[C]** efecto |
| A3 | "Cancelar" en Smart Scan y en el Analizador no cancela la tarea, solo oculta el progreso; los resultados aparecen después. | **[C]** |
| A4 | La purga de memoria usa `/usr/sbin/purge`, que sin root falla (**[P]**), pero siempre responde éxito. Si la RAM no baja, "liberado" es la suma de los procesos cerrados. | **[P]/[C]** |
| A5 | "Vaciar DNS": `killall -HUP mDNSResponder` necesita root; se ignora el fallo y se anuncia éxito. | **[C]** |
| A6 | Desinstalador: no hay casillas para elegir residuos. Los preseleccionados por nombre no se pueden excluir; contenedores compartidos y helpers no se pueden incluir. El botón muestra el tamaño total, incluido lo que no se borrará. | **[C]** |
| A7 | Desinstalador: asocia archivos por el nombre visible de la app (subcadena en servicios, helpers y contenedores; carpeta exacta preseleccionada en Application Support, Caches y Logs). Nombres genéricos pueden arrastrar datos de otra app. | **[C]** |
| A8 | Privacidad: la ruta del historial de Safari apunta dentro del contenedor (Safari lo guarda en `~/Library/Safari`); solo lee el perfil `Default`; anuncia Firefox sin implementarlo; borra bases con el navegador abierto, sin `-wal`/`-journal`; preselecciona cookies (cierra sesiones) y las manda a la Papelera. | **[C]** (rutas por confirmar en equipo) |
| A9 | Analizador de Disco: en "Todo el volumen" las rutas empiezan por `/System/Volumes/Data` y ninguna carpeta se marca como crítica. No se puede profundizar más de tres niveles. | **[C]** |
| A10 | El modal de vaciado se cierra antes de mostrar su barra de progreso. | **[C]** |

## 3. Hallazgos medios (ajustes que no hacen lo que dicen, UX)

- El selector de idioma no hace nada: `LumaStrings` no se usa en ninguna vista. **[P]** (búsqueda)
- La retención del historial solo se aplica al cambiar el selector, nunca "automáticamente". **[P]** (búsqueda)
- `showMenuBarIcon` no tiene efecto; "mantener en segundo plano" no tiene interruptor. **[P]** (búsqueda)
- La casilla de grupo "Papelera" aparece marcada aunque sus elementos no lo estén. **[C]**
- El resumen de Smart Scan mezcla tamaño total seleccionado con número de archivos filtrados. **[C]**
- En el diálogo de confirmación, Enter activa la acción destructiva y no se listan los archivos. **[C]**
- "Limpiar todo el historial" no pide confirmación. **[C]**
- El Gestor de Inicio dice mostrar Login Items pero solo lista LumaClean. **[C]**
- Textos que dicen "purgar/permanente" cuando el destino por defecto es la Papelera. **[C]**
- Restablecer ajustes borra la lista blanca sin avisarlo. **[C]**
- `SettingsManager` se lee y escribe desde varios hilos sin protección. **[C]**

## 4. Mantenibilidad

- `BuhoCloner` (app antigua, sus scripts y targets) sigue en el repo y rompe `swift build`. **[P]**
- Tres formas de compilar (SwiftPM, lista manual de archivos en `build_lumaclean.sh`, `build.sh`).
- Tests en un runner propio que aborta al primer fallo; no hay XCTest ni CI.
- `LumaCleanViewModel` concentra todos los módulos (unas 1.280 líneas).
- El README afirma más de lo que el código cumple.

## 5. Permisos: situación y propuesta

Situación:

- La firma ad-hoc hace que cada recompilación pueda perder el Acceso total al disco. **[P]** firma; efecto conocido de macOS.
- Al arrancar se consultan Papelera, volúmenes e ítems de inicio antes de terminar el onboarding, lo que puede provocar diálogos sin contexto; las consultas de disco se repiten cada pocos segundos. **[C]**
- El `Info.plist` declara Apple Events, Fotos y administración del sistema, y no se encontró código que los use. **[C]**
- No se contempla el permiso "Gestión de apps" (macOS 13+), que puede afectar al desinstalador. Por probar.
- El banner de Acceso total al disco trata todo como bloqueado aunque la mayoría de funciones no lo necesiten.

Propuesta:

1. Un único `PermissionCenter` con estado por capacidad: concedido, denegado, sin pedir, no necesario.
2. Matriz función → permiso. Cada pantalla pide solo lo suyo, en el momento de usarlo, explicando para qué, y funciona en modo parcial si se deniega.
3. Nada protegido se toca al arrancar.
4. Quitar las descripciones de uso que sobren.
5. Firma estable (certificado Apple Development como mínimo; Developer ID y notarización para distribuir).
6. Administrador: mantener la autorización puntual actual (está bien acotada) y no instalar un helper permanente.

## 6. Plan de trabajo

Cada fase termina con la app compilando, tests en verde y una comprobación manual. Tamaño relativo: S, M, L.

### Fase 0. Poder construir y probar (M)
- Instalar Xcode (requisito para compilar la interfaz aquí).
- Retirar `BuhoCloner`; dejar SwiftPM como única definición y que el script de empaquetado la use.
- Migrar los tests a XCTest o Swift Testing; CI en GitHub Actions con runner macOS.
- **Hecho cuando:** un clon limpio compila la app completa y la CI pasa.

### Fase 1. Detener el riesgo (L)
- C1: quitar el cierre automático; solo apps elegidas por el usuario, con confirmación, sin SIGTERM y respetando simulación.
- C2: nada preseleccionado; excluir `Library`, `/Applications`, `/opt` por defecto.
- C3: decodificar con valores por defecto por campo; respaldar el archivo antes de sobrescribir.
- C4: pasar a **lista de permitidos por módulo** (cada motor solo puede borrar dentro de sus raíces).
- C5: borrar contenido, nunca la carpeta raíz.
- C6: texto y alcance coherentes, listando qué discos se vacían.
- Cada punto con su test de regresión sobre carpetas temporales.

### Fase 2. Resultados honestos (M)
- A1–A5 y A10: enlaces simbólicos, cancelación real, mensajes basados en el resultado de cada comando, progreso visible.

#### Estado de la Fase 2 (2026-12-21): aplicada en el código, sin confirmar en git

- A1–A5 y A10 corregidos. A1, A2, A5 y los mensajes tienen regresiones; A3 y A10 son de interfaz y no tienen prueba automática.
- A4: se eliminó la llamada a `/usr/sbin/purge`; "liberado" es solo la diferencia medida.
- A5: sin administrador, "Vaciar DNS" informa que quedó incompleto y muestra el comando. La elevación queda para la Fase 3.

### Fase 3. Permisos (M)
- La propuesta de la sección 5.

#### Estado de la Fase 3 (2026-12-21): aplicada en el código, sin confirmar en git

- `System/PermissionCenter.swift` define qué función aprovecha cada permiso; cada pantalla solo avisa de lo suyo y permite continuar sin él.
- La Papelera no se lee en segundo plano hasta terminar el onboarding y tener Acceso total al disco.
- Se quitaron las declaraciones de Apple Events, Fotos y administración del sistema.
- "Vaciar DNS" ofrece completar con autorización puntual de administrador; no hay helper permanente.
- Firma: la ad-hoc ahora avisa al empaquetar. **Pendiente:** firmar con un certificado propio (requiere tu identidad).
- Por probar en un equipo: el permiso "Gestión de apps" al desinstalar y los diálogos reales de macOS.

### Fase 4. Completar funciones (L)
- Desinstalador con casillas y coincidencia estricta por bundle ID (A6, A7).
- Privacidad: rutas reales, perfiles, navegador cerrado, borrado coherente (A8).
- Analizador (A9) y los ajustes de la sección 3: implementar o quitar.

#### Estado de la Fase 4 (2026-12-21): aplicada en el código, sin confirmar en git

- A6 y A7: casillas en el Desinstalador; coincidencia por identificador; lo hallado solo por nombre no se marca.
- A8: historial de Safari en `~/Library/Safari`, todos los perfiles, navegador cerrado, borrado permanente con `-wal`/`-shm`. De Firefox solo cookies (su historial comparte base con los marcadores).
- A9: carpetas críticas por ruta canónica; los niveles profundos se cargan al entrar.
- Sección 3: se quitó el selector de idioma (la traducción queda sin hacer); el resto de puntos se implementó.
- Por confirmar en un equipo: rutas de cada navegador y todo lo que es solo interfaz.

### Fase 5. Arquitectura y distribución (M)
- Dividir el view model por módulo; concurrencia estricta de Swift 6.
- Firma, notarización y README ajustado a lo que hay.

#### Estado de la Fase 1 (2026-12-21): aplicada en el código, sin confirmar en git

- C1–C6 corregidos. Las pruebas del núcleo pasan (`./scripts/test.sh`), con regresiones nuevas en `DataLossTests.swift`.
- C4: el alcance por módulo está en `Security/DeletionScope.swift` y es obligatorio para borrar.
- Cambios de comportamiento: Duplicados y Archivos Grandes ya no muestran resultados de `~/Library`, `/Library`, `/Applications` ni `/opt` (salvo que el escaneo empiece dentro); las carpetas ocultas del usuario no se borran desde ellos.
- Sin verificar: la interfaz solo se comprobó por tipos (falta Xcode); no se ha probado en la app en ejecución.
- La app instalada en `/Applications` sigue siendo la anterior: hasta reconstruirla, no usar en ella "Purgar RAM", "Duplicados" ni el borrado del Analizador de Disco.

## 7. Decisiones pendientes

1. ¿Instalar Xcode, o compilar solo en CI?
2. ¿Eliminar `BuhoCloner` del repo?
3. ¿Uso personal o distribución? Define si hace falta Developer ID.
4. ¿Inglés de verdad o solo español?
5. ¿Conservar "Purgar RAM"? En macOS aporta poco; la recomendación es reducirlo a ver procesos y cerrar los que elijas.

## Estado de la Fase 5 (2026-12-21) — parcial

Hecho: README alineado con el comportamiento real (secciones históricas marcadas, permisos, alcance por módulo, firma y notarización), `scripts/prueba.py` para probar sin Xcode, y corrección del bucle de CPU de `MenuBarExtra(isInserted:)` detectado en la prueba manual.

Pendiente, depende de decisiones tuyas (sección 7): instalar Xcode para poder compilar la app de forma normal, firmar con tu certificado Developer ID, dividir `LumaCleanViewModel` y pasar a concurrencia estricta de Swift 6, y decidir si se elimina el código heredado `BuhoCloner`.
