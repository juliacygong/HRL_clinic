import sys
import numpy as np
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.gridspec import GridSpec
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from plot_compare import read_riscq
OUT=sys.argv[1]
RQ,TP='tab:blue','tab:orange'
plt.rcParams.update({'font.size':11,'axes.grid':True,'grid.color':'#b0b0b0','grid.linewidth':.8})
def rq(f,F):
    _,t,_,r=read_riscq(f); t=t[:4000]; r=r[:,:4000].astype(float)
    n=int(round(2000/F)); b=np.convolve(np.ones(n)/n,np.ones(n)/n)
    E=np.array([np.convolve(2*(x-x[:60].mean())*np.exp(-2j*np.pi*F*t*1e-3),b,mode='same') for x in r])
    return t,np.abs(E).mean(0),np.abs(E)
def qk(p):
    Q=[]
    for k in range(12):
        d=np.loadtxt(f'{p}_{k}.csv',delimiter=',',skiprows=1); Q.append(d[:,1]+1j*d[:,2])
    return d[:,0]*1000,np.abs(np.array(Q)).mean(0),np.abs(np.array(Q))
def cross(t,m,l,rise=True):
    on=m>l; k=np.where(np.diff(on.astype(int))==(1 if rise else -1))[0]
    return np.array([t[i]+(l-m[i])/(m[i+1]-m[i])*(t[i+1]-t[i]) for i in k])
def plateau(t,m,L):
    i=np.argmax(m>.75*m.max()); return np.median(m[(t>t[i]+50)&(t<t[i]+L-40)])
G=[('rq_dac14_a.csv','qick_r1',100.0,160,'Generator 0, 100 MHz, on DAC 14'),('rq_sw_a.csv','qicksw',200.0,460,'Generator 1, 200 MHz, swapped onto DAC 14')]
fig=plt.figure(figsize=(15,11)); gs=GridSpec(4,3,height_ratios=[1.4,1,1.4,1],hspace=.52,wspace=.14,left=.055,right=.985,top=.945,bottom=.055)
for row,(fr,fq,F,L,title) in enumerate(G):
    t,mr,Er=rq(fr,F); tq,mq,Eq=qk(fq)
    pr,pq=plateau(t,mr,L+40),plateau(tq,mq,L+40)
    print(title,'plateau RISC-Q',round(pr,1),'QICK',round(pq,1),'RISC-Q run spread %',round(100*(Er[:,(mr>.9*pr)].mean(1).std()/pr),2),'QICK round spread %',round(100*(Eq[:,(mq>.9*pq)].mean(1).std()/pq),2))
    a50=cross(t,mr/pr,.5); b50=cross(tq,mq/pq,.5); a50f=cross(t,mr/pr,.5,False); b50f=cross(tq,mq/pq,.5,False)
    a25=cross(t,mr/pr,.25); b25=cross(tq,mq/pq,.25)
    print(' 50% rise RQ',np.round(a50,1),'QK',np.round(b50,1)); print(' 50% fall RQ',np.round(a50f,1),'QK',np.round(b50f,1))
    print(' 25% rise RQ',np.round(a25,1),'QK',np.round(b25,1))
    # shaped pulses set the shift: 25% crossings of the non-const pulses
    if row==0: d=np.median((b25-a25)[[0,1,3,4]]); print(' shaped diffs',np.round((b25-a25)[[0,1,3,4]],1),' const 50% rise diff',round(b50[2]-a50[2],1) if len(b50)>2 else None)
    else: d=(b25-a25)[1]; print(' gauss diff',round(d,1),' const 50% rise',round(b50[0]-a50[0],1),' fall',round(b50f[0]-a50f[0],1))
    tq2=tq-d; nr,nq=mr/pr,mq/pq
    a=fig.add_subplot(gs[2*row,:]); a.plot(t/1000,nr,color=RQ,lw=3,label='RISC-Q on axis_signal_gen_v6 (10 runs)'); a.plot(tq2/1000,nq,color=TP,lw=1.1,label='QICK tProc v2 on axis_sg_int4_v2 (12 rounds)')
    a.set_xlim(0,2); a.set_ylim(-.05,1.25); a.set_xticks(np.arange(0,2.01,.25)); a.set_title(title+f' (QICK shifted {-d/1000:+.3f} us)',loc='left',fontsize=12.5)
    a.set_ylabel('|IQ| (normalized to const)'); a.set_xlabel('time in RISC-Q readout window (us)'); a.legend(loc='upper right' if row==0 else 'upper left',framealpha=.9)
    zs=[('A',165,'flat-top rise'),('B',895,'const start'),('C',1095,'const end')] if row==0 else [('D',595,'const start'),('E',1095,'const end'),('F',1695,'Gaussian')]
    for k,lo,_ in zs:
        a.axvspan(lo/1000,(lo+80)/1000,color='0.85',lw=0,zorder=0)
        a.text((lo+40)/1000,1.15,k,ha='center',va='center',fontsize=10.5,fontweight='bold')
    for j,(k,lo,nm) in enumerate(zs):
        z=fig.add_subplot(gs[2*row+1,j]); z.plot(t,nr,color=RQ,lw=3); z.plot(tq2,nq,color=TP,lw=1.1,marker='o',ms=3); z.set_xlim(lo,lo+80); z.set_ylim(-.05,1.15); z.set_title(f'{k}: {nm}',loc='left',fontsize=11); z.set_xlabel('time (ns)')
        if j==0: z.set_ylabel('|IQ| (normalized)')
        else: z.set_yticklabels([])
fig.suptitle('Two-generator MultiPulseProgram on the ZCU216 board: RISC-Q vs QICK tProc v2',x=.055,y=.99,ha='left',fontsize=14,fontweight='bold')
fig.savefig(OUT,dpi=170)
