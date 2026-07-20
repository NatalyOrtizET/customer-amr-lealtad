"""
Histograma de socios por año de antigüedad.
Estilo similar a histograma_periodo_meses.png
Uso:
    python histograma.py <archivo.csv> [--top 10] [--titulo "Mi titulo"]
"""

import sys
import argparse
import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.ticker as mticker


def generar_histograma(archivo_csv, top_n=10, titulo=None):
    df = pd.read_csv(archivo_csv)

    # Ordenar por año ascendente
    df = df.sort_values('ANIO_ANTIGUEDAD', ascending=True).reset_index(drop=True)

    anios = df['ANIO_ANTIGUEDAD'].values
    conteos = df['conteo'].values

    # Resaltar años del 2 al 10 (últimos 10 años de antigüedad)
    primeros_anios = set(range(2, 11))

    # Colores
    color_resaltado = '#C0392B'
    color_normal = '#2C3E50'
    colores = [color_resaltado if a in primeros_anios else color_normal for a in anios]

    fig, ax = plt.subplots(figsize=(16, 7))

    bars = ax.bar(range(len(anios)), conteos, color=colores, edgecolor='white', linewidth=0.5, width=0.85)

    # Etiquetas de valor sobre todas las barras
    for i, (bar, anio, conteo) in enumerate(zip(bars, anios, conteos)):
        color_texto = color_resaltado if anio in primeros_anios else color_normal
        ax.text(bar.get_x() + bar.get_width() / 2, bar.get_height(),
                f'{conteo:,.0f}', ha='center', va='bottom', fontsize=6,
                fontweight='bold', color=color_texto, rotation=90)

    # Eje X: años
    ax.set_xticks(range(len(anios)))
    ax.set_xticklabels(anios, rotation=0, fontsize=8)

    # Eje Y: formato con comas
    ax.yaxis.set_major_formatter(mticker.FuncFormatter(lambda x, _: f'{x:,.0f}'))

    ax.set_xlabel('Año de Antigüedad', fontsize=11, fontweight='bold')
    ax.set_ylabel('Conteo de Socios', fontsize=11, fontweight='bold')
    ax.set_title(titulo or 'Distribución de Socios por Año de Antigüedad', fontsize=13, fontweight='bold')

    # Grid horizontal sutil
    ax.yaxis.grid(True, alpha=0.3, linestyle='--')
    ax.set_axisbelow(True)

    # Leyenda
    from matplotlib.patches import Patch
    legend_elements = [
        Patch(facecolor=color_resaltado, label=f'Top {top_n} años (primeros)'),
        Patch(facecolor=color_normal, label='Resto')
    ]
    ax.legend(handles=legend_elements, loc='upper right', fontsize=9)

    # Limpiar bordes
    ax.spines['top'].set_visible(False)
    ax.spines['right'].set_visible(False)

    plt.tight_layout()

    # Exportar
    salida = archivo_csv.rsplit('.', 1)[0] + '.png'
    fig.savefig(salida, dpi=150, bbox_inches='tight')
    print(f"Histograma exportado: {salida}")
    plt.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Histograma de socios por año')
    parser.add_argument('archivo', help='Ruta al archivo CSV')
    parser.add_argument('--top', '-n', type=int, default=10, help='Cantidad de años a resaltar (default: 10)')
    parser.add_argument('--titulo', '-t', default=None, help='Título del histograma')

    args = parser.parse_args()
    generar_histograma(args.archivo, args.top, args.titulo)
