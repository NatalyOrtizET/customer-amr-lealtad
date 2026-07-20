import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
from matplotlib.patches import FancyBboxPatch
import numpy as np

# Colores
COLORS = {'ACT':'#4caf50','MRG':'#ff9800','CAN':'#f44336','INV':'#9c27b0','DCD':'#607d8b','PND':'#00bcd4','INA':'#795548'}
LABELS = {'ACT':'Activos','MRG':'Merge','CAN':'Cancelados','INV':'Invalidos','DCD':'Decesos','PND':'Pendientes','INA':'Inactivos'}
STATUSES = ['ACT','MRG','CAN','INV','DCD','PND','INA']
BG = '#1a1a2e'
CARD = '#16213e'
CYAN = '#00d4ff'

def parse_csv_cris(filepath):
    data = {}
    with open(filepath, 'r') as f:
        next(f)
        for line in f:
            parts = line.strip().split(',')
            if len(parts) == 3:
                conteo, anio, status = int(parts[0]), int(parts[1]), parts[2]
                if anio not in data:
                    data[anio] = {}
                data[anio][status] = data[anio].get(status, 0) + conteo
    return data

def gen_pdf(data, title, subtitle, output_path, insights):
    totals = {s:0 for s in STATUSES}
    for anio, vals in data.items():
        for s in STATUSES:
            totals[s] += vals.get(s, 0)
    grand_total = sum(totals.values())
    
    years_sorted = sorted(data.keys())
    years_filtered = [y for y in years_sorted if sum(data[y].values()) > 1000]
    
    with PdfPages(output_path) as pdf:
        # ===== PAGINA 1: Portada + KPIs + Dona =====
        fig = plt.figure(figsize=(11, 8.5))
        fig.patch.set_facecolor(BG)
        
        # Titulo
        fig.text(0.5, 0.94, title, ha='center', fontsize=18, color=CYAN, fontweight='bold')
        fig.text(0.5, 0.90, subtitle, ha='center', fontsize=9, color='#aaa')
        
        # KPIs como boxes
        kpi_data = [('TOTAL', grand_total, CYAN)]
        for s in STATUSES:
            if totals[s] > 0:
                kpi_data.append((LABELS[s], totals[s], COLORS[s]))
        
        n_kpis = len(kpi_data)
        kpi_width = 0.85 / n_kpis
        for i, (label, val, color) in enumerate(kpi_data):
            x = 0.07 + i * kpi_width
            ax_kpi = fig.add_axes([x, 0.74, kpi_width * 0.9, 0.12])
            ax_kpi.set_facecolor(CARD)
            ax_kpi.axis('off')
            for spine in ax_kpi.spines.values():
                spine.set_edgecolor('#0f3460')
                spine.set_visible(True)
            pct = f"({val/grand_total*100:.1f}%)" if label != 'TOTAL' else ''
            ax_kpi.text(0.5, 0.65, f"{val:,.0f}", ha='center', va='center', fontsize=9, color=color, fontweight='bold', transform=ax_kpi.transAxes)
            ax_kpi.text(0.5, 0.2, f"{label} {pct}", ha='center', va='center', fontsize=6.5, color='#aaa', transform=ax_kpi.transAxes)
        
        # Dona
        ax_pie = fig.add_axes([0.25, 0.08, 0.5, 0.6])
        ax_pie.set_facecolor(BG)
        vals_pie = [totals[s] for s in STATUSES if totals[s] > 0]
        labels_pie = [LABELS[s] for s in STATUSES if totals[s] > 0]
        colors_pie = [COLORS[s] for s in STATUSES if totals[s] > 0]
        wedges, texts, autotexts = ax_pie.pie(vals_pie, labels=labels_pie, colors=colors_pie,
                                               autopct='%1.1f%%', pctdistance=0.78, startangle=90,
                                               wedgeprops=dict(width=0.4, edgecolor=BG))
        for t in texts: t.set_color('#eee'); t.set_fontsize(9)
        for t in autotexts: t.set_color('#fff'); t.set_fontsize(7)
        ax_pie.set_title('Distribucion General por Estatus', color=CYAN, fontsize=11, pad=10)
        
        pdf.savefig(fig, facecolor=BG)
        plt.close()
        
        # ===== PAGINA 2: Top 10 + Barras Stacked =====
        fig, (ax_top, ax_stack) = plt.subplots(2, 1, figsize=(11, 8.5), gridspec_kw={'height_ratios':[1,1.3]})
        fig.patch.set_facecolor(BG)
        fig.subplots_adjust(hspace=0.35, top=0.93, bottom=0.08)
        
        # Top 10
        ax_top.set_facecolor(CARD)
        year_totals = {y: sum(data[y].values()) for y in data}
        top10 = sorted(year_totals.items(), key=lambda x: x[1], reverse=True)[:10]
        top10.reverse()
        bars = ax_top.barh(range(10), [t[1] for t in top10], color=CYAN, alpha=0.7, edgecolor=CYAN)
        ax_top.set_yticks(range(10))
        ax_top.set_yticklabels([f"Anio {t[0]}" for t in top10], fontsize=8, color='#eee')
        ax_top.set_title('Top 10 Anios de Enrolamiento (Mayor Volumen)', color=CYAN, fontsize=11)
        ax_top.tick_params(colors='#aaa')
        for i, (y, v) in enumerate(top10):
            ax_top.text(v + grand_total*0.005, i, f"{v:,.0f}", va='center', fontsize=7, color='#eee')
        ax_top.spines['top'].set_visible(False); ax_top.spines['right'].set_visible(False)
        ax_top.spines['bottom'].set_color('#0f3460'); ax_top.spines['left'].set_color('#0f3460')
        
        # Stacked bars
        ax_stack.set_facecolor(CARD)
        bottom = np.zeros(len(years_filtered))
        for s in STATUSES:
            if totals[s] > 0:
                vals = [data[y].get(s, 0) for y in years_filtered]
                ax_stack.bar(range(len(years_filtered)), vals, bottom=bottom, label=LABELS[s], color=COLORS[s], width=0.8)
                bottom += np.array(vals)
        ax_stack.set_xticks(range(len(years_filtered)))
        ax_stack.set_xticklabels([str(y) for y in years_filtered], fontsize=6.5, color='#aaa', rotation=45)
        ax_stack.set_title('Socios por Anio de Enrolamiento y Estatus', color=CYAN, fontsize=11)
        ax_stack.legend(loc='upper right', fontsize=7, facecolor=CARD, labelcolor='#eee', framealpha=0.9)
        ax_stack.tick_params(colors='#aaa')
        ax_stack.spines['top'].set_visible(False); ax_stack.spines['right'].set_visible(False)
        ax_stack.spines['bottom'].set_color('#0f3460'); ax_stack.spines['left'].set_color('#0f3460')
        
        pdf.savefig(fig, facecolor=BG)
        plt.close()
        
        # ===== PAGINA 3: Lineas ACT vs CAN + MRG vs INV =====
        fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(11, 8.5))
        fig.patch.set_facecolor(BG)
        fig.subplots_adjust(hspace=0.35, top=0.93, bottom=0.08)
        
        ax1.set_facecolor(CARD)
        act_vals = [data[y].get('ACT', 0) for y in years_filtered]
        can_vals = [data[y].get('CAN', 0) for y in years_filtered]
        ax1.fill_between(range(len(years_filtered)), act_vals, alpha=0.2, color=COLORS['ACT'])
        ax1.plot(range(len(years_filtered)), act_vals, color=COLORS['ACT'], label='ACT', linewidth=2, marker='o', markersize=3)
        ax1.fill_between(range(len(years_filtered)), can_vals, alpha=0.2, color=COLORS['CAN'])
        ax1.plot(range(len(years_filtered)), can_vals, color=COLORS['CAN'], label='CAN (Irrecuperables)', linewidth=2, marker='o', markersize=3)
        ax1.set_xticks(range(len(years_filtered)))
        ax1.set_xticklabels([str(y) for y in years_filtered], fontsize=6.5, color='#aaa', rotation=45)
        ax1.set_title('ACT vs CAN por Anio de Enrolamiento', color=CYAN, fontsize=11)
        ax1.legend(facecolor=CARD, labelcolor='#eee', fontsize=8)
        ax1.tick_params(colors='#aaa')
        ax1.spines['top'].set_visible(False); ax1.spines['right'].set_visible(False)
        ax1.spines['bottom'].set_color('#0f3460'); ax1.spines['left'].set_color('#0f3460')
        ax1.yaxis.set_major_formatter(plt.FuncFormatter(lambda x, _: f'{x/1000:.0f}K'))
        
        ax2.set_facecolor(CARD)
        mrg_vals = [data[y].get('MRG', 0) for y in years_filtered]
        inv_vals = [data[y].get('INV', 0) for y in years_filtered]
        ax2.plot(range(len(years_filtered)), mrg_vals, color=COLORS['MRG'], label='MRG', linewidth=2, marker='s', markersize=3)
        ax2.plot(range(len(years_filtered)), inv_vals, color=COLORS['INV'], label='INV', linewidth=2, marker='^', markersize=3)
        ax2.set_xticks(range(len(years_filtered)))
        ax2.set_xticklabels([str(y) for y in years_filtered], fontsize=6.5, color='#aaa', rotation=45)
        ax2.set_title('MRG + INV por Anio de Enrolamiento', color=CYAN, fontsize=11)
        ax2.legend(facecolor=CARD, labelcolor='#eee', fontsize=8)
        ax2.tick_params(colors='#aaa')
        ax2.spines['top'].set_visible(False); ax2.spines['right'].set_visible(False)
        ax2.spines['bottom'].set_color('#0f3460'); ax2.spines['left'].set_color('#0f3460')
        
        pdf.savefig(fig, facecolor=BG)
        plt.close()
        
        # ===== PAGINA 4: Insights =====
        fig = plt.figure(figsize=(11, 8.5))
        fig.patch.set_facecolor(BG)
        fig.text(0.5, 0.93, 'Insights Comerciales', ha='center', fontsize=16, color=CYAN, fontweight='bold')
        
        n_insights = len(insights)
        card_height = 0.12
        start_y = 0.78
        
        for i, insight in enumerate(insights):
            color = COLORS.get('ACT') if insight['type']=='success' else (COLORS.get('CAN') if insight['type']=='warning' else COLORS.get('MRG'))
            y = start_y - i * (card_height + 0.02)
            
            ax_ins = fig.add_axes([0.05, y, 0.9, card_height])
            ax_ins.set_facecolor(CARD)
            ax_ins.axis('off')
            for spine in ax_ins.spines.values():
                spine.set_visible(True)
                spine.set_edgecolor('#0f3460')
            # Barra lateral de color
            ax_ins.axvline(x=0, color=color, linewidth=6, solid_capstyle='butt')
            ax_ins.text(0.02, 0.72, insight['title'], fontsize=10, color='#fff', fontweight='bold', transform=ax_ins.transAxes, va='center')
            ax_ins.text(0.02, 0.28, insight['text'], fontsize=8, color='#bbb', transform=ax_ins.transAxes, va='center', wrap=True)
        
        pdf.savefig(fig, facecolor=BG)
        plt.close()
        
        # ===== PAGINA 5+: Tabla de detalle =====
        all_years = sorted(data.keys(), reverse=True)
        rows_per_page = 30
        
        for page_start in range(0, len(all_years), rows_per_page):
            page_years = all_years[page_start:page_start + rows_per_page]
            
            fig, ax = plt.subplots(1, 1, figsize=(11, 8.5))
            fig.patch.set_facecolor(BG)
            ax.set_facecolor(BG)
            ax.axis('off')
            
            if page_start == 0:
                ax.set_title('Detalle por Anio de Enrolamiento', color=CYAN, fontsize=14, fontweight='bold', pad=15)
            else:
                ax.set_title('Detalle por Anio de Enrolamiento (cont.)', color=CYAN, fontsize=14, fontweight='bold', pad=15)
            
            # Headers
            headers = ['Anio', 'Total', 'ACT', 'MRG', 'CAN', 'INV', 'DCD', 'PND', 'INA', '%ACT']
            col_x = [0.02, 0.10, 0.22, 0.34, 0.46, 0.58, 0.68, 0.76, 0.84, 0.92]
            
            y_start = 0.95
            row_h = 0.028
            
            # Header row
            for j, h in enumerate(headers):
                ax.text(col_x[j], y_start, h, fontsize=8, color=CYAN, fontweight='bold', transform=ax.transAxes)
            
            # Linea separadora header
            ax.plot([0.01, 0.99], [y_start - 0.008, y_start - 0.008], color='#0f3460', linewidth=0.5, transform=ax.transAxes, clip_on=False)
            
            # Data rows
            for i, y in enumerate(page_years):
                row_y = y_start - (i + 1) * row_h - 0.01
                row_vals = {s: data[y].get(s, 0) for s in STATUSES}
                total = sum(row_vals.values())
                pct_act = f"{row_vals['ACT']/total*100:.1f}%" if total > 0 else "0%"
                
                row_color = '#eee' if i % 2 == 0 else '#ccc'
                
                values = [str(y), f"{total:,.0f}", f"{row_vals['ACT']:,.0f}", f"{row_vals['MRG']:,.0f}",
                         f"{row_vals['CAN']:,.0f}", f"{row_vals['INV']:,.0f}", f"{row_vals['DCD']:,.0f}",
                         f"{row_vals['PND']:,.0f}", f"{row_vals['INA']:,.0f}", pct_act]
                
                for j, val in enumerate(values):
                    ax.text(col_x[j], row_y, val, fontsize=7, color=row_color, transform=ax.transAxes)
                
                # Linea sutil
                if i < len(page_years) - 1:
                    line_y = row_y - 0.005
                    ax.plot([0.01, 0.99], [line_y, line_y], color='#0f3460', linewidth=0.3, transform=ax.transAxes, clip_on=False)
            
            pdf.savefig(fig, facecolor=BG)
            plt.close()
    
    print(f"PDF generado: {output_path}")


