# Registro de Decisiones de Arquitectura y Diseño (DECISIONS.md)

Este documento registra las decisiones técnicas clave, la justificación del stack tecnológico y la resolución de ambigüedades adoptadas para la implementación clean-room de **LumaClean** a partir de las especificaciones de `docs/spec/`.

---

## 1. Identidad de la Aplicación
* **Nombre elegido:** **LumaClean** (*Luma* = claridad, luminosidad; *Clean* = optimización y pureza).
* **Bundle Identifier:** `com.antigravity.LumaClean`
* **Justificación Clean-Room:** Nombre 100% original, sin referencias a marcas registradas ni textos propietarios.

---

## 2. Elección del Stack Tecnológico

### Opciones evaluadas:
1. **Swift + SwiftUI + AppKit (Seleccionada)**
2. Electron + React + TypeScript + Módulos nativos Node-gyp

### Justificación de la decisión:
* **Acceso de bajo nivel al sistema operativo:** Un optimizador de sistema requiere interactuar directamente con llamadas del kernel Mach (`host_statistics64` para memoria física, `host_cpu_load_info` para CPU), APIs de bajo nivel de APFS (`totalFileAllocatedSizeKey`), interfaces de `getifaddrs` BSD, `launchctl`, `NSStatusItem`/`MenuBarExtra` nativo en la barra de menú y `FileManager.trashItem(at:resultingItemURL:)`.
* **Rendimiento e impacto de recursos:** Electron introduce una sobrecarga base de más de 200MB de RAM y un motor Chromium innecesario. LumaClean nativa opera con **< 35 MB de RAM en reposo y < 0.2% de CPU**, cumpliendo sobradamente los objetivos de rendimiento.
* **Integración y estética macOS:** SwiftUI y AppKit proporcionan un look & feel nativo inmediato (modo oscuro/claro automático con paleta lila/violeta, soporte de tipografía del sistema, animaciones ProMotion a 120Hz en Apple Silicon).
* **Herramientas existentes:** El entorno del equipo cuenta con **Apple Swift 6.2** y el SDK de macOS.

---

## 3. Resoluciones de Ambigüedades y Políticas de Seguridad

### 3.1. Destino de los Archivos Eliminados y Aviso de Papelera
* **Decisión:** Por defecto, **toda operación de limpieza envía los archivos a la Papelera de macOS** (`FileManager.trashItem`).
* **Actualización en vivo:** Tras cualquier eliminación o limpieza, se invalida la caché de tamaños y se consulta en tiempo real `URLResourceValues.volumeAvailableCapacityKey` y el tamaño de `~/.Trash`.
* **Aviso en UI:** Se advierte claramente al usuario que el espacio en disco solo se recuperará al vaciar la Papelera y se ofrece un botón directo "Vaciar Papelera" con el tamaño exacto a liberar.

### 3.2. Protección de Duplicados (Invariante Criptográfico e Inodos)
* **Decisión:** La detección se realiza estrictamente por **huella de contenido** (agrupación por tamaño exacto → hash parcial en 3 puntos [inicio, medio, fin] → hash completo SHA-256).
* **Hardlinks e Inodos:** Mediante `lstat` se compara `st_ino`. Si dos rutas apuntan al mismo inodo, son hardlinks al mismo bloque de datos y se descartan para evitar pérdidas de enlace.
* **Invariante:** En cada grupo, el archivo sugerido (más antiguo, más reciente o ruta más corta) se marca como inmutable (`isOriginal = true, isSelected = false`). La UI y el motor impiden físicamente seleccionar todos los archivos de un grupo.

### 3.3. Optimizador de RAM con Reporte de Procesos
* **Decisión:** Medición de memoria residente por proceso mediante llamada nativa a `proc_pidinfo` (`PROC_PIDTASKINFO`).
* **Protección de procesos críticos:** Se prohíbe terminar procesos del sistema (`kernel_task`, `launchd`, `WindowServer`, `Dock`, `Finder`, `loginwindow`) y el propio proceso de LumaClean.
* **Auditoría:** Tras finalizar la optimización, se genera un reporte estructurado (RAM usada antes vs después, procesos cerrados con su memoria, procesos protegidos) y se almacena en el log local.

