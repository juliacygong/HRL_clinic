import sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.gridspec import GridSpec
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from plot_compare import read_riscq
OUT=sys.argv[1]; F=100.0
meta,t,_,runs=read_riscq('rq_dac14_a.csv'); t=t[:4000]; runs=runs[:,:4000].astype(float)
# RISC-Q DDC with an FIR matched in spirit to QICK's readout: 2 one-period boxcars
n=20; b=np.convolve(np.ones(n)/n,np.ones(n)/n)
E=np.array([np.convolve(2*(r-r[:60].mean())*np.exp(-2j*np.pi*F*t*1e-3),b,mode='same') for r in runs]); mr=np.abs(E).mean(0)
Q=[]
for k in range(12):
    d=np.loadtxt(f'qick_r1_{k}.csv',delimiter=',',skiprows=1); tq=d[:,0]*1000; Q.append(d[:,1]+1j*d[:,2])
Q=np.array(Q); mq=np.abs(Q).mean(0)
def starts(t,m,pl):
    # first crossing of 25% of const on each rising run
    on=m>.25*pl; k=np.where(np.diff(on.astype(int))==1)[0]
    return np.array([np.interp(.25*pl,m[i:i+2],t[i:i+2]) for i in k])
def plateau(t,m):
    i=np.argmax(m>.75*m.max()); return np.median(m[(t>t[i]+50)&(t<t[i]+160)]),t[i]
pr,e=plateau(t,mr); pq,eq=plateau(tq,mq)
sr=starts(t,mr,pr); sq=starts(tq,mq,pq)
print('RISC-Q plateau',round(pr,1),'QICK',round(pq,1))
print('RISC-Q rise25',np.round(sr,1)); print('QICK rise25 ',np.round(sq,1)); print('difference  ',np.round(sq-sr,1))
d=np.median(sq-sr); print('shift',d)
def lv(t,m,p,e):  # const rising near e
    return dict(flat=np.median(m[(t>e-720)&(t<e-620)])/p, g1=m[(t>e-340)&(t<e-260)].max()/p, flat2=np.median(m[(t>e+480)&(t<e+590)])/p, g2=m[(t>e+850)&(t<e+930)].max()/p)
print('RISC-Q',{k:round(float(v),3) for k,v in lv(t,mr,pr,e).items()}); print('QICK  ',{k:round(float(v),3) for k,v in lv(tq,mq,pq,eq).items()})
tqs=tq-d
mi=np.interp(tqs,t,mr/pr); w=(tqs>50)&(tqs<1950)
print('residual rms of normalized envelope',round(float(np.sqrt(np.mean((mi[w]-(mq/pq)[w])**2))),4),'max',round(float(np.abs(mi[w]-(mq/pq)[w]).max()),3))
# run-run
print('RISC-Q const per run',np.round(np.abs(E[:,(t>e+50)&(t<e+160)]).mean(1),1)); 
np.savez('cmp0.npz',t=t,mr=mr/pr,tq=tqs,mq=mq/pq,shift=d)
fig=plt.figure(figsize=(14,8.5)); gs=GridSpec(2,3,height_ratios=[1.5,1],hspace=.42,wspace=.2,left=.06,right=.985,top=.91,bottom=.07)
RQ,TP='tab:blue','tab:orange'
plt.rcParams.update({'font.size':11})
a=fig.add_subplot(gs[0,:]); a.plot(t/1000,mr/pr,color=RQ,lw=2.8,label='RISC-Q (10-run mean of |IQ|)'); a.plot(tqs/1000,mq/pq,color=TP,lw=1.1,label='QICK tProc v2 (12-round mean of |IQ|)')
a.grid(True,color='#b0b0b0'); a.set_xlim(0,2); a.set_ylim(-.05,1.25); a.set_xticks(np.arange(0,2.01,.25)); a.legend(loc='upper right'); a.set_ylabel('|IQ| (normalized to const pulse)')
a.set_xlabel(f'time in RISC-Q readout window (us), QICK shifted {-d/1000:+.3f} us'); a.set_title('Generator 0 over the real loopback cable, DAC 14 to ADC',loc='left')
for j,(lo,nm) in enumerate(((165,'flat-top rise'),(895,'const start'),(1095,'const end'))):
    z=fig.add_subplot(gs[1,j]); z.plot(t,mr/pr,color=RQ,lw=2.8); z.plot(tqs,mq/pq,color=TP,lw=1.1,marker='o',ms=3); z.set_xlim(lo,lo+80); z.grid(True,color='#b0b0b0'); z.set_title(nm,loc='left'); z.set_xlabel('time (ns)'); z.set_ylim(-.05,1.15)
    if j==0: z.set_ylabel('|IQ| (normalized)')
fig.suptitle('Two-generator MultiPulseProgram on the ZCU216 board',x=.06,ha='left',fontweight='bold',fontsize=14)
fig.savefig(OUT,dpi=170)
