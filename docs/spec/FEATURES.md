# Especificación de Funcionalidades (FEATURES.md)
*Mapeo y catalogación técnica de funcionalidades de BuhoCleaner v1.16.4 para la implementación clean-room de LumaClean.*

---

## 1. Módulo: Smart Scan / Flash Clean (Limpieza Rápida)
* **Estado del hallazgo:** Confirmado (vía inspección de símbolos en `Core.framework` y `DesktopApplication.framework`).
* **Propósito:** Detección y purga integral y no destructiva de archivos prescindibles acumulados por el sistema operativo y las aplicaciones.
* **Subcategorías:**
  1. *Cachés de Usuario:* Archivos generados dinámicamente en `~/Library/Caches` para acelerar la ejecución, seguros de regenerar.
  2. *Registros y Diagnósticos del Sistema:* Archivos de log en `~/Library/Logs` y `/Library/Logs/DiagnosticReports`.
  3. *Papelera:* Elementos descartados por el usuario alojados en `~/.Trash`.
  4. *Basura de Xcode:* Datos derivados (`DerivedData`), archivos de compilación empaquetados (`Archives`) y cachés de soporte de dispositivos iOS.
  5. *Descargas y Caché de Correo:* Adjuntos descargados localmente por clientes de correo (Apple Mail, Spark, Microsoft Outlook).
  6. *Cachés de Navegadores Web:* Archivos temporales de Safari, Chrome, Firefox, Brave y Edge.
* **Opciones y Modos:**
  * Escaneo rápido con cálculo de tamaño total y por categoría.
  * Capacidad de deseleccionar elementos o carpetas individuales antes de proceder a la limpieza.
  * Resumen post-limpieza con cantidad exacta de bytes liberados.

---

## 2. Módulo: Desinstalador Completo de Aplicaciones (App Uninstaller)
* **Estado del hallazgo:** Confirmado (vía `Core.AppFileFinder`, `Core.AppJunkFinder`, `Core.AppBundleLoader`).
* **Propósito:** Eliminar no sólo el paquete `.app` principal, sino todos los archivos residuales esparcidos por el sistema de archivos de macOS.
* **Capacidades:**
  * Descubrimiento automático de aplicaciones en `/Applications` y `~/Applications`.
  * Identificación de Bundle ID (`CFBundleIdentifier`), versión legible (`CFBundleShortVersionString`) e icono nativo.
  * Mapeo de restos:
    * Carpetas de soporte (`~/Library/Application Support/<AppName>` y `<BundleID>`).
    * Cachés específicas (`~/Library/Caches/<BundleID>`).
    * Preferencias (`~/Library/Preferences/<BundleID>.plist`).
    * Contenedores Sandbox (`~/Library/Containers/<BundleID>`).
    * Contenedores Compartidos (`~/Library/Group Containers/*.<BundleID>`).
    * Estados guardados (`~/Library/Saved Application State/<BundleID>.savedState`).
    * Registros de aplicación (`~/Library/Logs/<AppName>`).
    * Almacenamiento WebKit y HTTP (`~/Library/WebKit/<BundleID>`, `~/Library/HTTPStorages/<BundleID>`).
  * Desinstalación selectiva o completa con confirmación.

---

## 3. Módulo: Archivos Grandes y Antiguos (Large & Old Files)
* **Estado del hallazgo:** Confirmado (vía `Core.LargeFileFinder`).
* **Propósito:** Descubrir ficheros de gran volumen que consumen cuota de almacenamiento excesiva.
* **Capacidades:**
  * Filtrado por umbrales de tamaño: `>50 MB`, `>100 MB`, `>500 MB`, `>1 GB`.
  * Filtrado por fecha de última modificación (antiguos sin acceso reciente).
  * Clasificación automática por tipo MIME / extensión:
    * Vídeos, Audio, Archivos Comprimidos/Imágenes de disco, Documentos, Otros.
  * Acción de revelado directo en Finder (`revealInFinder`).
  * Selección manual con borrado por lotes.

---

## 4. Módulo: Archivos Duplicados (Duplicate Finder)
* **Estado del hallazgo:** Confirmado (vía `Core.DuplicateFileFinder`, `Core.Duplicate`).
* **Propósito:** Localizar copias redundantes con contenido bit a bit idéntico.
* **Capacidades:**
  * Escaneo en carpetas objetivo (por defecto `~/Downloads`, ampliable a todo el Home).
  * Agrupación por clústeres de hash idéntico.
  * Selección inteligente (*Auto-Select*): Marca automáticamente las copias duplicadas dejando intacto el archivo original más antiguo.
  * **Regla de Seguridad Invariable:** Nunca permitir que se seleccionen simultáneamente todas las copias de un grupo (impedir pérdida de datos accidental).

