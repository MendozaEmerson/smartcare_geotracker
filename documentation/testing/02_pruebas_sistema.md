# Protocolo de pruebas del sistema completo (Fase 8)

> Los campos vacíos se completan al ejecutar. **No registrar valores que no se hayan medido.**
> La app del cuidador mide y guarda los tiempos automáticamente (pestaña **Dispositivo → Pruebas** → *Copiar CSV*).

| Dato de la sesión | Valor |
|---|---|
| Fecha / lugar | |
| Teléfono persona (modelo, Android) | Samsung SM A256E, Android ___ |
| Teléfono cuidador (modelo, Android) | |
| Broker (público / HiveMQ Cloud / Mosquitto) | |
| Red de cada teléfono (Wi-Fi / datos) | |

## A. Evidencia ya obtenida (automática, en el PC)

| ID | Prueba | Resultado obtenido | Estado |
|---|---|---|---|
| A-01 | `flutter test` (26 pruebas: detector, modelos, geocercas, eventos) | 26/26 aprobadas (29/11/2026) | Aprobado |
| A-02 | `flutter analyze` | 0 incidencias | Aprobado |
| A-03 | Compilación APK debug | Generado | Aprobado |
| A-04 | `dart run tool/mqtt_smoke_test.dart` (broker público real) | 6/6 OK; SOS 266 ms; RTT comando 727 ms | Aprobado |

## B. Comunicación entre dos teléfonos

| ID | Caso | Procedimiento | Esperado | Obtenido | Estado |
|---|---|---|---|---|---|
| B-01 | Conexión | Abrir ambas apps | "Conectado (MQTT)" en ambas | | |
| B-02 | Vinculación | Código + aceptar | El cuidador ve el panel del dispositivo | | |
| B-03 | Rechazo | Pulsar "Rechazar" | Mensaje "La persona rechazó la solicitud" | | |
| B-04 | Ubicación bajo demanda | "Ubicación actual" ×10 | Punto en el mapa; anotar tiempos | media ___ ms | |
| B-05 | Seguimiento | Activar y caminar 2 min | El recorrido se dibuja cada ~3 s | | |
| B-06 | SOS | Pulsar SOS ×10 | Sirena + pantalla roja en el cuidador | media ___ ms | |
| B-07 | Atendido | Pulsar "Atendido" | La persona ve "X vio tu alerta" | | |
| B-08 | Last Will | Activar modo avión en la persona | Cuidador: "Sin conexión" en ≤ 60 s | ___ s | |
| B-09 | Cola sin red | Modo avión → SOS → quitar modo avión | La alerta llega al reconectar | | |
| B-10 | Comando no autorizado | Desvincular y pedir ubicación | Rechazo "unauthorized" | | |

### Tabla de tiempos (copiar del CSV de la app)

| Tipo | n | Media (ms) | Mín | Máx |
|---|---|---|---|---|
| Ida y vuelta de comando (`cmd_rtt`) | | | | |
| Solicitud → ubicación (`locate_total`) | | | | |
| Retardo de evento (`event_delay`)* | | | | |

\*Válido solo si ambos teléfonos tienen la hora automática activada.

## C. Geocercas

| ID | Caso | Procedimiento | Esperado | Obtenido | Estado |
|---|---|---|---|---|---|
| C-01 | Salida | Zona de 100 m alrededor de la persona; caminar 200 m | Alerta "Salió de la zona segura" | distancia al alertar ___ m | |
| C-02 | Regreso | Volver | Evento "Volvió a la zona segura" (sin sirena) | | |
| C-03 | Borde | Caminar por el borde 2 min | Sin alertas repetidas (histéresis) | | |
| C-04 | Zona inactiva | Desactivar el interruptor | Sin alertas | | |

## D. Detección de caídas (ver también 01_pruebas_nodo_sensor.md)

| Actividad (10 repeticiones) | Detecciones | Esperado |
|---|---|---|
| Soltar el teléfono sobre la cama desde ~1 m | | detecta (ver nota) |
| Soltar el teléfono sobre la cama y tomarlo enseguida | | no detecta (hubo movimiento) |
| Caminar / sentarse / acostarse | | 0 |
| Caída controlada sobre colchón y quedarse quieto 5 s | | todas |

Nota: antes de la corrección del 29/11/2026, soltar el teléfono sobre la cama se descartaba como "Hubo movimiento" porque el colchón hacía rebotar el teléfono durante la ventana fija de 2 s. Ahora se busca una ventana quieta de 1.5 s durante hasta 4 s.

## E. Usabilidad (escala SUS, Brooke 1996)

Participantes: ___ (indicar edad y rol; pedir consentimiento). Tras usar la app, cada participante marca de 1 (muy en desacuerdo) a 5 (muy de acuerdo):

1. Creo que me gustaría usar esta app con frecuencia.
2. Encontré la app innecesariamente compleja.
3. Pensé que la app era fácil de usar.
4. Creo que necesitaría ayuda de una persona técnica para usarla.
5. Las funciones de la app están bien integradas.
6. Hay demasiada inconsistencia en la app.
7. La mayoría de la gente aprendería a usarla muy rápido.
8. La app me resultó muy incómoda de usar.
9. Me sentí muy seguro/a usando la app.
10. Necesité aprender muchas cosas antes de poder usarla.

**Cálculo:** ítems impares → (respuesta − 1); pares → (5 − respuesta); sumar y multiplicar por 2.5 → puntaje 0–100.

| Participante | Rol | P1 | P2 | P3 | P4 | P5 | P6 | P7 | P8 | P9 | P10 | SUS |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | | | | | | | | | | | | |
| 2 | | | | | | | | | | | | |
| 3 | | | | | | | | | | | | |
| 4 | | | | | | | | | | | | |
| 5 | | | | | | | | | | | | |
| **Media** | | | | | | | | | | | | |

Tareas a observar (anotar tiempo y errores): activar monitoreo, vincular, enviar SOS, pedir ubicación, crear geocerca.
