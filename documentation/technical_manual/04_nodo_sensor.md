# FASE 4 — El nodo sensor IoT: GPS, acelerómetro y detección de posibles caídas

> Este documento está escrito para que **tú** (responsable del nodo sensor) puedas entenderlo desde cero y explicarlo ante el docente. Cada sección indica el archivo de código donde está implementado.

---

## 1. ¿Qué es un nodo IoT?

Un sistema IoT (*Internet of Things*) tiene cuatro piezas:

```
 [ Mundo físico ] → [ NODO SENSOR ] → [ Red / protocolo ] → [ Nube / aplicación ]
   persona que se     mide, procesa      Wi-Fi/4G + MQTT      broker, BD, app del
   mueve o cae        y transmite                             cuidador
```

Un **nodo sensor** es el dispositivo que está en contacto con el mundo físico. Cumple cuatro funciones:

1. **Sensar** — convertir un fenómeno físico en números (posición, aceleración).
2. **Procesar** — filtrar y decidir localmente (*edge computing*): "¿esto es una caída?".
3. **Comunicar** — enviar el resultado por la red usando un protocolo (MQTT).
4. **Actuar / responder** — recibir órdenes (p. ej. "envía tu ubicación ahora") y avisar al usuario (vibración, pantalla).

### ¿Por qué un teléfono puede ser un nodo sensor?

Porque cumple las cuatro funciones mejor que muchos prototipos: tiene receptor **GNSS** multiconstelación, **acelerómetro MEMS** triaxial, procesador, batería, **conectividad 4G/Wi-Fi** y una interfaz para la persona (botón SOS, pantalla "¿Estás bien?"). Desde el punto de vista de la arquitectura, al broker MQTT le da igual si quien publica es un teléfono o un ESP32: ambos son **clientes MQTT** que publican en los mismos tópicos con el mismo JSON.

**Limitación honesta:** un teléfono es más caro, Android restringe las apps en segundo plano y la persona puede dejarlo sobre la mesa. Por eso el ESP32 (Fase 9) es la evolución natural.

---

## 2. Cómo se obtiene la ubicación GPS

### 2.1 Qué ocurre dentro del teléfono

1. Los satélites (GPS de EE. UU., GLONASS de Rusia, Galileo de la UE, BeiDou de China) transmiten continuamente su posición y la **hora exacta** de sus relojes atómicos.
2. El receptor mide cuánto tarda en llegar la señal de cada satélite → **distancia = velocidad de la luz × tiempo**.
3. Con **al menos 4 satélites** resuelve 4 incógnitas: latitud, longitud, altitud y el error de su propio reloj (**trilateración**).
4. Android combina además Wi-Fi, antenas celulares y sensores en el **Fused Location Provider** (Google Play Services). Por eso en interiores puede dar una posición aproximada sin ver satélites.

**La precisión** (`accuracy`) es el radio de un círculo con ~68 % de probabilidad de contener la posición real. Valores típicos: cielo abierto 3–10 m; ciudad con edificios 10–30 m; interior con Wi-Fi 20–100 m. El primer *fix* tras encender el GPS (*arranque en frío*) puede tardar de segundos a un minuto.

### 2.2 Permisos de ubicación en Android

Android clasifica la ubicación como **permiso peligroso**: hay que declararlo **y** pedirlo en tiempo de ejecución.

**(a) Declaración** — `mobile_app/android/app/src/main/AndroidManifest.xml`:
```xml
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
```
- `COARSE` = aproximada (~1–3 km, por red). `FINE` = precisa (GPS). Desde Android 12 el usuario puede elegir "aproximada" aunque pidas precisa; la app lo detecta por la `accuracy` resultante.

**(b) Solicitud en tiempo de ejecución** — `lib/services/sensors/location_service.dart`, método `ensurePermission()`:
```dart
if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceDisabled; // 1. ¿GPS encendido?
var p = await Geolocator.checkPermission();                                            // 2. ¿qué permiso hay?
if (p == LocationPermission.denied) p = await Geolocator.requestPermission();          // 3. pedirlo (diálogo de Android)
```
Resultados posibles y qué hace la app:

| Resultado | Significado | Acción en la interfaz |
|---|---|---|
| `granted` | Permiso "mientras se usa la app" o "siempre" | Empieza a medir |
| `serviceDisabled` | El interruptor de ubicación del teléfono está apagado | Chip rojo "GPS apagado" → abre Ajustes de ubicación |
| `denied` | El usuario dijo "No permitir" | Chip naranja → toca para pedirlo otra vez |
| `deniedForever` | Rechazó 2 veces: Android ya no muestra el diálogo | Chip → abre los Ajustes de la app |

