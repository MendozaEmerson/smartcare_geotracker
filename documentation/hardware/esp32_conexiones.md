# FASE 9 — Nodo dedicado ESP32 (segunda etapa)

> **Estado honesto:** el firmware (`esp32_firmware/`) está escrito y usa el mismo contrato MQTT y el mismo algoritmo que la app, pero **no fue compilado ni probado** porque no se dispone del hardware. El sistema principal funciona con el teléfono como nodo.

## 1. Componentes y costo aproximado (Perú, referencial)

| Componente | Función | Precio aprox. |
|---|---|---|
| ESP32 DevKit V1 (30 pines) | Microcontrolador con Wi-Fi | S/ 25–40 |
| GPS NEO-6M (GY-GPS6MV2) con antena | Posición | S/ 30–50 |
| MPU6050 (GY-521) | Acelerómetro + giroscopio | S/ 8–15 |
| Pulsador 12 mm | Botón SOS | S/ 1 |
| Zumbador activo 5 V (opcional) | Cuenta regresiva / avisos | S/ 2 |
| Batería 18650 + portapilas | Energía | S/ 15–25 |
| Cargador TP4056 con protección | Carga por USB | S/ 3–6 |
| Protoboard + cables dupont | Montaje | S/ 10–15 |
| **Total** | | **≈ S/ 95–155** |

## 2. Conexiones

```
            ESP32 DevKit V1
         ┌──────────────────┐
  3V3 ───┤3V3          GPIO21├─── SDA  MPU6050
  GND ───┤GND          GPIO22├─── SCL  MPU6050
         │             GPIO16├─── TX   NEO-6M   (RX2 del ESP32)
         │             GPIO17├─── RX   NEO-6M   (TX2 del ESP32)
         │              GPIO4├─── Pulsador ─── GND
         │             GPIO15├─── (+) Zumbador (−) ─── GND
         │              GPIO2│    LED integrado (estado)
  5V ────┤VIN                │
         └──────────────────┘
```

| Desde | Hacia | Cable | Para qué |
|---|---|---|---|
| ESP32 3V3 | MPU6050 VCC | rojo | alimentación 3.3 V |
| ESP32 GND | MPU6050 GND | negro | tierra común |
| ESP32 GPIO21 | MPU6050 SDA | azul | datos I2C |
| ESP32 GPIO22 | MPU6050 SCL | amarillo | reloj I2C |
| ESP32 3V3 (o VIN 5 V*) | NEO-6M VCC | rojo | alimentación |
| ESP32 GND | NEO-6M GND | negro | tierra |
| ESP32 GPIO16 (RX2) | NEO-6M TX | verde | el GPS envía tramas NMEA al ESP32 |
| ESP32 GPIO17 (TX2) | NEO-6M RX | blanco | (opcional) configurar el GPS |
| ESP32 GPIO4 | Pulsador pata 1 | naranja | botón SOS (pull-up interno) |
| GND | Pulsador pata 2 | negro | al pulsar, GPIO4 = 0 |
| ESP32 GPIO15 | Zumbador + | morado | pitidos |
| Batería → TP4056 → VIN | | | alimentación portátil |

\*Muchos módulos NEO-6M aceptan 3.3–5 V (traen regulador). Revisa tu módulo. **TX va a RX y RX a TX.** Todas las tierras (GND) deben estar unidas.

## 3. Software

1. Instala **VS Code** → extensión **PlatformIO IDE**.
2. Abre la carpeta `esp32_firmware`.
3. Copia `include/secrets.example.h` como `include/secrets.h` y completa: Wi-Fi, broker (el mismo que la app) y un `DEVICE_ID` nuevo (`[guid]::NewGuid()` en PowerShell).
4. Conecta el ESP32 por USB (si Windows no lo reconoce: driver CP210x o CH340 según tu placa).
5. En la barra de PlatformIO: **→ Upload**, luego **Serial Monitor** (115200 baudios).

## 4. Funcionamiento

| Acción | Resultado |
|---|---|
| Encender | Conecta Wi-Fi → hora NTP → MQTT con Last Will; LED fijo = conectado |
| Cada 20 ms | Lee el MPU6050 (±8 g) → detector (mismo algoritmo que la app) |
| Posible caída | Evento `fall_suspected`, 15 pitidos; pulsación corta = "estoy bien"; si no, `fall_alert` |
| Mantener botón 1–4 s | `sos` |
| Mantener botón ≥ 5 s | Modo vínculo: código de 6 dígitos en el monitor serie; al llegar la solicitud, pulsación corta = aceptar |
| Cada 30 s (3 s en seguimiento) | Publica ubicación y evalúa geocercas |
| Comandos | `locate`, `track_start`, `track_stop`, `ping`, `alert_ack` (solo de cuidadores aceptados, guardados en memoria NVS) |

## 5. Limitaciones del ESP32

- Solo Wi-Fi: fuera de casa necesita un hotspot o un módem celular (SIM7600/SIM7080, trabajo futuro).
- El NEO-6M no funciona bien en interiores; el primer fix puede tardar 30 s o más.
- La precisión se estima como HDOP × 5 m (aproximación, no es la "accuracy" de Android).
- Con TLS, `setInsecure()` cifra pero no verifica el certificado del broker; para verificarlo, usar `setCACert()` con el certificado raíz del broker.
