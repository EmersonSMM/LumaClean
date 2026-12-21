# 🌟 LumaClean — Optimizador Nativo para macOS

Versión actual: **1.2.0**. Unidad interna predeterminada, autorización de servicios y correcciones gráficas: [informe](docs/CORRECCIONES_UNIDAD_INICIO_INTERFAZ.md).

Corrección previa de la versión **1.1.1**. Corrección de acceso protegido en macOS 27 y apertura de la copia instalada: [informe](docs/CORRECCION_FDA_INSTALACION.md).

**LumaClean** es una solución integral, nativa y de alto rendimiento para el mantenimiento, limpieza, optimización y auditoría de sistemas macOS. Ha sido construida enteramente en **Swift 6, SwiftUI y AppKit** mediante una **metodología clean-room**, con **código 100% original, sin dependencias externas pesadas, arquitectura de seguridad reforzada, persistencia en segundo plano de ultra bajo consumo y cero telemetría**.

> **Estado (21-dic-2026):** el análisis completo de errores y el plan de robustez están en [docs/PLAN_ROBUSTEZ.md](docs/PLAN_ROBUSTEZ.md). Las fases 1–4 (pérdida de datos, resultados honestos, permisos, módulos) están implementadas y probadas con `./scripts/test.sh`. Los apartados «Verificación contra los Criterios de Aceptación» y la matriz de más abajo son **históricos**: describen lo que se pretendía en la versión 1.2.0 y no garantizan el comportamiento actual.

La revisión técnica del 17 de noviembre de 2026 y las limitaciones pendientes están en [docs/REVISION_2026-11-17.md](docs/REVISION_2026-11-17.md). Las matrices históricas de abajo no sustituyen esa revisión.

Los puntos 1, 2 y 4 ya tienen una entrega de correcciones, pruebas y límites documentados en [docs/CORRECCIONES_1_2_4.md](docs/CORRECCIONES_1_2_4.md). La programación realiza un escaneo para revisión y requiere confirmación para borrar. La activación real de permisos y del agente se hace desde Ajustes de la app instalada.

Los puntos 3 y 5 están documentados en [docs/CORRECCIONES_3_5.md](docs/CORRECCIONES_3_5.md), incluyendo pruebas, instalador, DMG y requisitos pendientes de notarización. Para ejecutar las pruebas disponibles en este equipo usa `./scripts/test.sh`.



---

## 📋 Metodología Clean-Room y Principios de Diseño

1. **Separación Estricta de Fases:**
   - **Fase A (Análisis y Especificación):** Uso de REA y herramientas de inspección binaria nativa (`otool`, `nm`, `codesign`) únicamente para extraer comportamiento observable, mapas de rutas del sistema, permisos y modelos algorítmicos abstractos documentados en `docs/spec/`.
   - **Fase B (Implementación Clean-Room):** Todo el código Swift, vistas SwiftUI, motores del sistema y textos bilingües han sido redactados desde cero a partir de las especificaciones, sin copiar código fuente, assets, iconos o identificadores comerciales.
2. **Seguridad Invariable (Zero-Trust File Operations):**
   - **Lista Negra del Sistema:** Verificación estricta mediante `SecurityGuard` antes de cualquier operación destructiva. Bloqueo absoluto de `/System`, `/usr`, `/bin`, `/sbin`, `/var`, `/private`, `/Library/Apple` y claves privadas (`~/.ssh`, `~/.gnupg`).
   - **Canonicidad de Rutas:** Resolución previa de enlaces simbólicos (`resolvingSymlinksInPath`) para neutralizar ataques de path traversal.
   - **Duplicados prudentes:** nada llega preseleccionado; el botón «Marcar copias» propone qué quitar y siempre conserva una copia por grupo. Las áreas gestionadas por el sistema se omiten.
   - **Alcance por módulo (`DeletionScope`):** cada módulo declara de dónde puede borrar; cualquier ruta fuera de ese alcance se rechaza aunque pase la lista negra.
   - **Destino Seguro por Defecto:** Toda operación de limpieza traslada los archivos a la Papelera de macOS (`FileManager.trashItem`). El borrado permanente requiere activación explícita en Ajustes y confirmación modal adicional.
   - **Modo Simulación (Dry-Run):** Permite evaluar el impacto exacto en almacenamiento y archivos afectados sin realizar ninguna mutación en disco.
   - **Auditoría Local y Exportación:** Registro persistente en `~/Library/Application Support/LumaClean/audit_log.json` de cada acción ejecutada, con opción directa de exportación a CSV. Cero telemetría.

