# Configurar el broker MQTT y Firebase (paso a paso)

La app funciona **sin configurar nada**: usa el broker público de prueba y el "modo demo local" (sin cuentas en la nube). Para una demostración seria y para datos reales, configura lo siguiente.

---

## A. Broker privado gratuito: HiveMQ Cloud (recomendado)

1. Entra a https://console.hivemq.cloud y pulsa **Sign up** (puedes usar tu cuenta de Google).
2. Elige **Serverless (Free)** → **Create cluster**. Espera a que diga *Running*.
3. En **Overview** copia el **Cluster URL** (ejemplo `abc123.s1.eu.hivemq.cloud`). El puerto TLS es **8883**.
4. Ve a **Access Management** → **Credentials** → crea un usuario y contraseña con permiso **Publish and Subscribe**.
5. En **cada teléfono** (persona y cuidador): app → ⚙ **Configuración** → **Cambiar broker**:
   - Host: el Cluster URL · Puerto: 8883 · **Usar TLS: activado**
   - Usuario y contraseña del paso 4 → **Guardar y reconectar**.
6. El indicador debe pasar a **Conectado (MQTT)**. Ambos teléfonos deben usar el **mismo** broker.

> La contraseña se guarda cifrada en el teléfono (Android Keystore). No la escribas en el código ni la subas a GitHub.

Alternativa sin escribirla en la app: copiar `mobile_app/config/env.example.json` como `config/env.json`, completar `MQTT_HOST`, `MQTT_USERNAME`, `MQTT_PASSWORD` y ejecutar:
```powershell
flutter run --dart-define-from-file=config/env.json
```

## B. Broker local en tu PC: Mosquitto con Docker (laboratorio)

1. Abre **Docker Desktop** y espera a que diga *Engine running*.
2. En PowerShell:
```powershell
cd "D:\Proyecto Plataformas\smartcare_geotracker\backend\mqtt\mosquitto"
```
```powershell
docker compose up -d
```
3. Busca la IP de tu PC con `ipconfig` (línea **Dirección IPv4**, p. ej. `192.168.1.40`).
4. En los teléfonos (misma Wi-Fi que el PC): Host = esa IP, Puerto 1883, TLS desactivado.
5. Para ver TODO el tráfico en vivo (útil para la exposición):
```powershell
docker exec -it smartcare-mosquitto mosquitto_sub -v -t "smartcare/#"
```
6. Si Windows pregunta por el Firewall, permite el acceso en **redes privadas**.

## C. Firebase (cuentas reales, historial en la nube)

1. Entra a https://console.firebase.google.com → **Agregar proyecto** → nombre `smartcare-unsa` → puedes desactivar Google Analytics → **Crear**.
2. **Authentication** → **Comenzar** → pestaña *Sign-in method* → **Correo electrónico/contraseña** → Habilitar → Guardar.
3. **Firestore Database** → **Crear base de datos** → modo **producción** → ubicación `southamerica-east1` (São Paulo) → Crear.
4. Pestaña **Reglas** → borra todo, pega el contenido de `backend/firebase/firestore.rules` → **Publicar**.
5. (Opcional, borrado automático a 90 días) Firestore → **TTL** → crear política: grupo de colecciones `events`, campo `expireAt`.
6. ⚙ **Configuración del proyecto** → *Tus apps* → icono **Android** → nombre del paquete `pe.edu.unsa.smartcare_geotracker` → Registrar. Puedes **omitir** la descarga de `google-services.json` (la app no lo necesita).
7. En la misma página (Configuración del proyecto → General) copia:
   - **Clave de API web** → `FIREBASE_API_KEY`
   - **ID de la app** (empieza con `1:`) → `FIREBASE_APP_ID`
   - **ID del proyecto** → `FIREBASE_PROJECT_ID`
   - **Número del proyecto** → `FIREBASE_MESSAGING_SENDER_ID`
8. Pon esos valores en `mobile_app/config/env.json` (copiado de `env.example.json`) y ejecuta:
```powershell
flutter run --dart-define-from-file=config/env.json
```
9. Ahora la pantalla de inicio pide **correo y contraseña** y en Configuración se lee "cuenta Firebase".

> Si Firebase no se configura, todo lo demás funciona igual; solo no hay cuentas en la nube ni historial compartido en Firestore. La app lo dice claramente ("modo demo local").
