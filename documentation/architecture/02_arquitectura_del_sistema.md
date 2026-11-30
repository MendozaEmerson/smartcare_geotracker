# FASE 2 — Arquitectura del sistema, diagramas y modelo de datos

> Los diagramas están en **Mermaid**. Se ven renderizados en GitHub y en VS Code (extensión *Markdown Preview Mermaid Support*). Para exportarlos como imagen: https://mermaid.live (pegar el bloque → *Actions → PNG/SVG*).

---

## 1. Vista general (diagrama de componentes)

```mermaid
flowchart LR
  subgraph NODO["📱 Teléfono de la persona monitoreada (NODO SENSOR)"]
    GPS[GNSS / Fused Location]
    ACC[Acelerómetro MEMS]
    BTN[Botón SOS]
    DET[FallDetector<br/>máquina de estados]
    GEO[Evaluador de geocercas]
    NODE[SensorNodeProvider]
    MQC1[Cliente MQTT]
    GPS --> NODE
    ACC --> DET --> NODE
    BTN --> NODE
    NODE --> GEO --> NODE
    NODE <--> MQC1
  end

  subgraph ESP["🔧 ESP32 (Fase 9, opcional)"]
    NEO[NEO-6M] --> FW[Firmware]
    MPU[MPU6050] --> FW
    PB[Pulsador SOS] --> FW
  end

  subgraph CLOUD["☁️ Nube"]
    BROKER[(Broker MQTT<br/>HiveMQ Cloud / Mosquitto<br/>TLS 8883)]
    AUTH[Firebase Authentication]
    FS[(Cloud Firestore)]
  end

  subgraph CUID["📱 Teléfono del cuidador"]
    MQC2[Cliente MQTT]
    UI[Mapa · Alertas · Historial · Geocercas]
    MQC2 <--> UI
  end

  MQC1 <-- "telemetría / eventos / comandos" --> BROKER
  FW <-- "mismo contrato MQTT" --> BROKER
  BROKER <--> MQC2
  NODE -- "alertas (registro)" --> FS
  UI -- "lee historial, guarda geocercas" --> FS
  NODE -. login .-> AUTH
  UI -. login .-> AUTH
```

**Lectura del diagrama:** los sensores alimentan al nodo; el nodo decide (¿caída? ¿salió de la geocerca?) y **publica** en el broker; el cuidador está **suscrito** y recibe en tiempo real. Firestore guarda lo que debe perdurar. El ESP32 se conecta al **mismo broker con los mismos tópicos**.

## 2. Arquitectura en capas de la app Flutter

```mermaid
flowchart TB
  S[screens / widgets<br/>Interfaz] --> P[providers<br/>Estado ChangeNotifier]
  P --> R[repositories<br/>Firestore: usuarios, dispositivos, eventos, geocercas]
  P --> SV[services<br/>sensores · fall_detection · mqtt · geofence]
  R --> M[models<br/>GeoFix · AccelSample · NodeEvent · Geofence ...]
  SV --> M
  SV --> PLAT[(Plugins: geolocator, sensors_plus,<br/>mqtt_client, firebase)]
```

Reglas: la interfaz **no** habla con sensores ni con MQTT directamente; los `services` no conocen widgets; los `models` son Dart puro y serializables a JSON (el mismo JSON que produce el ESP32).

## 3. Diagrama de casos de uso

```mermaid
flowchart LR
  PM((Persona<br/>monitoreada))
  CU((Cuidador /<br/>familiar))
  SIS((Sistema / nodo))

  subgraph SmartCare & GeoTracker
    UC1([Registrarse e iniciar sesión])
    UC2([Otorgar consentimiento y vincular cuidador])
    UC3([Activar / desactivar monitoreo])
    UC4([Enviar SOS])
    UC5([Cancelar falsa alarma de caída])
    UC6([Detectar posible caída])
    UC7([Publicar ubicación periódica])
    UC8([Evaluar geocercas])
    UC9([Ver ubicación en mapa])
    UC10([Solicitar ubicación actual])
    UC11([Activar seguimiento continuo])
    UC12([Recibir y atender alertas])
    UC13([Consultar historial])
    UC14([Configurar geocercas])
    UC15([Ver estado del dispositivo])
  end

  PM --- UC1 & UC2 & UC3 & UC4 & UC5
  CU --- UC1 & UC9 & UC10 & UC11 & UC12 & UC13 & UC14 & UC15
  SIS --- UC6 & UC7 & UC8
```

