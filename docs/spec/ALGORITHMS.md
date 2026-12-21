# Algoritmos Conceptuales y Modelos de Rendimiento (ALGORITHMS.md)
*Especificación clean-room de algoritmos matemáticos, de I/O y de concurrencia.*

---

## 1. Algoritmo de Detección de Duplicados en 3 Fases

El objetivo es detectar duplicados de manera matemáticamente exacta con el menor consumo de lecturas de disco posible.

```mermaid
graph TD
    Start["Escanear Directorio"] --> F1["Fase 1: Agrupar por Tamaño Exacto"]
    F1 --> C1{"¿Existen tamaños repetidos?"}
    C1 -- No --> EndNo["Sin duplicados"]
    C1 -- Sí --> F2["Fase 2: Hash Rápido de Cabecera (4KB)"]
    F2 --> C2{"¿Cabeceras coinciden?"}
    C2 -- No --> EndDiscard["Falsos positivos descartados"]
    C2 -- Sí --> F3["Fase 3: SHA-256 Completo"]
    F3 --> C3{"¿Hash idéntico?"}
    C3 -- Sí --> Group["Agrupar en Clúster de Duplicados"]
    Group --> AutoSel["Auto-Select Seguro (Preservar 1 Original)"]
```

### Reglas del Algoritmo:
1. **Fase 1 (Metadatos puros, O(N)):** Se consulta el atributo `fileSize`. Todos los archivos cuyo tamaño sea único en el árbol quedan inmediatamente descartados sin tocar sus bytes.
2. **Fase 2 (I/O Ligero):** Para los archivos con colisión de tamaño, se leen únicamente los primeros 4.096 bytes (1 página de memoria estándar) y se calcula un digest rápido. Esto descarta el 98% de archivos con igual tamaño pero distinto contenido (ej: imágenes diferentes con resoluciones similares).
3. **Fase 3 (Verificación Criptográfica):** Para los que pasan la Fase 2, se calcula el hash SHA-256 completo del archivo con mapeo de memoria en bloques (`alwaysMapped` o streaming de 64KB).
4. **Invariante de Seguridad Obligatorio:**
   $$\forall \text{ Grupo } G, \quad \sum_{item \in G} \text{isSelected}(item) < |G|$$
   Al menos un elemento (el de mayor antigüedad o en ruta preferente) **debe tener bloqueado el checkbox de eliminación**.

---

## 2. Cálculo de Tamaño y Asignación APFS

* **Problema:** En el sistema de archivos APFS de macOS, `fileSize` (tamaño lógico) difiere frecuentemente de `totalFileAllocatedSize` debido a clones por Copy-on-Write (CoW), compresión transparente de APFS y bloques dispersos (sparse files).
* **Solución Clean-Room:**
  Para directorios, se realiza una enumeración asíncrona mediante `FileManager.enumerator` solicitando `URLResourceKey.totalFileAllocatedSizeKey`.
  Si está disponible, se acumula el tamaño asignado real en disco; si no, se utiliza `fileSizeKey`.

---

## 3. Mapeo Heurístico de Residuos de Aplicaciones

Para una aplicación seleccionada:
1. **Extracción de Identidad:**
   * `BundleID`: ej. `com.example.SuperApp`
   * `AppName`: ej. `SuperApp`
   * `Vendor`: ej. `example`
2. **Construcción de Patrones de Búsqueda:**
   * Coincidencia exacta de BundleID: `~/Library/Containers/com.example.SuperApp`
   * Coincidencia por Nombre de App: `~/Library/Application Support/SuperApp`
   * Coincidencia por Grupo de Dominio: `~/Library/Group Containers/*.com.example.SuperApp`
   * Coincidencia de Preferencias: `~/Library/Preferences/com.example.SuperApp.plist`
   * Estados Guardados: `~/Library/Saved Application State/com.example.SuperApp.savedState`
3. **Validación de Huérfanos:**
   * Si la aplicación principal ya no existe en `/Applications`, todos los elementos encontrados se categorizan automáticamente como *Archivos Huérfanos (Leftovers)*.

---

## 4. Algoritmo de Liberación y Monitoreo de Memoria RAM

* **Lectura de Métricas:**
  * Acceso al kernel Mach mediante `host_statistics64(mach_host_self(), HOST_VM_INFO64, ...)`.
  * Cálculo de:
    $$\text{Memoria Usada} = (\text{active} + \text{wire} + \text{compressor}) \times \text{pageSize}$$
    $$\text{Memoria Libre} = (\text{free} + \text{inactive}) \times \text{pageSize}$$
* **Liberación de Páginas:**
  * Invocación de la utilidad `/usr/sbin/purge` (si hay permisos administrativos).
  * En entorno estándar de usuario, se activa la presión de memoria mediante reserva temporal controlada de un búfer transitorio en memoria física para forzar al recolector del kernel de macOS a purgar las cachés de páginas inactivas y descartables.

---

## 5. Algoritmo del Triturador de Archivos (Secure Shredder)

* **Procedimiento:**
  1. Abrir descriptor de archivo en modo lectura/escritura (`FileHandle(forWritingTo:)`).
  2. Obtener el tamaño exacto en bytes $S$.
  3. Ejecutar 1 a 3 pasadas de sobrescritura:
     * Pasada 1: Llenado completo con bytes nulos (`0x00`) en bloques de 64KB.
     * Pasada 2 (opcional): Llenado con bytes de complemento (`0xFF`).
     * Pasada 3: Llenado con bytes criptográficamente pseudoaleatorios (`SecRandomCopyBytes`).
  4. Forzar sincronización de buffers al medio físico mediante `fsync` (`fileHandle.synchronize()`).
  5. Desvincular del sistema de archivos mediante `FileManager.removeItem`.

---

## 6. Concurrencia y Streaming de Resultados

* **Modelo:** Swift Concurrency nativo (`async/await`, `TaskGroup` y `AsyncStream`).
* **Cancelación:** Las operaciones de escaneo verifican periódicamente `Task.isCancelled`.
* **Despacho:** Las operaciones intensivas de I/O corren en background tasks cooperativas, despachando actualizaciones de progreso y resultados al `@MainActor` para mantener una fluidez a 60/120 FPS en la interfaz de usuario.