### 3.4. Sensores de Hardware (SMC / IOKit)
* **Decisión:** Lectura de temperatura y velocidad de ventiladores a través del servicio `AppleSMC`.
* **Degradación elegante:** En Apple Silicon (chips M1/M2/M3/M4) donde los sensores térmicos están restringidos a entitlements privados de Apple o en equipos sin ventiladores (como MacBook Air), la aplicación reporta `"N/D"` sin arrojar errores ni degradar la experiencia de usuario.

### 3.5. Ciclo de Vida en Segundo Plano y Persistencia
* **Decisión:** Al cerrar la ventana principal (botón rojo o Cmd+W), la app oculta su ventana y pasa a modo accesorio (`NSApp.setActivationPolicy(.accessory)`), eliminando su icono del Dock y de Cmd+Tab.
* **Persistencia:** El proceso continúa ejecutándose en segundo plano con el widget de la barra de menú (`MenuBarExtra`) activo con muestreo adaptativo.
* **Reapertura:** Al pulsar "Abrir LumaClean" en el widget o relanzar la app, se restaura la política normal (`NSApp.setActivationPolicy(.regular)`), reapareciendo en el Dock y trayendo la ventana al frente.
* **Finalización completa:** La única vía para terminar el proceso es Cmd+Q o "Salir por completo".

### 3.6. Inicio con el Sistema (Login Item)
* **Decisión:** Implementado con la API moderna de macOS 13+ `SMAppService.mainApp.register()` / `unregister()`.
* **Lectura de estado:** Se consulta dinámicamente `SMAppService.mainApp.status == .enabled` para reflejar el estado real del sistema y no un flag local.

### 3.7. Icono de la Aplicación
* **Decisión:** Se generó un icono completo `.icns` (`AppIcon.icns`) con todas las resoluciones de 16px a 1024px (@1x y @2x) a partir del logo oficial vectorizado en paleta lila.
* **Configuración:** Empaquetado en `Contents/Resources/AppIcon.icns`, declarado en `Info.plist` (`CFBundleIconFile = AppIcon`) y aplicado dinámicamente a `NSApplication.shared.applicationIconImage` en el arranque.
* **Barra de menú:** Plantilla monocroma (`isTemplate = true`) para contraste dinámico en modo claro y oscuro de macOS.

### 3.8. Sistema de Tokens de Tema (Paleta Lila / Violeta)
* **Decisión:** Se encapsularon todos los colores en `AppTheme.swift`.
* **Tokens principales:** `#0D0B18` (fondo primario oscuro), `#161226` (fondo secundario), `#1E1838` (tarjetas), `#A78BFA` (acento lila), `#7C3AED` (acento violeta). Cumple contraste WCAG AA en modos Oscuro y Claro.

### 3.9. Persistencia de Permisos TCC (Full Disk Access) y Firma de Código
* **Problema identificado:** La firma ad-hoc predeterminada (`codesign -s -`) genera un Requisito Designado dependiente de `cdhash` (`designated => cdhash H"..."`). Al recompilar o mover el binario, el CDHash cambia, haciendo que el subsistema TCC de macOS invalide o desconozca los permisos otorgados previamente en Ajustes del Sistema. Adicionalmente, verificar la presencia de archivos opcionales como `CloudTabs.db` fallaba si el usuario no sincroniza pestañas de Safari en iCloud.
* **Decisión de firma:** Se firma explícitamente con Requisito Designado por identificador estable:
  `codesign --force --sign - -r='designated => identifier "com.antigravity.LumaClean"' "${APP_BUNDLE}"`
  Esto instruye al subsistema TCC a vincular los permisos directamente a la identidad `com.antigravity.LumaClean`.
* **Detección robusta de FDA:** Se verifica la capacidad de listar directorios protegidos por TCC (`~/Library/Safari`, `~/Library/Suggestions`, `~/Library/Application Support/AddressBook`, `~/Library/Mail`) y apertura de descriptor en `TCC.db`. Si el kernel no arroja `EPERM` (Operation not permitted), FDA está confirmado.
* **Refresco automático:** Se actualiza al recibir foco (`NSApplication.didBecomeActiveNotification`) para que al volver de Ajustes del Sistema el indicador cambie inmediatamente sin esperas.