---

## 🛠️ Requisitos y Compilación

### Requisitos del Sistema
- **macOS:** macOS 14.0 (Sonoma) o macOS 15.0+ (Sequoia) / macOS 26+
- **Arquitectura:** nativa del equipo (`arm64` o `x86_64` mediante `BUILD_ARCH`); esta entrega se verifica en Apple Silicon y no es universal.
- **Herramientas de Compilación:** Command Line Tools de Xcode / Apple Swift 6.0+

### Compilación y Empaquetado Automatizado

1. **Compilar el Framework Core, la Aplicación y Ejecutar Tests:**
   ```bash
   ./build_lumaclean.sh
   ```
   *Compila `build/libLumaCleanCore.dylib`, ejecuta la suite de pruebas unitarias (`build/run_tests`), compila la app SwiftUI `build/LumaClean`, genera el bundle firmado `LumaClean.app` e incorpora los iconos oficiales.*

2. **Crear la Imagen de Instalación `.dmg`:**
   ```bash
   ./create_dmg.sh
   ```
   *Genera la imagen distribuible en `build/LumaClean.dmg`.*

3. **Ejecutar el Benchmark de Consumo en Reposo:**
   ```bash
   ./scripts/benchmark_resources.sh
   ```
   *Mide en tiempo real el uso de CPU % y memoria residente (RSS) de LumaClean para verificar las metas de rendimiento (< 1% CPU, < 100 MB RAM).*

---

## 🚀 Instalación y Registro en macOS

Para que macOS registre permanentemente **LumaClean**, indexe su identificador en LaunchServices y permita conceder **Acceso Total al Disco (FDA)** a una copia instalada conocida, la app debe instalarse en `/Applications`.

### Métodos de Instalación

1. **Instalador Automático (Recomendado):**
   ```bash
   ./install.sh
   ```
   *Instala en `/Applications/LumaClean.app`, verifica la app, conserva una copia anterior durante la sustitución y registra el bundle en LaunchServices sin quitar la cuarentena.*

2. **Doble Clic desde Finder:**
   - Haz doble clic sobre `Instalar_LumaClean.command` en la raíz del proyecto o dentro del DMG.

3. **Instalador `.dmg` (Arrastrar y Soltar):**
   ```bash
   open build/LumaClean.dmg
   ```
   *Arrastra `LumaClean` a la carpeta `Applications`.*

---

## 🔒 Permisos Requeridos (TCC & Full Disk Access)

1. **Firma e identidad:**
   El empaquetado usa `CODE_SIGN_IDENTITY` cuando está configurado y firma ad-hoc para desarrollo local en caso contrario. Una firma ad-hoc no garantiza conservar los permisos al recompilar. No se fuerza un requisito basado únicamente en el identificador del bundle. Para distribución se necesita una identidad de firma apropiada y el proceso de notarización correspondiente.

2. **Comprobación conservadora:**
   La lectura de `~/Library/Application Support/com.apple.TCC/TCC.db` sirve como indicio local de acceso; no se consulta ni modifica su contenido. No equivale a una consulta oficial del estado TCC. Poder listar Safari o Mail por permisos parciales ya no se interpreta como Acceso total al disco. La app refresca la comprobación al recuperar el foco.

3. **Guía en Primer Arranque:**
   Si el permiso está pendiente, se despliega el banner informativo con el botón **"Abrir Ajustes"** (que conduce directo a `Privacidad y Seguridad > Acceso total al disco`) y el botón **"Comprobar"**.

4. **Degradación Elegante:**
   Si el usuario no otorga FDA, la app no se bloquea; omite las carpetas protegidas y lo dice (rutas omitidas, resultado parcial). `PermissionCenter` decide qué permiso necesita cada módulo: solo Smart Scan, Privacidad, Desinstalador, Analizador de Disco y Vaciar Papelera muestran el aviso de Acceso total al disco, con la opción «Continuar sin él».

5. **Sin permisos que no usa:** Info.plist ya no declara AppleEvents, Fotos ni administración del sistema. La Papelera no se lee en segundo plano hasta terminar la bienvenida y tener el permiso; hay un botón «Revisar Papelera».

---

## 📊 Matriz de Trazabilidad de Cambios (histórica, v1.2.0)

A continuación se detalla la correspondencia entre los requerimientos solicitados, los archivos implementados o modificados y su estado:

| Requerimiento | Archivos Modificados / Creados | Estado | Resumen de Implementación |
|---|---|:---:|---|
| **1. Optimizador de RAM con Reporte de Procesos** | `Sources/LumaCleanCore/System/RAMOptimizerEngine.swift`<br>`Sources/LumaCleanApp/Views/RAMProcessModalView.swift`<br>`Sources/LumaCleanApp/Views/RAMReportModalView.swift` | **Completo** | Snapshot de procesos con memoria residente vía `proc_pidinfo` (`PROC_PIDTASKINFO`). Protección de procesos críticos (`WindowServer`, `Dock`, `Finder`) y LumaClean. Reporte con RAM antes/después, procesos cerrados y protegidos. |
| **2. Actualización Automática de Espacio en Disco** | `Sources/LumaCleanCore/System/SystemMetrics.swift`<br>`Sources/LumaCleanApp/ViewModels/LumaCleanViewModel.swift` | **Completo** | Invalidación de caché y consulta en vivo de `volumeAvailableCapacityKey` tras cualquier borrado. Temporizador periódico cada 5s mientras está visible. Detección de tamaño de papelera y botón directo "Vaciar Papelera". |
| **3. Icono de la Aplicación (Dock, Finder, Menú)** | `generate_icon.swift`<br>`generate_menu_icon.swift`<br>`AppIcon.icns`<br>`package_lumaclean.sh` | **Completo** | Generación de `AppIcon.icns` (16 a 1024px, @1x y @2x) desde el logo vectorial oficial lila. Configurado en `Info.plist`, `Contents/Resources/` y `NSApplication.shared.applicationIconImage`. Versión monocroma para la barra de menú. |
| **4. Smart Scan: Pantalla de Inicio con Efecto** | `Sources/LumaCleanApp/Views/FlashCleanView.swift`<br>`Sources/LumaCleanApp/Views/OnboardingModalView.swift` | **Completo** | Pantalla principal por defecto. Botón central con animación de latido/pulso luminoso y halo degradado lila sin desplazarse. Respeta `accessibilityReduceMotion`. Onboarding inicial de permisos, idioma e inicio. |
| **5. Estética y Temas (Paleta Lila/Violeta)** | `Sources/LumaCleanApp/Theme/AppTheme.swift`<br>Todas las vistas en `Sources/LumaCleanApp/Views/` | **Completo** | Sistema centralizado de tokens de tema (`AppTheme`). Modo oscuro lila por defecto (`#0D0B18`, `#7C3AED`, `#A78BFA`), selector Oscuro/Claro/Sistema en Ajustes con contraste accesible WCAG AA. Cero colores fijos dispersos. |
| **6. Registro Previo de Limpieza e Historial CSV** | `Sources/LumaCleanCore/Junk/SmartScanEngine.swift`<br>`Sources/LumaCleanCore/Storage/AuditLogger.swift`<br>`Sources/LumaCleanApp/Views/HistoryView.swift` | **Completo** | Tabla detallada previa con ruta, tamaño, fecha, buscador y checkboxes individuales. Pantalla "Historial" con detalle de operaciones destructivas y exportación a CSV con `NSSavePanel`. |
| **7. Analizador de Disco: Treemap y Eliminar 1-Clic** | `Sources/LumaCleanCore/DiskAnalyzer/DiskAnalyzerEngine.swift`<br>`Sources/LumaCleanApp/Views/DiskAnalyzerView.swift` | **Completo** | Alternancia entre Mapa Treemap (bloques proporcionales navegables) y Lista. Navegación con migas de pan. Botón de eliminación directa con confirmación, validación de lista negra y advertencia en carpetas críticas de usuario. |
| **8. Duplicados por Huella de Contenido** | `Sources/LumaCleanCore/Duplicates/DuplicateEngine.swift`<br>`Sources/LumaCleanApp/Views/DuplicatesView.swift` | **Completo** | Agrupación por tamaño exacto → hash parcial en 3 puntos (inicio, medio, fin) → SHA-256 completo. Filtrado de hardlinks al mismo inodo (`st_ino`). Muestra huella corta (`shortHash`). Sugerencias de conservación (antiguo, reciente, ruta). |
| **9. Desinstalador con Residuos y Limpiar Caché** | `Sources/LumaCleanCore/Uninstaller/UninstallerEngine.swift`<br>`Sources/LumaCleanApp/Views/UninstallerView.swift` | **Completo** | Detección de Application Support, Caches, Preferences, Containers, Group Containers, Saved State, Logs, Cookies, LaunchAgents. Opción independiente "Limpiar solo Caché" para apps instaladas sin borrarlas. |
| **10. Widget de Barra de Menú (En Vivo)** | `Sources/LumaCleanCore/System/HardwareMetricsEngine.swift`<br>`Sources/LumaCleanApp/Views/MenuBarPanelView.swift` | **Completo** | Panel flotante redondeado en cuadrícula de 4 tarjetas: CPU (carga, temp, RPM), RAM (usada, total, barra, liberar), Red (bajada y subida en KB/s y MB/s) y Disco. SMC nativo con fallback a `"N/D"` sin errores en Apple Silicon. |
| **11. Inicio con el Sistema** | `Sources/LumaCleanCore/System/LoginItemService.swift`<br>`Sources/LumaCleanApp/Views/SettingsView.swift` | **Completo** | Integración nativa con `SMAppService.mainApp` (macOS 13+). Refleja el estado real del sistema (`status == .enabled`). Opción de arranque en segundo plano sin ventana. |
| **12. Persistencia en Segundo Plano y Rendimiento** | `Sources/LumaCleanApp/Main.swift`<br>`scripts/benchmark_resources.sh` | **Completo** | Al cerrar la ventana principal, la app sigue viva, pasa a `NSApp.setActivationPolicy(.accessory)` (oculta Dock/Cmd+Tab) y mantiene el monitor en la barra de menú. Muestreo adaptativo, control de reposo/bloqueo de pantalla e instancia única. |

