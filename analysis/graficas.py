"""Gráficas del informe a partir de los datos de SLURM y de los logs.

Uso (desde la carpeta del proyecto):  python3 analysis/graficas.py
1. Guarda en analysis/tareas.csv los tiempos de cada tarea según sacct
   (solo la primera vez: así las gráficas se pueden rehacer aunque sacct
   ya no conserve esos trabajos).
2. Dibuja tres figuras PNG en analysis/.
"""
import csv
import os
import re
import subprocess
from datetime import datetime

import matplotlib
matplotlib.use("Agg")  # Dibujar en ficheros, sin pantalla
import matplotlib.pyplot as plt
from matplotlib.patches import Patch

TAREAS = "analysis/tareas.csv"
COLOR = {"VALIDO": "#0aac23", "INVALIDO": "#f18a59", "FALLIDO": "#dc3c3d"}
TEXTO, TEXTO_2, BARRA = "#191919", "#666666", "#257de0"
plt.rcParams.update({"font.size": 10, "axes.edgecolor": "#cccccc",
                     "axes.labelcolor": TEXTO_2, "xtick.color": TEXTO_2,
                     "ytick.color": TEXTO_2, "axes.spines.top": False,
                     "axes.spines.right": False})


def leer_csv(ruta):
    with open(ruta, newline="") as f:
        return list(csv.DictReader(f))


def segundos(fecha):
    return datetime.fromisoformat(fecha).timestamp()


def estado_desde_log(trabajo, tarea):
    """Caso y resultado de un intento, leídos de su log."""
    with open(f"logs/campana_{trabajo}_{tarea}.out") as f:
        texto = f.read()
    caso = re.search(r"Caso: (\S+)", texto).group(1)
    codigo = re.search(r"Código de salida: (\d+)", texto)
    if codigo is None or codigo.group(1) != "0":
        return caso, "FALLIDO"
    if "STATUS=OK" not in texto:
        return caso, "INVALIDO"
    return caso, "VALIDO"


def exportar_tareas():
    """Lee sacct y los logs de las campañas que se dibujan y lo guarda en CSV."""
    campanas = {f"exp_{e}_1": [] for e in "ABC"}
    for fila in leer_csv("analysis/experimentos.csv"):
        if fila["repeticion"] == "1":
            campanas[f"exp_{fila['estrategia']}_1"].append(fila["trabajo"])
    with open("logs/workflow_final.log") as f:
        campanas["final"] = re.findall(r"Submitted batch job (\d+)", f.read())

    filas = []
    for campana, trabajos in campanas.items():
        for fase, trabajo in enumerate(trabajos):
            salida = subprocess.run(
                ["sacct", "-X", "-n", "-P", "-j", trabajo,
                 "--format=JobID,Submit,Start,End,CPUTimeRAW"],
                capture_output=True, text=True, check=True).stdout
            for linea in salida.split():
                jobid, envio, inicio, fin, cpu = linea.split("|")
                tarea = jobid.split("_")[1]
                caso, estado = estado_desde_log(trabajo, tarea)
                filas.append({"campana": campana, "fase": fase,
                              "trabajo": trabajo, "tarea": tarea,
                              "caso": caso, "estado": estado,
                              "envio": envio, "inicio": inicio, "fin": fin,
                              "cpu_reservada_s": cpu})
    with open(TAREAS, "w", newline="") as f:
        escritor = csv.DictWriter(f, fieldnames=filas[0].keys())
        escritor.writeheader()
        escritor.writerows(filas)


def figura_comparacion():
    """Figura 1: tiempo medio y CPU reservada de A, B y C (dos paneles)."""
    datos = leer_csv("analysis/experimentos.csv")
    nombres = {"A": "A\norden original\n10 × 1 CPU",
               "B": "B\nlargos primero\n10 × 1 CPU",
               "C": "C\nlargos primero\n5 × 2 CPU"}
    fig, paneles = plt.subplots(1, 2, figsize=(9, 3.6))
    for panel, (columna, titulo) in zip(paneles, [
            ("tiempo_s", "Tiempo total de la campaña (s)"),
            ("cpu_reservada_s", "CPU reservada (CPU·s)")]):
        medias = []
        for e in "ABC":
            valores = [int(d[columna]) for d in datos if d["estrategia"] == e]
            medias.append(sum(valores) / len(valores))
            # Cada repetición como punto, para ver la dispersión
            panel.scatter([nombres[e]] * len(valores), valores, s=12,
                          color=TEXTO, zorder=3)
        barras = panel.bar([nombres[e] for e in "ABC"], medias, width=0.5,
                           color=BARRA)
        panel.bar_label(barras, labels=[f"{m:.0f}" for m in medias],
                        padding=3, color=TEXTO)
        panel.set_title(titulo, loc="left", color=TEXTO)
        panel.set_ylim(0, max(medias) * 1.18)
        panel.grid(axis="y", color="#eeeeee")
        panel.set_axisbelow(True)
    fig.text(0.01, 0.01, "Barras: media de 3 repeticiones. Puntos: cada "
             "repetición. Primera pasada, 30 casos, máximo 10 CPU a la vez.",
             color=TEXTO_2, fontsize=8)
    fig.tight_layout(rect=(0, 0.04, 1, 1))
    fig.savefig("analysis/fig1_comparacion_ABC.png", dpi=150)


