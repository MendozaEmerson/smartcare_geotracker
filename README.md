# SmartCare & GeoTracker

Sistema Movil IoT de Teleasistencia, Rastreo Georreferenciado en Tiempo Real y Deteccion Temprana de Incidentes para Personas en Situacion de Vulnerabilidad y Desorientacion.

---

## Integrantes del Proyecto

- Marco Antonio Ponce de Leon Aguilar
- Claudia Asuncion Contreras Mamani
- Emerson Danny Mendoza Hilasaca

---

## 1. Introduccion

SmartCare & GeoTracker es una plataforma movil distribuida de teleasistencia basada en el Internet de las Cosas (IoT), diseñada para brindar acompañamiento continuo, monitoreo cinematico y localizacion en tiempo real a personas en situacion de vulnerabilidad motriz o cognitiva (como adultos mayores o personas con episodios de desorientacion espacial).

El sistema desacopla la adquisicion sensorial, el transporte de datos y la visualizacion mediante una arquitectura cliente-servidor reactiva sobre el protocolo MQTT v5.0. Una sola aplicacion movil desarrollada en Flutter opera bajo dos roles independientes: el rol de Persona Monitoreada (que convierte el smartphone en un nodo sensor IoT con computacion en el borde) y el rol de Cuidador o Familiar (que supervisa la telemetria, recibe alarmas de rescate y gestiona zonas seguras sobre mapas interactivos).

---

## 2. Caracteristicas Principales

- Doble rol en una sola aplicacion:
  Permite seleccionar en la pantalla inicial si el telefono funcionara como nodo sensor de la persona que recibe apoyo o como consola de supervision del familiar o cuidador.

- Deteccion cinematica de caidas en el borde (Edge Computing):
  El nodo procesa continuamente la acelerometria triaxial a 50 Hz mediante una maquina de estados determinista de cuatro etapas:
  1. Caida libre: deteccion de desgravitacion por debajo de 0.6 g durante al menos 60 ms.
  2. Impacto: registro de desaceleracion brusca por encima de 2.5 g en una ventana menor o igual a 1000 ms tras la caida libre.
  3. Ventana de asentamiento: filtrado de 1000 ms para absorber rebotes mecanicos del dispositivo.
  4. Evaluacion de quietud y cambio postural: verificacion de inmovilidad posterior (desviacion estandar menor o igual a 1.2 m/s²) y cambio angular de orientacion de al menos 45 grados mediante producto escalar vectorial.

- Prevencion de falsas alarmas (Pre-alarma de 15 segundos):
  Ante un impacto sospechoso, la aplicacion despliega un dialogo modal prioritario con vibracion y cuenta regresiva de 15 segundos. Si la persona presiona "Estoy bien", el evento se descarta localmente sin perturbar al cuidador. Si expira el tiempo o se presiona "Necesito ayuda", se despacha la alerta de auxilio con la ubicacion satelital inmediata.

- Boton de panico SOS:
  Boton fisico virtual de alta visibilidad que requiere una pulsacion sostenida de 1.0 segundo con retroalimentacion haptica para evitar pulsaciones accidentales.

- Rastreo satelital GNSS continuo y bajo demanda:
  Renderizado cartografico en tiempo real sobre OpenStreetMap mediante vectores y teselas cacheadas. Dispone de modo centinela (actualizacion cada 10 s) y modo seguimiento intensivo (actualizacion cada 3 s).

- Geocercas preventivas con histeresis espacial:
  Permite al cuidador definir zonas seguras circulares (por ejemplo, el hogar). La evaluacion geometrica se realiza en el nodo sensor mediante la formula de Haversine con una banda de histeresis de 10 metros (+/- 10 m) para eliminar oscilaciones espurias provocadas por ruido satelital.

- Mensajeria reactiva ultraligera MQTT v5.0:
  Comunicacion asincrona sobre sockets seguros TLS (puerto 8883) hacia brokers MQTT (HiveMQ Cloud o Mosquitto). Entrega de eventos criticos con Calidad de Servicio QoS 1 y deteccion automatica de desconexion repentina mediante mensajes Last Will and Testament (LWT).

- Resiliencia ante caidas de red (Offline-First):
  Buffer local de almacenamiento y reenvio (Store-and-Forward). Si el smartphone entra en una zona sin cobertura celular, las alertas se serializan en almacenamiento local persistente con su marca temporal original y se drenan ordenadamente en rafaga al reanudar la conexion.

- Emparejamiento seguro con consentimiento:
  Vinculacion directa entre dispositivos mediante codigos efimeros de 6 digitos y autorizacion explicita en pantalla por parte de la persona monitoreada.

- Extensibilidad hacia hardware dedicado (ESP32):
  El repositorio incluye el firmware en C++ para microcontroladores ESP32 con sensor inercial MPU6050 y modulo GPS u-blox NEO-6M, respetando exactamente el mismo contrato de topicos MQTT y esquemas JSON.

---

## 3. Arquitectura del Sistema

