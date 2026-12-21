# Unidad predeterminada, servicios e interfaz — versión 1.2.0

## Unidad de la Mac por defecto

Los buscadores de Archivos Grandes y Duplicados arrancan con la unidad de inicio (`Macintosh HD`) seleccionada, antes de la primera actualización asíncrona. Cada buscador conserva una selección independiente durante la sesión; una selección manual en uno no cambia el otro. Una unidad desconectada vuelve a la unidad de inicio.

La identidad y el hash de `LumaDiskStats` dependen únicamente de la ruta de volumen. Antes también dependían del espacio libre, que cambia cada pocos segundos e invalidaba el valor del Picker. Las actualizaciones de métricas ahora conservan una selección válida.

Los motores sin raíz explícita usan la raíz de datos de la unidad de arranque, no Downloads/Home. En APFS se usa `/System/Volumes/Data`, evitando recorrer también el snapshot del sistema. Se omiten puntos de montaje descendientes para no incluir otras unidades accidentalmente. Se normalizan los alias de la raíz de datos al comprobar seguridad y mostrar rutas: las protecciones de `.ssh`, aplicaciones Apple y directorios del sistema siguen vigentes.

## Operaciones de administrador en el gestor de inicio

Se sustituyó el bloqueo genérico “no hay un helper privilegiado” para los LaunchDaemons por autorización puntual mediante el diálogo nativo de macOS. No se instala un servicio root permanente ni se concede acceso root a toda la app.

Al habilitar o deshabilitar un servicio del sistema, la aplicación genera una operación limitada y solicita autorización a macOS. Solo permite plists regulares de terceros en `/Library/LaunchDaemons`; para retirar LaunchAgents del sistema se restringe a `/Library/LaunchAgents` y al dominio de la sesión del usuario. Dentro de la operación autorizada se vuelven a comprobar propietario root, permisos de archivo/directorios, ausencia de symlinks, identidad del archivo y Label. Los servicios Apple y las exclusiones del usuario continúan bloqueados.

Los comandos son herramientas fijas del sistema. No se ejecuta un helper desde una carpeta modificable por el usuario ni se almacena o solicita la contraseña dentro de una vista de LumaClean. La autorización la gestiona macOS mediante `do shell script … with administrator privileges`. [Referencia de Apple](https://developer.apple.com/library/archive/documentation/AppleScript/Conceptual/AppleScriptLangGuide/reference/ASLR_cmds.html).

La operación comprueba política y carga del servicio al finalizar. Ante un fallo intenta restaurar el estado anterior e informa los problemas de recuperación. La simulación no solicita autorización. Las acciones simultáneas del gestor se bloquean mientras hay una operación pendiente.

La eliminación de un plist del sistema tiene una advertencia específica: es permanente y no pasa por Papelera, independientemente del destino general. Después requiere autorización de administrador. Para una operación reversible se recomienda deshabilitar, que conserva el plist. Esto se aplica al gestor de inicio; no habilita limpieza arbitraria como root ni cambia la política del desinstalador general.

## Corrección gráfica

El aviso de resultados/errores dejó de insertarse sobre el NavigationSplitView completo. Ahora ocupa espacio normal exclusivamente dentro de la columna de contenido. El área de detalle queda acotada al tamaño real de la ventana. Los títulos y controles de Archivos Grandes, Duplicados y Analizador se distribuyen en dos filas.

La fila de categorías tiene desplazamiento horizontal y altura limitada. Antes podía forzar el tamaño ideal de la ventana, dejando cabecera y barra lateral fuera de los límites. El mínimo de tamaño de archivos dispone de ancho suficiente para mostrar la opción completa.

## Verificación

- Runner portátil completo aprobado, incluyendo identidad estable de volumen, raíz predeterminada y alias APFS protegidos.
- Scripts de autorización compilados como AppleScript y comprobados con `sh -n`, sin ejecutarlos como administrador.
- Transacciones de habilitar, deshabilitar, eliminar y recuperar un fallo ejecutadas con comandos sustitutos y archivos temporales bajo un usuario normal. Se prueban también cancelación y rechazo de peticiones no permitidas. No se cambiaron servicios reales del equipo ni se concedieron privilegios.
- Verificación visual de la copia instalada en `/Applications/LumaClean.app`, versión 1.2.0: unidad Macintosh HD visible en ambos buscadores; selección manual de una unidad distinta en Duplicados sin afectar Archivos Grandes; selección de Duplicados restaurada después de la prueba.
- Escaneo real de Archivos Grandes: 82 resultados y 13 rutas omitidas en la prueba. Se verificó visualmente el aviso, título, filtros y lista dentro de la ventana, sin superposición con la barra lateral. No se eliminó ningún resultado.
- Gestor de inicio revisado visualmente con los servicios ADMIN identificados. La autorización real y la modificación de un servicio concreto deben confirmarlas el usuario al ejecutar esa acción; no se afirma haberlas completado durante la verificación.

Los DMG se regeneran con 1.2.0. La firma local sigue siendo ad-hoc y no notarizada; no cambian las limitaciones de distribución ya documentadas.
