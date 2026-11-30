# SmartCare & GeoTracker

<div align="center">

![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20IoT%20Edge-02569B?style=for-the-badge)
![Flutter](https://img.shields.io/badge/Flutter-3.19+-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.3+-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![MQTT](https://img.shields.io/badge/MQTT-v5.0%20TLS-660066?style=for-the-badge&logo=mqtt&logoColor=white)
![HiveMQ](https://img.shields.io/badge/HiveMQ-Cloud%20TLS-FFC000?style=for-the-badge&logo=hivemq&logoColor=black)
![Firebase](https://img.shields.io/badge/Firebase-Firestore%20%26%20Auth-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)
![ESP32](https://img.shields.io/badge/ESP32-C%2B%2B%20Firmware-E7352C?style=for-the-badge&logo=espressif&logoColor=white)
![OpenStreetMap](https://img.shields.io/badge/OpenStreetMap-GPS%20Tracking-7EBC6F?style=for-the-badge&logo=openstreetmap&logoColor=white)
![License](https://img.shields.io/badge/License-Open%20Source-228B22?style=for-the-badge)

<p align="center">
  <b>Sistema Movil IoT de Teleasistencia, Rastreo Georreferenciado en Tiempo Real y Deteccion Temprana de Incidentes</b><br>
  <i>Plataforma de alta resiliencia diseñada para el acompañamiento y proteccion de personas en situacion de vulnerabilidad y desorientacion espacial.</i>
</p>

</div>

---

## Equipo de Desarrollo

| Integrante | Rol en el Proyecto |
| :--- | :--- |
| **Marco Antonio Ponce de Leon Aguilar** | Desarrollo Frontend, UI/UX Cuidador, Integracion Cartografica y Alarmas |
| **Claudia Asuncion Contreras Mamani** | Nodo Sensor Cinemático, Algoritmo de Deteccion de Caidas y Evaluacion de Geocercas |
| **Emerson Danny Mendoza Hilasaca** | Infraestructura de Comunicaciones Cloud, Contratos MQTT v5.0 y Resiliencia Offline-First |

---

## 1. Introduccion

**SmartCare & GeoTracker** es una solucion ciberfisica distribuida que combina computacion en el borde (*Edge Computing*), redes de sensores moviles (*Mobile Sensing*) y mensajeria reactiva ultraligera mediante el protocolo **MQTT v5.0 sobre TLS 8883**. 

La arquitectura unifica en una sola aplicacion dos roles operativos claramente diferenciados:
1. **Rol Persona Monitoreada:** Transforma el smartphone en un nodo sensor periferico que muestrea acelerometria a 50 Hz, detecta caidas en tiempo real y calcula violaciones de geocercas mediante algoritmos trigonometricos locales.
2. **Rol Familiar / Cuidador:** Proporciona un centro de mando visual con renderizado cartografico vectorial sobre OpenStreetMap, trazado de rutas historicas, notificaciones acusticas de emergencia y envio de comandos de localizacion bajo demanda.

---

## 2. Arquitectura del Sistema

La solucion se fundamenta en un modelo desacoplado en tres capas bajo el estandar metodologico **SSD (Subsystem Specification & Design)**:

```mermaid
flowchart TB
    %% Estilos de Nodos
    classDef edgeClass fill:#E8F0FE,stroke:#1A73E8,stroke-width:2px,color:#0D47A1;
    classDef cloudClass fill:#F3E8FD,stroke:#7B1FA2,stroke-width:2px,color:#4A148C;
    classDef appClass fill:#E6F4EA,stroke:#188038,stroke-width:2px,color:#137333;
    classDef extClass fill:#FFF8E1,stroke:#F57F17,stroke-width:2px,color:#E65100;

    subgraph CAPA_EDGE ["CAPA 1: PERCEPCION Y BORDE (Edge Sensing Layer)"]
        direction TB
        subgraph SMARTPHONE ["Smartphone Android (Nodo Sensor)"]
            ACC["Acelerometro MEMS Triaxial<br/><b>50 Hz</b> (dt = 20 ms)"]:::edgeClass
            GNSS["Receptor GNSS Satelital<br/><b>Fused Location Provider</b>"]:::edgeClass
            DETECTOR["Motor de Deteccion de Caidas<br/><b>Maquina de Estados Finitos</b>"]:::edgeClass
            GEOCERCA["Evaluador de Geocercas<br/><b>Haversine + Histeresis 10 m</b>"]:::edgeClass
            BUFFER["Almacenamiento Local Offline<br/><b>Store-and-Forward (SQLite)</b>"]:::edgeClass
            
            ACC --> DETECTOR
            GNSS --> GEOCERCA
            DETECTOR --> BUFFER
            GEOCERCA --> BUFFER
        end

        subgraph ESP32 ["Prototipo Wearable Opcional"]
            ESP_DEV["ESP32 DevKit V1<br/>MPU6050 + NEO-6M + SOS"]:::extClass
        end
    end

    subgraph CAPA_CLOUD ["CAPA 2: COMUNICACIONES CLOUD Y BROKERAGE"]
        direction TB
        BROKER[("Broker MQTT v5.0 (HiveMQ Cloud)<br/><b>Puerto TLS 8883 | QoS 1 | LWT</b>")]:::cloudClass
        FIRESTORE[("Cloud Firestore<br/><b>Historico Inmutable de Eventos</b>")]:::cloudClass
        AUTH["Firebase Authentication<br/><b>Gestion Criptografica de Usuarios</b>"]:::cloudClass
        
        BROKER <--> FIRESTORE
    end

    subgraph CAPA_SUPERVISION ["CAPA 3: SUPERVISION Y ASISTENCIA (Caregiver Layer)"]
        direction TB
        subgraph APP_CUIDADOR ["Terminal del Cuidador Primario"]
            MAPA["Visor Cartografico Vectorial<br/><b>OpenStreetMap / flutter_map</b>"]:::appClass
            ALERTAS["Consola de Alarmas Criticas<br/><b>Sirena Acustica + Pantalla Roja</b>"]:::appClass
            ZONAS["Gestion Tactil de Geocercas<br/><b>Radio Dinamico 50 m - 1000 m</b>"]:::appClass
            TELEMETRIA["Diagnostico de Enlace<br/><b>Ping RTT + Estado de Bateria</b>"]:::appClass
        end
    end

    %% Conexiones principales
    SMARTPHONE <-- "MQTT TLS 8883<br/>smartcare/v1/devices/{id}/*" --> BROKER
    ESP32 <-- "Mismo Contrato de Topicos" --> BROKER
    BROKER <-- "Suscripcion Reactiva QoS 1<br/>Comandos RPC (/cmd)" --> APP_CUIDADOR
    APP_CUIDADOR -.-> AUTH
```

---

## 3. Matriz de Topicos y Contratos MQTT (smartcare/v1/)

| Topico | Direccion | QoS / Retencion | Contenido del Payload JSON |
| :--- | :---: | :---: | :--- |
| `devices/{id}/status` | Nodo $\rightarrow$ Cuidador | QoS 1 / Retenido | `deviceId`, `online` (bool), `battery` (%), `charging` (bool), `gpsStatus` |
| `devices/{id}/telemetry/location` | Nodo $\rightarrow$ Cuidador | QoS 0 / Retenido | `deviceId`, `latitude`, `longitude`, `accuracy` (m), `speed`, `timestamp` |
| `devices/{id}/telemetry/accel` | Nodo $\rightarrow$ Cuidador | QoS 0 / No Retenido | `deviceId`, `svm` (g), `peakSvm`, `sampleCount` (Resumen sintetico a 1 Hz) |
| `devices/{id}/events` | Nodo $\rightarrow$ Cuidador | QoS 1 / No Retenido | `eventId`, `type` (`sos`, `fall`, `geofence_exit`), `severity`, `payload` |
| `devices/{id}/cmd` | Cuidador $\rightarrow$ Nodo | QoS 1 / No Retenido | `commandId`, `cmd` (`request_location`, `start_tracking`, `ping`), `senderId` |
| `devices/{id}/cmd/ack` | Nodo $\rightarrow$ Cuidador | QoS 1 / No Retenido | `commandId`, `status` (`ok`, `error`, `unauthorized`), `timestamp` |
| `devices/{id}/config/geofences` | Cuidador $\rightarrow$ Nodo | QoS 1 / Retenido | `deviceId`, `geofences`: `[{id, name, lat, lng, radiusMeters, enabled}]` |
| `pair/{codigo}/request` | Cuidador $\rightarrow$ Nodo | QoS 1 / No Retenido | `code` (PIN 6 digitos), `caregiverId`, `caregiverName`, `timestamp` |
| `pair/{codigo}/response` | Nodo $\rightarrow$ Cuidador | QoS 1 / No Retenido | `code`, `deviceId`, `accepted` (bool), `timestamp` |

---

## 4. Algoritmo de Deteccion de Caidas

El algoritmo ejecuta localmente en el smartphone un procesamiento determinista en cuatro fases cinemáticas con el objetivo de eliminar falsos positivos producidos por actividades cotidianas vigorosas:

```mermaid
flowchart TD
    A["<b>Monitoreo Basal (50 Hz)</b><br/>Vector Magnitud: |a| = sqrt(ax² + ay² + az²) / 9.80665"] --> B{"¿Caida Libre?<br/>|a| < 0.6 g durante >= 60 ms"}
    B -- No --> A
    B -- Si --> C["<b>Fase de Caida Libre</b><br/>Cronometro activado (Ventana <= 1000 ms)"]
    C --> D{"¿Impacto Fuerte?<br/>|a| >= 2.5 g"}
    D -- No (Tiempo > 1 s) --> A
    D -- Si --> E["<b>Fase de Asentamiento</b><br/>Espera de 1000 ms para atenuar rebotes mecánicos"]
    E --> F["<b>Ventana Deslizante de Quietud (1500 ms)</b><br/>Calculo de estabilidad e inclinacion"]
    F --> G{"¿Criterios de Reposo?<br/>1. sigma_SVM <= 1.2 m/s²<br/>2. Delta_theta >= 45 grados"}
    G -- No (Sigue en movimiento) --> H["<b>Descarte AVD</b><br/>Actividad cotidiana o reincorporacion inmediata"]
    H --> A
    G -- Si (Inmovilidad confirmada) --> I["<b>Pre-Alarma en Pantalla (15 segundos)</b><br/>Vibracion haptica continua y advertencia acustica"]
    I --> J{"¿Respuesta de Usuario?"}
    J -- Presiona 'Estoy bien' --> K["<b>Falsa Alarma Descartada</b><br/>Registro local (fall_dismissed)"]
    K --> A
    J -- Presiona 'Ayuda' o Expira Tiempo --> L["<b>DESPACHO DE EMERGENCIA MQTT (QoS 1)</b><br/>Envio de alerta critica con ubicacion GNSS al Cuidador"]
```

---

## 5. Requisitos del Sistema

### Entorno de Desarrollo
- **Flutter SDK:** Version `3.19.0` o superior.
- **Dart SDK:** Version `3.3.0` o superior (integrado en Flutter).
- **Android Studio / VS Code:** Con extensiones oficiales de Flutter y Dart.
- **JDK:** Java Development Kit 17 o superior.
- **Android SDK:** Platform API 34, Android Build Tools y Google Play Services.

### Dispositivos de Destino
- **Sistema Operativo:** Android 7.0 (API nivel 24) o superior.
- **Sensores de Hardware:** Sensor inercial acelerometro triaxial y receptor satelital GNSS/GPS activo.
- **Conectividad:** Enlace de datos a Internet (Wi-Fi o red celular 4G/5G).

---

## 6. Guia de Instalacion y Ejecucion Paso a Paso

### 1. Clonar y verificar el entorno

```bash
git clone https://github.com/MendozaEmerson/smartcare_geotracker.git
cd smartcare_geotracker
flutter doctor
```

### 2. Instalar dependencias del proyecto

```bash
cd mobile_app
flutter pub get
```

### 3. Ejecutar la suite de pruebas unitarias

Verifica la integridad de los modelos de datos, contratos JSON, logica del detector cinemático y evaluacion de geocercas:

```bash
flutter test
```

> [!NOTE]
> La suite consta de **26 casos de prueba automatizados**, los cuales deben aprobar al 100% sin advertencias.

### 4. Validar comunicacion telemétrica con el Broker MQTT

Antes de desplegar en dispositivos moviles, verifique la conectividad con el broker en la nube mediante el script de prueba integrado:

```bash
dart run tool/mqtt_smoke_test.dart
```

### 5. Ejecutar la aplicacion en dispositivos Android

Conecte dos smartphones mediante cable USB con la **Depuracion USB** activada:

```bash
# Listar los identificadores de dispositivos conectados
flutter devices

# Iniciar el Nodo Sensor en el Telefono 1
flutter run -d <ID_DISPOSITIVO_1>

# En otra terminal, iniciar la App Cuidador en el Telefono 2
flutter run -d <ID_DISPOSITIVO_2>
```

### 6. Compilar el archivo binario instalador (APK Debug)

Para instalar manualmente la aplicacion sin requerir el cable USB conectado:

```bash
flutter build apk --debug
```
*El archivo generado se ubica en:* `mobile_app/build/app/outputs/flutter-apk/app-debug.apk`.

---

## 7. Flujo de Operacion y Casos de Uso

```mermaid
sequenceDiagram
    autonumber
    actor Persona as Persona Monitoreada
    participant Nodo as Nodo Sensor (Flutter)
    participant Broker as Broker MQTT (HiveMQ TLS)
    participant CuidadorApp as App del Cuidador
    actor Cuidador as Familiar / Cuidador

    Note over Persona,Cuidador: Fase 1: Vinculacion Inicial
    Persona->>Nodo: Presiona "Vincular a Familiar"
    Nodo-->>Persona: Despliega PIN: 749201
    Cuidador->>CuidadorApp: Introduce PIN: 749201
    CuidadorApp->>Broker: PUBLISH pair/749201/request
    Broker->>Nodo: Entrega solicitud de enlace
    Nodo->>Persona: Muestra dialogo de consentimiento
    Persona->>Nodo: Presiona "Aceptar"
    Nodo->>Broker: PUBLISH pair/749201/response (accepted: true)
    Broker->>CuidadorApp: Enlace completado exitosamente

    Note over Persona,Cuidador: Fase 2: Incidente de Emergencia (SOS o Caida)
    alt Deteccion de Caida
        Nodo->>Nodo: Deteccion cinematica (Impacto 3.58g + Quietud)
        Nodo->>Persona: Dialogo pre-alarma 15 s (Sin respuesta)
    else Boton SOS Manual
        Persona->>Nodo: Mantiene pulsado SOS por 1 segundo
    end

    Nodo->>Broker: PUBLISH devices/{id}/events (QoS 1, Lat/Lng)
    Broker-->>Nodo: PUBACK (Confirmacion de recepcion)
    Broker->>CuidadorApp: PUBLISH devices/{id}/events (QoS 1)
    CuidadorApp->>Cuidador: Dispara Sirena Acustica + Mapa de Rescate
    Cuidador->>CuidadorApp: Presiona "Atendido - Voy en Camino"
    CuidadorApp->>Broker: PUBLISH devices/{id}/cmd (ack)
    Broker->>Nodo: Entrega confirmacion
    Nodo->>Persona: Muestra: "Tu familiar vio tu alerta y va en camino"
```

---

## 8. Estructura del Repositorio

```text
smartcare_geotracker/
├── mobile_app/                  # Aplicacion multiplataforma Flutter
│   ├── android/                 # Configuracion nativa de Android, permisos y servicios en background
│   ├── assets/                  # Recursos de sonido (sirena, alertas) e iconos
│   ├── config/                  # Plantillas de configuracion de entorno (env.example.json)
│   ├── lib/                     # Codigo fuente Dart
│   │   ├── core/                # Configuraciones globales y estilos tematicos
│   │   ├── models/              # Modelos de datos (telemetria, eventos, geocercas, estado)
│   │   ├── providers/           # Controladores de estado reactivos (Provider / ChangeNotifier)
│   │   ├── routes/              # Compuertas de sesion y navegacion
│   │   ├── screens/             # Vistas de usuario (monitoreado, cuidador, mapa, laboratorio)
│   │   ├── services/            # Modulos de acelerometria, GNSS, MQTT, Firestore y geocercas
│   │   ├── utils/               # Operaciones matematicas vectoriales y trigonometria esferica
│   │   └── widgets/             # Componentes visuales (mapa interactivo, graficas, boton SOS)
│   ├── test/                    # Suite de pruebas unitarias automatizadas (26 pruebas)
│   └── tool/                    # Scripts de verificacion telemétrica (mqtt_smoke_test.dart)
├── backend/                     # Reglas de seguridad y esquemas de base de datos Firestore
├── esp32_firmware/              # Firmware C++ para microcontrolador ESP32 (NEO-6M y MPU6050)
└── documentation/               # Documentacion tecnica, manuales y articulos de investigacion
```

---

## 9. Licencia

Este proyecto se distribuye bajo los terminos de la licencia de codigo abierto para fines de investigacion cientifica, desarrollo tecnologico y teleasistencia comunitaria.
