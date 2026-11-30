"""Genera las figuras del artículo IEEE de SmartCare & GeoTracker.

Uso (desde documentation/ieee_article/):
    python figures/make_figures.py

Requiere matplotlib. Lee los CSV de data/ producidos por
mobile_app/tool/export_simulation.dart (salida real del detector sobre
señales sintéticas). Escribe PDF (vectorial, para LaTeX) y PNG.
"""
import csv
import os

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Ellipse

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data")
plt.rcParams.update({"font.family": "serif", "font.size": 8})

IMPL = "#dbeafe"   # implementado
PLAN = "#f3f4f6"   # propuesto (fases futuras)
EDGE = "#1f2937"


def save(fig, name):
    for ext in ("pdf", "png"):
        fig.savefig(os.path.join(HERE, f"{name}.{ext}"), bbox_inches="tight", dpi=300)
    plt.close(fig)


def box(ax, x, y, w, h, text, planned=False, fs=7, bold=False):
    ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.02,rounding_size=0.08",
                                fc=PLAN if planned else IMPL, ec=EDGE, lw=0.8,
                                ls="--" if planned else "-"))
    ax.text(x + w / 2, y + h / 2, text, ha="center", va="center", fontsize=fs,
            weight="bold" if bold else "normal", wrap=True)


def arrow(ax, x1, y1, x2, y2, text="", dashed=False, both=False, fs=6):
    ax.annotate("", xy=(x2, y2), xytext=(x1, y1),
                arrowprops=dict(arrowstyle="<->" if both else "->", lw=0.8,
                                ls="--" if dashed else "-", color=EDGE))
    if text:
        ax.text((x1 + x2) / 2, (y1 + y2) / 2 + 0.12, text, ha="center", va="bottom", fontsize=fs)


# ---------------------------------------------------------------- Fig. 1
def fig_architecture():
    fig, ax = plt.subplots(figsize=(7.16, 3.4))
    ax.set_xlim(0, 14); ax.set_ylim(0, 6.2); ax.axis("off")

    # Nodo sensor (implementado)
    ax.add_patch(FancyBboxPatch((0.1, 0.3), 5.6, 5.6, boxstyle="round,pad=0.02", fc="white", ec=EDGE, lw=1))
    ax.text(2.9, 5.6, "Teléfono Android — nodo sensor (Flutter)", ha="center", fontsize=6.8, weight="bold")
    box(ax, 0.3, 4.3, 1.6, 0.8, "GNSS / Fused\nLocation\n(geolocator)", fs=5.6)
    box(ax, 2.1, 4.3, 1.6, 0.8, "Acelerómetro\n~50 Hz\n(sensors_plus)", fs=5.6)
    box(ax, 3.9, 4.3, 1.6, 0.8, "Botón SOS\n(pulsación 1 s)", fs=5.6)
    box(ax, 2.1, 3.0, 1.6, 0.8, "FallDetector\n(máquina de\nestados)", fs=5.6)
    box(ax, 0.3, 3.0, 1.6, 0.8, "FallSimulator\n(modo prueba)", fs=5.6)
    box(ax, 3.9, 3.0, 1.6, 0.8, "SensorRecorder\n(CSV)", fs=5.6)
    box(ax, 0.9, 1.7, 3.9, 0.8, "SensorNodeProvider — orquestación, cuenta\nregresiva de 15 s, registro de eventos", fs=5.6)
    box(ax, 0.3, 0.5, 2.5, 0.8, "LocalOnlyEventSink\n(sin transmisión)", fs=5.6)
    box(ax, 3.0, 0.5, 2.5, 0.8, "MqttEventSink\n(Fase 5)", planned=True, fs=5.6)
    arrow(ax, 2.9, 4.3, 2.9, 3.8)
    arrow(ax, 1.9, 3.4, 2.1, 3.4)
    arrow(ax, 2.9, 3.0, 2.9, 2.5)
    arrow(ax, 1.1, 4.3, 1.4, 2.5)
    arrow(ax, 4.7, 4.3, 4.4, 2.5)
    arrow(ax, 4.4, 2.5, 4.7, 3.0)
    arrow(ax, 1.9, 1.7, 1.55, 1.3)
    arrow(ax, 3.8, 1.7, 4.25, 1.3, dashed=True)

    # Nube (propuesta)
    ax.add_patch(FancyBboxPatch((6.3, 0.3), 3.5, 5.6, boxstyle="round,pad=0.02", fc="white", ec=EDGE, lw=1, ls="--"))
    ax.text(8.05, 5.6, "Nube (propuesta)", ha="center", fontsize=6.8, weight="bold")
    box(ax, 6.6, 3.9, 2.9, 1.2, "Broker MQTT\n(HiveMQ Cloud, TLS 8883)\npub/sub, QoS, Last Will", planned=True, fs=5.6)
    box(ax, 6.6, 2.2, 2.9, 1.1, "Firebase Authentication", planned=True, fs=5.6)
    box(ax, 6.6, 0.6, 2.9, 1.1, "Cloud Firestore\n(usuarios, geocercas,\nhistorial)", planned=True, fs=5.6)
    arrow(ax, 5.5, 0.9, 6.6, 4.4, "eventos /\ntelemetría", dashed=True, both=True)

    # Cuidador (propuesto)
    ax.add_patch(FancyBboxPatch((10.4, 0.3), 3.5, 5.6, boxstyle="round,pad=0.02", fc="white", ec=EDGE, lw=1, ls="--"))
    ax.text(12.15, 5.6, "App del cuidador (propuesta)", ha="center", fontsize=6.8, weight="bold")
    box(ax, 10.7, 3.9, 2.9, 1.2, "Alertas y\nnotificación sonora", planned=True, fs=5.6)
    box(ax, 10.7, 2.2, 2.9, 1.1, "Mapa OpenStreetMap\n(flutter_map)", planned=True, fs=5.6)
    box(ax, 10.7, 0.6, 2.9, 1.1, "Historial y geocercas", planned=True, fs=5.6)
    arrow(ax, 9.5, 4.5, 10.7, 4.5, "", dashed=True, both=True)
    arrow(ax, 9.5, 1.15, 10.7, 1.15, "", dashed=True, both=True)

    from matplotlib.patches import Rectangle
    ax.add_patch(Rectangle((0.2, -0.45), 0.4, 0.25, fc=IMPL, ec=EDGE, lw=0.6))
    ax.text(0.7, -0.33, "implementado y verificado por pruebas", va="center", fontsize=6.5)
    ax.add_patch(Rectangle((6.0, -0.45), 0.4, 0.25, fc=PLAN, ec=EDGE, lw=0.6, ls="--"))
    ax.text(6.5, -0.33, "propuesto / fases posteriores (no implementado)", va="center", fontsize=6.5)
    ax.set_ylim(-0.6, 6.2)
    save(fig, "fig1_arquitectura")