def dibujar_tareas(panel, tareas, origen):
    """Una barra horizontal por intento, coloreada según su resultado."""
    tareas = sorted(tareas, key=lambda t: (segundos(t["inicio"]), int(t["tarea"])))
    for fila, t in enumerate(tareas):
        inicio = segundos(t["inicio"]) - origen
        duracion = max(segundos(t["fin"]) - segundos(t["inicio"]), 0.5)
        panel.barh(fila, duracion, left=inicio, height=0.75,
                   color=COLOR[t["estado"]])
        if t["caso"] == "case_0024":
            panel.text(inicio + duracion + 1, fila, "case_0024",
                       va="center", fontsize=8, color=TEXTO)
    panel.set_ylim(len(tareas), -1)
    panel.set_yticks([])
    panel.grid(axis="x", color="#eeeeee")
    panel.set_axisbelow(True)


def leyenda(fig):
    nombres = {"VALIDO": "Válido", "INVALIDO": "Inválido", "FALLIDO": "Fallido"}
    fig.legend(handles=[Patch(color=COLOR[e], label=nombres[e])
                        for e in ("VALIDO", "INVALIDO", "FALLIDO")],
               loc="upper right", ncol=3, frameon=False)


def figura_cronogramas(tareas):
    """Figura 2: cronograma de la primera repetición de A, B y C."""
    fig, paneles = plt.subplots(3, 1, figsize=(9, 8), sharex=True)
    titulos = {"A": "A: orden original, 10 × 1 CPU",
               "B": "B: largos primero, 10 × 1 CPU",
               "C": "C: largos primero, 5 × 2 CPU"}
    for panel, e in zip(paneles, "ABC"):
        propias = [t for t in tareas if t["campana"] == f"exp_{e}_1"]
        origen = min(segundos(t["envio"]) for t in propias)
        fin = max(segundos(t["fin"]) for t in propias) - origen
        dibujar_tareas(panel, propias, origen)
        panel.axvline(fin, color=TEXTO_2, linewidth=1, linestyle="--")
        panel.set_title(f"{titulos[e]}  (fin: {fin:.0f} s)", loc="left",
                        color=TEXTO)
        panel.set_ylabel("tareas")
    paneles[-1].set_xlabel("segundos desde el envío")
    leyenda(fig)
    fig.tight_layout(rect=(0, 0, 1, 0.96))
    fig.savefig("analysis/fig2_cronograma_ABC.png", dpi=150)


def figura_final(tareas):
    """Figura 3: campaña final con sus dos rondas de reintento."""
    propias = [t for t in tareas if t["campana"] == "final"]
    origen = min(segundos(t["envio"]) for t in propias)
    fig, panel = plt.subplots(figsize=(9, 6))
    dibujar_tareas(panel, propias, origen)
    nombres = ["Primera pasada", "Reintento 1", "Reintento 2"]
    for fase in sorted({int(t["fase"]) for t in propias}):
        envio = min(segundos(t["envio"]) for t in propias
                    if int(t["fase"]) == fase) - origen
        panel.axvline(envio, color=TEXTO_2, linewidth=1, linestyle="--")
        panel.text(envio + 1, -1.6, nombres[fase], fontsize=8, color=TEXTO_2)
    panel.set_xlabel("segundos desde el primer envío")
    panel.set_ylabel("intentos (43)")
    panel.set_title("Campaña final (estrategia C): 24 válidos, 6 a revisar",
                    loc="left", color=TEXTO, pad=18)
    leyenda(fig)
    fig.tight_layout(rect=(0, 0, 1, 0.95))
    fig.savefig("analysis/fig3_campana_final.png", dpi=150)


if __name__ == "__main__":
    if not os.path.exists(TAREAS):
        exportar_tareas()
    tareas = leer_csv(TAREAS)
    figura_comparacion()
    figura_cronogramas(tareas)
    figura_final(tareas)
    print("Figuras guardadas en analysis/")
