// Pines y parámetros del nodo ESP32 (ver documentation/hardware/esp32_conexiones.md)
#pragma once

// --- Pines
#define PIN_I2C_SDA     21   // MPU6050 SDA
#define PIN_I2C_SCL     22   // MPU6050 SCL
#define PIN_GPS_RX      16   // ESP32 RX2  <- TX del NEO-6M
#define PIN_GPS_TX      17   // ESP32 TX2  -> RX del NEO-6M
#define PIN_SOS_BUTTON  4    // pulsador a GND (pull-up interno)
#define PIN_LED         2    // LED integrado del DevKit
#define PIN_BUZZER      15   // zumbador activo (opcional)

// --- Sensores
#define GPS_BAUD        9600
#define MPU_ADDR        0x68  // AD0 a GND
#define SAMPLE_PERIOD_MS 20   // 50 Hz, igual que la app

// --- Detector (mismos valores por defecto que FallDetectionConfig en Dart)
#define FF_THRESHOLD_G      0.6f
#define FF_MIN_MS           60
#define FF_TO_IMPACT_MAX_MS 1000
#define IMPACT_THRESHOLD_G  2.5f
#define SETTLE_MS           1000
#define STILL_WINDOW_MS     1500
#define STILL_MAX_WAIT_MS   4000
#define STILL_MAX_STD       1.2f   // m/s²
#define MIN_ANGLE_DEG       45.0f
#define COOLDOWN_MS         10000
#define CONFIRM_SECONDS     15

// --- Publicación
#define LOCATION_EVERY_MS   30000
#define TRACKING_EVERY_MS   3000
#define STATUS_EVERY_MS     60000
#define PAIRING_WINDOW_MS   120000