# ---------------------------------------------------------------- Fig. 2
def fig_algorithm():
    fig, ax = plt.subplots(figsize=(3.45, 4.6))
    ax.set_xlim(0, 7); ax.set_ylim(0, 10); ax.axis("off")
    W, H = 5.2, 0.95
    x = 0.8
    steps = [
        (8.7, "IDLE (vigilando)\nregistra caída libre si |a| < 0.6 g ≥ 60 ms"),
        (7.2, "¿|a| > 2.5 g y caída libre\nen los últimos 1000 ms?"),
        (5.7, "SETTLING: ignora rebotes 1000 ms\n(registra pico de impacto)"),
        (4.2, "CHECKING: ventana de 2000 ms\nσ(|a|) y orientación media"),
        (2.7, "¿σ < 1.2 m/s² y Δθ ≥ 45°?"),
        (1.2, "POSIBLE CAÍDA → cuenta regresiva 15 s\n→ alerta o cancelación; cooldown 10 s"),
    ]
    for y, t in steps:
        box(ax, x, y, W, H, t, fs=5.8)
    for (y1, _), (y2, _) in zip(steps, steps[1:]):
        arrow(ax, x + W / 2, y1, x + W / 2, y2 + H)
    ax.text(x + W / 2 + 0.1, 7.0, "sí", fontsize=6)
    ax.text(x + W / 2 + 0.1, 2.5, "sí", fontsize=6)
    # retornos
    ax.annotate("", xy=(x, 9.1), xytext=(x, 7.65),
                arrowprops=dict(arrowstyle="->", lw=0.8, connectionstyle="arc3,rad=-0.6"))
    ax.text(0.0, 8.3, "no", fontsize=6)
    ax.annotate("", xy=(x + W, 9.1), xytext=(x + W, 3.15),
                arrowprops=dict(arrowstyle="->", lw=0.8, connectionstyle="arc3,rad=0.35"))
    ax.text(x + W + 0.25, 6.0, "no:\ndescartado\n(Candidate\nRejected)", fontsize=5.8)
    save(fig, "fig2_algoritmo")


# ---------------------------------------------------------------- Fig. 3
def read_signal(name):
    t, m = [], []
    with open(os.path.join(DATA, f"sim_{name}.csv"), newline="") as f:
        for row in csv.DictReader(f):
            t.append(float(row["t_ms"]) / 1000.0)
            m.append(float(row["mag"]) / 9.80665)
    return t, m


def fig_signals():
    names = [("walking", "Caminar"), ("jump", "Saltar"),
             ("fallAndLieStill", "Caída + quedar en el suelo"), ("fallThenGetUp", "Caída + levantarse")]
    fig, axes = plt.subplots(4, 1, figsize=(3.45, 4.4), sharex=True)
    for ax, (n, label) in zip(axes, names):
        t, m = read_signal(n)
        ax.plot(t, m, lw=0.8, color="#1d4ed8")
        ax.axhline(2.5, color="#b91c1c", lw=0.7, ls="--")
        ax.axhline(0.6, color="#c2410c", lw=0.7, ls=":")
        ax.set_ylim(0, 4.8); ax.set_ylabel("|a| (g)", fontsize=6.5)
        ax.set_title(label, fontsize=7, pad=2)
        ax.tick_params(labelsize=6)
        ax.grid(alpha=0.3, lw=0.4)
    axes[-1].set_xlabel("tiempo (s)", fontsize=7)
    axes[0].text(0.1, 2.65, "umbral impacto 2.5 g", fontsize=5.5, color="#b91c1c")
    axes[0].text(0.1, 0.12, "umbral caída libre 0.6 g", fontsize=5.5, color="#c2410c")
    fig.tight_layout(h_pad=0.4)
    save(fig, "fig3_senales_sinteticas")


