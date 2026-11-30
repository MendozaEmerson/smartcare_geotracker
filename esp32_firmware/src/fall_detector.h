// Detector de posibles caídas — port en C++ de
// mobile_app/lib/services/fall_detection/fall_detector.dart
// (misma máquina de estados y mismos umbrales).
#pragma once
#include <Arduino.h>

struct FallAnalysis {
  float peakG = 0;
  uint32_t freeFallMs = 0;
  float angleDeg = 0;
  float postStd = 0;
  bool isFall = false;
};

class FallDetector {
 public:
  enum State { IDLE, SETTLING, CHECKING, COOLDOWN };

  // Procesa una muestra (m/s², incluye gravedad). Devuelve true si terminó
  // un análisis; el resultado queda en last().
  bool addSample(uint32_t tMs, float x, float y, float z);
  const FallAnalysis& last() const { return _last; }
  State state() const { return _state; }
  void reset();

 private:
  static const int HIST = 160;   // ~3.2 s a 50 Hz
  static const int WIN = 100;    // ventana deslizante (hasta 2 s)
  struct S { uint32_t t; float x, y, z, m; };

  S _hist[HIST];
  int _histHead = 0, _histCount = 0;
  S _win[WIN];
  int _winHead = 0, _winCount = 0;

  State _state = IDLE;
  int64_t _ffStart = -1, _ffEnd = -1;
  uint32_t _ffDur = 0;
  uint32_t _impactMs = 0, _phaseStart = 0;
  float _peakG = 0, _minStd = 1e9;
  float _preX = 0, _preY = 0, _preZ = 0;
  FallAnalysis _last;

  void pushHist(const S& s);
  void pushWin(const S& s, uint32_t windowMs);
  void computePreOrientation(uint32_t impactMs);
  float windowStd() const;
  FallAnalysis evaluate(float std) const;
};
