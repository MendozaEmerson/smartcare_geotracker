# FASE 1 — Análisis del proyecto y selección tecnológica

**Proyecto:** SmartCare & GeoTracker — Sistema Móvil IoT de Teleasistencia, Rastreo Georreferenciado en Tiempo Real y Detección Temprana de Incidentes para Personas en Situación de Vulnerabilidad y Desorientación.
**Curso:** Plataformas Emergentes (2026B) — Ingeniería de Sistemas, UNSA.

---

## 1. Lo que el sistema debe resolver (en una frase cada uno)

| Problema | Qué necesita el sistema | Dato IoT que lo resuelve |
|---|---|---|
| Extravío / desorientación | Saber **dónde** está la persona y si salió de una zona segura | Coordenadas GNSS + geocercas |
| Caídas accidentales | Saber **que algo pasó** aunque la persona no pueda pedir ayuda | Aceleración triaxial + algoritmo |
| Tiempo de respuesta | Que el aviso llegue en **segundos**, no minutos | Mensajería en tiempo real (pub/sub) |

De aquí salen los tres requisitos técnicos dominantes:

1. **Un nodo sensor** que mida posición y aceleración de forma continua.
2. **Un canal de baja latencia** entre el nodo y el cuidador (bidireccional, para pedir la ubicación bajo demanda).
3. **Persistencia y control de acceso**: usuarios, quién puede ver a quién, historial y geocercas.

---

## 2. Comparación de las tres alternativas

### A. Flutter + Firebase Realtime Database + sensores del teléfono

El teléfono monitoreado escribe su ubicación en un nodo de la base de datos; la app del cuidador "escucha" ese nodo.

| Criterio | Evaluación |
|---|---|
| Ventajas | Una sola plataforma (Auth + BD + reglas). SDK oficial para Flutter. Sincronización automática y caché offline. Plan gratuito (Spark). |
| Desventajas | **No es un protocolo IoT**: es una base de datos que se sincroniza. Difícil de justificar como "integración IoT" ante el docente. Un ESP32 no tiene SDK oficial de Firebase (hay que usar REST o librerías de terceros). Cada actualización de ubicación es una escritura facturable/cuotada. |
| Costo | S/ 0 dentro del plan gratuito (verificar cuotas vigentes en firebase.google.com/pricing). |
| Complejidad | Baja. |
| Implementación | Muy viable, pero el componente IoT queda débil. |

### B. Flutter + broker MQTT + sensores del teléfono

El teléfono es un **cliente MQTT**: publica telemetría en tópicos; el cuidador se suscribe.

| Criterio | Evaluación |
|---|---|
| Ventajas | **MQTT es el estándar de facto de IoT** (OASIS MQTT 3.1.1 / 5.0, ISO/IEC 20922). Modelo publicar/suscribir, mensajes de pocos bytes, QoS, *Last Will* (detecta desconexión del nodo), mensajes *retained* (última ubicación disponible al conectarse). El **mismo protocolo** lo habla un ESP32 → migrar a hardware es cambiar el publicador, no la arquitectura. |
| Desventajas | MQTT **no** trae usuarios con registro/login ni base de datos histórica. Habría que construir eso aparte. |
| Costo | S/ 0 con HiveMQ Cloud Serverless (plan gratuito) o Mosquitto local en Docker. |
| Complejidad | Media. |
| Implementación | Viable; requiere complementar con un servicio de autenticación y almacenamiento. |

### C. Flutter + ESP32 + GPS NEO-6M + MPU6050 + broker MQTT

Un dispositivo dedicado (pulsera/colgante) hace de nodo sensor.