## 4. Diagramas de secuencia

### 4.1 Detección de posible caída

```mermaid
sequenceDiagram
  participant A as Acelerómetro (50 Hz)
  participant D as FallDetector
  participant N as Nodo (app persona)
  participant B as Broker MQTT
  participant F as Firestore
  participant C as App cuidador

  loop cada 20 ms
    A->>D: AccelSample(t, x, y, z)
  end
  D->>D: caída libre (<0.6 g) → impacto (>2.5 g)
  D->>D: espera rebotes 1 s → quietud 2 s + cambio de postura ≥45°
  D-->>N: FallDetected(pico, ángulo, std)
  N->>N: pantalla "¿Estás bien?" (15 s)
  alt la persona pulsa "Estoy bien"
    N->>F: evento fall_cancelled (falsa alarma, para estadística)
  else no responde
    N->>N: obtiene ubicación fresca (≤ 8 s)
    N->>B: PUBLISH .../events {type: fall_alert, location} QoS 1
    B->>C: entrega en tiempo real
    C->>C: notificación sonora + pantalla de emergencia
    N->>F: guarda evento en devices/{id}/events
    C->>F: marca "atendido por" (ack)
  end
```

### 4.2 Solicitud de ubicación bajo demanda

```mermaid
sequenceDiagram
  participant C as App cuidador
  participant B as Broker MQTT
  participant N as Nodo
  C->>B: PUBLISH .../cmd {cmdId, type: locate, from: uid}
  B->>N: entrega comando
  N->>N: ¿uid autorizado? ¿cmd no repetido?
  N->>N: getCurrentPosition (alta precisión)
  N->>B: PUBLISH .../cmd/ack {cmdId, ok: true}
  N->>B: PUBLISH .../telemetry/location (retained)
  B->>C: ubicación → se dibuja en el mapa
  Note over C: Si no llega ack en 30 s:<br/>"Dispositivo sin respuesta"
```

### 4.3 Salida de geocerca

```mermaid
sequenceDiagram
  participant C as App cuidador
  participant F as Firestore
  participant B as Broker
  participant N as Nodo
  C->>F: guarda geocerca (centro, radio)
  C->>B: PUBLISH .../config/geofences (retained)
  B->>N: lista de geocercas
  loop cada nueva ubicación
    N->>N: distancia Haversine al centro > radio + margen?
  end
  N->>B: PUBLISH .../events {type: geofence_exit, geofenceId}
  B->>C: alerta
  N->>F: registra evento
```

### 4.4 Estado en línea (Last Will)

```mermaid
sequenceDiagram
  participant N as Nodo
  participant B as Broker
  participant C as Cuidador
  N->>B: CONNECT (will: .../status = {online:false}, retained)
  N->>B: PUBLISH .../status {online:true, battery, gps} retained
  B->>C: online
  Note over N: Se pierde la red / se apaga el teléfono
  B->>B: keep-alive vencido (≈1.5 × 30 s)
  B->>C: PUBLISH automático del Will {online:false}
```

## 5. Contrato MQTT

Prefijo: `smartcare/v1/devices/{deviceId}/` — `deviceId` es un UUID v4 aleatorio (122 bits): imposible de adivinar por fuerza bruta.

| Tópico (sufijo) | Dirección | QoS | Retained | Contenido |
|---|---|:-:|:-:|---|
| `status` | nodo → | 1 | Sí | Estado; también es el *Last Will* (`online:false`) |
| `telemetry/location` | nodo → | 1 | Sí | Última ubicación (periódica o por comando) |
| `telemetry/accel` | nodo → | 0 | No | Resumen 1 Hz del acelerómetro, solo en modo "en vivo" |
| `events` | nodo → | 1 | No | SOS, caída, cancelación, salida/entrada de geocerca |
| `cmd` | cuidador → nodo | 1 | No | `locate`, `track_start`, `track_stop`, `ping` |
| `cmd/ack` | nodo → | 1 | No | Respuesta a un comando |
| `config/geofences` | cuidador → nodo | 1 | Sí | Lista de geocercas activas |

> **QoS 0** = "como mucho una vez" (puede perderse: aceptable para datos de 1 Hz que se reemplazan). **QoS 1** = "al menos una vez" (el broker confirma con PUBACK; puede duplicarse, por eso cada evento lleva `eventId` y el receptor descarta repetidos). **Retained** = el broker guarda el último mensaje del tópico y se lo entrega a quien se suscriba después.

