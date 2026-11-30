// SmartCare & GeoTracker — Firmware del nodo ESP32 (Fase 9)
//
// Publica EXACTAMENTE el mismo contrato MQTT que el teléfono (status,
// telemetry/location, events, cmd/ack) para que la app del cuidador funcione
// sin cambios. Ver mobile_app/lib/services/mqtt/topics.dart.
//
// Hardware: ESP32 DevKit V1 + NEO-6M (UART2) + MPU6050 (I2C) + pulsador SOS.
// Estado: escrito para la segunda etapa; NO compilado ni probado sin hardware.

#include <Arduino.h>
#include <ArduinoJson.h>
#include <Preferences.h>
#include <PubSubClient.h>
#include <TinyGPSPlus.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <Wire.h>
#include <time.h>

#include "config.h"
#include "fall_detector.h"
#include "secrets.h"

// ---------------------------------------------------------------- tópicos
static String T_BASE = String("smartcare/v1/devices/") + DEVICE_ID;
static String T_STATUS = T_BASE + "/status";
static String T_LOC = T_BASE + "/telemetry/location";
static String T_EVENTS = T_BASE + "/events";
static String T_CMD = T_BASE + "/cmd";
static String T_ACK = T_BASE + "/cmd/ack";
static String T_GEOF = T_BASE + "/config/geofences";

// ---------------------------------------------------------------- objetos
#if MQTT_USE_TLS
WiFiClientSecure net;
#else
WiFiClient net;
#endif
PubSubClient mqtt(net);
TinyGPSPlus gps;
HardwareSerial gpsSerial(2);
FallDetector detector;
Preferences prefs;

// Cuidadores autorizados (guardados en NVS, sobreviven a reinicios).
static const int MAX_CG = 5;
String caregivers[MAX_CG];
int caregiverCount = 0;

// Geocercas (máx. 5)
struct Fence { String id, name; double lat, lng, r; bool active; int8_t inside; };
Fence fences[5];
int fenceCount = 0;

// Estado
bool tracking = false;
uint32_t lastSample = 0, lastLoc = 0, lastStatus = 0;
int32_t countdownLeft = -1;      // cuenta regresiva tras posible caída
uint32_t countdownTick = 0;
FallAnalysis pendingFall;
String pairingCode = "";
uint32_t pairingUntil = 0;
String pendingPairCaregiver = "", pendingPairName = "";
uint32_t pendingPairAt = 0;

// ---------------------------------------------------------------- utilidades
uint64_t nowMs() {
  time_t t = time(nullptr);
  if (t < 1700000000) return 0;  // aún sin hora NTP
  return (uint64_t)t * 1000ULL + (millis() % 1000);
}

String newUuid() {
  char b[37];
  uint32_t r[4] = {esp_random(), esp_random(), esp_random(), esp_random()};
  snprintf(b, sizeof(b), "%08x-%04x-4%03x-%04x-%04x%08x", r[0], r[1] >> 16, r[1] & 0xfff,
           (r[2] >> 16 & 0x3fff) | 0x8000, r[2] & 0xffff, r[3]);
  return String(b);
}

bool isCaregiver(const String& id) {
  for (int i = 0; i < caregiverCount; i++) if (caregivers[i] == id) return true;
  return false;
}

void loadCaregivers() {
  prefs.begin("smartcare", true);
  caregiverCount = prefs.getInt("cgN", 0);
  for (int i = 0; i < caregiverCount && i < MAX_CG; i++) caregivers[i] = prefs.getString(("cg" + String(i)).c_str(), "");
  prefs.end();
}

void addCaregiver(const String& id) {
  if (isCaregiver(id) || caregiverCount >= MAX_CG) return;
  caregivers[caregiverCount++] = id;
  prefs.begin("smartcare", false);
  prefs.putInt("cgN", caregiverCount);
  prefs.putString(("cg" + String(caregiverCount - 1)).c_str(), id);
  prefs.end();
}

void beep(int ms) {
  digitalWrite(PIN_BUZZER, HIGH);
  delay(ms);
  digitalWrite(PIN_BUZZER, LOW);
}

double haversine(double la1, double lo1, double la2, double lo2) {
  const double R = 6371000, d2r = PI / 180;
  double dLa = (la2 - la1) * d2r, dLo = (lo2 - lo1) * d2r;
  double a = sin(dLa / 2) * sin(dLa / 2) + cos(la1 * d2r) * cos(la2 * d2r) * sin(dLo / 2) * sin(dLo / 2);
  return 2 * R * asin(min(1.0, sqrt(a)));
}

