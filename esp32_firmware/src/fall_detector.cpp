#include "fall_detector.h"

#include <math.h>

#include "config.h"

static const float G = 9.80665f;

void FallDetector::reset() {
  _state = IDLE;
  _histHead = _histCount = 0;
  _winHead = _winCount = 0;
  _ffStart = _ffEnd = -1;
  _ffDur = 0;
}

void FallDetector::pushHist(const S& s) {
  _hist[_histHead] = s;
  _histHead = (_histHead + 1) % HIST;
  if (_histCount < HIST) _histCount++;
}

void FallDetector::pushWin(const S& s, uint32_t windowMs) {
  _win[_winHead] = s;
  _winHead = (_winHead + 1) % WIN;
  if (_winCount < WIN) _winCount++;
  // descartar muestras más antiguas que la ventana
  while (_winCount > 1) {
    int oldest = (_winHead - _winCount + WIN) % WIN;
    if (s.t - _win[oldest].t > windowMs) _winCount--; else break;
  }
}

void FallDetector::computePreOrientation(uint32_t impactMs) {
  // Promedio del vector entre 2.5 s y 1 s antes del impacto.
  float sx = 0, sy = 0, sz = 0;
  int n = 0;
  for (int i = 0; i < _histCount; i++) {
    const S& s = _hist[(_histHead - 1 - i + HIST) % HIST];
    uint32_t age = impactMs - s.t;
    if (age >= 1000 && age <= 2500) { sx += s.x; sy += s.y; sz += s.z; n++; }
  }
  if (n == 0 && _histCount > 0) {  // poco historial: la muestra más antigua
    const S& s = _hist[(_histHead - _histCount + HIST) % HIST];
    sx = s.x; sy = s.y; sz = s.z; n = 1;
  }
  if (n > 0) { _preX = sx / n; _preY = sy / n; _preZ = sz / n; }
}

float FallDetector::windowStd() const {
  if (_winCount < 2) return 0;
  float mean = 0;
  for (int i = 0; i < _winCount; i++) mean += _win[(_winHead - 1 - i + WIN) % WIN].m;
  mean /= _winCount;
  float acc = 0;
  for (int i = 0; i < _winCount; i++) {
    float d = _win[(_winHead - 1 - i + WIN) % WIN].m - mean;
    acc += d * d;
  }
  return sqrtf(acc / _winCount);
}

FallAnalysis FallDetector::evaluate(float std) const {
  float px = 0, py = 0, pz = 0;
  for (int i = 0; i < _winCount; i++) {
    const S& s = _win[(_winHead - 1 - i + WIN) % WIN];
    px += s.x; py += s.y; pz += s.z;
  }
  if (_winCount > 0) { px /= _winCount; py /= _winCount; pz /= _winCount; }
  float dot = _preX * px + _preY * py + _preZ * pz;
  float n = sqrtf(_preX * _preX + _preY * _preY + _preZ * _preZ) * sqrtf(px * px + py * py + pz * pz);
  float c = n > 0 ? dot / n : 1;
  if (c > 1) c = 1;
  if (c < -1) c = -1;
  FallAnalysis a;
  a.peakG = _peakG;
  a.freeFallMs = _ffDur;
  a.angleDeg = acosf(c) * 180.0f / PI;
  a.postStd = std;
  a.isFall = std <= STILL_MAX_STD && a.angleDeg >= MIN_ANGLE_DEG;
  return a;
}

bool FallDetector::addSample(uint32_t t, float x, float y, float z) {
  S s{t, x, y, z, sqrtf(x * x + y * y + z * z)};
  pushHist(s);
  float g = s.m / G;

  switch (_state) {
    case IDLE:
      // 1) caída libre
      if (g < FF_THRESHOLD_G) {
        if (_ffStart < 0) _ffStart = t;
      } else if (_ffStart >= 0) {
        uint32_t dur = t - (uint32_t)_ffStart;
        if (dur >= FF_MIN_MS) { _ffEnd = t; _ffDur = dur; }
        _ffStart = -1;
      }
      // 2) impacto precedido de caída libre
      if (g >= IMPACT_THRESHOLD_G && _ffEnd >= 0 && t - (uint32_t)_ffEnd <= FF_TO_IMPACT_MAX_MS) {
        _impactMs = t;
        _peakG = g;
        computePreOrientation(t);
        _phaseStart = t;
        _state = SETTLING;
      }
      break;
    case SETTLING:  // 3) ignorar rebotes
      if (g > _peakG) _peakG = g;
      if (t - _phaseStart >= SETTLE_MS) {
        _winCount = 0;
        _minStd = 1e9;
        _phaseStart = t;
        _state = CHECKING;
      }
      break;
    case CHECKING: {  // 4) buscar una ventana quieta + cambio de postura
      pushWin(s, STILL_WINDOW_MS);
      if (t - _phaseStart >= STILL_WINDOW_MS) {
        float std = windowStd();
        if (std < _minStd) _minStd = std;
        if (std <= STILL_MAX_STD) {
          _last = evaluate(std);
          _phaseStart = t;
          _state = _last.isFall ? COOLDOWN : IDLE;
          _ffEnd = -1;
          return true;
        }
        if (t - _phaseStart >= STILL_MAX_WAIT_MS) {
          _last = evaluate(_minStd);
          _last.isFall = false;
          _state = IDLE;
          _ffEnd = -1;
          return true;
        }
      }
      break;
    }
    case COOLDOWN:
      if (t - _phaseStart >= COOLDOWN_MS) _state = IDLE;
      break;
  }
  return false;
}