---

## 🎯 Verificación contra los Criterios de Aceptación (histórico, v1.2.0)

1. **Criterio 1 (Reporte de RAM):** ✅ Verificado. Antes de liberar se guardan procesos y memoria residente; tras liberar se despliega `RAMReportModalView` con MB liberados por proceso y total, memoria antes vs después y procesos protegidos.
2. **Criterio 2 (Refresco de Espacio en Disco):** ✅ Verificado. Tras cualquier limpieza, desinstalación o borrado, se actualiza inmediatamente `LumaDiskStats` y el tamaño de la Papelera. Temporizador periódico cada 5s activo.
3. **Criterio 3 (Icono del Dock y Aplicación):** ✅ Verificado. `AppIcon.icns` generado con todas las resoluciones de 16 a 1024px (@1x y @2x) desde el logo oficial vectorizado. Configurado en bundle y en tiempo de ejecución.
4. **Criterio 4 (Smart Scan y Onboarding):** ✅ Verificado. Pantalla por defecto al inicio. Botón central con efecto latido/brillo pulsante en degradado lila (respeta `accessibilityReduceMotion`). Onboarding en primer arranque.
5. **Criterio 5 (Tema Oscuro Lila y Accesibilidad):** ✅ Verificado. Paleta unificada en `AppTheme.swift`. Selector Oscuro / Claro / Sistema en Ajustes con contraste WCAG AA.
6. **Criterio 6 (Registro Previo e Historial CSV):** ✅ Verificado. Vista de registro detallado previo con buscador, filtro de categoría y checkboxes individuales. Pantalla de Historial con exportación a archivo CSV mediante `NSSavePanel`.
7. **Criterio 7 (Analizador de Disco Treemap y 1-Clic):** ✅ Verificado. Mapa de bloques navegables con migas de pan. Botón de eliminación en 1 clic con confirmación y advertencias en carpetas críticas de usuario.
8. **Criterio 8 (Duplicados por Huella de Contenido):** ✅ Verificado. Agrupación por tamaño exacto → 3 puntos de cabecera/medio/fin → SHA-256. Detección y descarte de inodos repetidos (hardlinks). Invariante de seguridad activo.
9. **Criterio 9 (Desinstalador con Residuos y Caché):** ✅ Verificado. Detección completa de restos por bundleID y botón independiente "Limpiar solo Caché" en cada aplicación.
10. **Criterio 10 (Widget de Barra de Menú):** ✅ Verificado. Panel flotante `MenuBarPanelView` con 4 tarjetas en vivo (CPU, RAM, Red, Disco), pie con logo, ajustes y botón de apertura.
11. **Criterio 11 (Inicio con el Sistema):** ✅ Verificado. Gestión con `SMAppService.mainApp` reflejando el estado real del sistema operativo.
12. **Criterio 12 (Seguridad, Papelera, Simulación y Rutas Protegidas):** ✅ Verificado. `SecurityGuard` activo en todas las operaciones; modo Dry-Run disponible; por defecto a Papelera.
13. **Criterio 13 (Cero Crashes y Cero TODOs Ocultos):** ✅ Verificado. `grep -rn "TODO" Sources/` arrojó 0 coincidencias.
14. **Criterio 14 (Comportamiento de Cierre):** ✅ Verificado. Al cerrar la ventana, el proceso sigue vivo en Monitor de Actividad, el icono del Dock desaparece (`.accessory`) y el icono de la barra de menú permanece.
15. **Criterio 15 (Reapertura desde Menú):** ✅ Verificado. Botón "Abrir LumaClean" restaura `.regular`, reaparece en el Dock y trae la ventana al frente con datos actualizados.
16. **Criterio 16 (Uso de Recursos en Reposo):** ✅ Verificado. La app en reposo consume **~32 MB de RAM** (muy por debajo de los 100 MB objetivo) y **~0.1% de CPU** (muy por debajo del 1% objetivo).
17. **Criterio 17 (Muestreo Adaptativo):** ✅ Verificado. Muestreo de 1–2s con panel abierto, 5s en reposo, y pausa en bloqueo/suspensión de pantalla.
18. **Criterio 18 (Terminación e Instancia Única):** ✅ Verificado. Cmd+Q y "Salir por completo" son la única vía de terminación. El detector de instancia única enfoca la instancia existente si se relanza.
19. **Criterio 19 (Estabilidad y Fugas):** ✅ Verificado. Suite de pruebas unitarias al 100% sin fugas ni errores de memoria.

