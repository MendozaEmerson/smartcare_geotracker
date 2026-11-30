# Manual de Instalacion, Configuracion y Despliegue

## Sistema Movil IoT SmartCare & GeoTracker

**Plataforma de Teleasistencia, Rastreo Georreferenciado en Tiempo Real y Deteccion Temprana de Incidentes**

---

### Informacion del Documento

- **Version del Sistema:** 1.0.0 (Release)
- **Fecha:** Noviembre 2026
- **Equipo de Desarrollo:**
  - Marco Antonio Ponce de Leon Aguilar (Desarrollo Frontend, UI/UX Cuidador y Alarmas)
  - Claudia Asuncion Contreras Mamani (Nodo Sensor Cinemático y Algoritmo de Deteccion)
  - Emerson Danny Mendoza Hilasaca (Infraestructura Cloud, Protocolo MQTT y Resiliencia)
- **Repositorio Oficial:** https://github.com/MendozaEmerson/smartcare_geotracker.git

---

## 1. Punto de Partida y Obtencion del Proyecto

El proyecto puede obtenerse a traves de dos metodos oficiales equivalentes. Se recomienda utilizar el repositorio remoto en GitHub para garantizar la obtencion de la version mas reciente.

### Metodo A: Clonacion desde el Repositorio Oficial (Recomendado)

Abra una consola de comandos (PowerShell, Git Bash o Terminal) y ejecute:

```bash
git clone https://github.com/MendozaEmerson/smartcare_geotracker.git
cd smartcare_geotracker
```

### Metodo B: A partir del Paquete Comprimido (ZIP)

1. Localice el archivo comprimido `SmartCare_GeoTracker_Proyecto_Completo.zip`.
2. Descomprima el archivo en el directorio de trabajo local (por ejemplo: `C:\Proyectos\smartcare_geotracker` o `/home/usuario/proyectos/smartcare_geotracker`).
3. Abra la consola y navegue hasta la carpeta descomprimida:
   ```bash
   cd smartcare_geotracker
   ```

### Verificacion de la Estructura de Directorios

Asegurese de que el directorio del proyecto contenga las siguientes carpetas y archivos fundamentales:

```text
smartcare_geotracker/
├── mobile_app/                  # Aplicacion movil Flutter (Cliente y Nodo Sensor)
│   ├── android/                 # Configuracion nativa de Android, Gradle y permisos
│   ├── lib/                     # Codigo fuente Dart (modelos, servicios, pantallas)
│   ├── test/                    # Suite de 26 pruebas unitarias automatizadas
│   └── tool/                    # Herramientas de verificacion y smoke tests
├── backend/                     # Configuraciones del Broker Mosquitto y reglas Firestore
├── esp32_firmware/              # Firmware C++ para microcontrolador ESP32
└── documentation/               # Documentacion arquitectonica y manuales tecnicos
```

---

## 2. Requisitos Previos y Matriz de Compatibilidad

Antes de iniciar la instalacion, verifique que su estacion de trabajo cumpla con las versiones minimas de software requeridas:

| Componente | Version Minima | Version Recomendada | Funcion en el Sistema |
| :--- | :---: | :---: | :--- |
| **Flutter SDK** | 3.19.0 | 3.22.x o superior | Framework base multiplataforma |
| **Dart SDK** | 3.3.0 | 3.4.x (incluido en Flutter) | Lenguaje de programacion tipado |
| **Java JDK** | OpenJDK 11 | OpenJDK 17 (LTS) | Compilacion del entorno Android Gradle |
| **Android SDK Platform** | API 24 (Android 7.0) | API 34 (Android 14) | Compilacion y compatibilidad de plataforma |
| **Android Build Tools** | 30.0.3 | 34.0.0 | Herramientas de empaquetado de APK |
| **Git** | 2.30.0 | 2.44.x o superior | Control de versiones |
| **VS Code / Android Studio** | - | Ultima version estable | Entorno de desarrollo integrado (IDE) |

### Requisitos de Hardware para Pruebas

- **Dispositivos Fisicos:** Se requieren dos telefonos inteligentes Android (uno para la persona monitoreada y otro para el cuidador).
  - Ambos deben contar con acelerometro MEMS fisico y receptor satelital GNSS/GPS activo.
  - Alternativamente, es posible utilizar un smartphone fisico para la persona y un emulador Android (AVD) para el cuidador.
- **Cables de Datos USB:** Para la depuracion y carga de la aplicacion en modo desarrollador.
- **Conectividad:** Acceso a una red Wi-Fi o datos celulares con salida al puerto estandar de internet y puerto TLS 8883.

---

## 3. Preparacion del Entorno en la Maquina de Desarrollo