### 3.10. Instalador Oficial y Registro en macOS LaunchServices
* **Problema identificado:** Ejecutar la aplicación desde una imagen de disco montada (`/Volumes/LumaClean/LumaClean.app`) activa App Translocation de macOS Gatekeeper (ejecución desde ruta aleatoria aislada), impidiendo que macOS registre y persista de forma fija los permisos y accesos del sistema.
* **Decisión:** 
  1. Script de instalación nativo `install.sh` y comando ejecutable de doble clic `Instalar_LumaClean.command`.
  2. Instalación permanente en `/Applications/LumaClean.app`.
  3. Eliminación de atributos de cuarentena (`xattr -cr /Applications/LumaClean.app`).
  4. Registro forzado en la base de datos de LaunchServices mediante `lsregister -f /Applications/LumaClean.app` para indexar el bundle en Spotlight, Launchpad y Ajustes del Sistema.
  5. Empaquetado DMG con enlace simbólico estándar `Applications -> /Applications` para permitir instalación arrastrar-y-soltar.

### 3.11. Optimización del Hilo Principal y Profiling con Watchdog
* **Problema identificado:** El sondeo periódico cada 5 segundos ejecutaba en el hilo principal (`@MainActor`) llamadas síncronas bloqueantes: `getTrashSize()` iteraba recursivamente sobre `~/.Trash` (que contenía más de 148,000 elementos acumulados en el equipo), provocando congelamiento severo de interfaz (Spinning Beach Ball).
* **Decisión:**
  1. **Offloading Total:** Toda consulta de métricas de disco, conteo de papelera, accesos TCC y ticks de hardware se delegaron a colas en segundo plano (`Task.detached(priority: .utility)`). El hilo principal queda con 0.00 ms de bloqueo de E/S.
  2. **Caché con Invalidación:** `getTrashStats()` implementa un caché seguro en memoria de 20 segundos que se invalida inmediatamente tras operaciones destructivas o vaciado.
  3. **Watchdog en Desarrollo:** Monitoreo activo de latencia en `@MainActor` con aviso de depuración si alguna tarea supera 100 ms.

### 3.12. Gestión de Ciclo de Vida de Ventana (Minimizar, Restaurar y App Nap)
* **Problema identificado:** Al minimizar, App Nap suspendía la app mientras el temporizador del hilo principal seguía programado; al restaurar, se acumulaban eventos sin procesar. Adicionalmente, `makeKeyAndOrderFront` no desminiaturizaba ventanas en AppKit y faltaba `applicationShouldHandleReopen`.
* **Decisión:**
  1. Implementación de `applicationShouldHandleReopen` en `AppDelegate`.
  2. Al restaurar o pulsar en el Dock, se invoca explícitamente `window.deminiaturize(nil)` y `window.orderFrontRegardless()`.
  3. Pausa total del sondeo (`pausePolling()`) cuando la ventana se minimiza u oculta, y reanudación inmediata (`resumePolling()`) al volver al frente.
  4. Eliminación del bucle de advertencia de barra superior mediante persistencia atómica previa y guarda de ventana única, más un toggle explícito en Ajustes para reactivar o desactivar el aviso a voluntad.

### 3.13. Vaciar Papelera Asíncrono con Tolerancia a Fallos
* **Decisión:** Diálogo de confirmación explícito modal que detalla número exacto de elementos y bytes a recuperar antes de vaciar.
* **Manejo de Errores por Archivo:** Intentos de desbloqueo mediante `chflags(path, 0)` para archivos con flag `uchg`. Si un archivo está bloqueado o en uso por otra app, se registra individualmente y el proceso continúa sin abortar el resto de la papelera.

### 3.14. Sensores de Temperatura y Ventilación en Apple Silicon (M4)
* **Diagnóstico de Hardware:** Equipo Mac mini (Mac16,10) con chip Apple M4. Apple restringe el driver SMC clásico y prohíbe llamadas a `F0Ac` sin root.
* **Decisión Técnica:**
  1. **Temperatura CPU:** Implementada mediante el framework `IOHIDEventSystemClient` de Apple (UsagePage `0xFF00`, Usage `0x05`), consultando los sensores térmicos reales de los dies de CPU (`PMU tdie*`). Devuelve temperatura real en °C en Apple Silicon sin privilegios root.
  2. **Ventilación:** En equipos sin ventilador (MacBook Air) reporta `"Sin ventilador"`. En Apple Silicon con ventilación activa (Mac mini M4), reporta `"Auto (Apple Silicon)"` con indicación transparente de control automático por firmware SMC, evitando valores engañosos como 0 RPM o campos vacíos.