**(c) Segundo plano (Fase 7):** para medir con la pantalla apagada hace falta `ACCESS_BACKGROUND_LOCATION` **o** un *servicio en primer plano* con notificación permanente. Google Play exige justificar la ubicación en segundo plano. Se implementará en la Fase 7 y se documentarán las limitaciones (ver §9).

### 2.3 Leer la ubicación desde Flutter

`location_service.dart` ofrece tres formas:

| Método | Cuándo se usa | Detalle |
|---|---|---|
| `getCurrent()` | SOS, caída, solicitud del cuidador | Fix fresco de alta precisión, con tiempo límite |
| `getLastKnown()` | Respaldo si `getCurrent` no responde a tiempo | Instantáneo, puede estar desactualizado |
| `watch(interval:)` | Actualizaciones periódicas mientras el monitoreo está activo | `AndroidSettings(intervalDuration: 10 s)` |

Cada lectura se convierte en un `GeoFix` (`lib/models/geo_fix.dart`): latitud, longitud, precisión, altitud, velocidad, rumbo, hora, `isMocked` (detecta apps de ubicación falsa) y `source`. Su `toJson()` es exactamente el payload MQTT de `telemetry/location`.

---

## 3. Cómo funciona el acelerómetro

### 3.1 Física en 30 segundos

Un acelerómetro MEMS es una **micro-masa suspendida por resortes de silicio** dentro del chip. Cuando el teléfono acelera, la masa se desplaza un poco por inercia; ese desplazamiento cambia una capacitancia que el chip convierte en un número. Hay una masa por eje: **X, Y, Z**.

**Detalle clave:** el acelerómetro mide la *aceleración propia*, es decir, también "siente" la **gravedad**. Un teléfono quieto sobre la mesa marca ≈ **9.8 m/s² (1 g)** hacia arriba, y un objeto en **caída libre marca ≈ 0**, porque la masa interna cae junto con el chip y no se desplaza. Esto es lo que permite detectar caídas.

### 3.2 Ejes del teléfono

```
        +Y (hacia arriba)
          ▲
          │   ┌────────┐
          │   │        │
          │   │ pantal │ ──► +X (derecha)
          │   │   la   │
          │   └────────┘
          ⊙ +Z sale de la pantalla hacia ti
```

| Posición del teléfono | X | Y | Z | \|a\| |
|---|---|---|---|---|
| Vertical (de pie, en el bolsillo) | ≈ 0 | **≈ 9.8** | ≈ 0 | 9.8 |
| Acostado boca arriba sobre la mesa | ≈ 0 | ≈ 0 | **≈ 9.8** | 9.8 |
| Caída libre | ≈ 0 | ≈ 0 | ≈ 0 | **≈ 0** |
| Golpe contra el suelo | picos de 20–40 en varios ejes | | | **> 25** |

### 3.3 Leer X, Y, Z desde Flutter

`lib/services/sensors/accelerometer_service.dart`:
```dart
accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval) // ≈ 50 Hz
    .map((e) => AccelSample(_clock.elapsedMilliseconds, e.x, e.y, e.z));
```
- Camino interno: chip MEMS → driver → `SensorManager` de Android (`TYPE_ACCELEROMETER`) → plugin `sensors_plus` → `Stream` de Dart.
- Se usa el acelerómetro **con gravedad** (no `userAccelerometer`) porque la gravedad indica la **orientación** del teléfono, que el algoritmo necesita.
- 50 Hz (una muestra cada 20 ms) basta: un impacto dura 50–150 ms → se capturan 3–7 muestras del golpe. Android trata la frecuencia como sugerencia; la app **mide la frecuencia real** y la muestra en el chip "Hz".
- Se usa un reloj monotónico (`Stopwatch`) en vez de la hora del día, porque la hora puede saltar (sincronización de red) y arruinaría el cálculo de duraciones.

### 3.4 Interpretar los datos: la magnitud

Como el teléfono puede estar en cualquier orientación dentro del bolsillo, no conviene mirar un eje aislado. Se calcula la **magnitud del vector** (SVM, *Signal Vector Magnitude*):

\[ |a| = \sqrt{x^2 + y^2 + z^2} \]