// ---------------------------------------------------------------- publicación
void publishJson(const String& topic, JsonDocument& doc, bool retain = false) {
  char buf[768];
  size_t n = serializeJson(doc, buf, sizeof(buf));
  mqtt.publish(topic.c_str(), (const uint8_t*)buf, n, retain);
}

void fillLocation(JsonObject o) {
  o["lat"] = gps.location.lat();
  o["lng"] = gps.location.lng();
  // NEO-6M no da "accuracy" directa: se estima como HDOP × 5 m (aprox.).
  o["acc"] = gps.hdop.isValid() ? gps.hdop.hdop() * 5.0 : 25.0;
  if (gps.altitude.isValid()) o["alt"] = gps.altitude.meters();
  if (gps.speed.isValid()) o["spd"] = gps.speed.mps();
  o["ts"] = nowMs();
  o["mock"] = false;
  o["src"] = "esp32_neo6m";
}

void publishStatus() {
  JsonDocument d;
  d["online"] = true;
  d["ts"] = nowMs();
  d["gps"] = gps.location.isValid();
  d["monitoring"] = true;
  d["net"] = "Wi-Fi";
  d["node"] = "esp32";
  d["tracking"] = tracking;
  publishJson(T_STATUS, d, true);
}

void publishLocation(const char* reason) {
  if (!gps.location.isValid()) return;
  JsonDocument d;
  fillLocation(d.to<JsonObject>());
  d["reason"] = reason;
  publishJson(T_LOC, d, true);
}

void publishEvent(const char* type, JsonDocument* details = nullptr) {
  JsonDocument d;
  d["eventId"] = newUuid();
  d["type"] = type;
  d["ts"] = nowMs();
  d["simulated"] = false;
  if (gps.location.isValid()) fillLocation(d["location"].to<JsonObject>());
  if (details) d["details"] = *details;
  publishJson(T_EVENTS, d);
  Serial.printf("[EVENTO] %s\n", type);
}

// ---------------------------------------------------------------- MQTT entrante
void ack(const char* cmdId, const char* type, bool ok, const char* error = nullptr) {
  JsonDocument d;
  d["cmdId"] = cmdId;
  d["type"] = type;
  d["ok"] = ok;
  d["ts"] = nowMs();
  if (error) d["error"] = error;
  publishJson(T_ACK, d);
}

void onMessage(char* topicC, byte* payload, unsigned int len) {
  String topic(topicC);
  JsonDocument j;
  if (len == 0 || deserializeJson(j, payload, len)) return;

  if (topic == T_CMD) {
    const char* cmdId = j["cmdId"] | "";
    const char* type = j["type"] | "";
    String from = j["from"] | "";
    if (!isCaregiver(from)) return ack(cmdId, type, false, "unauthorized");
    if (!strcmp(type, "locate")) {
      bool ok = gps.location.isValid();
      publishLocation("on_demand");
      ack(cmdId, type, ok, ok ? nullptr : "no_location");
    } else if (!strcmp(type, "track_start")) { tracking = true; ack(cmdId, type, true); publishStatus(); }
    else if (!strcmp(type, "track_stop")) { tracking = false; ack(cmdId, type, true); publishStatus(); }
    else if (!strcmp(type, "ping")) ack(cmdId, type, true);
    else if (!strcmp(type, "alert_ack")) {  // el familiar vio la alerta
      for (int i = 0; i < 3; i++) { digitalWrite(PIN_LED, HIGH); beep(80); delay(120); digitalWrite(PIN_LED, LOW); delay(120); }
      ack(cmdId, type, true);
    } else ack(cmdId, type, false, "unknown_command");
  } else if (topic == T_GEOF) {
    fenceCount = 0;
    for (JsonObject g : j["geofences"].as<JsonArray>()) {
      if (fenceCount >= 5) break;
      fences[fenceCount++] = {g["id"] | "", g["name"] | "Zona", g["lat"] | 0.0, g["lng"] | 0.0,
                              g["radius_m"] | 150.0, g["active"] | true, -1};
    }
    Serial.printf("[GEOCERCAS] %d recibidas\n", fenceCount);
  } else if (pairingCode.length() && topic.endsWith("/request")) {
    // Solicitud de vínculo: se acepta pulsando el botón (consentimiento).
    pendingPairCaregiver = j["caregiverId"] | "";
    pendingPairName = j["name"] | "Cuidador";
    pendingPairAt = millis();
    Serial.printf("[VINCULO] %s quiere vincularse. Pulsa el botón para ACEPTAR (30 s)\n", pendingPairName.c_str());
  }
}

