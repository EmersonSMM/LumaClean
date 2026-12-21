# Catálogo de Rutas del Sistema y Patrones de Escaneo (PATHS.md)
*Mapeo exhaustivo de rutas inspeccionadas en BuhoCleaner y definición de la lista negra de seguridad.*

---

## 1. Rutas de Limpieza Rápida (Flash Clean)

### 1.1. Cachés de Usuario
* **Ruta Base:** `~/Library/Caches/`
* **Comportamiento:** Escaneo de subdirectorios de primer nivel.
* **Exclusiones Críticas:** 
  * `~/Library/Caches/com.apple.coresymbolicationd`
  * Procesos y aplicaciones en ejecución activa.

### 1.2. Registros y Diagnósticos
* **Rutas:**
  * `~/Library/Logs/` (Logs de usuario)
  * `/Library/Logs/DiagnosticReports/` (Reportes de fallos / crash reports de macOS)

### 1.3. Papelera del Sistema
* **Rutas:**
  * `~/.Trash/` (Papelera del usuario principal)
  * `/Volumes/*/.Trashes/` (Papeleras en discos externos y volúmenes montados)

### 1.4. Basura de Desarrollo (Xcode)
* **Rutas:**
  * `~/Library/Developer/Xcode/DerivedData/` (Índices y binarios intermedios de compilación)
  * `~/Library/Developer/Xcode/Archives/` (Paquetes generados para distribución)
  * `~/Library/Developer/Xcode/iOS DeviceSupport/` (Símbolos de versiones de iOS antiguas)

### 1.5. Descargas y Adjuntos de Correo
* **Apple Mail:** `~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads/`
* **Spark Mail:**
  * `~/Library/Containers/com.readdle.SparkDesktop.appstore/Data/Library/Caches/Spark Desktop/messagesData`
  * `~/Library/Group Containers/3L68KQB4HG.group.com.readdle.smartemail/databases/messagesData`
* **Microsoft Outlook:**
  * `~/Library/Containers/com.microsoft.Outlook/Data/tmp/Outlook Temp`
  * `~/Library/Group Containers/UBF8T346G9.Office/Outlook/Outlook 15 Profiles/Main Profile/Files`

### 1.6. Cachés de Navegadores Web
* **Google Chrome:** `~/Library/Caches/Google/Chrome/Default/Cache/`
* **Safari:** `~/Library/Containers/com.apple.Safari/Data/Library/Caches/`
* **Brave Browser:** `~/Library/Caches/BraveSoftware/Brave-Browser/Default/Cache/`
* **Mozilla Firefox:** `~/Library/Caches/Firefox/Profiles/*/cache2/`
* **Microsoft Edge:** `~/Library/Caches/Microsoft Edge/Default/Cache/`

---

## 2. Rutas del Desinstalador de Aplicaciones (App Uninstaller)

Dado un Bundle Identifier `$ID` (ej: `com.example.app`) y nombre de aplicación `$APP` (ej: `ExampleApp`):

| Componente | Rutas Buscadas |
| :--- | :--- |
| **Binario Principal** | `/Applications/$APP.app` o `~/Applications/$APP.app` |
| **Application Support** | `~/Library/Application Support/$APP/` y `~/Library/Application Support/$ID/` |
| **Cachés** | `~/Library/Caches/$ID/` |
| **Preferencias** | `~/Library/Preferences/$ID.plist` |
| **Contenedor Sandbox** | `~/Library/Containers/$ID/` |
| **Group Containers** | `~/Library/Group Containers/*.$ID/` |
| **Saved App State** | `~/Library/Saved Application State/$ID.savedState/` |
| **HTTP Storages** | `~/Library/HTTPStorages/$ID/` |
| **WebKit Storage** | `~/Library/WebKit/$ID/` |
| **Registros Locales** | `~/Library/Logs/$APP/` y `~/Library/Logs/$ID/` |
| **Crash Reports** | `~/Library/Application Support/CrashReporter/$APP_*` |

---

## 3. Rutas de Elementos de Inicio (Startup Items)

* **LaunchAgents de Usuario:** `~/Library/LaunchAgents/*.plist`
* **LaunchAgents Globales:** `/Library/LaunchAgents/*.plist`
* **LaunchDaemons del Sistema:** `/Library/LaunchDaemons/*.plist`

---

## 4. Rutas de Privacidad de Navegadores

* **Cookies de Safari:** `~/Library/Containers/com.apple.Safari/Data/Library/Cookies/Cookies.binarycookies`
* **Historial de Safari:** `~/Library/Containers/com.apple.Safari/Data/Library/Safari/History.db`
* **Cookies de Chrome:** `~/Library/Application Support/Google/Chrome/Default/Cookies`
* **Historial de Chrome:** `~/Library/Application Support/Google/Chrome/Default/History`

---

## 5. LISTA NEGRA ESTRICTA DE SEGURIDAD (Critical Blacklist)

> [!CAUTION]
> **REGLA DE ORO DE SEGURIDAD CLEAN-ROOM:**
> Ninguna rutina de limpieza, desinstalación o triturado puede mutar, mover o eliminar rutas que coincidan con la lista negra. Toda ruta debe validarse resolviendo enlaces simbólicos (`resolvingSymlinksInPath`) antes de cualquier operación I/O.

### 5.1. Directorios Protegidos por SIP y Sistema Base
* `/System` y todos sus subdirectorios
* `/usr` (excepto `/usr/local` específico si el usuario lo solicita explícitamente)
* `/bin`, `/sbin`
* `/private/var/db`, `/private/var/root`
* `/Library/Apple`
* `/Library/Preferences/Logging`
* `/Library/Security`

### 5.2. Archivos Críticos del Usuario
* `~/.ssh`
* `~/.gnupg`
* `~/.zshrc`, `~/.bashrc`, `~/.profile`
* `~/Library/Keychains`
* `~/Library/Accounts`
* `~/Library/Mail/V*` (las bases de datos de correos reales, solo se limpian descargas temporales)
* `~/Library/Messages`
* `~/Library/PersonalizationPortrait`