que **no depende de la orientación**. Expresada en g: `|a| / 9.80665`. Implementado en `AccelSample.magnitude` (`lib/models/accel_sample.dart`). La gráfica de la app dibuja |a| en g con las líneas de umbral.

---

## 4. Cómo se detecta una posible caída

### 4.1 Las 4 fases físicas de una caída

```
 |a| (g)
   3 ┤              ▲ ② IMPACTO (> 2.5 g)
   2 ┤              █
   1 ┤━━━━━━━━━╮    █ ╭╮╭─ rebotes ─╮━━━━━━━━━━━━━━━━  ④ quieto en el suelo
 0.6 ┤- - - - -│- - █-╰╯- - - - - - - - - - - - - - -
   0 ┤         ╰──╯ ① CAÍDA LIBRE (< 0.6 g)
     └──────────────────────────────────────────────── t
         de pie    │caída│ ③ 1 s │   ventana de 2 s
```

1. **Caída libre**: al perder el equilibrio el cuerpo "flota" un instante → |a| baja hacia 0.
2. **Impacto**: el cuerpo golpea el suelo → pico alto (varias g).
3. **Rebotes**: oscilaciones durante ~1 s → se ignoran.
4. **Postura e inactividad**: la persona queda tumbada (orientación distinta a la de pie) y quieta.

### 4.2 El algoritmo implementado (máquina de estados)

Archivo: `lib/services/fall_detection/fall_detector.dart` · Parámetros: `fall_detection_config.dart`

```mermaid
stateDiagram-v2
  [*] --> Vigilando
  Vigilando --> Vigilando: |a| < 0.6 g ≥ 60 ms → registra caída libre
  Vigilando --> EsperandoRebotes: |a| > 2.5 g y hubo caída libre en el último segundo
  EsperandoRebotes --> VerificandoQuietud: pasan 1000 ms
  VerificandoQuietud --> Pausa: alguna ventana de 1.5 s con std(|a|) < 1.2 y ángulo ≥ 45° → POSIBLE CAÍDA
  VerificandoQuietud --> Vigilando: 4 s sin quedarse quieto, o quieto sin cambio de postura → descartado
  Pausa --> Vigilando: pasan 10 s (evita alertas repetidas)
```

| Condición | Valor por defecto | Por qué ese valor |
|---|---|---|
| Caída libre | \|a\| < 0.6 g durante ≥ 60 ms | Caminar rara vez baja de 0.7 g |
| Impacto | \|a\| > 2.5 g | Caminar llega a ~1.3–1.6 g; sentarse bruscamente ~1.5–2 g |
| Tiempo caída libre → impacto | ≤ 1000 ms | Una caída desde la altura de una persona dura < 1 s |
| Rebotes ignorados | 1000 ms | Las oscilaciones del golpe no son "movimiento de la persona" |
| Quietud | alguna ventana **deslizante** de 1.5 s con desviación estándar de \|a\| < 1.2 m/s², buscada durante hasta 4 s | Persona tumbada ≈ 0.1–0.4; caminando ≈ 2–4. La espera tolera rebotes de superficies blandas |
| Cambio de postura | ángulo ≥ 45° entre la gravedad antes y después | De pie → tumbado ≈ 60°–90° |

**Cálculo del cambio de postura:** se promedia el vector (x, y, z) entre 2.5 s y 1 s **antes** del impacto (persona aún de pie) y durante la ventana de quietud **después**. El ángulo entre ambos vectores es:

\[ \theta = \arccos\left(\frac{\vec{g}_{antes} \cdot \vec{g}_{después}}{|\vec{g}_{antes}|\,|\vec{g}_{después}|}\right) \]

(`Vec3.angleToDeg` en `lib/utils/vector_math.dart`). Ejemplo: (0, 9.8, 0) → (0, 0, 9.8) = 90°.

### 4.2.1 Corrección tras la prueba real (29/11/2026): soltar el teléfono en la cama

**Lo observado:** al soltar el teléfono sobre la cama no apareció "ALERTA DE CAÍDA"; el último análisis decía *"Hubo movimiento después del impacto"*.

**Por qué pasaba:** la versión anterior medía la quietud en una ventana **fija** de 2 s que empezaba 1 s después del golpe. El colchón hace rebotar el teléfono 1–2 s, así que esa ventana caía justo sobre los rebotes (desviación > 1.2 m/s²) y el algoritmo concluía que "la persona seguía moviéndose".

