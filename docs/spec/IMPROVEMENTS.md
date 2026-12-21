# Mejoras de Seguridad, Rendimiento y UX respecto a BuhoCleaner (IMPROVEMENTS.md)
*Debilidades detectadas en el análisis de BuhoCleaner y soluciones de ingeniería implementadas en LumaClean.*

---

## 1. Seguridad de Datos y Prevención de Borrado Accidental

| Aspecto | BuhoCleaner (Observado) | LumaClean (Mejora Clean-Room) |
| :--- | :--- | :--- |
| **Destino de Borrado** | En varias rutinas de `Core.Deleter` ejecuta borrado directo en disco (`unlink`) sin confirmación de papelera. | **Papelera por Defecto:** Toda operación de limpieza usa `FileManager.trashItem(at:resultingItemURL:)`. El borrado permanente sólo está disponible como ajuste avanzado con confirmación explícita. |
| **Protección de Duplicados** | El usuario puede desmarcar el original o seleccionar todos los elementos por error. | **Invariante Criptográfico Bloqueado:** La UI y el motor impiden físicamente que el 100% de las copias de un grupo sean seleccionadas. El original siempre está protegido contra borrado. |
| **Rutas Protegidas (Blacklist)** | Verificación básica de exclusiones. | **Lista Negra Estricta con Resolución de Enlaces Simbólicos:** Validación previa que resuelve symlinks (`resolvingSymlinksInPath`) para impedir ataques de evasión o borrado accidental de `/System`, `/usr`, `/bin`, `~/.ssh`, etc. |
| **Modo Simulación (Dry-Run)** | Inexistente. Todo escaneo que limpia aplica mutaciones directas. | **Modo Dry-Run Nativo:** Permite simular limpiezas completas generando estadísticas y registros sin alterar un solo byte en disco. |

---

## 2. Privacidad y Telemetría

| Aspecto | BuhoCleaner (Observado) | LumaClean (Mejora Clean-Room) |
| :--- | :--- | :--- |
| **Librerías de Terceros** | Enlaza `Sentry.framework` para reporte de fallos remoto y consultas periódicas de activación/actualizaciones. | **Zero-Telemetry:** Cero conexiones salientes, sin trackers, sin frameworks de analítica externa. Toda la telemetría es 100% local. |
| **Auditoría de Acciones** | No ofrece al usuario un registro histórico de qué archivos fueron eliminados. | **Log de Auditoría Local:** Registro persistente con fecha, módulo, ruta de archivo, tamaño recuperado y resultado de la operación. |

---

## 3. Experiencia de Usuario y Permisos

| Aspecto | BuhoCleaner (Observado) | LumaClean (Mejora Clean-Room) |
| :--- | :--- | :--- |
| **Manejo de Permisos (FDA)** | Muestra ventanas modales bloqueantes solicitando permisos al detectar errores de lectura. | **Degradación Elegante:** Banner superior informativo con botón directo a Preferencias de macOS; las funciones que no requieren FDA continúan operando normalmente. |
| **Monitoreo en Tiempo Real** | Bloqueo ocasional del hilo principal durante la enumeración de árboles masivos de directorios. | **Streaming Asíncrono Continuo:** Uso de Swift Concurrency (`TaskGroup` y `AsyncStream`), permitiendo pausar o cancelar el escaneo instantáneamente. |
| **Lista Blanca de Exclusiones** | Oculta en menús secundarios con configuración rígida. | **Gestión Rápida de Exclusiones:** El usuario puede añadir cualquier archivo o carpeta a la lista blanca directamente desde los resultados o desde Ajustes. |