---

## 5. Módulo: Elementos de Inicio (Startup Items & Daemons)
* **Estado del hallazgo:** Confirmado (vía `Core.LaunchItem`, `Core.LaunchItemType`).
* **Propósito:** Visualizar y controlar qué programas y servicios se inician durante el arranque o login de macOS.
* **Capacidades:**
  * Mapeo de `~/Library/LaunchAgents` (servicios del usuario actual).
  * Mapeo de `/Library/LaunchAgents` (servicios globales del sistema).
  * Mapeo de `/Library/LaunchDaemons` (daemons que operan a nivel de root).
  * Lectura de metadatos del plist: `Label`, `ProgramArguments`, `RunAtLoad`.
  * Conmutador para habilitar o deshabilitar vía `launchctl`.

---

## 6. Módulo: Analizador de Espacio en Disco (Disk Analyzer / Treemap)
* **Estado del hallazgo:** Confirmado (vía `Core.DiskUsage`, `Core.DiskTraverseOperation`, `DUResultPageView`).
* **Propósito:** Mapeo visual interactivo del árbol de directorios para detectar qué carpetas consumen más espacio.
* **Capacidades:**
  * Exploración jerárquica con cálculo de tamaño real asignado (`totalFileAllocatedSize`).
  * Representación en árbol/gráfico navegable de mayor a menor consumo.

---

## 7. Módulo: Privacidad de Navegadores (Browser Privacy)
* **Estado del hallazgo:** Confirmado (vía cadenas y flujos de limpieza web en `DesktopApplication`).
* **Propósito:** Limpiar rastros de navegación, cookies, historiales de búsqueda y cachés web.
* **Capacidades:**
  * Detección de perfiles de Safari, Google Chrome, Mozilla Firefox, Brave y Microsoft Edge.
  * Purga selectiva de bases de datos de cookies e historiales.

---

## 8. Módulo: Triturador de Archivos (File Shredder)
* **Estado del hallazgo:** Confirmado (vía `Core.Deleter.isShredder`).
* **Propósito:** Eliminación segura e irreversible de archivos confidenciales.
* **Capacidades:**
  * Sobrescritura previa de los bloques de almacenamiento con ceros / patrones aleatorios antes de desenlazar el archivo (`unlink`).

---

## 9. Módulo: Herramientas de Mantenimiento del Sistema (Toolkit)
* **Estado del hallazgo:** Confirmado (vía `Core.SMC`, `SystemToolkit`).
* **Capacidades:**
  * *Liberar Memoria RAM:* Forzar compresión de memoria y expulsión de páginas inactivas.
  * *Vaciar Caché DNS:* Ejecución de `dscacheutil -flushcache` y refresco de `mDNSResponder`.
  * *Monitor de Sensores de Hardware:* Lectura de temperatura y velocidad de ventiladores mediante `AppleSMC`.

---

## 10. Módulo: Barra de Menú (Menu Bar Monitor)
* **Estado del hallazgo:** Confirmado (vía `BuhoCleanerMenu.app` en `Contents/Library/LoginItems/`).
* **Propósito:** Monitor permanente en la barra de menú con `LSUIElement = true`.
* **Capacidades:**
  * Lectura en tiempo real de uso de CPU (`host_processor_info`).
  * Consumo de RAM y botón directo de "Liberar RAM".
  * Velocidad de red actual (subida y bajada).
  * Espacio libre en disco principal.

---

## 11. Módulo: Ajustes, Lista Blanca y Auditoría
* **Estado del hallazgo:** Confirmado (vía `PreferenceContainerViewController` y clases `IgnoreFiles`).
* **Capacidades Requeridas para Clean-Room:**
  * *Lista Blanca / Exclusiones:* Rutas o nombres que nunca deben ser tocados.
  * *Modo Simulación (Dry-Run):* Inspección y cálculo sin realizar ninguna mutación en disco.
  * *Destino de Limpieza:* Papelera por defecto, borrado permanente opcional con advertencia.
  * *Registro de Auditoría Local (Log):* Historial de archivos y fechas de limpiezas ejecutadas.