**Qué se cambió:** ahora el detector busca, durante hasta 4 s después de los rebotes, **la primera ventana deslizante de 1.5 s** en la que el teléfono quede quieto. Se agregó el escenario de prueba `Teléfono cae a la cama` (rebote largo): con la ventana fija la desviación era 1.68 m/s² (descartado) y con la ventana deslizante se detecta. Si después del golpe hay movimiento durante 4 s (alguien recoge el teléfono, la persona se levanta), se sigue descartando.

**Calibración:** en *Diagnóstico → Detector → Calibración de umbrales* puedes cambiar impacto, caída libre, quietud y postura, repetir la prueba y anotar los resultados (sección D del plan de pruebas).

### 4.3 Cómo se diferencian movimientos normales de caídas

| Actividad | ¿Caída libre? | ¿Impacto > 2.5 g? | ¿Quieto después? | ¿Cambió postura? | Resultado |
|---|:-:|:-:|:-:|:-:|---|
| Caminar | No | No | — | — | Ignorado (nunca entra al análisis) |
| Sentarse bruscamente | Leve | **No** (~1.8 g) | — | — | Ignorado |
| Saltar | Sí | Sí | **No** (sigue caminando) | No | Descartado: "hubo movimiento" |
| Caer y levantarse enseguida | Sí | Sí | **No** | — | Descartado (el SOS manual sigue disponible) |
| Caer y quedar en el suelo | Sí | Sí | Sí | Sí | **POSIBLE CAÍDA** |
| Palmada fuerte al bolsillo | **No** | Sí | — | — | Ignorado si "exigir caída libre" está activo |
| Se cae solo el teléfono (mesa o cama) | Sí | Sí | Sí (tras los rebotes) | Sí | **Falso positivo conocido** (sirve como prueba del detector) |

Ningún umbral es perfecto: por eso existe la **cuenta regresiva "¿Estás bien?"** de 15 s (`fall_countdown_overlay.dart`). Si la persona responde "Estoy bien", se registra como falsa alarma (dato útil para calibrar) y no se molesta al cuidador.

### 4.4 Limitaciones del algoritmo (decirlas ante el docente es una fortaleza)

- **No es un dispositivo médico** ni está validado clínicamente. Los umbrales son un punto de partida tomado de la literatura de detectores por umbrales y deben calibrarse con datos propios (Fase 8).
- Depende de **dónde se lleve el teléfono** (bolsillo, cartera, mano, mesa). Los umbrales asumen que va con la persona, cerca de la cadera.
- **Caídas lentas** (deslizarse de una silla, desmayo apoyado en la pared) pueden no superar 2.5 g ni tener caída libre clara → no se detectan. Se puede desactivar "exigir caída libre" a costa de más falsos positivos.
- **Caer y levantarse** no genera alerta automática (por diseño).
- **No distingue** la caída del teléfono de la caída de la persona.
- Algoritmos más robustos usan aprendizaje automático con bases de datos públicas de caídas; quedan como mejora futura.

---

## 5. Modo de prueba (simulación)

Archivo: `lib/services/fall_detection/fall_simulator.dart`

Genera **señales sintéticas** de 7 escenarios (de pie, caminar, sentarse, saltar, caída + quedar en el suelo, caída + levantarse, teléfono cae a la mesa) y las reproduce a 50 Hz **a través del mismo detector** que usan los datos reales. Así se prueba toda la cadena *muestras → detector → cuenta regresiva → evento* sin que nadie se caiga.

- En la app: tarjeta amarilla **"Modo de prueba (SIMULACIÓN)"**. Mientras corre se ignoran los datos reales.
- Todo evento generado lleva la marca **[SIMULADO]** (`simulated: true` en el JSON), que también se transmitirá por MQTT.
- **Las señales sintéticas no sustituyen a datos reales**: son fórmulas que imitan la forma de cada actividad. La validación real usa la **grabación CSV** (§7).

## 6. Pruebas automáticas (en el PC, sin teléfono)

```powershell
cd C:\Users\Asus\IINFOUNSA\FinalProject\smartcare_geotracker\mobile_app
```
```powershell
flutter test
```
Resultado obtenido en este PC el 23/11/2026: **18 pruebas, todas aprobadas**. Verifican que cada escenario sintético produzca el resultado esperado, que el análisis reporte pico/ángulo/quietud, el *cooldown*, el funcionamiento a 25 Hz y la serialización JSON. Estas pruebas validan la **lógica del código**, no la precisión frente a caídas reales.

