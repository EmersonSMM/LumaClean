# Flujo de Experiencia de Usuario y Navegación (UX_FLOW.md)
*Definición completa de pantallas, navegación, estados y onboarding.*

---

## 1. Arquitectura de Navegación

La aplicación utiliza un esquema estándar de macOS basado en `NavigationSplitView` con barra lateral (`Sidebar`) persistente y vista de detalle dinámica:

```
+-----------------------------------------------------------------------------------+
|  [Traffic Lights]             LumaClean - Mac Optimizer                          |
+---------------------+-------------------------------------------------------------+
|                     |                                                             |
|  [🦉 LumaClean]     |   Header: Título de Módulo + Botón de Acción Principal     |
|  v1.0.0             |   --------------------------------------------------------  |
|                     |                                                             |
|  ⚡ Smart Clean     |                                                             |
|  📦 Desinstalador   |                                                             |
|  📁 Archivos Grandes|                       ÁREA DE CONTENIDO DINÁMICO            |
|  👯 Duplicados      |                                                             |
|  🚀 Inicio          |        (Hero Button -> Scanning Ring -> Results List)       |
|  📊 Analizador Disco|                                                             |
|  🔒 Privacidad Web  |                                                             |
|  🔥 Destructor      |                                                             |
|  🛠️ Herramientas   |   --------------------------------------------------------  |
|  ⚙️ Ajustes & Logs  |   Barra de Estado Inferior / Confirmación de Operación      |
|                     |                                                             |
|  [Widget Disco]     |                                                             |
+---------------------+-------------------------------------------------------------+
```

---

## 2. Ciclo de Vida de Escaneo y Limpieza

Cada módulo interactivo sigue un flujo de 4 estados claros y sin fricción:

```mermaid
stateDiagram-v2
    [*] --> Idle: Inicio / Pantalla en reposo
    Idle --> Scanning: Click en "Escanear"
    Scanning --> Results: Análisis finalizado con éxito
    Scanning --> Idle: Usuario cancela escaneo
    Results --> ConfirmSheet: Click en "Limpiar Ahora"
    ConfirmSheet --> Results: Cancela confirmación
    ConfirmSheet --> Cleaning: Acepta resumen (N archivos, X GB)
    Cleaning --> Completed: Limpieza terminada
    Completed --> Idle: Click en "Volver al Inicio"
```

1. **Estado Inicial (Idle):**
   * Botón circular visualmente destacado con degradado moderno.
   * Texto explicativo de qué examinará el módulo.
2. **Estado de Escaneo (Scanning):**
   * Anillo de progreso animado con porcentaje en tiempo real.
   * Etiqueta de ruta actual que se está examinando.
   * Botón visible de "Cancelar".
3. **Estado de Resultados (Results):**
   * Resumen destacado del espacio recuperable total y seleccionado.
   * Selector por lotes y checkboxes individuales.
   * Posibilidad de inspeccionar cualquier archivo en Finder.
4. **Diálogo de Confirmación (Confirmation Sheet):**
   * Detalle explícito: Número de archivos y tamaño exacto.
   * Advertencia de destino: *Se moverán a la Papelera* o *Borrado permanente* (según configuración).
   * Indicador visual destacado si el **Modo Simulación (Dry-Run)** está activo.
5. **Estado Completado (Completed):**
   * Icono de éxito con animación suave.
   * Métricas finales de espacio liberado.

---

## 3. Onboarding y Manejo de Permisos (Full Disk Access)

* **Comprobación Silenciosa al Inicio:**
  * Al iniciar la aplicación, se evalúa si el permiso FDA está concedido.
* **Degradación Elegante:**
  * Si el permiso **no** está activo:
    * La aplicación **no bloquea** al usuario ni le impide usarla.
    * Muestra un banner informativo no intrusivo en la parte superior:
      > 💡 *Para limpiar cachés de navegadores, correo y registros del sistema, LumaClean requiere Acceso Total al Disco.*
    * Botón "Abrir Ajustes del Sistema" que abre directamente la pestaña correspondiente mediante:
      `x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles`
    * Las funciones que no requieren FDA (Papelera, descargas, duplicados, archivos grandes, etc.) funcionan sin restricción.

---

## 4. Agente de Barra de Menú (Menu Bar Monitor)

* Icono monocromático discreto en el área de estado de macOS.
* Al hacer clic, despliega un menú flotante tipo popover con:
  * Medidor de porcentaje de CPU y gráfico mini.
  * Medidor de uso de memoria RAM con botón de un clic: "Optimizar Memoria".
  * Velocidad instantánea de red ($\downarrow$ Descarga / $\uparrow$ Subida).
  * Barra de capacidad del disco principal.
  * Acceso directo para abrir la ventana principal de LumaClean.