```text
[ NODO SENSOR: Telefono Persona ]          [ CAPA CLOUD ]                 [ TERMINAL CUIDADOR ]
 - Sensores MEMS (50 Hz)                     - Broker MQTT TLS 8883        - Mapa OpenStreetMap
 - Fused Location GNSS                       (HiveMQ Cloud / Mosquitto)    - Sirena y Alertas
 - FallDetector (Maquina de estados)  <--->  Topicos smartcare/v1/   <---> - Gestion de Geocercas
 - Evaluador de Geocercas (Haversine)        - Firestore (Opcional)        - Consola de Latencia
 - Cola Offline persistente
```

### Contrato de Topicos MQTT (smartcare/v1/)

- `smartcare/v1/devices/{id}/status`: Estado de conectividad, bateria y GPS (Retenido, Last Will).
- `smartcare/v1/devices/{id}/telemetry/location`: Coordenadas de latitud, longitud, precision y velocidad (Retenido).
- `smartcare/v1/devices/{id}/telemetry/accel`: Resumen de magnitud acelerometrica a 1 Hz.
- `smartcare/v1/devices/{id}/events`: Notificaciones de caidas, SOS y salidas de geocerca (QoS 1).
- `smartcare/v1/devices/{id}/cmd`: Comandos remotos del cuidador al nodo (solicitud de posicion, tracking, ping).
- `smartcare/v1/devices/{id}/cmd/ack`: Respuestas de confirmacion emitidas por el nodo sensor.
- `smartcare/v1/devices/{id}/config/geofences`: Configuracion de zonas seguras enviada al nodo (Retenido).
- `smartcare/v1/pair/{codigo}/request`: Solicitud de emparejamiento iniciada por el cuidador.
- `smartcare/v1/pair/{codigo}/response`: Respuesta de aceptacion emitida por el nodo sensor.

---

## 4. Requisitos Previos

Para compilar, ejecutar y probar la aplicacion se requiere:

1. Sistema Operativo:
   - Windows 10/11, macOS o Linux.
2. Herramientas de Desarrollo:
   - Flutter SDK (version 3.19 o superior).
   - Dart SDK (version 3.3 o superior, incluido con Flutter).
   - Android Studio con Android SDK Platform 34 y herramientas de linea de comandos instaladas.
   - Java Development Kit (JDK 17 recomendado o JDK 11+).
3. Dispositivos de Prueba:
   - Dos telefonos inteligentes con sistema operativo Android 7.0 (API 24) o superior, con receptor GPS y sensor acelerometro fisico.
   - Alternativamente, un telefono fisico y un emulador Android (AVD) con acelerometro emulado.
   - Cable de datos USB y modo de Depuracion USB activado en las opciones de desarrollador de cada dispositivo.
4. Conectividad:
   - Conexion a Internet activa (Wi-Fi o datos moviles) para comunicar ambos dispositivos con el broker MQTT.

---

## 5. Instalacion y Puesta en Marcha Paso a Paso

### Paso 1: Clonar o situarse en el directorio del proyecto

Abra una terminal (PowerShell o Git Bash) y navegue a la carpeta del proyecto:

```bash
cd SmartCare_GeoTracker_Proyecto_Completo/smartcare_geotracker
```

### Paso 2: Verificar la instalacion de Flutter y Android

Compruebe que el entorno de desarrollo este en orden:

```bash
flutter doctor
```

Asegurese de que Flutter y la cadena de herramientas de Android figuren marcados como correctos.

### Paso 3: Descargar dependencias del proyecto

Ingrese a la carpeta de la aplicacion movil e instale los paquetes de dependencias:

```bash
cd mobile_app
flutter pub get
```

### Paso 4: Ejecutar la suite de pruebas unitarias

Verifique el correcto funcionamiento de los modelos de datos, detector de caidas, evaluador de geocercas y contratos JSON:

```bash
flutter test
```

Todas las pruebas deben concluir satisfactoriamente (26/26 pruebas aprobadas).

### Paso 5: Probar la conectividad con el Broker MQTT (Smoke Test)

Antes de instalar en los dispositivos, puede validar la comunicacion con el broker MQTT desde la consola del computador ejecutando:

```bash
dart run tool/mqtt_smoke_test.dart
```

Este script simula el ciclo de vida completo de un nodo sensor: conexion TLS, publicacion de estado, despacho de evento SOS con QoS 1, recepcion de comando remoto y medicion de latencias.

### Paso 6: Conectar los dispositivos moviles por USB

1. Conecte el primer telefono (que funcionara como Persona Monitoreada).
2. Verifique que sea detectado por el sistema:
   ```bash
   flutter devices
   ```
3. Ejecute la aplicacion en el primer dispositivo:
   ```bash
   flutter run -d <ID_DEL_DISPOSITIVO_1>
   ```
4. Conecte el segundo telefono (que funcionara como Cuidador) y lance la aplicacion en una segunda ventana de terminal:
   ```bash
   flutter run -d <ID_DEL_DISPOSITIVO_2>
   ```

Nota alternativa: Tambien puede compilar el archivo instalador APK y transferirlo directamente a los dispositivos:

```bash
flutter build apk --debug
```

El archivo generado se encontrara en: `build/app/outputs/flutter-apk/app-debug.apk`.

---

## 6. Guia de Uso y Demostracion

### Configuracion del Telefono de la Persona Monitoreada (Nodo Sensor)

1. En la pantalla de bienvenida, seleccione: "Soy la persona que recibe apoyo".
2. Ingrese el nombre del usuario (o inicie sesion si cuenta con credenciales).
3. Lea y marque la casilla de consentimiento informado para continuar.
4. En el panel principal:
   - Conceda los permisos de ubicacion satelital solicitados por el sistema ("Permitir todo el tiempo" o "Mientras la app esta en uso").
   - Active el interruptor de "Monitoreo Activo". Verifique que los indicadores superiores muestren "MQTT Conectado" y "GPS Concedido".
   - Pulse en "Vincular a un familiar": se generara en pantalla un codigo de 6 digitos (por ejemplo, `749201`).
   - El icono superior de antena permite acceder a la vista "Sensor Lab" para visualizar las lecturas del acelerometro triaxial a 50 Hz en tiempo real.

### Configuracion del Telefono del Familiar o Cuidador

1. En la pantalla de bienvenida, seleccione: "Soy familiar o cuidador".
2. Ingrese el nombre del cuidador.
3. En la opcion "Vincular dispositivo", escriba el codigo de 6 digitos que muestra el telefono de la persona monitoreada y presione "Enviar solicitud".
4. En el telefono de la persona aparecera un dialogo de autorizacion. Pulse "Aceptar".
5. Una vez enlazados, el cuidador dispondra de cuatro secciones:
   - Mapa: visualizacion en tiempo real de la posicion de la persona, radio de incertidumbre de precision y trazado del recorrido. Botones para solicitar ubicacion inmediata o activar seguimiento continuo cada 3 segundos.
   - Alertas: historial cronologico de eventos recibidos con acceso cartografico directo al punto de origen.
   - Geocercas: creacion de zonas seguras sobre el mapa ajustando el radio con el control deslizante.
   - Dispositivo: diagnostico de bateria, enlace de red, ejecucion de ping telemétrico y mediciones de tiempo de viaje redondo (RTT).

### Verificacion de Respuestas ante Emergencias

- Prueba de SOS: En el telefono de la persona monitoreada, mantenga presionado el boton rojo SOS durante 1 segundo. En el telefono del cuidador sonara de inmediato una sirena de alarma y aparecera la pantalla roja de auxilio con las coordenadas de rescate. Al presionar "Atendido", la sirena se silenciara y el nodo recibira confirmacion de asistencia.
- Prueba de Caida: Simule un impacto brusco con el dispositivo y mantengalo en reposo horizontal. Aparecera la pantalla modal "¿Estas bien?" con cuenta regresiva de 15 segundos antes de transmitir la alarma automatica.

---

## 7. Estructura del Repositorio

```text
smartcare_geotracker/
├── mobile_app/                  # Aplicacion multiplataforma Flutter
│   ├── android/                 # Configuracion nativa de Android, permisos y servicios
│   ├── assets/                  # Iconos y recursos graficos
│   ├── config/                  # Plantillas de configuracion de entorno
│   ├── lib/                     # Codigo fuente Dart
│   │   ├── core/                # Configuraciones globales y temas visuales
│   │   ├── models/              # Modelos de datos (telemetria, eventos, geocercas)
│   │   ├── providers/           # Controladores de estado (Provider / ChangeNotifier)
│   │   ├── routes/              # Navegacion y compuertas de acceso
│   │   ├── screens/             # Vistas de autenticacion, monitoreo, cuidador y alertas
│   │   ├── services/            # Logica de sensores, detector de caidas, MQTT y nube
│   │   ├── utils/               # Operaciones vectoriales y trigonometria
│   │   └── widgets/             # Componentes visuales reutilizables (mapa, graficas, SOS)
│   ├── test/                    # Suite de pruebas unitarias automatizadas
│   └── tool/                    # Herramientas de smoke test para el broker MQTT
├── backend/                     # Reglas de seguridad y configuracion de base de datos
├── esp32_firmware/              # Firmware C++ para microcontrolador ESP32
│   ├── include/                 # Cabeceras y definicion de contratos
│   └── src/                     # Implementacion de sensores MPU6050, NEO-6M y MQTT
└── documentation/               # Documentacion tecnica detallada
    ├── architecture/            # Analisis tecnologico y arquitectura del sistema
    ├── hardware/                # Esquemas y conexiones para hardware embebido
    ├── technical_manual/        # Guias tecnicas de sensores, MQTT y Firebase
    ├── testing/                 # Protocolos de prueba de nodos y sistema
    └── user_manual/             # Manual ilustrado de operacion para usuarios
```

---

## 8. Licencia

Este proyecto se distribuye como software de codigo abierto para fines de investigacion, desarrollo y fortalecimiento de sistemas comunitarios de teleasistencia.