## 7. Grabación de datos reales (CSV) para la Fase 8

Tarjeta **"Grabación de datos (CSV)"**: escribe una etiqueta (`caminar`, `sentarse`, `caida_colchon`…), pulsa **Iniciar**, realiza la actividad y pulsa **Detener y guardar**. El archivo queda en:

```
Este equipo\<tu teléfono>\Almacenamiento interno\Android\data\pe.edu.unsa.smartcare_geotracker\files\recordings\
```
Formato: `t_ms,x,y,z,mag`. Se abre en Excel para graficar y elegir umbrales. **Seguridad:** las "caídas controladas" se hacen dejándose caer sobre un **colchón grueso**, nunca sobre el suelo, y nunca con personas mayores.

## 8. Cómo se enviarán los datos a la nube, se recibirán solicitudes y se enviará el SOS

En esta fase el nodo usa `LocalOnlyEventSink` (`lib/services/events/node_event_sink.dart`): **no transmite nada** y la interfaz lo dice explícitamente con el chip gris **"Solo local"**. No hay ninguna conexión IoT simulada.

En la Fase 5 se agrega `MqttEventSink`, que implementa la misma interfaz `publish(NodeEvent)`:
- **Enviar a la nube:** `NodeEvent.toJson()` → `PUBLISH smartcare/v1/devices/{id}/events` con QoS 1.
- **Recibir solicitudes de ubicación:** el nodo se suscribe a `.../cmd`; al llegar `{"type":"locate"}` llama a `refreshLocation()` (ya implementado) y publica la respuesta en `.../telemetry/location` y `.../cmd/ack`.
- **SOS:** `triggerSos()` (ya implementado) obtiene una ubicación fresca (máx. 8 s; si no, la última conocida) y llama a `sink.publish()`.

## 9. Segundo plano, batería y precisión (limitaciones de Android)

| Tema | Realidad | Cómo lo aborda el proyecto |
|---|---|---|
| Segundo plano | Desde Android 8 las apps en segundo plano tienen límites estrictos; desde Android 10 la ubicación en segundo plano requiere un permiso aparte; los fabricantes (Xiaomi, Samsung, Huawei) cierran apps agresivamente para ahorrar batería | Fase 7: servicio en primer plano con notificación permanente + guía para excluir la app de la optimización de batería |
| Batería | GPS de alta precisión y acelerómetro a 50 Hz consumen energía | Intervalo de ubicación configurable; telemetría del acelerómetro solo como resumen 1 Hz y bajo demanda; la detección es local |
| Doze / pantalla apagada | Android agrupa y retrasa tareas | Servicio en primer plano; QoS 1 en eventos |
| Precisión GPS | Se degrada en interiores y entre edificios | Siempre se transmite `accuracy`; el mapa dibuja el círculo de incertidumbre; las geocercas usan un margen de histéresis |

## 10. Archivos creados en esta fase

| Ruta (desde `mobile_app/`) | Función | Se relaciona con |
|---|---|---|
| `lib/main.dart` | Arranque; registra el provider; abre el laboratorio | `sensor_node_provider.dart`, `sensor_lab_screen.dart` |
| `lib/models/accel_sample.dart` | Muestra X/Y/Z + magnitud | detector, simulador, grabador |
| `lib/models/geo_fix.dart` | Ubicación normalizada + JSON | `location_service.dart`, eventos |
| `lib/models/node_event.dart` | Evento del nodo (SOS, caída…) + JSON | provider, sink |
| `lib/utils/vector_math.dart` | Vectores, ángulo, media, desviación estándar | detector |
| `lib/services/sensors/accelerometer_service.dart` | Lectura del acelerómetro (sensors_plus) | provider |
| `lib/services/sensors/location_service.dart` | Permisos y lectura GPS (geolocator) | provider |
| `lib/services/sensors/sensor_recorder.dart` | Grabación CSV (path_provider) | provider, pantalla |
| `lib/services/fall_detection/fall_detection_config.dart` | Umbrales | detector, pantalla |
| `lib/services/fall_detection/fall_detector.dart` | Algoritmo (máquina de estados) | provider, pruebas |
| `lib/services/fall_detection/fall_simulator.dart` | Señales sintéticas del modo de prueba | provider, pruebas |
| `lib/services/events/node_event_sink.dart` | Interfaz de salida de eventos (local ahora, MQTT en Fase 5) | provider |
| `lib/providers/sensor_node_provider.dart` | Orquestador del nodo | todo lo anterior |
| `lib/screens/sensor_lab/sensor_lab_screen.dart` | Pantalla del laboratorio | provider, widgets |
| `lib/screens/sensor_lab/fall_countdown_overlay.dart` | Pantalla "¿Estás bien?" | provider |
| `lib/widgets/accel_chart.dart`, `sos_button.dart`, `status_chip.dart` | Componentes de interfaz | pantalla |
| `lib/core/theme/app_theme.dart` | Tema accesible | `main.dart` |
| `android/app/src/main/AndroidManifest.xml` | Permisos de ubicación, Internet y vibración | Android |
| `test/fall_detector_test.dart`, `test/models_test.dart` | Pruebas unitarias | detector, modelos |

