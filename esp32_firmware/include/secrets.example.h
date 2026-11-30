// Copia este archivo como include/secrets.h y completa tus datos.
// secrets.h está en .gitignore: NUNCA lo subas al repositorio.
#pragma once

#define WIFI_SSID      "nombre_de_tu_wifi"
#define WIFI_PASSWORD  "contraseña_wifi"

// Broker MQTT (el MISMO que usa la app).
// - Mosquitto local:  host = IP del PC, puerto 1883, MQTT_USE_TLS 0
// - HiveMQ Cloud:     host = xxxx.s1.eu.hivemq.cloud, puerto 8883, MQTT_USE_TLS 1
#define MQTT_HOST      "broker.hivemq.com"
#define MQTT_PORT      1883
#define MQTT_USE_TLS   0
#define MQTT_USER      ""
#define MQTT_PASS      ""

// Identificador único del dispositivo (UUID v4). Genera uno nuevo, p. ej.
// en PowerShell:  [guid]::NewGuid()
#define DEVICE_ID      "00000000-0000-4000-8000-000000000000"
#define DEVICE_NAME    "Pulsera ESP32"