void connectMqtt() {
  if (mqtt.connected() || WiFi.status() != WL_CONNECTED) return;
  String cid = String("sc-esp32-") + String(DEVICE_ID).substring(0, 8);
  const char* will = "{\"online\":false,\"node\":\"esp32\"}";
  bool ok = strlen(MQTT_USER)
                ? mqtt.connect(cid.c_str(), MQTT_USER, MQTT_PASS, T_STATUS.c_str(), 1, true, will)
                : mqtt.connect(cid.c_str(), nullptr, nullptr, T_STATUS.c_str(), 1, true, will);
  if (!ok) { Serial.printf("[MQTT] fallo rc=%d\n", mqtt.state()); return; }
  Serial.println("[MQTT] conectado");
  mqtt.subscribe(T_CMD.c_str(), 1);
  mqtt.subscribe(T_GEOF.c_str(), 1);
  if (pairingCode.length()) mqtt.subscribe(("smartcare/v1/pair/" + pairingCode + "/request").c_str(), 1);
  publishStatus();
}

// ---------------------------------------------------------------- MPU6050
void mpuWrite(uint8_t reg, uint8_t val) {
  Wire.beginTransmission(MPU_ADDR); Wire.write(reg); Wire.write(val); Wire.endTransmission();
}

bool mpuRead(float& x, float& y, float& z) {
  Wire.beginTransmission(MPU_ADDR);
  Wire.write(0x3B);  // ACCEL_XOUT_H
  if (Wire.endTransmission(false) != 0) return false;
  if (Wire.requestFrom(MPU_ADDR, 6) != 6) return false;
  int16_t ax = (Wire.read() << 8) | Wire.read();
  int16_t ay = (Wire.read() << 8) | Wire.read();
  int16_t az = (Wire.read() << 8) | Wire.read();
  const float k = 9.80665f / 4096.0f;  // rango ±8 g → 4096 LSB/g
  x = ax * k; y = ay * k; z = az * k;
  return true;
}

// ---------------------------------------------------------------- botón
// Pulsación 1–4 s = SOS · ≥ 5 s = modo vínculo · corta = cancelar/aceptar
void handleButton() {
  static uint32_t downAt = 0;
  static bool wasDown = false;
  bool down = digitalRead(PIN_SOS_BUTTON) == LOW;
  if (down && !wasDown) downAt = millis();
  if (!down && wasDown) {
    uint32_t held = millis() - downAt;
    if (countdownLeft >= 0 && held < 1000) {          // "Estoy bien"
      countdownLeft = -1;
      JsonDocument det; det["peak_g"] = pendingFall.peakG; det["angle_deg"] = pendingFall.angleDeg;
      publishEvent("fall_cancelled", &det);
    } else if (pendingPairCaregiver.length() && held < 1000) {  // aceptar vínculo
      addCaregiver(pendingPairCaregiver);
      JsonDocument r;
      r["accepted"] = true; r["caregiverId"] = pendingPairCaregiver;
      r["deviceId"] = DEVICE_ID; r["deviceName"] = DEVICE_NAME; r["ts"] = nowMs();
      publishJson("smartcare/v1/pair/" + pairingCode + "/response", r);
      Serial.printf("[VINCULO] %s aceptado\n", pendingPairName.c_str());
      pendingPairCaregiver = ""; pairingCode = "";
    } else if (held >= 5000) {                          // modo vínculo
      pairingCode = String(100000 + esp_random() % 900000);
      pairingUntil = millis() + PAIRING_WINDOW_MS;
      mqtt.subscribe(("smartcare/v1/pair/" + pairingCode + "/request").c_str(), 1);
      Serial.printf("[VINCULO] Código: %s (válido 2 min)\n", pairingCode.c_str());
    } else if (held >= 1000) {                          // SOS
      JsonDocument det; det["trigger"] = "button";
      publishEvent("sos", &det);
      beep(300);
    }
  }
  wasDown = down;
}

// ---------------------------------------------------------------- geocercas
void evaluateFences() {
  if (!gps.location.isValid()) return;
  double margin = max(15.0, gps.hdop.hdop() * 5.0);
  for (int i = 0; i < fenceCount; i++) {
    Fence& f = fences[i];
    if (!f.active) continue;
    double d = haversine(gps.location.lat(), gps.location.lng(), f.lat, f.lng);
    int8_t now = f.inside;
    if (d > f.r + margin) now = 0;
    else if (d < f.r - margin || (f.inside < 0 && d <= f.r)) now = 1;
    if (now >= 0 && now != f.inside && !(f.inside < 0 && now == 1)) {
      JsonDocument det;
      det["geofenceId"] = f.id; det["geofenceName"] = f.name;
      det["distance_m"] = (int)d; det["radius_m"] = (int)f.r;
      publishEvent(now == 0 ? "geofence_exit" : "geofence_enter", &det);
    }
    f.inside = now;
  }
}

