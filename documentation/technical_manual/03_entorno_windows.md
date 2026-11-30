# FASE 3 — Configuración del entorno de desarrollo en Windows

> **Estado de TU computadora (revisado el 23/11/2026 con `flutter doctor`):**
>
> | Componente | Estado |
> |---|---|
> | Flutter 3.47.9 (stable) + Dart 3.13.7 | ✅ Instalado en `C:\Users\Asus\flutter` |
> | Android SDK 36 | ✅ Instalado |
> | Android **cmdline-tools** | ❌ Falta → Paso 3.2 |
> | Licencias de Android | ❌ Sin aceptar → Paso 3.3 |
> | Chrome, Visual Studio Build Tools, Git, Docker, Node.js | ✅ |
>
> Puedes saltar los pasos que ya están hechos (marcados "ya lo tienes").

---

## 1. Qué es cada programa (en una línea)

| Programa | Para qué sirve |
|---|---|
| **Flutter SDK** | Framework para crear la app; incluye el compilador y la herramienta `flutter`. |
| **Dart** | El lenguaje de Flutter. **Viene dentro de Flutter**: no se instala aparte. |
| **Android Studio** | Trae el *Android SDK* (compiladores, herramientas `adb`) y el emulador. |
| **VS Code** | Editor donde escribirás y ejecutarás el código. |
| **Git** | Control de versiones (trabajo en equipo). |
| **Docker Desktop** | Ejecuta el broker Mosquitto local (opcional, Fase 5). |

## 2. Instalar Flutter (ya lo tienes — referencia para tus compañeros)

1. Abre https://docs.flutter.dev/get-started/install/windows → **Android** → descarga el ZIP del SDK estable.
2. Extrae en `C:\Users\<tu_usuario>\flutter` (**no** en `C:\Program Files`, que exige permisos de administrador).
3. Tecla Windows → escribe **"variables de entorno"** → *Editar las variables de entorno de esta cuenta* → selecciona **Path** → **Editar** → **Nuevo** → `C:\Users\<tu_usuario>\flutter\bin` → **Aceptar** en todas las ventanas.
4. Cierra y abre de nuevo la terminal y comprueba:

```powershell
flutter --version
```
Resultado esperado: `Flutter 3.x.x • channel stable …` y `Tools • Dart 3.x.x`.

## 3. Android Studio y Android SDK

### 3.1 Instalar Android Studio (ya tienes el SDK)
1. https://developer.android.com/studio → **Download Android Studio** → ejecuta el instalador con las opciones por defecto.
2. Primera apertura: **Standard** → **Next** → acepta → **Finish**. Descarga el SDK (≈ 3 GB).

### 3.2 Instalar *Android SDK Command-line Tools* (TE FALTA)
1. Abre Android Studio → en la pantalla de bienvenida: **More Actions → SDK Manager** (con un proyecto abierto: **File → Settings → Languages & Frameworks → Android SDK**).
2. Pestaña **SDK Tools**.
3. Marca **Android SDK Command-line Tools (latest)**.
4. **Apply** → **OK** → espera a que termine.

### 3.3 Aceptar las licencias (TE FALTA)
```powershell
flutter doctor --android-licenses
```
Responde `y` + Enter a cada pregunta. Al final: `All SDK package licenses accepted`.

### 3.4 Verificar
```powershell
flutter doctor
```
Esperado: `[√] Android toolchain - develop for Android devices`. Las advertencias de *Visual Studio* o *Chrome* no afectan a este proyecto.

## 4. Configurar VS Code
1. Instala VS Code desde https://code.visualstudio.com.
2. Abre VS Code → icono de **Extensiones** (cuatro cuadrados, barra izquierda, o `Ctrl+Shift+X`) → busca **Flutter** (de Dart Code) → **Install** (instala también *Dart*).
3. Recomendadas: **Markdown Preview Mermaid Support** (para ver los diagramas), **Error Lens**.
4. **File → Open Folder…** → selecciona `smartcare_geotracker\mobile_app`.
5. En la barra inferior derecha aparece el dispositivo seleccionado (p. ej. *No Device* o el nombre de tu teléfono).

## 5. Preparar tu teléfono Android
1. **Ajustes → Acerca del teléfono** → toca **Número de compilación** 7 veces → "Ahora eres desarrollador". (En Xiaomi: *Versión de MIUI/HyperOS*; en Samsung: *Información de software → Número de compilación*.)
2. **Ajustes → Sistema → Opciones de desarrollador** → activa **Depuración por USB**.
3. Conecta el cable USB (de **datos**, no solo de carga). En el teléfono aparece *¿Permitir depuración USB?* → marca *Permitir siempre* → **Aceptar**.
4. En la PC:
```powershell
flutter devices
```
Esperado: una línea con tu modelo, p. ej. `SM A546E (mobile) • R58N… • android-arm64 • Android 15 (API 35)`.

> Xiaomi/Redmi/POCO: activa también **Instalar vía USB** y **Depuración USB (ajustes de seguridad)** en Opciones de desarrollador.

## 6. Abrir y ejecutar el proyecto (Fase 4)

```powershell
cd C:\Users\Asus\IINFOUNSA\FinalProject\smartcare_geotracker\mobile_app
```
```powershell
flutter pub get
```
Esperado: `Got dependencies!` (descarga `geolocator`, `sensors_plus`, `provider`, `path_provider`).

```powershell
flutter test
```
Esperado: `+18: All tests passed!` (pruebas del detector y de los modelos; no necesitan teléfono).

```powershell
flutter run
```
Esperado: compila (la primera vez tarda 3–8 minutos por Gradle), instala la app **SmartCare** en el teléfono y muestra *Nodo sensor*. En la terminal: `Flutter run key commands. r Hot reload…`.

Desde VS Code: abre `lib/main.dart` → **F5** (o *Run → Start Debugging*).

## 7. Errores frecuentes

| Mensaje | Causa | Solución |
|---|---|---|
| `'flutter' no se reconoce como comando` | Falta en el PATH | Paso 2.3 y reabrir la terminal |
| `Android sdkmanager not found` / `cmdline-tools component is missing` | Falta cmdline-tools | Paso 3.2 |
| `Android license status unknown` | Licencias | Paso 3.3 |
| `No connected devices` | Cable, depuración USB o driver | Otro cable/puerto; revoca autorizaciones USB en Opciones de desarrollador y reconecta; en Windows instala el *Google USB Driver* (SDK Manager → SDK Tools) o el driver del fabricante |
| `INSTALL_FAILED_USER_RESTRICTED` | Xiaomi bloquea instalación por USB | Activa *Instalar vía USB* |
| Gradle se queda en `Running Gradle task 'assembleDebug'` mucho tiempo | Primera descarga de dependencias | Esperar (necesita Internet). Si falla: `flutter clean` y repetir |
| `Lost connection to device` | El teléfono bloqueó la pantalla o el cable se movió | Reconectar y `flutter run` |

## 8. Lo que se configurará en fases siguientes (no lo hagas todavía)
- **Fase 5:** cuenta en HiveMQ Cloud y/o Mosquitto en Docker; archivo `config/env.json` con las credenciales del broker.
- **Fase 6:** proyecto en Firebase Console + `flutterfire configure`.