### Ejemplos de mensajes

`status`
```json
{"online": true, "ts": 1795455600000, "battery": 0.82, "gps": true,
 "monitoring": true, "node": "phone", "app": "1.0.0"}
```

`telemetry/location`
```json
{"lat": -16.398803, "lng": -71.536883, "acc": 7.5, "alt": 2335.0,
 "spd": 0.4, "ts": 1795455600000, "mock": false, "src": "phone_gps",
 "reason": "periodic"}
```
`reason`: `periodic` | `on_demand` | `tracking` | `event`.

`telemetry/accel` (resumen de 1 s, no las 50 muestras crudas)
```json
{"ts": 1795455600000, "n": 50, "mag_min": 9.41, "mag_max": 10.32,
 "mag_mean": 9.81, "mag_std": 0.18, "last": {"x": 0.12, "y": 9.77, "z": 0.65}}
```

`events`
```json
{"eventId": "6f1c0a2e-3b0e-4a51-9a63-0c0e8a5b7d11", "type": "fall_alert",
 "ts": 1795455612000, "simulated": false,
 "location": {"lat": -16.398803, "lng": -71.536883, "acc": 9.0, "ts": 1795455610000, "src": "phone_gps"},
 "details": {"peak_g": 3.41, "free_fall_ms": 280, "angle_deg": 78.5, "post_std": 0.21, "is_fall": true}}
```
Tipos: `sos`, `fall_suspected`, `fall_alert`, `fall_cancelled`, `geofence_exit`, `geofence_enter`, `low_battery`. El campo `simulated` es **obligatorio**: el cuidador ve "PRUEBA" y nunca confunde una simulación con una emergencia real.

`cmd` / `cmd/ack`
```json
{"cmdId": "b7e2…", "type": "locate", "from": "uidCuidador123", "ts": 1795455620000}
```
```json
{"cmdId": "b7e2…", "ok": true, "ts": 1795455623500, "latency_ms": 3500}
```
Si el comando es rechazado: `{"cmdId": "…", "ok": false, "error": "unauthorized"}`.

`config/geofences`
```json
{"version": 3, "updatedBy": "uidCuidador123", "geofences": [
  {"id": "casa", "name": "Casa", "lat": -16.4090, "lng": -71.5375, "radius_m": 150, "active": true}
]}
```

## 6. Modelo de datos (Cloud Firestore)

```mermaid
erDiagram
  USERS ||--o{ DEVICES : "es dueño (persona monitoreada)"
  USERS }o--o{ DEVICES : "cuida (caregiverIds)"
  DEVICES ||--o{ GEOFENCES : tiene
  DEVICES ||--o{ EVENTS : registra
  DEVICES ||--o{ LOCATIONS : "historial muestreado"
  DEVICES ||--o{ SENSOR_WINDOWS : "ventanas de impacto"
  PAIRING_CODES }o--|| DEVICES : vincula
```

| Colección | Documento | Propósito | Retención |
|---|---|---|---|
| `users/{uid}` | perfil y rol | identidad | mientras exista la cuenta |
| `devices/{deviceId}` | nodo, dueño, cuidadores, consentimiento, ajustes | autorización | mientras exista |
| `devices/{id}/geofences/{gid}` | zonas seguras | configuración | hasta borrarse |
| `devices/{id}/events/{eventId}` | alertas e incidentes | historial / auditoría | 90 días (`expireAt` + política TTL) |
| `devices/{id}/locations/{auto}` | 1 punto cada 5 min o por evento | recorrido reciente | 7 días (TTL) |
| `devices/{id}/sensor_windows/{eventId}` | 6 s de acelerometría alrededor de un impacto | calibrar el algoritmo (Fase 8) | 30 días, solo con consentimiento |
| `pairingCodes/{code}` | código de 6 dígitos para vincular | emparejamiento | 10 minutos |

### Ejemplos JSON

`users/uidMaria`
```json
{"displayName": "María Quispe", "email": "maria@example.com", "role": "monitored",
 "phone": "+51 9XX XXX XXX", "createdAt": "2026-11-23T15:00:00Z"}
```

