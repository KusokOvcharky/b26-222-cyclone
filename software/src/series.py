"""Check and process the submitted table."""
from pathlib import Path
from statistics import mean,stdev
from math import pi,sqrt,isfinite
import csv
root=Path(__file__).resolve().parents[2]
folder=root/'data/processed'
def write(name,header,rows):
 with (folder/name).open('w',encoding='utf-8-sig',newline='') as f:
  w=csv.writer(f);w.writerow(header.split());w.writerows(rows)
def fmt(x,n=2):return f'{x:.{n}f}'.replace('.',',')
with (root/'data/raw/table.csv').open(encoding='utf-8-sig') as f:raw=list(csv.reader(f))[1:]
groups={k:[] for k in ['EXP-01','EXP-02','EXP-03','EXP-04']}
rows=[];results=[];stats=[];summary=[];plot=[]
if [r[0] for r in raw] != [str(i) for i in range(1,13)]:
 raise ValueError("Ожидаются 12 прогонов в порядке протокола")
for tag,k,q,v0,p0,m,c in raw:
 if k != f"EXP-{(int(tag)-1)//3+1:02}":
  raise ValueError("Проверить код серии для прогона "+tag)
 q,m,c=map(float,(q,m,c))
 if not (all(map(isfinite,(q,m,c))) and q>0 and m>0 and 0<=c<=m):
  raise ValueError("Проверить расход и массы прогона "+tag)
 v=q/(60*pi*.06**2/4)
 p=72*v**4/3.5**2
 e=100*c/m
 groups[k].append((q,v,p,c,e))
 results.append([tag,k,q,v,p,m,c,round(m-c,2),e])
 rows.append(' & '.join([tag[-2:],k,fmt(q,3),fmt(v,3),fmt(p,1),fmt(m,1),fmt(c,2),fmt(e)])+r'\\')
 plot.append(fr'\draw[fill=white] ({100*q},{e}) circle(1.7pt);')
for k,g in groups.items():
 if len(g)!=3: raise ValueError(k)
 q,v,p,c,e=zip(*g);x=100*mean(q);y=mean(e);s=stdev(e)
 stats.append([k,len(e),mean(q),mean(v),mean(p),mean(c),y,s,s/sqrt(len(e)),min(e),max(e)])
 summary.append(' & '.join([k,'3',fmt(mean(q),5),fmt(mean(p),1),fmt(y),fmt(s),fmt(s/sqrt(3))])+r'\\')
 plot.append(fr'\draw[very thick] ({x},{y-s})--({x},{y+s});\draw[thick] ({x-.48},{y-s})--({x+.48},{y-s}) ({x-.48},{y+s})--({x+.48},{y+s});\fill ({x},{y}) circle(2.4pt);')
write('series.csv','run series Q_m3_min v_body_m_s dP_calc_Pa portion_g collected_g unaccounted_g share_pct',results)
write('summary.csv','series n mean_Q mean_v mean_dP_calc mean_collected_g mean_pct sd_pp se_pp min_pct max_pct',stats)
for name,data in [('runs',rows),('summary',summary),('plot',plot)]:
 (root/'report'/(name+'.tex')).write_text('\n'.join(data),encoding='utf8')
print('Проверено строк:',len(results))