# ========== GENERAR PDF 27M ==========
data_27 = parse_csv_cris('depuracion/COUNT_PERIODO_ANIO_27_cris.csv')
totals_27 = {s: sum(data_27[y].get(s,0) for y in data_27) for s in STATUSES}
gt_27 = sum(totals_27.values())

insights_27 = [
    {'type':'warning','title':'2.7M Socios Sin Balance ni Movimientos','text':f"{gt_27:,.0f} socios sin balance y sin movimientos. Base refinada para dormicion por anios de enrolamiento."},
    {'type':'warning','title':'Cancelados: Irrecuperables','text':f"{totals_27['CAN']:,.0f} socios ({totals_27['CAN']/gt_27*100:.1f}%) cancelados. No se pueden recuperar ni reactivar. Dormicion directa sin correo."},
    {'type':'success','title':'Oportunidad en MRG','text':f"{totals_27['MRG']:,.0f} socios ({totals_27['MRG']/gt_27*100:.1f}%) en MRG. Consolidar cuentas podria revelar actividad en otro perfil vinculado."},
    {'type':'info','title':'ACT: Foco de Campana de Correo','text':f"{totals_27['ACT']:,.0f} socios ACT ({totals_27['ACT']/gt_27*100:.1f}%) son el objetivo real de la comunicacion antes de dormir."},
    {'type':'warning','title':'Concentracion de Cancelados','text':'Los anios 8 y 10 de enrolamiento concentran la mayor cantidad de cancelados irrecuperables. Solo enviar correo a ACT.'},
    {'type':'success','title':'Pico ACT Rescatable','text':'Priorizar correo a anios de enrolamiento con mayor volumen de ACT para maximizar impacto de campana.'}
]

