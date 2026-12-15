import numpy as np,glob
L=[]
print('single rounds: plateau |IQ|, phase at const, edge(50%) ns')
ts=None
for k in range(12):
    d=np.loadtxt(f'qick_r1_{k}.csv',delimiter=',',skiprows=1); t=d[:,0]*1000; z=d[:,1]+1j*d[:,2]; L.append(z); ts=t
    m=np.abs(z); s=(m>.75*np.percentile(m,99)); i=np.argmax(s)
    seg=(t>t[i]+40)&(t<t[i]+170); pl=np.median(m[seg]); p=np.angle(z[seg].mean())
    w=(t>t[i]-30)&(t<t[i]+15); e=np.interp(pl/2,m[w],t[w])
    print(k,round(float(pl),1),round(float(np.degrees(p)),1),round(float(e),1))
L=np.array(L); print('dt',round(float(np.diff(ts)[0]),3))
m=np.abs(L); i=np.argmax(m.mean(0)>.75*m.mean(0).max()); seg=(ts>ts[i]+40)&(ts<ts[i]+170)
print('plateau of coherent mean of 12',round(float(np.median(np.abs(L.mean(0))[seg])),1),' mean of |IQ|',round(float(np.median(m.mean(0)[seg])),1))
