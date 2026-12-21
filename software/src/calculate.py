"""Расчёты ЦН-15. Стандартная библиотека Python 3."""
import csv
from math import pi, isfinite
from pathlib import Path
from statistics import mean, stdev
root = Path(__file__).resolve().parents[2]
def read(name):
    with (root/name).open(encoding='utf-8-sig',newline='') as f:
        return list(csv.DictReader(f))
def save(name, header, rows):
    with (root/'data/processed'/name).open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.writer(f)
        w.writerow(header.split())
        w.writerows(rows)
D=0.060
F=pi*D**2/4
rho=1.2
v0=3.5
K=217.7 # Условно в м^-4, см. раздел 5 отчёта
def model(q):
    v=q/(60*F)
    z=120*(v/v0)**2
    dp=z*rho*v**2/2
    extra=K*rho*(q/60)**2
    return [round(x,7) for x in (q,v,z,dp,extra,dp+extra)]
save('model.csv','Q_m3_min v_body_m_s xi dP_cyclone_Pa dP_filter_conditional_Pa sum_conditional_Pa',
     [model(q) for q in sorted([i/100 for i in range(76)]+[60*F*v0])])
print('Режим 0.7:',model(.7))
groups={}
for r in read('analysis/next.csv'):
    fields=['Q_m3_min','dP_Pa','portion_g','tare_g','gross_g']
    if not all(r[k].strip() for k in fields):
        continue
    q,p,m,t,g=[float(r[k].replace(',','.')) for k in fields]
    if not (all(map(isfinite,(q,p,m,t,g))) and q>0 and m>0 and t>=0 and 0<=g-t<=m+1e-8):
        raise ValueError('Проверить строку '+r['run'])
    if r['type']=='main':
        groups.setdefault(r['mode'],[]).append((q,p,100*(g-t)/m))
summary=[]
for mode,values in groups.items():
    qs,ps,es=zip(*values)
    summary.append([mode,len(es),mean(qs),mean(ps),mean(es),stdev(es) if len(es)>1 else ''])
save('next_summary.csv','mode n mean_Q_m3_min mean_dP_Pa mean_share_pct sd_pp',summary)