gen_pdf(data_27, 'Dashboard Depuracion - 2.7M Socios',
        'Socios sin balance ni movimientos, descartando aquellos con movimientos que no acumulan puntos (por anios de enrolamiento)',
        'depuracion/dashboard_27M_socios.pdf', insights_27)

# ========== GENERAR PDF GENERAL ==========
data_gen = parse_csv_cris('depuracion/COUNT_PERIODO_ANIO_cris.csv')
totals_gen = {s: sum(data_gen[y].get(s,0) for y in data_gen) for s in STATUSES}
gt_gen = sum(totals_gen.values())

insights_gen = [
    {'type':'warning','title':'Universo Total Sin Balance ni Movimientos','text':f"{gt_gen:,.0f} socios sin balance y sin movimientos desde su enrolamiento. Universo completo de candidatos a dormicion."},
    {'type':'warning','title':'Cancelados: Irrecuperables','text':f"{totals_gen['CAN']:,.0f} socios ({totals_gen['CAN']/gt_gen*100:.1f}%) cancelados. No se pueden recuperar. Dormicion directa."},
    {'type':'info','title':'Potencial de Recuperacion (MRG)','text':f"{totals_gen['MRG']:,.0f} socios en MRG ({totals_gen['MRG']/gt_gen*100:.1f}%). Verificar si operan bajo otra cuenta fusionada con balance."},
    {'type':'success','title':'ACT: Objetivo de Campana','text':f"{totals_gen['ACT']:,.0f} socios ACT ({totals_gen['ACT']/gt_gen*100:.1f}%) son el foco de comunicacion. Unicos con posibilidad de respuesta."},
    {'type':'success','title':'Enrolamiento Reciente: Mayor Respuesta','text':'Socios ACT con 2-5 anios de enrolamiento tienen mayor probabilidad de respuesta al correo. Priorizar en campana.'},
    {'type':'warning','title':'Dormicion Directa Recomendada','text':'Cancelados + anios con >50% de cancelacion: dormir directamente sin envio de correo para optimizar costos.'}
]

gen_pdf(data_gen, 'Dashboard Depuracion - Universo General',
        'Socios sin balance, sin movimientos y sin acumulacion de puntos (por anios de enrolamiento)',
        'depuracion/dashboard_general_64M_socios.pdf', insights_gen)