// ---------------------------------------------------------------- setup / loop
void setup() {
  Serial.begin(115200);
  pinMode(PIN_SOS_BUTTON, INPUT_PULLUP);
  pinMode(PIN_LED, OUTPUT);
  pinMode(PIN_BUZZER, OUTPUT);
  Wire.begin(PIN_I2C_SDA, PIN_I2C_SCL);
  mpuWrite(0x6B, 0x00);  // despertar MPU6050
  mpuWrite(0x1C, 0x10);  // acelerómetro ±8 g
  gpsSerial.begin(GPS_BAUD, SERIAL_8N1, PIN_GPS_RX, PIN_GPS_TX);
  loadCaregivers();

  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("[WiFi] conectando");
  for (int i = 0; i < 40 && WiFi.status() != WL_CONNECTED; i++) { delay(500); Serial.print('.'); }
  Serial.println(WiFi.status() == WL_CONNECTED ? " OK" : " sin conexión (reintentará)");
  configTime(0, 0, "pool.ntp.org", "time.google.com");  // hora UTC para "ts"

#if MQTT_USE_TLS
  // Cifra la conexión pero NO verifica el certificado del broker. Para
  // verificarlo, reemplazar por net.setCACert(<certificado raíz PEM>).
  net.setInsecure();
#endif
  mqtt.setServer(MQTT_HOST, MQTT_PORT);
  mqtt.setCallback(onMessage);
  mqtt.setBufferSize(1024);
  Serial.printf("[NODO] deviceId=%s\n", DEVICE_ID);
}

void loop() {
  uint32_t ms = millis();

  // GPS: alimentar el decodificador NMEA continuamente
  while (gpsSerial.available()) gps.encode(gpsSerial.read());

  // Conectividad
  static uint32_t lastTry = 0;
  if (!mqtt.connected() && ms - lastTry > 5000) {
    lastTry = ms;
    if (WiFi.status() != WL_CONNECTED) WiFi.reconnect();
    connectMqtt();
  }
  mqtt.loop();

  // Acelerómetro a 50 Hz → detector
  if (ms - lastSample >= SAMPLE_PERIOD_MS) {
    lastSample = ms;
    float x, y, z;
    if (mpuRead(x, y, z) && detector.addSample(ms, x, y, z)) {
      const FallAnalysis& a = detector.last();
      Serial.printf("[DETECTOR] pico=%.2fg ang=%.0f std=%.2f -> %s\n", a.peakG, a.angleDeg,
                    a.postStd, a.isFall ? "POSIBLE CAIDA" : "descartado");
      if (a.isFall && countdownLeft < 0) {
        pendingFall = a;
        countdownLeft = CONFIRM_SECONDS;
        countdownTick = ms;
        JsonDocument det; det["peak_g"] = a.peakG; det["angle_deg"] = a.angleDeg;
        det["post_std"] = a.postStd; det["free_fall_ms"] = a.freeFallMs;
        publishEvent("fall_suspected", &det);
      }
    }
  }

  // Cuenta regresiva: pitido cada segundo; botón corto = "Estoy bien"
  if (countdownLeft >= 0 && ms - countdownTick >= 1000) {
    countdownTick = ms;
    beep(100);
    if (--countdownLeft < 0) {
      JsonDocument det; det["peak_g"] = pendingFall.peakG; det["angle_deg"] = pendingFall.angleDeg;
      det["post_std"] = pendingFall.postStd; det["free_fall_ms"] = pendingFall.freeFallMs;
      publishEvent("fall_alert", &det);
    }
  }

  handleButton();

  // Ubicación periódica / seguimiento y geocercas
  if (ms - lastLoc >= (tracking ? TRACKING_EVERY_MS : LOCATION_EVERY_MS)) {
    lastLoc = ms;
    publishLocation(tracking ? "tracking" : "periodic");
    evaluateFences();
  }
  if (ms - lastStatus >= STATUS_EVERY_MS) { lastStatus = ms; publishStatus(); }

  // Vencimiento del modo vínculo
  if (pairingCode.length() && ms > pairingUntil) { pairingCode = ""; pendingPairCaregiver = ""; }
  if (pendingPairCaregiver.length() && ms - pendingPairAt > 30000) pendingPairCaregiver = "";

  digitalWrite(PIN_LED, mqtt.connected() ? (pairingCode.length() ? (ms / 250) % 2 : HIGH) : (ms / 1000) % 2);
}
