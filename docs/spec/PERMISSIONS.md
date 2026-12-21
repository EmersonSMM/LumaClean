# Permisos, Entitlements y Elevación de Privilegios (PERMISSIONS.md)
*Análisis técnico de permisos requeridos en macOS y estrategia de elevación segura.*

---

## 1. Entitlements y Permisos Declarados en BuhoCleaner

### 1.1. Inspección de Entitlements (`codesign -d --entitlements`)
* **Estado:** Confirmado.
* **Entitlement observado:**
  ```xml
  <dict>
      <key>com.apple.security.personal-information.photos-library</key>
      <true/>
  </dict>
  ```
* **Observación Clave:** BuhoCleaner **no** opera en sandbox estricto (`com.apple.security.app-sandbox` está ausente). Esto le permite ejecutar como una app de escritorio tradicional con acceso a las rutas del usuario (`$HOME/Library`), pero sujeto al sistema TCC (Transparency, Consent, and Control) de macOS.

### 1.2. Declaraciones en `Info.plist` (TCC Prompts)
1. `NSAppDataUsageDescription`: "BuhoCleaner needs your permission to access your application junk/cache data so as to uninstall them completely."
2. `NSAppleEventsUsageDescription`: "In order to remove remaining startup items and completely uninstall BuhoCleaner, please grant the permission of System Events."
3. `NSPhotoLibraryUsageDescription`: "This will allow the app to scan your library. Your photos will be analyzed locally and won’t be uploaded or transferred anywhere."

---

## 2. Acceso Total al Disco (Full Disk Access - FDA)

### 2.1. Necesidad
* En macOS Mojave (10.14) y superior, carpetas como `~/Library/Mail`, `~/Library/Containers/com.apple.mail`, `~/Library/Safari` y los diagnósticos en `/Library/Logs` están protegidos por TCC.
* Sin Full Disk Access, las llamadas del `FileManager` devuelven error de permiso denegado (`EPERM` / `NSFileReadNoPermissionError`).

### 2.2. Detección de Estado de Permiso FDA
* Para verificar si la aplicación goza de FDA sin colgar la UI:
  Intentar abrir en modo lectura un archivo que siempre está protegido por TCC, por ejemplo:
  `~/Library/Safari/CloudTabs.db` o `~/Library/Preferences/com.apple.mail.plist`.
* Si la lectura falla con error de permisos, FDA está inactivo.

---

## 3. Elevación de Privilegios y Helper Privilegiado

### 3.1. Arquitectura Observada en BuhoCleaner
* **Mecanismo:** `SMPrivilegedExecutables` en `Info.plist` enlazado con `SMJobBless`.
* **Ruta de instalación:** `/Library/PrivilegedHelperTools/com.drbuho.BuhoCleaner.PrivilegedHelperTool`.
* **Daemon plist:** `/Library/LaunchDaemons/com.drbuho.BuhoCleaner.PrivilegedHelperTool.plist`.
* **Comunicación:** Protocolo `NSXPCConnection` bidireccional (`BCHelperProtocol` / `BCHelperDelegate`).
* **Operaciones delegadas al helper:**
  * Eliminación de archivos pertenecientes a `root` (ej: Daemons en `/Library/LaunchDaemons`).
  * Finalización forzosa de procesos bloqueados de otras cuentas.

### 3.2. Estrategia Clean-Room para LumaClean
* **Enfoque Moderno (macOS 13+ Ventura / Sonoma / Sequoia):**
  * Emplear `SMAppService.daemon(plistName:)` o degradación elegante sin forzar la instalación inmediata de un helper.
  * **Principio de Mínimo Privilegio:** El 95% de la limpieza (Cachés de usuario, Papelera, Descargas, Archivos grandes, Duplicados, Xcode) opera dentro del contexto del usuario estándar y **no requiere root**.
  * Solicitar privilegios elevados *únicamente* cuando el usuario intente eliminar un LaunchDaemon del sistema en `/Library/LaunchDaemons`.
  * Si el permiso falta o el usuario cancela la elevación, el sistema degrada elegantemente: omite el archivo protegido, notifica al usuario y continúa con el resto de la cola.
