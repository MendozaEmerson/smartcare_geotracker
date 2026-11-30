# Protocolo de pruebas — Nodo sensor (Fase 4)

> **Los campos "Resultado obtenido" y "Estado" están vacíos a propósito.** Se completan al ejecutar cada prueba. No registrar valores que no se hayan medido.
> Las pruebas de comunicación, geocercas y usabilidad completas se agregan en la Fase 8.

**Datos de la sesión de prueba**

| Campo | Valor |
|---|---|
| Fecha | |
| Responsable | |
| Teléfono (marca, modelo, versión de Android) | |
| Versión de la app (commit) | |
| Lugar / condiciones (interior, exterior, cielo abierto) | |

---

## A. Pruebas automáticas (PC)

| ID | Caso | Procedimiento | Resultado esperado | Resultado obtenido | Estado |
|---|---|---|---|---|---|
| PA-01 | Suite unitaria | `flutter test` en `mobile_app` | `All tests passed!` | 18/18 aprobadas (23/11/2026, PC del desarrollador) | Aprobado |

## B. Captura GPS

| ID | Caso | Procedimiento | Resultado esperado | Resultado obtenido | Estado |
|---|---|---|---|---|---|
| GPS-01 | Permiso por primera vez | Instalar la app, activar monitoreo | Aparece el diálogo de Android; al aceptar el chip dice "Permiso concedido" | | |
| GPS-02 | Permiso denegado | Rechazar el diálogo | Chip naranja "Permiso denegado"; al tocarlo se vuelve a pedir | | |
| GPS-03 | GPS apagado | Apagar la ubicación desde el panel rápido | Chip rojo "GPS apagado" en < 3 s; al tocar abre ajustes | | |
| GPS-04 | Primer fix exterior | Cielo abierto, pulsar "Obtener ubicación ahora", cronometrar | Coordenadas con precisión ≤ 15 m | Tiempo: ___ s · Precisión: ___ m | |
| GPS-05 | Fix en interior | Repetir dentro de un aula | Coordenadas con precisión mayor (documentar) | Tiempo: ___ s · Precisión: ___ m | |
| GPS-06 | Actualización periódica | Monitoreo ON, caminar 3 min | La hora del fix se actualiza ~cada 10 s | | |

### B.1 Tabla de precisión GPS (exactitud frente a un punto de referencia)

Elegir un punto con coordenadas conocidas (p. ej. medidas en Google Maps con zoom máximo o con un GPS de referencia). Tomar 10 lecturas.

Punto de referencia: lat ________ lng ________ · Lugar: ____________

| # | Latitud | Longitud | Precisión reportada (m) | Error real (m)* |
|---|---|---|---|---|
| 1 | | | | |
| 2 | | | | |
| 3 | | | | |
| 4 | | | | |
| 5 | | | | |
| 6 | | | | |
| 7 | | | | |
| 8 | | | | |
| 9 | | | | |
| 10 | | | | |
| **Media** | | | | |

\*Error real = distancia Haversine entre la lectura y el punto de referencia (se puede calcular en https://www.movable-type.co.uk/scripts/latlong.html).

## C. Acelerómetro

| ID | Caso | Procedimiento | Resultado esperado | Resultado obtenido | Estado |
|---|---|---|---|---|---|
| ACC-01 | Reposo | Teléfono sobre la mesa, pantalla arriba | Z ≈ 9.8; \|a\| ≈ 1.00 g | | |
| ACC-02 | Vertical | Teléfono de pie | Y ≈ 9.8 | | |
| ACC-03 | Frecuencia | Monitoreo ON, leer chip Hz durante 30 s | ≥ 40 Hz | ___ Hz | |
| ACC-04 | Caminar | Caminar 30 s con el teléfono en el bolsillo | \|a\| máx. < 2.5 g; sin impactos analizados | Máx.: ___ g | |

## D. Detección de posibles caídas

### D.1 Modo de prueba (simulación)

| ID | Escenario | Resultado esperado | Resultado obtenido | Estado |
|---|---|---|---|---|
| SIM-01 | De pie, quieto | Sin eventos | | |
| SIM-02 | Caminar | Sin eventos | | |
| SIM-03 | Sentarse bruscamente | Sin eventos | | |
| SIM-04 | Saltar | "Impacto descartado (hubo movimiento)" | | |
| SIM-05 | Caída + quedar en el suelo | Pantalla "¿Estás bien?"; sin respuesta → "ALERTA DE CAÍDA [SIMULADO]" | | |
| SIM-06 | Caída + levantarse | "Impacto descartado" | | |
| SIM-07 | Teléfono cae a la mesa | Posible caída (falso positivo conocido) | | |
| SIM-08 | Cancelar | En SIM-05 pulsar "Estoy bien" | "Falsa alarma (cancelada)", sin alerta | | |

### D.2 Actividades reales controladas

⚠ **Seguridad:** caídas solo de estudiantes voluntarios, sobre colchón grueso, desde posición de rodillas o de pie con supervisión. Nunca con adultos mayores. Teléfono en el bolsillo delantero del pantalón.

Repeticiones sugeridas: 10 por actividad. Grabar CSV de cada repetición con la etiqueta correspondiente.

| Actividad | Repeticiones | Detecciones (posible caída) | Esperado |
|---|---|---|---|
| Caminar 1 min | | | 0 |
| Sentarse bruscamente en silla | | | 0 |
| Acostarse en la cama | | | 0 |
| Subir/bajar escaleras | | | 0 |
| Saltar | | | 0 |
| Dejar caer el teléfono en la cama | | | (registrar) |
| Caída hacia adelante sobre colchón y quedarse quieto 5 s | | | todas |
| Caída hacia atrás sobre colchón y quedarse quieto 5 s | | | todas |
| Caída lateral sobre colchón y quedarse quieto 5 s | | | todas |

**Métricas** (calcular al terminar):
- VP = caídas detectadas · FN = caídas no detectadas · FP = actividades normales detectadas · VN = actividades normales no detectadas.
- **Sensibilidad** = VP / (VP + FN) = ______
- **Especificidad** = VN / (VN + FP) = ______

## E. Botón SOS (local, Fase 4)

| ID | Caso | Procedimiento | Resultado esperado | Resultado obtenido | Estado |
|---|---|---|---|---|---|
| SOS-01 | Toque corto | Tocar y soltar enseguida | Mensaje "Mantén pulsado…"; no se genera SOS | | |
| SOS-02 | Pulsación de 1 s | Mantener pulsado | Vibración, evento "ALERTA SOS" con ubicación | Tiempo hasta evento: ___ s | |
| SOS-03 | SOS sin permiso de ubicación | Revocar permiso y pulsar SOS | Evento SOS "SIN ubicación" (no se bloquea) | | |