# ---------------------------------------------------------------- Fig. 4
def fig_sequence():
    fig, ax = plt.subplots(figsize=(3.45, 3.3))
    ax.set_xlim(-0.1, 10.1); ax.set_ylim(0, 10); ax.axis("off")
    lanes = [(0.9, "Persona"), (2.9, "SosButton"), (5.0, "SensorNode\nProvider"), (7.1, "Location\nService"), (9.1, "LocalOnly\nEventSink")]
    for x, n in lanes:
        box(ax, x - 0.85, 9.0, 1.7, 0.85, n, fs=5.4)
        ax.plot([x, x], [0.4, 9.0], color="gray", lw=0.6, ls=":")
    msgs = [
        (0.9, 2.9, 8.2, "mantiene pulsado 1 s"),
        (2.9, 5.0, 7.3, "onActivated()"),
        (5.0, 5.0, 6.6, "vibración háptica"),
        (5.0, 7.1, 5.6, "getCurrent(8 s)"),
        (7.1, 5.0, 4.8, "GeoFix o error"),
        (5.0, 7.1, 4.0, "getLastKnown() si falla"),
        (5.0, 5.0, 3.3, "crea NodeEvent(sos)"),
        (5.0, 9.1, 2.2, "publish(evento): solo log"),
        (5.0, 0.9, 1.2, "SnackBar: SOS generado"),
    ]
    for x1, x2, y, t in msgs:
        if x1 == x2:
            ax.plot([x1, x1 + 0.35, x1 + 0.35], [y, y, y - 0.35], color=EDGE, lw=0.7)
            ax.annotate("", xy=(x1, y - 0.35), xytext=(x1 + 0.35, y - 0.35),
                        arrowprops=dict(arrowstyle="->", lw=0.7, color=EDGE))
            ax.text(x1 + 0.45, y - 0.17, t, fontsize=5.4, va="center")
        else:
            arrow(ax, x1, y, x2, y)
            ax.text((x1 + x2) / 2, y + 0.1, t, ha="center", fontsize=5.4)
    save(fig, "fig4_secuencia_sos")


# ---------------------------------------------------------------- Fig. 5
def fig_use_cases():
    fig, ax = plt.subplots(figsize=(3.45, 3.6))
    ax.set_xlim(0, 10); ax.set_ylim(0, 11); ax.axis("off")
    ax.add_patch(FancyBboxPatch((2.4, 0.2), 5.2, 10.5, boxstyle="round,pad=0.02", fc="white", ec=EDGE, lw=0.8))
    ax.text(5.0, 10.35, "SmartCare & GeoTracker", ha="center", fontsize=7, weight="bold")
    left = [("Activar/desactivar\nmonitoreo", False), ("Enviar SOS", False),
            ("Cancelar falsa\nalarma", False), ("Detectar posible\ncaída (sistema)", False),
            ("Consentir y vincular\ncuidador", True)]
    right = [("Ver ubicación\nen mapa", True), ("Solicitar ubicación\nactual", True),
             ("Recibir alertas", True), ("Consultar historial", True), ("Configurar\ngeocercas", True)]
    def uc(y, t, planned, actor_x):
        ax.add_patch(Ellipse((5.0, y), 4.4, 0.85, fc=PLAN if planned else IMPL, ec=EDGE, lw=0.7,
                             ls="--" if planned else "-"))
        ax.text(5.0, y, t, ha="center", va="center", fontsize=5.6)
        ax.plot([actor_x, 2.8 if actor_x < 5 else 7.2], [5.3, y], color=EDGE, lw=0.4)
    ys = [9.5 - i * 0.98 for i in range(10)]
    for (t, p), y in zip(left, ys[:5]):
        uc(y, t, p, 1.3)
    for (t, p), y in zip(right, ys[5:]):
        uc(y, t, p, 8.7)
    for x, n in [(1.0, "Persona\nmonitoreada"), (9.0, "Cuidador")]:
        ax.add_patch(plt.Circle((x, 6.1), 0.3, fc="white", ec=EDGE, lw=0.8))
        ax.plot([x, x], [5.8, 4.9], color=EDGE, lw=0.8)
        ax.plot([x - 0.4, x + 0.4], [5.5, 5.5], color=EDGE, lw=0.8)
        ax.plot([x, x - 0.35], [4.9, 4.3], color=EDGE, lw=0.8)
        ax.plot([x, x + 0.35], [4.9, 4.3], color=EDGE, lw=0.8)
        ax.text(x, 3.7, n, ha="center", fontsize=6)
    save(fig, "fig5_casos_de_uso")


if __name__ == "__main__":
    fig_architecture()
    fig_algorithm()
    fig_signals()
    fig_sequence()
    fig_use_cases()
    print("Figuras generadas en", HERE)