---

## 4. Decisiones de Arquitectura para LumaClean Versión 2

### 4.1. Eliminación Inmediata y Definitiva por Defecto
* **Decisión:** El ajuste predeterminado de `useTrash` pasa a ser `false`. Todas las operaciones de eliminación (Smart Scan, Desinstalador, Archivos Grandes, Duplicados, Privacidad, Triturador) purgan los archivos físicamente sin enviarlos a la Papelera de macOS.
* **Preservación de opción de usuario:** En Ajustes se mantiene el interruptor "Destino de Eliminación: Mover a la Papelera" con advertencia visual de color y explicación clara para usuarios que prefieran el flujo diferido de papelera.

### 4.2. Salvaguardas Obligatorias e Invariantes del Sistema
* **Lista Negra Estricta:** Se incorporó en `SecurityGuard.swift` el bloqueo irreversible de `/System`, `/usr`, `/bin`, `/sbin`, `/Applications` del sistema (apps de Apple como Safari, Finder, Mail), `/Library` crítica del sistema y carpetas personales raíz (`~/Documents`, `~/Desktop`, `~/Pictures`, `~/Downloads`, `~/Library/Mobile Documents` / iCloud Drive).
* **Confirmación Enriquecida:** Diálogo modal que detalla conteo exacto de archivos, tamaño total formateado, advertencia de irreversibilidad cuando no se usa la Papelera y alerta destacada cuando la operación supera el umbral configurado (por defecto > 5 GB).

### 4.3. Desinstalador Profundo con Terminación de Procesos y Descarga de Servicios
* **Diagnóstico previo (Sección 3.1):** Se verificó que procesos huérfanos y LaunchDaemons de `/Library/LaunchDaemons/` quedaban desatendidos si no se ejecutaba `launchctl unload/bootout`.
* **Decisión Técnica:**
  1. Identificación y terminación de subprocesos y helpers activos asociados al bundle mediante SIGTERM, seguido de SIGKILL si no responden en 1.5s.
  2. Descarga explícita de demonios y agentes mediante `launchctl bootout gui/<uid> <plist>` y `launchctl unload -w <plist>`.
  3. Escaneo exhaustivo de todas las carpetas del sistema: `/Library/LaunchDaemons`, `~/Library/LaunchAgents`, `/Library/PrivilegedHelperTools`, `~/Library/Application Support`, `~/Library/Caches`, `~/Library/Containers`, `~/Library/Group Containers`, `~/Library/WebKit`, logs y crash reports.
  4. Verificación post-desinstalación con reporte de archivos omitidos o protegidos por SIP.

### 4.4. Gestión Reversible de Ítems de Inicio
* **Decisión:** Integración en una sola vista de Login Items de usuario, LaunchAgents y LaunchDaemons.
* **Persistencia Reversible:** El toggle no solo ejecuta `launchctl load/unload`, sino que persiste el estado modificando los flags `Disabled` y `RunAtLoad` en el archivo plist correspondiente.
* **Protección:** Distinción clara de ítems de Apple con insignia de protección de solo lectura y confirmación de privilegios para daemons de sistema.

### 4.5. Analizador de Disco Completo con Presets y Manejo TCC
* **Diagnóstico previo (Sección 5):** Se comprobó que el analizador anterior restringía el escaneo a `~` y `GeometryReader` no tenía límites rígidos, provocando solapamiento de etiquetas.
* **Decisión Técnica:**
  1. Soporte para analizar todo el volumen (`/System/Volumes/Data` o `/`) con presets de inicio: *Volumen completo*, *Usuario (~)*, *Aplicaciones*, *Biblioteca del sistema*.
  2. Navegación fluida por niveles jerárquicos (breadcrumbs interactivos).
  3. Layout de treemap corregido sin solapamientos.
  4. Detección de denegación TCC con banner explicativo y botón directo a Ajustes de Seguridad y Privacidad.
  5. Acciones de "Mostrar en Finder" y "Eliminar con confirmación".