| Criterio | Evaluación |
|---|---|
| Ventajas | Hardware dedicado, más barato que un teléfono por unidad, el más "IoT puro". Botón SOS físico. |
| Desventajas | Requiere comprar, soldar/cablear, alimentar con batería. **El ESP32 solo tiene Wi-Fi**: fuera de casa no transmite (haría falta un módem 4G/LTE-M tipo SIM7600/SIM7080, +S/ 80–150). El NEO-6M tarda 30 s o más en el primer *fix* y no funciona bien en interiores. Más puntos de falla en una demostración. |
| Costo aproximado (Perú, 2026) | ESP32 DevKit V1 S/ 25–40 · NEO-6M con antena S/ 30–50 · MPU6050 (GY-521) S/ 8–15 · pulsador + resistencias S/ 2 · batería Li-ion 18650 + porta-pilas S/ 15–25 · cargador TP4056 S/ 3–6 · protoboard + cables S/ 10–15 → **≈ S/ 95–155**. *Precios referenciales: verificar en tiendas locales.* |
| Complejidad | Alta. |
| Implementación | Viable como **segunda etapa**; arriesgado como única vía para la demostración. |

### Tabla resumen (1 = peor, 5 = mejor)

| Criterio (prioridad del enunciado) | A | B | C |
|---|:-:|:-:|:-:|
| Bajo costo | 5 | 5 | 3 |
| Facilidad de implementación | 5 | 4 | 2 |
| Compatibilidad Android | 5 | 5 | 4 |
| Integración real con IoT | 2 | 5 | 5 |
| Ampliable a hardware dedicado | 2 | 5 | 5 |
| Facilidad de demostración universitaria | 4 | 5 | 3 |
| Usuarios, login, historial | 5 | 1 | 1 |

---

## 3. Arquitectura seleccionada: **B + servicios de Firebase, con C preparada**

> **Teléfono Android como nodo sensor + MQTT como bus IoT en tiempo real + Firebase (Auth y Firestore) para identidad y persistencia. El ESP32 queda como nodo alternativo que habla el mismo contrato MQTT.**

### ¿Por qué no es redundante tener Firebase y MQTT?

Porque **no hacen lo mismo**. Cada dato tiene un solo "dueño":

| Responsabilidad | Tecnología | Motivo |
|---|---|---|
| Registro, inicio de sesión, identidad | **Firebase Authentication** | Seguro, gratuito, sin programar un servidor de contraseñas. |
| Usuarios, dispositivos, vínculos cuidador↔persona, consentimiento, geocercas, **historial de alertas** | **Cloud Firestore** | Datos que deben persistir, consultarse y protegerse con reglas por usuario. |
| Ubicación en vivo, aceleración, alertas instantáneas, solicitud de ubicación bajo demanda, estado en línea | **MQTT** (HiveMQ Cloud / Mosquitto) | Baja latencia, bidireccional, liviano y compatible con ESP32. |

Regla práctica: **MQTT transporta, Firestore recuerda.**
- Una ubicación periódica viaja **solo** por MQTT (con *retained*, el cuidador ve la última al abrir la app). No se guarda cada punto en Firestore: ahorra cuota y protege la privacidad.
- Una **alerta** (SOS, caída, salida de geocerca) viaja por MQTT (para que llegue en < 1–2 s) **y** se registra en Firestore (para el historial y la auditoría). No es duplicación: son dos necesidades distintas (aviso inmediato vs. registro permanente).

### ¿Por qué Firestore y no Realtime Database?

Firestore tiene consultas por campos (historial filtrado por fecha/tipo), reglas de seguridad más expresivas y es el producto recomendado por Google para proyectos nuevos. La sincronización en tiempo real ya la cubre MQTT.

### ¿Por qué el teléfono como nodo sensor en la primera etapa?

1. Ya tiene GNSS multiconstelación, acelerómetro, batería, pantalla, 4G y Wi-Fi.
2. Funciona **fuera de casa** (datos móviles), algo que el ESP32 solo no logra.
3. Permite la demostración con dos teléfonos sin comprar nada.
4. El firmware ESP32 publicará **los mismos tópicos y el mismo JSON**, así que la app del cuidador no cambia.

### Broker MQTT elegido