**Dependencias** (`pubspec.yaml`): `provider`, `geolocator`, `sensors_plus`, `path_provider`.

## 11. Guion para explicar al docente (respuestas cortas)

| Pregunta | Respuesta |
|---|---|
| ¿Qué es un nodo IoT? | El dispositivo que sensa el mundo físico, procesa localmente y comunica por la red con un protocolo estándar. |
| ¿Por qué un teléfono? | Tiene GNSS, acelerómetro, procesador, batería y 4G; publica en MQTT igual que un ESP32. Se usa en la primera etapa por costo cero y disponibilidad. |
| ¿Cómo se obtiene la ubicación? | Trilateración con ≥ 4 satélites, fusionada con Wi-Fi/celular por el Fused Location Provider; Flutter la lee con `geolocator` tras pedir permiso en tiempo de ejecución. |
| ¿Cómo funciona el acelerómetro? | Micro-masa MEMS con resortes; mide aceleración propia, incluida la gravedad. Quieto = 1 g; caída libre ≈ 0 g. |
| ¿Cómo se detecta una caída? | Máquina de estados: caída libre → impacto > 2.5 g → rebotes → quietud + cambio de postura ≥ 45°; luego 15 s para cancelar. |
| ¿Cómo se diferencia de saltar o sentarse? | Sentarse no supera 2.5 g; al saltar la persona sigue moviéndose y no cambia de postura. |
| ¿Cómo se envía a la nube? | El evento se serializa en JSON y se publica en un tópico MQTT con QoS 1 (Fase 5); las alertas también se registran en Firestore. |
| ¿Qué hace MQTT? | Es el protocolo publicar/suscribir que desacopla al nodo del cuidador mediante un broker; liviano, con QoS, retained y Last Will. |
| ¿Cómo se comprueba que los datos llegan? | `cmd/ack` con `cmdId`, suscripción de diagnóstico con `mosquitto_sub`/consola web de HiveMQ, y medición de latencia con marcas de tiempo (Fase 8). |
| ¿Cómo se evalúa? | Pruebas unitarias (lógica), escenarios sintéticos (cadena completa), grabaciones CSV de actividades controladas (sensibilidad/especificidad), pruebas de latencia y de usabilidad (SUS) en la Fase 8. |

## 12. Referencias verificables

1. Bourke, A. K., O'Brien, J. V., & Lyons, G. M. (2007). *Evaluation of a threshold-based tri-axial accelerometer fall detection algorithm.* Gait & Posture, 26(2), 194–199. https://doi.org/10.1016/j.gaitpost.2006.09.012
2. Kangas, M., Konttila, A., Lindgren, P., Winblad, I., & Jämsä, T. (2008). *Comparison of low-complexity fall detection algorithms for body attached accelerometers.* Gait & Posture, 28(2), 285–291. https://doi.org/10.1016/j.gaitpost.2008.01.003
3. Igual, R., Medrano, C., & Plaza, I. (2013). *Challenges, issues and trends in fall detection systems.* BioMedical Engineering OnLine, 12, 66. https://doi.org/10.1186/1475-925X-12-66
4. Organización Mundial de la Salud. *Caídas — Nota descriptiva.* https://www.who.int/es/news-room/fact-sheets/detail/falls
5. Android Developers. *Sensors overview* y *Motion sensors.* https://developer.android.com/develop/sensors-and-location/sensors/sensors_overview
6. Android Developers. *Request location permissions* y *Access location in the background.* https://developer.android.com/develop/sensors-and-location/location/permissions
7. Paquete `geolocator`: https://pub.dev/packages/geolocator · Paquete `sensors_plus`: https://pub.dev/packages/sensors_plus

> Verifica cada DOI en https://doi.org antes de citarlo en el artículo final.
