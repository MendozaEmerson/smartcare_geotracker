# FASES 5–7 — Comunicación IoT, app del cuidador e integración

## 1. Qué se agregó

| Componente | Archivo | Qué hace |
|---|---|---|
| Cliente MQTT | `lib/services/mqtt/mqtt_service.dart` | Conecta al broker (TLS + usuario si se configuran), *Last Will*, reconexión automática, publicar/recibir JSON |
| Contrato de tópicos | `lib/services/mqtt/topics.dart` | Mismos tópicos en teléfono y ESP32 |
| Lado del nodo | `lib/providers/device_link_provider.dart` | Publica estado, ubicación, eventos y acelerómetro; recibe comandos y geocercas; vinculación con consentimiento |
| Envío de eventos | `lib/services/events/mqtt_event_sink.dart` | MQTT QoS 1 + cola si no hay conexión + registro en Firestore |
| Geocercas | `lib/services/geofence/geofence_evaluator.dart` | Haversine + histéresis, evaluadas en el nodo |
| Lado del cuidador | `lib/providers/caregiver_provider.dart` | Suscripciones, mapa, alarmas, historial, comandos, mediciones de latencia |
| Sesión y roles | `lib/providers/session_provider.dart` | Rol, identidad (Firebase o local), consentimiento |
| Firebase (opcional) | `lib/services/cloud/firebase_services.dart` | Auth correo/contraseña, usuarios, dispositivos, eventos, geocercas |
| Pantallas | `lib/screens/**` | Bienvenida, login/registro, consentimiento, panel persona, panel cuidador (mapa, alertas, geocercas, dispositivo), emergencia, configuración |
| Segundo plano | `location_service.dart` (`keepAliveInBackground`) + manifiesto | Servicio en primer plano con notificación |

## 2. Cómo viaja un SOS (de punta a punta)

```
Persona mantiene SOS 1 s
  → SensorNodeProvider.triggerSos()  (ubicación fresca ≤ 8 s)
  → _addEvent() → MqttEventSink.publish()
      → MQTT PUBLISH smartcare/v1/devices/{id}/events  QoS 1  {"type":"sos",...}
      → Firestore devices/{id}/events/{eventId}       (si Firebase está activo)
Broker HiveMQ / Mosquitto
  → entrega a todos los suscritos a ese tópico
CaregiverProvider._onEvent()
  → descarta duplicados (eventId) → historial → _raiseAlarm()
  → pantalla roja de emergencia + sirena en bucle
Cuidador pulsa "Atendido"
  → MQTT .../cmd {"type":"alert_ack"} → el teléfono de la persona muestra
    "Carlos vio tu alerta y está en camino."
```

## 3. Vinculación con consentimiento (sin servidor propio)

```mermaid
sequenceDiagram
  participant P as Teléfono persona
  participant B as Broker
  participant C as Teléfono cuidador
  P->>P: "Vincular a un familiar" → código 482 913 (10 min)
  P->>B: SUBSCRIBE smartcare/v1/pair/482913/request
  C->>B: SUBSCRIBE .../pair/482913/response
  C->>B: PUBLISH .../pair/482913/request {caregiverId, name}
  B->>P: solicitud
  P->>P: "Carlos quiere acompañarte" → [Aceptar] (consentimiento)
  P->>B: PUBLISH .../pair/482913/response {accepted, deviceId}
  B->>C: respuesta → guarda deviceId y se suscribe al dispositivo
```

Desde ese momento el nodo **solo obedece comandos** cuyo campo `from` esté en su lista de cuidadores aceptados; los demás reciben `{"ok":false,"error":"unauthorized"}`.

## 4. Comandos implementados

| `type` | Qué hace el nodo | Respuesta |
|---|---|---|
| `locate` | Obtiene una ubicación nueva y la publica con `reason: on_demand` | ack `ok` + `latency_ms` |
| `track_start` | Ubicación cada 3 s + resumen del acelerómetro cada 1 s | ack |
| `track_stop` | Vuelve a ubicación periódica (publicada cada 30 s) | ack |
| `ping` | Nada (prueba de comunicación) | ack |
| `alert_ack` | Muestra "Tu familiar vio tu alerta" | ack |

## 5. Comunicación REAL comprobada

`tool/mqtt_smoke_test.dart` simula en el PC un nodo y un cuidador con el **mismo** `MqttService` de la app, conectados a un broker real. Resultado obtenido el 29/11/2026 contra `broker.hivemq.com` (público):

```
[OK] Nodo conecta al broker (482 ms)
[OK] Cuidador conecta al broker (501 ms)
[OK] Mensaje RETENIDO de estado llega al suscriptor tardío
[OK] Evento SOS llega al cuidador (retardo 266 ms)
[OK] Comando locate → ack (ida y vuelta) (RTT 727 ms)
[OK] Geocercas retenidas llegan al nodo
Resultado: 6 OK, 0 fallas
```

> Esta es una prueba de comunicación PC↔broker↔PC. La prueba entre **dos teléfonos** está en `documentation/testing/02_pruebas_sistema.md` y debe ejecutarla el equipo.

Para repetirla:
```powershell
cd "D:\Proyecto Plataformas\smartcare_geotracker\mobile_app"
dart run tool/mqtt_smoke_test.dart
```

## 6. Segundo plano (Fase 7) — qué se hizo y qué limita Android

- Al activar el monitoreo, la ubicación se pide mediante un **servicio en primer plano** (notificación fija "SmartCare: monitoreo activo"). Android no suele cerrar una app con ese servicio, así que el acelerómetro, el GPS y MQTT siguen funcionando con la pantalla apagada.
- No se usa `ACCESS_BACKGROUND_LOCATION` (Google Play exige justificarlo); el servicio visible es la alternativa permitida.
- **Limitaciones:** algunos fabricantes (Xiaomi, Samsung, Huawei) cierran apps igualmente → en el teléfono: *Ajustes → Batería → SmartCare → Sin restricciones*. En Android 13+, permitir **Notificaciones** cuando la app lo pida para ver el aviso fijo.
- **Teléfono del cuidador:** recibe alertas mientras la app está abierta o en segundo plano reciente. Si Android cierra la app, no hay notificación push (requeriría Firebase Cloud Messaging + un servidor: trabajo futuro).

## 7. Seguridad: lo implementado y lo pendiente

| Control | Estado |
|---|---|
| Credenciales fuera del código (`--dart-define-from-file`, almacenamiento seguro Android Keystore) | ✅ |
| TLS hacia HiveMQ Cloud (puerto 8883) | ✅ (al configurar el broker privado) |
| Consentimiento registrado y revocable | ✅ |
| Vinculación con código temporal + aceptación explícita | ✅ |
| Autorización de comandos por lista de cuidadores | ✅ |
| Eventos con `eventId` (antiduplicado) y bandera `simulated` | ✅ |
| Reglas Firestore por dueño/cuidadores | ✅ (`backend/firebase/firestore.rules`) |
| ACL por tópico en el broker | ✅ referencia para Mosquitto (`backend/mqtt/mosquitto/config/acl`); en HiveMQ Cloud gratuito las credenciales comparten permisos |
| Broker público de prueba | ⚠ sin cifrado: solo para demostrar; la app lo advierte en pantalla |
| Notificaciones push con la app cerrada | ❌ trabajo futuro |