| Opción | Uso en el proyecto |
|---|---|
| **HiveMQ Cloud Serverless** (gratuito, TLS en el puerto 8883, usuario/contraseña) | **Principal**: accesible desde cualquier red, sirve para la demostración con dos teléfonos en redes distintas. |
| **Eclipse Mosquitto en Docker** (tu PC) | Laboratorio: pruebas en la misma red Wi-Fi, ver todo el tráfico con `mosquitto_sub`, ACL por tópico. |
| broker.hivemq.com (público, sin contraseña) | **Solo para una primera prueba de humo**. Cualquiera puede leer esos mensajes: **prohibido** con datos reales. |

### Una sola app con dos roles

En lugar de dos aplicaciones separadas se construye **una app Flutter con dos roles** elegidos al registrarse: *Persona monitoreada* (nodo sensor) y *Cuidador/familiar*. Ventajas: un solo código, un solo APK para instalar en ambos teléfonos, modelos y servicios compartidos. Desventaja menor: el APK incluye pantallas que un rol no usa.

---

## 4. Tecnologías seleccionadas

| Capa | Tecnología | Versión verificada en este PC |
|---|---|---|
| Lenguaje / framework | Dart / Flutter (canal stable) | Flutter 3.47.9 · Dart 3.13.7 |
| Gestión de estado | `provider` | 6.1.5+1 |
| GPS | `geolocator` (Fused Location Provider en Android) | 14.1.2 |
| Acelerómetro | `sensors_plus` | 7.1.1 |
| Archivos (CSV) | `path_provider` | 2.1.6 |
| MQTT (Fase 5) | `mqtt_client` | a fijar en la Fase 5 |
| Firebase (Fase 6) | `firebase_core`, `firebase_auth`, `cloud_firestore` | a fijar en la Fase 6 |
| Mapas (Fase 6) | `flutter_map` + OpenStreetMap (sin API key ni tarjeta) | a fijar en la Fase 6 |
| Segundo plano (Fase 7) | Servicio en primer plano de Android (notificación persistente) | a fijar en la Fase 7 |
| Firmware (Fase 9) | ESP32 + PlatformIO (framework Arduino), `PubSubClient`, `TinyGPSPlus` | Fase 9 |

**Mapas:** se elige OpenStreetMap con `flutter_map` en vez de Google Maps porque Google Maps exige una API key con cuenta de facturación (tarjeta). Si el docente lo exige, se puede cambiar en la Fase 6.

---

## 5. Componentes necesarios

**Para la etapa principal (sin comprar nada):**
- PC Windows con Flutter, Android Studio (SDK) y VS Code — *ya tienes Flutter instalado*.
- 2 teléfonos Android (8.0 o superior recomendado) con cable USB de datos.
- Cuenta de Google (para Firebase) y cuenta gratuita en HiveMQ Cloud.
- Docker Desktop (opcional, para Mosquitto local) — *ya está instalado en tu PC*.

**Para la segunda etapa (ESP32):** ver lista y costos en la tabla de la alternativa C.

---

## 6. Plan de desarrollo y estado

| Fase | Contenido | Depende de ti | Estado |
|---|---|---|---|
| 1 | Análisis y selección tecnológica | — | ✅ Este documento |
| 2 | Arquitectura, diagramas, modelo de datos, tópicos MQTT | — | ✅ `02_arquitectura_del_sistema.md` |
| 3 | Entorno de desarrollo en Windows | Instalar Android Studio / cmdline-tools | ✅ Guía lista (`technical_manual/03_entorno_windows.md`) |
| 4 | Nodo sensor: GPS + acelerómetro + detector + modo de prueba | Probar en tu teléfono | ✅ Código + 18 pruebas unitarias |
| 5 | Comunicación IoT (MQTT) | **Crear cuenta HiveMQ Cloud** | ⏳ Pendiente de tu confirmación |
| 6 | App completa: login, roles, mapa, geocercas, historial | **Crear proyecto Firebase** | ⏳ |
| 7 | Integración + segundo plano | Pruebas con 2 teléfonos | ⏳ |
| 8 | Pruebas y corrección | Ejecutar pruebas de campo | ⏳ (plantillas ya creadas) |
| 9 | Firmware ESP32 | Hardware (opcional) | ⏳ |
| 10 | Documentación técnica final y artículo IEEE | — | ⏳ |
