# Manual de usuario — SmartCare & GeoTracker

## 1. Instalar en los dos teléfonos

Con cada teléfono conectado por USB (depuración USB activada):
```powershell
cd "D:\Proyecto Plataformas\smartcare_geotracker\mobile_app"
```
```powershell
flutter run
```
Repite con el segundo teléfono. (También puedes copiar el APK de `build\app\outputs\flutter-apk\app-debug.apk` al teléfono e instalarlo.)

## 2. Teléfono de la persona (nodo sensor)

1. **Bienvenida** → "Soy la persona que recibe apoyo".
2. **Perfil** → escribe el nombre (o correo y contraseña si Firebase está configurado).
3. **Consentimiento** → leer, marcar "Acepto" → continuar.
4. **Panel principal**:
   - Indicadores: MQTT (conexión), Internet, GPS.
   - Interruptor grande **Monitoreo** → actívalo y acepta el permiso de ubicación ("Mientras se usa la app") y el de notificaciones.
   - **Botón SOS** (rojo, abajo): mantenerlo pulsado 1 segundo.
   - **Vincular a un familiar** → aparece un código de 6 dígitos.
   - Icono 📡 (arriba) → **Diagnóstico del nodo**: datos del GPS y acelerómetro, detector, calibración, modo de prueba y grabación CSV.
5. Si se detecta una posible caída aparece la pantalla roja **"¿Estás bien?"** durante 15 s:
   - **Estoy bien** → no se avisa a nadie (se guarda como falsa alarma).
   - **Necesito ayuda ahora** o no responder → se envía la alerta con la ubicación.

## 3. Teléfono del familiar o cuidador

1. **Bienvenida** → "Soy familiar o cuidador" → nombre.
2. **Vincular dispositivo** → escribe el código que muestra el otro teléfono → **Enviar solicitud**.
3. En el teléfono de la persona aparece "*X quiere acompañarte*" → **Aceptar**.
4. Pestañas:
   - **Mapa**: posición, círculo de precisión y recorrido. **Ubicación actual** pide una posición nueva; **Seguimiento** la actualiza cada 3 s.
   - **Alertas**: historial (SOS, caídas, zonas). Toca una alerta para ver dónde ocurrió.
   - **Geocercas**: **Nueva zona** → mantén pulsado el mapa en el centro (p. ej. la casa) → ajusta el radio → Guardar. Si la persona sale, llega una alerta.
   - **Dispositivo**: en línea/sin conexión, GPS, monitoreo, **ping** y tiempos medidos (para las pruebas).
5. Cuando llega una alerta suena una sirena y aparece la pantalla roja con el mapa. **Atendido** apaga el sonido y avisa a la persona que vas en camino.

## 4. Demostración rápida en clase (10 minutos)

| Paso | Acción | Qué se ve |
|---|---|---|
| 1 | Ambos teléfonos abiertos, indicador "Conectado (MQTT)" | Conexión IoT real con el broker |
| 2 | Vincular con el código | Consentimiento explícito |
| 3 | Cuidador → **Ubicación actual** | Punto en el mapa; en Dispositivo, el tiempo de ida y vuelta |
| 4 | Persona → **SOS** | Sirena y pantalla roja en el cuidador en ~1 s |
| 5 | Persona → Diagnóstico → Modo de prueba → "Caída + quedar en el suelo" → dejar pasar 15 s | Alerta de caída marcada **[PRUEBA]** |
| 6 | Cuidador crea una geocerca pequeña lejos de la persona | Alerta "Salió de la zona segura" |
| 7 | Apagar los datos/Wi-Fi del teléfono de la persona | ~45 s después el cuidador ve "Sin conexión" (Last Will) |

## 5. Problemas frecuentes

| Problema | Solución |
|---|---|
| "Error de conexión" MQTT | Revisa Internet; en Configuración verifica host/puerto/TLS/usuario. Ambos teléfonos en el mismo broker |
| El código de vínculo "no responde" | Los dos teléfonos deben estar conectados al mismo broker y la app de la persona abierta |
| No llegan alertas con la pantalla apagada | Ajustes → Batería → SmartCare → Sin restricciones; permitir notificaciones |
| Ubicación imprecisa | Salir al exterior; la precisión se muestra con ± metros |
| La caída no se detecta | Ver "Último análisis" en Diagnóstico: indica el motivo (sin caída libre, impacto bajo, siguió en movimiento, postura) |