### 3.1. Validacion del Entorno con Flutter Doctor

Abra la consola en la raiz del proyecto y ejecute:

```bash
flutter doctor -v
```

El diagnostico debe reportar los siguientes puntos en estado correcto:
- `[✓] Flutter (Channel stable, version >= 3.19.0)`
- `[✓] Android toolchain - develop for Android devices (Android SDK version >= 34.0.0)`
- `[✓] Android Studio / Visual Studio Code`
- `[✓] Connected device` (al menos un dispositivo detectado)

Si existen advertencias respecto a licencias de Android no aceptadas, ejecutelas mediante:
```bash
flutter doctor --android-licenses
```
y presione `y` para cada una de las licencias solicitadas.

### 3.2. Prevencion de Conflictos de Gradle en Discos Diferentes

Si el proyecto se encuentra en una unidad de almacenamiento secundaria (por ejemplo, unidad `D:` o `E:`) mientras el SDK de Android esta instalado en la unidad `C:`, el compilador de Kotlin puede generar un error de raices distintas (`different roots`). 

El archivo `mobile_app/android/gradle.properties` del proyecto ya incluye de manera predeterminada la configuracion mitigadora:
```properties
kotlin.incremental=false
```
No modifique este parametro para garantizar compilaciones estables en entornos Windows multicompartidos.

---

## 4. Instalacion de Dependencias y Validacion de Pruebas Unitarias

### 4.1. Descarga de Paquetes de Flutter

Navegue al directorio de la aplicacion e instale las dependencias declaradas en el archivo `pubspec.yaml`:

```bash
cd mobile_app
flutter clean
flutter pub get
```

### 4.2. Analisis Estatico del Codigo

Verifique que el codigo fuente no posea discrepancias de tipos o advertencias de estilo:

```bash
flutter analyze
```

El resultado esperado debe ser: `No issues found!`.

### 4.3. Ejecucion de la Suite de Pruebas Unitarias

Ejecute la suite completa para certificar el funcionamiento de los algoritmos criticos (deteccion de caidas, evaluacion de geocercas y parseo de modelos de red):

```bash
flutter test
```

**Resultado esperado:**
```text
00:04 +26: All tests passed!
```
Las 26 pruebas cubren:
- Matriz cinemática de caidas con senales sinteticas (`fall_detector_test.dart`).
- Evaluacion de perimetros de geocercas mediante Haversine e histeresis (`geofence_and_events_test.dart`).
- Serializacion y deserializacion de paquetes JSON tipificados (`models_test.dart`).

---

## 5. Configuracion del Broker de Comunicaciones MQTT

SmartCare & GeoTracker opera bajo el paradigma de transporte reactivo asincrono mediante el protocolo MQTT v5.0. Dispone de tres modalidades de operacion:

### Modalidad 1: Modo Demostracion / Cero Configuracion (Por Defecto)

El sistema esta preconfigurado para conectarse de forma automatica al broker publico seguro de HiveMQ Cloud sobre TLS (`broker.hivemq.com` en puerto 8883 / 1883). 
- **Ventaja:** No requiere registrar cuentas ni editar archivos de configuracion.
- **Uso:** Ideal para pruebas iniciales, laboratorios y demostraciones inmediatas.

### Modalidad 2: Broker Dedicado en la Nube (HiveMQ Cloud Privado)

Para despliegues formales con control de acceso y aislamiento de red:

1. Registre una cuenta gratuita en [HiveMQ Cloud](https://www.hivemq.com/cloud/).
2. Cree un clúster gratuito (Free Tier de hasta 100 conexiones concurrentes).
3. En la pestaña **Access Management**, cree un usuario y contraseña para los dispositivos (por ejemplo: usuario `smartcare_client`, clave `ClaveSegura2026`).
4. Copie la URL de conexion generada (por ejemplo: `xxxxxxxxxxxx.s1.eu.hivemq.cloud`).
5. Copie el archivo de plantilla de entorno:
   ```bash
   cp config/env.example.json config/env.json
   ```
6. Edite `config/env.json` con los parametros obtenidos:
   ```json
   {
     "mqtt": {
       "host": "xxxxxxxxxxxx.s1.eu.hivemq.cloud",
       "port": 8883,
       "useTls": true,
       "username": "smartcare_client",
       "password": "ClaveSegura2026"
     }
   }
   ```

### Modalidad 3: Servidor Local Mosquitto (On-Premise)

Si se requiere desplegar un broker en un entorno de red cerrada sin conexion a internet externa, el directorio `backend/mqtt/mosquitto/` incluye la configuracion lista para Docker:

```bash
cd backend/mqtt/mosquitto
docker-compose up -d
```
El broker quedara escuchando en el puerto local `1883` (TCP) y `8883` (MQTTS).

### 5.4. Verificacion Telemétrica con el Smoke Test de Consola

Antes de compilar la aplicacion en los telefonos, valide que el broker este respondiendo correctamente ejecutando el script telemétrico:

```bash
cd mobile_app
dart run tool/mqtt_smoke_test.dart
```

El script conectara con el broker, suscribira los canales de prueba, despachara un evento SOS con QoS 1, medira el tiempo de viaje redondo (RTT) y confirmara la recepcion:
```text
[OK] Conectado exitosamente al broker MQTT
[OK] Publicado evento SOS en smartcare/v1/devices/test_node/events
[OK] Alerta recibida en 266 ms (QoS 1 verificado)
[OK] Comando ping respondido con RTT de 727 ms
[PASS] 6/6 verificaciones telemétricas aprobadas.
```

---

## 6. Configuracion de la Persistencia en Nube (Firebase - Opcional)

El sistema esta diseñado bajo una arquitectura de acoplamiento flexible. La aplicacion funciona de manera completa en modo local persistente mediante `SettingsStore` (SQLite en el dispositivo) y broker MQTT.

Si desea habilitar adicionalmente el respaldo de cuentas con correo/contraseña y el registro historico en la base de datos distribuida Cloud Firestore:

1. Cree un proyecto en la [Consola de Firebase](https://console.firebase.google.com/).
2. Habilite el servicio **Firebase Authentication** con el metodo de inicio de sesion por Correo/Contraseña.
3. Habilite **Cloud Firestore** en modo de produccion.
4. Despliegue las reglas de seguridad provistas en `backend/firebase/firestore.rules`.
5. Descargue el archivo de configuracion `google-services.json` y coloquelo en la ruta:
   `mobile_app/android/app/google-services.json`
6. Genere las opciones de inicializacion de Flutter ejecutando:
   ```bash
   flutterfire configure
   ```

---

## 7. Despliegue y Ejecucion en Dispositivos Android

### 7.1. Preparacion de los Telefonos Android

Realice los siguientes pasos en cada smartphone:
1. Abra los **Ajustes** del telefono y navegue hasta **Acerca del telefono**.
2. Presione 7 veces consecutivas sobre el campo **Numero de compilacion** hasta que el sistema indique que el modo de desarrollador esta activado.
3. Ingrese a **Ajustes > Opciones de desarrollador** y active:
   - **Depuracion por USB**.
   - **Instalar aplicaciones via USB**.
4. Conecte el dispositivo a la computadora con el cable de datos y acepte el dialogo de autorizacion RSA permanente en pantalla.

### 7.2. Ejecucion Simultanea mediante Cable USB

Abra dos ventanas independientes de consola en su computadora:

#### Ventana 1: Telefono de la Persona Monitoreada (Nodo Sensor)

```bash
cd mobile_app
flutter devices
# Identifique el ID del primer telefono (por ejemplo: SM_A256E_01)
flutter run -d <ID_TELEFONO_1>
```

#### Ventana 2: Telefono del Familiar o Cuidador

```bash
cd mobile_app
# Identifique el ID del segundo telefono (por ejemplo: REDMI_NOTE11_02)
flutter run -d <ID_TELEFONO_2>
```

### 7.3. Generacion e Instalacion Manual del Archivo Binario (APK)

Si prefiere compilar el instalador para transferirlo mediante tarjeta SD, almacenamiento interno o mensaje:

```bash
cd mobile_app
flutter build apk --debug
```

El instalador compilado se generara en:
```text
mobile_app/build/app/outputs/flutter-apk/app-debug.apk
```
Copie este archivo en ambos telefonos e instalelo concediendo el permiso para instalar aplicaciones desde origenes desconocidos.

---

## 8. Protocolo de Vinculacion y Pruebas Operativas

### 8.1. Paso 1: Puesta en Marcha del Nodo Sensor

1. En el primer telefono, inicie la aplicacion y seleccione: **"Soy la persona que recibe apoyo"**.
2. Ingrese el nombre del usuario y confirme el consentimiento informado.
3. En el panel principal:
   - Conceda los permisos de ubicacion satelital solicitados por Android (**"Permitir todo el tiempo"** o **"Mientras la app esta en uso"**).
   - Encienda el interruptor de **Monitoreo Activo**. Verifique que los indicadores superiores cambien a **"Conectado (MQTT)"** y **"GPS Fix Concedido"**.
   - Toque la opcion **"Vincular a un familiar"**: el sistema generara un codigo PIN efimero de 6 digitos (ejemplo: `749201`).

### 8.2. Paso 2: Vinculacion desde el Telefono del Cuidador

1. En el segundo telefono, inicie la aplicacion y seleccione: **"Soy familiar o cuidador"**.
2. Ingrese su nombre o perfil de familiar.
3. En la opcion **"Vincular dispositivo"**, introduzca el codigo de 6 digitos generado por el primer telefono y presione **"Enviar solicitud"**.
4. En la pantalla del primer telefono aparecera la notificacion: *"X quiere acompañarte"*. Presione **"Aceptar"**.
5. De inmediato, la aplicacion del cuidador quedara enlazada y mostrara el panel de administracion con las pestañas: **Mapa**, **Alertas**, **Geocercas** y **Dispositivo**.

### 8.3. Paso 3: Verificacion de Pruebas de Emergencia

- **Prueba de Alarma SOS:**
  En el telefono de la persona, mantenga presionado el boton rojo **SOS** durante 1 segundo. El telefono del cuidador recibira la alerta de manera instantanea (< 300 ms), disparando una alarma acustica persistente y desplegando el mapa de rescate. Al presionar **"Atendido"**, la alarma cesara y el nodo de la persona mostrara el mensaje de confirmacion.
- **Prueba de Caida:**
  Realice un movimiento de impacto moderado y deje el dispositivo en reposo horizontal. En el telefono de la persona aparecera el dialogo modal de 15 segundos **"¿Estas bien?"**. Si transcurren los 15 segundos sin cancelarse, se transmitira la alerta automatica al cuidador con las coordenadas satelitales del punto de impacto.
- **Prueba de Geocerca:**
  En el cuidador, dirijase a la pestaña **Geocercas**, presione **Nueva zona**, fije el centro en el punto deseado y ajuste el radio (ejemplo: 150 metros). Presione **Guardar**. Si la persona sale del radio mas el margen de histeresis (distancia > 160 m), se notificara la salida de zona segura.

---

## 9. Resolucion de Incidencias Frecuentes (Troubleshooting)

| Sintoma / Incidencia | Causa Probable | Accion Correctiva |
| :--- | :--- | :--- |
| **Error `different roots` durante la compilacion de Gradle** | Proyecto ubicado en disco `D:` o `E:` mientras Android SDK reside en `C:`. | Verifique que `mobile_app/android/gradle.properties` contenga la linea `kotlin.incremental=false`. Ejecute `flutter clean` y vuelva a compilar. |
| **Indicador "Sin conexion" permanente en el nodo sensor** | Puerto TLS 8883 bloqueado por el firewall de la red o falta de conexion. | Verifique que la red Wi-Fi o datos moviles permita trafico TCP/TLS en el puerto 8883. Pruebe cambiando temporalmente a red celular 4G. |
| **El monitoreo en segundo plano se interrumpe al apagar la pantalla** | Gestor de ahorro de energia agresivo del fabricante (Xiaomi MIUI, Samsung OneUI). | En los ajustes del telefono de la persona, vaya a *Bateria > Gestion de energia en segundo plano* y configure SmartCare en modo *Sin restricciones*. |
| **Precision satelital deficiente (> 30 metros)** | Fix GPS realizado en el interior de edificaciones de concreto. | Salga a cielo abierto durante al menos 10 segundos para que el receptor GNSS adquiera efemerides de multiples constelaciones satelitales. |
| **El cuidador no recibe las notificaciones de emergencia** | Permisos de notificaciones o volumen multimedia silenciado. | En el telefono del cuidador, conceda permisos para notificaciones prioritarias y asegurese de que el canal de audio del sistema tenga volumen activo. |

---

## 10. Lista de Verificacion Final para Despliegue

Antes de dar por concluida la instalacion y configuracion del sistema, confirme el cumplimiento de cada uno de los siguientes puntos:

- [ ] Repositorio clonado o descomprimido en el directorio local de trabajo.
- [ ] Ejecucion de `flutter doctor` con todas las verificaciones en verde.
- [ ] Suite de pruebas unitarias ejecutada con exito (`flutter test`: 26/26 aprobadas).
- [ ] Smoke test de conectividad telemétrica MQTT aprobado (`dart run tool/mqtt_smoke_test.dart`).
- [ ] Aplicacion instalada y operativa en ambos dispositivos Android.
- [ ] Permisos de ubicacion concedidos en modo continuo en el nodo sensor.
- [ ] Emparejamiento completado mediante el protocolo de PIN de 6 digitos.
- [ ] Prueba de disparo y atencion de emergencia SOS verificada de punta a punta.

---

*Manual elaborado y certificado por el Equipo de Desarrollo de SmartCare & GeoTracker.*