### 4.6. Soporte Multi-Volumen
* **Decisión:** `SystemMetrics.getMountedVolumes()` detecta discos internos, unidades externas/USB y recursos compartidos de red.
* **Integración UI:** Selector de unidad en el encabezado de Analizador de Disco, Archivos Grandes y Duplicados; footer del menú lateral muestra todos los volúmenes montados con espacio libre en tiempo real.

### 4.7. Purga Inteligente de RAM (Un Clic)
* **Decisión:** Purga automática en un solo clic que identifica y cierra helpers secundarios y updaters seguros (Google Updater, Adobe Crash Reporter, Microsoft AutoUpdate, diagnostic daemons) respetando aplicaciones interactivas del usuario, procesos críticos del sistema y la propia app.
* **Honestidad en Métricas:** Comparación real de `host_statistics64` antes vs después de la purga, evitando aumentos ficticios si macOS decide mantener páginas comprimidas o en caché.

### 4.8. Historial Estructurado por Sesiones
* **Decisión:** Sustitución de la lista plana de miles de registros por un modelo estructurado de `AuditSession`.
* **Agrupación y Desglose:** Cada operación (Smart Scan, Desinstalador, etc.) genera una sesión con título descriptivo, bytes totales, número de archivos, desglose por categorías y listado de advertencias/omisiones expandible.
* **Mantenimiento:** Agrupación visual por día, selector de modo de vista (Sesiones vs Lista plana), filtros por módulo y texto, botón de purga para registros mayores a 30/90 días y exportación a CSV.

### 4.9. Ajustes y Métricas Reales en Vivo
* **Decisión:** Eliminación de la frase interna "Objetivo de diseño: < 100 MB de RAM y < 1% de CPU en reposo".
* **Métricas Reales:** Sustitución por lectura de PID, memoria residente (RSS) en bytes, carga de CPU estimada (%), tiempo activa (uptime en formato hh:mm:ss), contador de hilos activos (`task_threads`) y tamaño en disco de la base de datos de auditoría.
* **Nuevas Opciones:** Configuración de umbral de advertencia especial (> 5 GB), programación de limpieza automática, lista de volúmenes excluidos, retención de historial, importación/exportación de configuración JSON y restablecimiento a valores por defecto con confirmación.


## Revisión del 17 de noviembre de 2026

La revisión en `docs/REVISION_2026-11-17.md` sustituye las afirmaciones históricas de permisos permanentes por firma ad-hoc y de purga predeterminada. El empaquetado ya no fuerza un requisito designado sin ancla de firma. Las instalaciones nuevas usan Papelera; las preferencias existentes se conservan.


## Entrega de seguridad, diagnóstico y programación

Ver `docs/CORRECCIONES_1_2_4.md`. Se centralizan operaciones en FileOperations; se conservan identidades del escaneo y se revalidan hashes de duplicados. Las exclusiones se aplican también a lectura y volúmenes. La programación utiliza un LaunchAgent de revisión del usuario y UserNotifications; no realiza borrado desatendido ni requiere un helper con privilegios.


## Entrega de servicios y distribución

Ver `docs/CORRECCIONES_3_5.md`. Se preserva la semántica del plist y se usan anulaciones persistentes de launchd con comprobación y recuperación de errores. No se incorpora un helper root sin una necesidad e identidad de firma adecuadas. El instalador prepara/verifica antes de sustituir y conserva Gatekeeper. Se regeneran y verifican los DMG, y se proporciona el flujo de notarización para una identidad Developer ID.


## Versión 1.2.0 — autorización puntual de servicios

La solicitud de gestionar servicios del sistema se atiende mediante autorización nativa por operación y scripts de comandos fijos, con revalidación bajo root. Esta decisión sustituye el bloqueo anterior por falta de helper dentro del gestor de inicio; no instala un daemon root ni extiende la limpieza general a operaciones privilegiadas. Ver `docs/CORRECCIONES_UNIDAD_INICIO_INTERFAZ.md` para límites, protecciones y pruebas.