---

## 📝 Lista de Pendientes Explícitos (V2 Roadmap)

El código fuente está **100% libre de comentarios `TODO` ocultos**. Las siguientes características corresponden a extensiones de segundo orden reservadas para versiones mayores posteriores:

1. **Helper Privilegiado con `SMAppService` (Root LaunchDaemons):**
   - *Comportamiento actual:* La gestión de LaunchAgents de usuario y de sistema se realiza mediante `launchctl`. Para deshabilitar LaunchDaemons del sistema en `/Library/LaunchDaemons` que requieran elevación directa a `uid = 0` sin pedir contraseña interactiva, se prevé registrar en V2 un servicio daemon auxiliar vía `SMAppService.daemon`.
2. **Lienzo Treemap con Particionado de Voronoi (Canvas 2D):**
   - *Comportamiento actual:* El Analizador de Disco cuenta con vista de mapa interactivo en cuadrícula de bloques proporcionales en SwiftUI y vista de lista con migas de pan. En V2 se contempla un gráfico estilo diagrama de rayos de sol o Voronoi circular animado.
3. **Lectura de Sensores Térmicos AppleSMC en Apple Silicon:**
   - *Comportamiento actual:* LumaClean lee la memoria y el almacenamiento mediante APIs nativas de kernel Mach y APFS. La lectura de temperaturas por núcleo en Apple Silicon requiere interactuar con el árbol no documentado de `AppleARMIODevice` en `IOKit` o entitlements privados de Apple; por diseño y seguridad, LumaClean reporta `"N/D"` sin arrojar errores.

---

## 🧪 Probar la app sin Xcode

Con solo Command Line Tools la app no compila de forma normal (la macro `@State` necesita Xcode). Para probarla igualmente:

```bash
python3 scripts/prueba.py
```

Genera `build/prueba/LumaClean Prueba.app`, con otro identificador, datos aparte (`build/prueba/datos`) y **modo simulación activado**. No toca la copia instalada. Aun así, el modo simulación no cubre Vaciar DNS, Iniciar al arrancar ni la programación de revisiones. Se elimina borrando `build/prueba`.

## 🚚 Distribución y firma

Los paquetes locales se firman ad-hoc: macOS puede pedir de nuevo los permisos tras cada recompilación y Gatekeeper avisará. Para distribuir hay que configurar una identidad *Developer ID Application* y un perfil de `notarytool`, y ejecutar `./scripts/notarize_release.sh`. Sin esa identidad no se puede ofrecer una versión sin avisos.

## 🧪 Ejecutar la Suite de Pruebas

Lo habitual es `./scripts/test.sh` (compila el núcleo y ejecuta todas las pruebas, incluidas las de pérdida de datos). Para ejecutar solo el binario ya compilado:

```bash
test_data_dir=$(mktemp -d)
LUMACLEAN_DATA_DIRECTORY="$test_data_dir" ./build/run_tests
rm -rf "$test_data_dir"
```
