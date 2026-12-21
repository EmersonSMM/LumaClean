# Servicios de inicio, pruebas y distribución — 17 de noviembre de 2026

## Servicios de inicio

`ServiceController` centraliza la ejecución de launchctl con salida capturada, códigos de salida comprobados y un tiempo máximo de 10 segundos. Se usa `enable`/`disable` para la política persistente y `bootstrap`/`bootout` para cargar/descargar. No se sobrescriben RunAtLoad, KeepAlive ni las condiciones de calendario del plist de terceros.

El estado de habilitación se obtiene de `print-disabled`, respetando la política Disabled del plist cuando no existe una anulación. RunAtLoad=false ya no equivale a servicio deshabilitado: puede tener otros disparadores. La interfaz distingue estado no verificado y no permite cambiarlo cuando la consulta falló. Habilitado/cargado no significa que su proceso esté ejecutándose en este instante.

Antes de modificar un servicio se comprueban la identidad del archivo, las exclusiones y el Label. Los servicios Apple se protegen. Un fallo de bootstrap, bootout o verificación se informa e intenta restaurar la política y el estado cargado previos; los fallos de recuperación también se muestran. El código 113 de consulta indica servicio ausente; otros errores no se tratan como ausencia.

La eliminación comprueba permisos antes de descargar y usa la política común de Papelera/simulación. La desinstalación solo descarga servicios seleccionados y aborta el borrado si no puede confirmar la descarga. La simulación no ejecuta comandos de modificación.

**Límite explícito:** no se instala un helper root. Los LaunchDaemons se rechazan con un mensaje de administrador; los LaunchAgents del sistema se pueden gestionar en el dominio de la sesión cuando macOS lo permite, pero retirar archivos sin permisos de escritura sigue requiriendo administrador. Para esos casos se indica gestionar el servicio desde la aplicación que lo instaló. No se usan sudo, AppleScript de elevación ni cambios de SIP.

El registro del login item propio comprueba el resultado real de SMAppService: una aprobación pendiente ya no se anuncia como inicio automático activo. Las operaciones de inicio se ejecutan fuera del hilo principal.

## Pruebas

- `./scripts/test.sh` ejecuta el runner portátil con ajustes e historial aislados. El ejecutable de pruebas también crea su propio aislamiento si se ejecuta directamente sin variable de entorno.
- Se repararon firmas antiguas de los XCTest y se añadió el target de `swift test`. La suite puede ejecutarse desde Xcode completo. En este equipo únicamente están las Command Line Tools: el intento de `swift test` falla porque no hay módulo XCTest. El script lo indica y conserva la verificación portátil.
- El runner incluye los casos históricos y de archivos/calendario de la entrega anterior, más habilitación/deshabilitación de servicios sin alterar el plist, verificación posterior, bootstrap fallido con restauración, falta de permisos, simulación, archivo cambiado y limitación de administrador. Los comandos mutadores de servicios se simulan; no se manipulan servicios reales del usuario.
- `./scripts/test_installer.sh` instala en un destino temporal con espacios, comprueba que se conservan las banderas de cuarentena, fuerza un fallo de verificación final para comprobar la recuperación de la app anterior y rechaza una app alterada antes de sustituirla. No escribe en /Applications.
- El argumento de desarrollo `--verify-bundle` comprueba la carga real del ejecutable y su Core sin crear ventanas ni solicitar permisos. Encontró un fallo real de Library Validation al combinar Hardened Runtime, firma ad-hoc y dylib sin Team ID.

## Instalador y DMG

El instalador verifica firma e identificador antes de copiar, prepara la app en el mismo volumen del destino, verifica de nuevo y mantiene la copia anterior hasta confirmar el resultado. No mata procesos, no desmonta imágenes ajenas y no elimina la cuarentena. Si la copia del destino está abierta, solicita cerrarla. No necesita compilar código desde el DMG.

`create_dmg.sh` incluye LumaClean.app, Applications, install.sh, Instalar_LumaClean.command y las instrucciones. Antes faltaba install.sh, por lo que el acceso de instalación del DMG estaba roto. Se generan tanto `build/LumaClean.dmg` como la copia de la raíz y un checksum en `build/LumaClean.dmg.sha256`.

`python3 scripts/verify_distribution.py` verifica la imagen, la monta en solo lectura, compara binarios/plist con la app construida, ejecuta el diagnóstico del bundle y prueba el instalador incluido hacia un destino temporal. Desmonta la imagen al terminar.

La versión del bundle es 1.1.0 (build 2). La compilación genera la arquitectura nativa del equipo, configurable con BUILD_ARCH; esta entrega se verifica en arm64. No se afirma haber generado o probado una versión universal/Intel.

## Firma y notarización

La compilación local utiliza firma ad-hoc sin Hardened Runtime, ya que Library Validation no admite esta dylib interna sin Team ID. Al configurar CODE_SIGN_IDENTITY se firman framework y app con la misma identidad, Hardened Runtime y timestamp.

`scripts/notarize_release.sh` prepara el flujo de distribución: exige una identidad Developer ID Application y un perfil NOTARY_PROFILE de notarytool, construye, envía la app a Apple, adjunta/verifica el ticket, verifica Gatekeeper, genera/firma el DMG, lo notariza y adjunta su ticket. No acepta la firma ad-hoc para ese flujo.

No se ejecutó el envío a Apple. La única identidad local disponible es de desarrollo QA, no Developer ID Application, y no se suministró un perfil de notarización. Los artefactos de esta entrega son locales, **no notarizados**. No se instalaron certificados ni se cambiaron permisos o protecciones del sistema.

Referencia: [requisitos de notarización de Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/). La semántica de launchctl se contrastó con el manual instalado de macOS (`man launchctl`).

## Resultado final de la verificación

- `./build_lumaclean.sh`: runner portátil completo aprobado, compilación de Core y SwiftUI, firma de integridad y arranque de diagnóstico aprobados.
- `swift build --product LumaClean`: aprobado.
- Pruebas negativas de bootstrap, bootout y recuperación fallida: aprobadas con ejecutor simulado.
- `./scripts/test_installer.sh`: instalación temporal, conservación de banderas de cuarentena, fallo al mover la copia anterior, rollback por verificación final y rechazo de bundle alterado aprobados.
- `./create_dmg.sh` y `python3 scripts/verify_distribution.py`: aprobados. La imagen se montó en solo lectura, el instalador incluido funcionó hacia un destino temporal y el bundle arrancó en modo diagnóstico. La imagen se desmontó correctamente.
- Bundle y plist válidos; scripts con sintaxis comprobada. Persisten advertencias de obsolescencia de SwiftUI y de hdiutil en este macOS.
- `swift test`: no ejecutable en este entorno por ausencia del framework XCTest. Notarización: no ejecutada por falta de Developer ID Application y perfil de notarytool.

Los dos DMG actuales contienen la misma versión 1.1.0 arm64. No se sustituyó `/Applications/LumaClean.app` ni se cambiaron servicios reales del usuario.
