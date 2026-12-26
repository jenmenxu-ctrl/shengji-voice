"""Within-clip movement ranks, not labels or truth estimates."""
import numpy as np
def dynamics(rows):
 a=np.array(rows,dtype=float)
 vals=a[:,2:10]
 floor=np.array([3,3,12,8,3,8,18,4])
 z=np.full(vals.shape,np.nan)
 for j,v in enumerate(vals.T):
  finite=np.isfinite(v)
  if finite.sum()<5:continue
  center=np.median(v[finite])
  scale=max(floor[j],np.median(np.abs(v[finite]-center))*1.4826)
  z[:,j]=np.minimum(4,np.abs(v-center)/scale)
 raw=[]; names=[]
 for i in range(len(z)):
  window=z[max(0,i-7):i+1]
  count=np.isfinite(window).sum(axis=0)
  avg=np.divide(np.nansum(window,axis=0),count,out=np.zeros(8),where=count>0)
  active=count>0
  def part(lo,hi):
   b=avg[lo:hi][active[lo:hi]]
   return np.sqrt(np.mean(b**2)) if len(b) else None
  # Mouth, upper face, head and voice each contribute one group.
  groups=[part(0,2),part(2,4),part(4,5),part(6,8)]
  if active[5]:groups[0]=float(np.sqrt(np.mean(avg[[0,1,5]]**2)))
  if a[i,1]!=1 or not any(active[:6]):
   raw.append(None);names.append('面部缺测');continue
  v=[x for x in groups if x is not None]
  raw.append(round(float(np.mean(v)),4))
  names.append(['唇间距','嘴宽','闭眼','提眉','头部倾斜','嘴角上扬','音高','响度'][int(avg.argmax())])
 pool=np.array([x for x in raw if x is not None])
 return [[round(100*int((pool<x).sum())/len(pool),1) if x!=None and len(pool)>=20 else None,n] for x,n in zip(raw,names)]
