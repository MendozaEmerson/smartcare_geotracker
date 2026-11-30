/// Parámetros (umbrales y ventanas de tiempo) del detector de caídas.
///
/// Los valores por defecto son un PUNTO DE PARTIDA inspirado en la literatura
/// de detectores por umbrales (p. ej. Bourke et al., 2007; Kangas et al., 2008:
/// ver documentation/technical_manual/04_nodo_sensor.md). NO están validados
/// clínicamente: deben calibrarse con las pruebas de la Fase 8.
class FallDetectionConfig {
  /// 1) CAÍDA LIBRE: |a| por debajo de este valor (en g) indica que el cuerpo
  /// está "flotando" un instante (en caída libre ideal |a| = 0 g).
  final double freeFallThresholdG;

  /// Duración mínima por debajo del umbral para contar como caída libre.
  final int minFreeFallMs;

  /// Si es true, solo se analiza un impacto si antes hubo caída libre.
  /// Reduce falsos positivos (golpes sobre la mesa, palmadas al bolsillo)
  /// pero puede perder caídas lentas (deslizarse de una silla).
  final bool requireFreeFall;

  /// Tiempo máximo entre el fin de la caída libre y el impacto.
  final int freeFallToImpactMaxMs;

  /// 2) IMPACTO: |a| por encima de este valor (en g) = golpe fuerte.
  /// Caminar llega a ~1.3–1.6 g; sentarse bruscamente ~1.5–2 g.
  final double impactThresholdG;

  /// 3) ASENTAMIENTO: tras el impacto el teléfono rebota; se ignora este
  /// intervalo antes de evaluar la quietud.
  final int settleMs;

  /// 4) VALIDACIÓN POSTERIOR AL IMPACTO: longitud de la VENTANA DESLIZANTE
  /// en la que se mide si quedó quieto. Se busca la primera ventana quieta
  /// dentro de [maxStillnessWaitMs]. Así una superficie blanda (cama,
  /// colchón) que rebota 1–2 s no anula la detección.
  final int stillnessWindowMs;

  /// Tiempo máximo (desde el fin del asentamiento) para encontrar una ventana
  /// quieta. Si la persona sigue moviéndose todo ese tiempo, se descarta.
  final int maxStillnessWaitMs;

  /// Desviación estándar máxima de |a| (m/s²) para considerar "quieto".
  final double stillnessMaxStd;

  /// Cambio mínimo de orientación (grados) entre antes y después de la caída.
  /// De pie → tumbado ≈ 60°–90°.
  final double minOrientationChangeDeg;

  /// Ventana (ms) ANTES del impacto usada para estimar la orientación previa.
  /// Se toma [preOrientationFromMs, preOrientationToMs] antes del impacto,
  /// para no mezclar la orientación previa con la propia caída.
  final int preOrientationFromMs;
  final int preOrientationToMs;

  /// Tiempo tras una detección durante el cual no se vuelve a detectar.
  final int cooldownMs;

  const FallDetectionConfig({
    this.freeFallThresholdG = 0.6,
    this.minFreeFallMs = 60,
    this.requireFreeFall = true,
    this.freeFallToImpactMaxMs = 1000,
    this.impactThresholdG = 2.5,
    this.settleMs = 1000,
    this.stillnessWindowMs = 1500,
    this.maxStillnessWaitMs = 4000,
    this.stillnessMaxStd = 1.2,
    this.minOrientationChangeDeg = 45,
    this.preOrientationFromMs = 2500,
    this.preOrientationToMs = 1000,
    this.cooldownMs = 10000,
  });

  FallDetectionConfig copyWith({
    double? freeFallThresholdG,
    int? minFreeFallMs,
    bool? requireFreeFall,
    double? impactThresholdG,
    double? stillnessMaxStd,
    double? minOrientationChangeDeg,
    int? maxStillnessWaitMs,
  }) =>
      FallDetectionConfig(
        freeFallThresholdG: freeFallThresholdG ?? this.freeFallThresholdG,
        minFreeFallMs: minFreeFallMs ?? this.minFreeFallMs,
        requireFreeFall: requireFreeFall ?? this.requireFreeFall,
        freeFallToImpactMaxMs: freeFallToImpactMaxMs,
        impactThresholdG: impactThresholdG ?? this.impactThresholdG,
        settleMs: settleMs,
        stillnessWindowMs: stillnessWindowMs,
        maxStillnessWaitMs: maxStillnessWaitMs ?? this.maxStillnessWaitMs,
        stillnessMaxStd: stillnessMaxStd ?? this.stillnessMaxStd,
        minOrientationChangeDeg:
            minOrientationChangeDeg ?? this.minOrientationChangeDeg,
        preOrientationFromMs: preOrientationFromMs,
        preOrientationToMs: preOrientationToMs,
        cooldownMs: cooldownMs,
      );

  Map<String, dynamic> toJson() => {
        'ff_g': freeFallThresholdG,
        'ff_min_ms': minFreeFallMs,
        'require_ff': requireFreeFall,
        'impact_g': impactThresholdG,
        'still_std': stillnessMaxStd,
        'min_angle': minOrientationChangeDeg,
        'still_win_ms': stillnessWindowMs,
        'still_wait_ms': maxStillnessWaitMs,
      };
}
