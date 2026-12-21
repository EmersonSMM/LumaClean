# Corrección de acceso protegido e instalación — 17 de noviembre de 2026

Versión 1.1.1 (build 3).

## Causas reproducidas

1. En este equipo (macOS 27.0.1), `~/Library/Application Support/com.apple.TCC/TCC.db` no existe. La comprobación anterior dependía exclusivamente de abrir ese archivo y convertía su ausencia en un falso negativo.
2. Seguía abierta la copia del proyecto. El instalador anterior verificaba que la copia de destino no estuviera en uso, pero permitía otra copia abierta. El control de instancia única activaba esa copia anterior y cerraba la instalada, ocultando qué ejecutable se estaba usando.
3. El mensaje “Instalado y verificado” confirmaba copia y firma; no confirmaba que la aplicación instalada hubiera quedado abierta. La pausa “Presiona Enter” era el cierre normal del script, no un error por sí misma.

## Corrección

- `DiskAccessProbe` comprueba la base del sistema, la base opcional del usuario y lectura de Mail, Safari y Papelera. Nunca lee contenido de las bases ni escribe en TCC. Distingue lectura disponible, parcial y no determinable. Una ruta ausente no implica denegación. Es evidencia de lectura, no una API privada para consultar o conceder permisos.
- Ajustes muestra Diagnóstico con la ruta exacta del bundle en ejecución y el resultado de cada prueba, además de Mostrar copia.
- El instalador detecta instancias abiertas de otras copias antes de comenzar y solicita cerrarlas. Después de abrir comprueba que LaunchServices reporte una instancia desde el destino esperado. En modo `--no-open` informa explícitamente que no comprobó el arranque.
- La app ya no redirige silenciosamente a otra copia con el mismo identificador. Informa ambas rutas y pide cerrar la otra copia.

## Comprobación real en este equipo

Se cerró la copia del proyecto mediante la interfaz, se instaló 1.1.1 en `/Applications/LumaClean.app` y se abrió esa copia. El diálogo de diagnóstico de la propia aplicación mostró:

- Copia en ejecución: `/Applications/LumaClean.app`.
- Base TCC del sistema: lectura disponible.
- Base TCC del usuario: no existe; no indica denegación.
- Mail: lectura disponible.
- Safari: lectura disponible.
- Papelera: lectura disponible.

No se modificó la base TCC, no se restablecieron permisos ni se cambiaron los interruptores de Acceso total al disco. No se realizó limpieza de datos del usuario.

Pasaron el runner portátil, las regresiones nuevas de archivo de comprobación ausente/lectura parcial, la compilación SwiftPM, las pruebas del instalador y el preflight real con la app instalada abierta. Se regeneraron ambos DMG y se verificó la imagen en solo lectura, el instalador incluido y el arranque de diagnóstico.

La firma sigue siendo ad-hoc para desarrollo local. Los permisos de esta copia funcionan en la comprobación realizada; no se promete su persistencia entre futuras recompilaciones. [Apple documenta que el requisito designado de una firma ad-hoc depende de esa versión del código](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements).