`devices/6f2d…-uuid`
```json
{"ownerUid": "uidMaria", "displayName": "Teléfono de María", "nodeType": "phone",
 "caregiverIds": ["uidCarlos"],
 "consent": {"accepted": true, "grantedBy": "self", "representativeName": null,
             "acceptedAt": "2026-11-23T15:02:00Z", "policyVersion": "1.0"},
 "settings": {"locationIntervalSec": 30, "confirmationSec": 15,
              "fall": {"impact_g": 2.5, "ff_g": 0.6, "require_ff": true}},
 "createdAt": "2026-11-23T15:01:00Z"}
```

`devices/{id}/geofences/casa`
```json
{"name": "Casa", "center": {"lat": -16.4090, "lng": -71.5375}, "radiusM": 150,
 "active": true, "createdBy": "uidCarlos", "createdAt": "2026-11-23T16:00:00Z"}
```

`devices/{id}/events/6f1c…`
```json
{"type": "sos", "ts": "2026-11-23T17:20:05Z", "simulated": false,
 "location": {"lat": -16.3988, "lng": -71.5369, "acc": 8.0},
 "details": {"trigger": "button"},
 "ackBy": "uidCarlos", "ackAt": "2026-11-23T17:20:40Z",
 "expireAt": "2027-02-21T17:20:05Z"}
```

`devices/{id}/locations/auto`
```json
{"lat": -16.3988, "lng": -71.5369, "acc": 6.0, "ts": "2026-11-23T17:15:00Z",
 "reason": "sampled", "expireAt": "2026-11-30T17:15:00Z"}
```

`devices/{id}/sensor_windows/6f1c…`
```json
{"eventId": "6f1c…", "rateHz": 50, "label": "fall_alert",
 "samples": [{"t": 0, "x": 0.1, "y": 9.8, "z": 0.3}, {"t": 20, "x": 0.2, "y": 9.6, "z": 0.4}],
 "expireAt": "2026-12-23T17:20:05Z"}
```

`pairingCodes/482913`
```json
{"deviceId": "6f2d…-uuid", "ownerUid": "uidMaria", "expiresAt": "2026-11-23T15:12:00Z"}
```

## 7. Diseño de seguridad y privacidad (resumen; detalle en la Fase 6)

| Riesgo | Control |
|---|---|
| Alguien sin cuenta ve ubicaciones | Firebase Auth obligatorio; reglas Firestore: un dispositivo solo lo leen `ownerUid` y los `caregiverIds`. |
| Vincularse sin permiso | Código de 6 dígitos generado por la **persona monitoreada**, válido 10 min, de un solo uso; requiere **consentimiento** registrado (propio o del representante legal). |
| Espionaje del tráfico | MQTT sobre **TLS** (8883). Firestore siempre usa HTTPS. |
| Credenciales en el código | No hay credenciales en el repositorio: se inyectan con `--dart-define-from-file=config/env.json` (archivo en `.gitignore`); se entrega `env.example.json`. |
| Comandos falsificados | Comandos con `cmdId` único, marca de tiempo (se rechazan los de > 60 s) y `from` verificado contra `caregiverIds`. |
| Limitación honesta del plan gratuito de HiveMQ | Todos los clientes comparten credenciales del clúster: la protección por tópico depende del UUID secreto + TLS. En producción: credenciales por dispositivo y **ACL por tópico** (se entrega `backend/mqtt/mosquitto/acl` como referencia) o autenticación del broker con el token de Firebase. |
| Conservación indefinida | `expireAt` + política TTL de Firestore; botón "Borrar mi historial" (Fase 6). |
| Confundir prueba con emergencia | Campo `simulated` obligatorio en todos los eventos. |

## 8. Decisiones de diseño clave (para defender ante el docente)

1. **La detección ocurre en el borde (edge computing)**: el teléfono analiza 50 muestras/s localmente y solo transmite el resultado. Enviar 50 mensajes/s a la nube gastaría batería y datos sin beneficio.
2. **Las geocercas también se evalúan en el nodo**: funciona aunque el cuidador tenga la app cerrada; el evento queda en Firestore.
3. **Contrato de datos único** (`GeoFix`, `NodeEvent`): el ESP32 genera el mismo JSON que el teléfono → la app del cuidador no distingue el tipo de nodo.
4. **Inversión de dependencias** (`NodeEventSink`): el nodo funciona y se prueba sin red (Fase 4) y luego se conecta a MQTT (Fase 5) sin reescribirlo.
