"""Local descriptions use image-plane measurements, never inferred intentions."""
import math,statistics
import numpy as np
mid=statistics.median
def spans(mask,n,bridge=0):
 ids=[i for i,x in enumerate(mask) if x]
 if not ids:return
 start=prev=ids[0]
 for i in ids[1:]+[len(mask)+bridge+2]:
  if i-prev>bridge+1:
   if prev-start+1>=n:yield start,prev+1
   start=i
  prev=i

def track_frames(hands):
 # Match by palm displacement, not unstable handedness labels.
 last=None; result=[]
 for frame in hands:
  if len(frame)!=2:
   last=None;result.append(None);continue
  pts=np.asarray(frame).reshape(2,21,2)
  center=pts[:,[0,5,9,13,17]].mean(axis=1)
  scale=float(np.linalg.norm(pts[:,0]-pts[:,9],axis=1).mean())
  if scale<.025:
   last=None;result.append(None);continue
  if last is not None and np.linalg.norm(center[::-1]-last)<np.linalg.norm(center-last):
   center=center[::-1];pts=pts[::-1]
  last=center
  result.append((center,scale,pts))
 return result

def bridge_seq(seq):
 """Fill single-frame hand tracking dropouts when surrounding palms stay close."""
 out=list(seq)
 for k in range(1,len(out)-1):
  if out[k] is not None or out[k-1] is None or out[k+1] is None:continue
  c0,s0,p0=out[k-1];c1,s1,p1=out[k+1]
  scale=(s0+s1)/2
  if max(s0,s1)>1.5*min(s0,s1):continue
  if np.linalg.norm(c1-c0).mean()<.55*scale:
   out[k]=((c0+c1)/2,scale,(p0+p1)/2)
 return out

def rubbing(seq):
 # Require close palms, repeated opposed sliding on a shared axis and no major tracking jump.
 seq=bridge_seq(seq)
 flags=[False]*len(seq)
 for j in range(14,len(seq)+1):
  span=seq[j-14:j]
  if any(x is None for x in span):continue
  scale=mid(x[1] for x in span)
  if max(x[1] for x in span)>1.6*min(x[1] for x in span):continue
  centers=np.asarray([x[0] for x in span])/scale
  delta=centers[:,0]-centers[:,1]
  if np.max(np.linalg.norm(delta,axis=1))>1.65 or np.median(np.linalg.norm(delta,axis=1))>1.22:continue
  if np.max(np.linalg.norm(np.diff(centers,axis=0),axis=2))>.85:continue
  _,sv,vec=np.linalg.svd(delta-delta.mean(axis=0),full_matrices=False)
  if sv[0]<.48 or sv[0]<1.5*sv[1]:continue
  x=delta@vec[0]
  if np.ptp(x)<.42:continue
  travel=0;sign=0;last=x[0];turns=0
  for v in x[1:]:
   if abs(v-last)<.16:continue
   new=1 if v>last else -1
   if sign and sign!=new:turns+=1
   travel+=abs(v-last);last=v;sign=new
  if turns>=3 and travel>=1.45:
   flags[j-14:j]=[True]*14
 return list(spans(flags,14))

def occluded_rubbing(seq,hands,hand_energy,rub_spans):
 """Detect possible palm rubbing when overlapping hands cause single-hand tracking."""
 if not hand_energy or len(hand_energy)!=len(hands):return []
 flags=[False]*len(hands)
 for j in range(10,len(hands)+1):
  a,b=j-10,j
  if any(i<b and k>a for i,k in rub_spans):continue
  if not all(hands[k] for k in range(a,b)):continue
  single_count=0
  centers=[]
  scales=[]
  for k in range(a,b):
   if len(hands[k])==1:
    single_count+=1
    pts=np.asarray(hands[k][0]).reshape(21,2)
    centers.append(pts[[0,5,9,13,17]].mean(axis=0))
    scales.append(float(np.linalg.norm(pts[0]-pts[9])))
   elif seq[k] is not None:
    c,scale,_=seq[k]
    if np.linalg.norm(c[0]-c[1])/scale>=1.25:
     centers=[];break
    centers.append(c.mean(axis=0))
    scales.append(scale)
   else:
    pts=np.asarray(hands[k]).reshape(-1,21,2)
    centers.append(pts[:,[0,5,9,13,17],:].mean(axis=(0,1)))
    scales.append(float(np.linalg.norm(pts[:,0]-pts[:,9],axis=1).mean()))
  if len(centers)<10 or single_count<7:continue
  c_arr=np.asarray(centers)
  mean_scale=max(.025,float(np.mean(scales)))
  if float(np.std(c_arr,axis=0).sum())>=.35*mean_scale:continue
  eng=hand_energy[a:b]
  if mid(eng)<.065:continue
  peaks=sum(1 for k in range(1,len(eng)-1) if eng[k]>eng[k-1]+.012 and eng[k]>eng[k+1]+.012)
  if peaks<2:continue
  flags[a:b]=[True]*10
 return list(spans(flags,10))

def detect(rows,hands,face,hand_energy=None):
 events=[]
 def add(a,b,title,detail):
  events.append(dict(at=a/10,end=b/10,title=title,detail=detail))
 def peaks(series,minimum,above,n,title,detail):
  v=[x for x in series if x is not None]
  if len(v)<8:return
  m=mid(v);edge=max(minimum,m+max(above,2.4*mid(abs(x-m) for x in v)))
  for a,b in spans([x is not None and x>=edge for x in series],n):
   add(a,b,title,detail)
 peaks([r[5] for r in rows],17,12,2,'眉心上提','内眉抬高。若与重读同步，可能在提示重点，也可能是提问时的习惯动作。')
 peaks([r[7] for r in rows],32,18,4,'嘴角上扬','嘴角上扬可能在缓和交流气氛，也可能只是发音牵动。')
 peaks([f[0] for f in face],22,14,3,'眉尾上挑','眉尾上扬可能在邀请对方回应，也可能在强调刚说的词。')
 peaks([f[1] for f in face],27,16,4,'眉头收紧','可能正在集中注意、斟酌措辞。光线或看远处也会让人皱眉。')
 peaks([f[2] for f in face],24,13,2,'双眼睁大','注意力可能转向新信息，也可能在配合语气加重。')
 for a,b in spans([r[4]!=None and r[4]>66 for r in rows],4):
  add(a,b,'较长闭眼','短暂闭眼可能和回忆、换气或疲劳有关。')
 seq=track_frames(hands)
 rub=rubbing(seq)
 for a,b in rub:add(a,b,'疑似反复搓手','两掌靠近并反复相对移动。可能是自我安抚，也可能因寒冷或习惯。画面不能确认手掌接触。')
 occ_rub=occluded_rubbing(seq,hands,hand_energy,rub)
 for a,b in occ_rub:add(a,b,'疑似重叠搓手','画面中手部区域重叠并持续往复移动，遮挡可能导致手指跟踪漏检，已交由连续画面复核。可能是自我安抚，也可能因寒冷或习惯。')
 all_rub=rub+occ_rub
 def apart(x):
  if x is None:return None
  c,w,p=x;return float(np.linalg.norm(c[0]-c[1])/w)
 gaps=[apart(x) for x in seq]
 for a,b in spans([x!=None and x<1.5 for x in gaps],6):
  if not any(i<b and j>a for i,j in all_rub):
   add(a,b,'双手靠拢','双手在画面中靠近，可能在停下来整理思路，也可能只是自然放置。')
 for a,b in spans([x!=None and x>2.1 for x in gaps],4):
  add(a,b,'双手分开','双手分开可能在展开说明或对比两个观点，也可能只是换姿势。')
 for a,b in spans([bool(frame) for frame in hands],5):
  if not any(x['title'].startswith(('双手','疑似')) and x['at']<b/10 and x['end']>a/10 for x in events):
   if not any(len(hands[k])==1 for k in range(a,b)):continue
   rise=False
   for k in range(a+3,b):
    if any(len(hands[m])!=1 for m in range(k-3,k+1)):continue
    track=[np.array(hands[m][0]).reshape(21,2)[[0,5,9,13,17]].mean(axis=0) for m in range(k-3,k+1)]
    if track[0][1]-track[-1][1]>.055 and max(np.linalg.norm(np.diff(track,axis=0),axis=1))<.12:
     add(k-3,k+1,'手掌上移','手掌向上移动，可能在提示接下来的重点，也可能是调整姿势。');break
 for a,b in spans([r[1]==1 for r in rows],5):
  def tilt(j):
   return abs(rows[j][6]-rows[j-4][6]) if j>=a+4 else 0
  for u,v in spans([tilt(j)>9 for j in range(a,b)],2):
   add(a+u-4,a+v,'头部侧倾变化','头部角度明显改变。可能在转换话题，或调整面对听众的方向。')
 return sorted(events,key=lambda x:(x['at'],x['end']))

def extra(rows,hands,face,marks,pauses,events):
 def add(a,b,title,detail):
  events.append(dict(at=round(a,2),end=round(b,2),title=title,detail=detail))
 def lip(f):return f[3] if len(f)>3 else None
 valid=[lip(f) for f in face if lip(f)!=None]
 if valid:
  limit=max(20,mid(valid)+15)
  for a,b in spans([lip(f)!=None and lip(f)>limit and r[2]!=None and r[2]<3.5 for f,r in zip(face,rows)],3):
   add(a/10,b/10,'抿嘴','双唇收紧，可能在措辞或暂缓开口。闭唇发音、嘴唇干燥也会出现相同动作。')
 # The camera only sees a 2D projection. Require several consecutive frames with fingers inside the face silhouette.
 close=[]
 for h,f in zip(hands,marks):
  if not h or len(f)<94:close.append(False);continue
  p=np.asarray(f).reshape(-1,2)
  ctr=(p[45]+p[46])/2
  scale=max(.025,np.linalg.norm(p[45]-p[46]))
  tips=np.asarray(h).reshape(-1,21,2)[:,[4,8,12,16,20],:]
  near=np.linalg.norm((tips-ctr)/[.51,.67],axis=2)<scale
  close.append(bool(near.any()))
 for a,b in spans(close,4):
  add(a/10,b/10,'手指靠近脸部','指尖与脸部在画面上重叠，可能在思考时做习惯性动作，也可能在扶眼镜。不能确认接触。')
 def sound(a,b):
  return [r[8] for r in rows[max(0,a):b] if r[8]!=None]
 changed=[]
 for i in range(len(rows)):
  prev=sound(i-11,i-1);now=sound(i,i+3)
  if len(prev)<4 or len(now)!=3:changed.append(0);continue
  ratio=mid(now)/mid(prev)
  changed.append(1 if ratio>1.38 else (-1 if ratio<.72 else 0))
 for direction in [-1,1]:
  for a,b in spans([x==direction for x in changed],2):
   add(a/10,min(len(rows),b+2)/10,'音调突然升高' if direction==1 else '音调明显降低','与前一秒的有声部分相比，音高明显改变。可能在强调、犹豫或结束一句话，也要排除换人说话和背景声。')
 for a,b in pauses:
  if b-a>=.35 and len(sound(int(a*10)-7,int(a*10)))>=2 and len(sound(int(b*10),int(b*10)+8))>=2:
   add(a,b,'语音短暂停顿','前后有声，中间音量较低。可能在回忆、斟酌，也可能只是吸气或等对方回应。')
 return sorted(events,key=lambda x:(x['at'],x['end']))

_CHANNEL_MAP={
 '眉心上提':'眉眼','眉尾上挑':'眉眼','眉头收紧':'眉眼','双眼睁大':'眉眼','较长闭眼':'眉眼',
 '嘴角上扬':'嘴部','抿嘴':'嘴部',
 '疑似反复搓手':'手势','疑似重叠搓手':'手势','双手靠拢':'手势','双手分开':'手势','手掌上移':'手势','手指靠近脸部':'手势',
 '头部侧倾变化':'头部',
 '音调突然升高':'声音','音调明显降低':'声音','语音短暂停顿':'声音',
}

def find_clusters(events,window=0.6):
 """Group overlapping or closely-spaced events across >=2 behavioral channels."""
 if not events:return []
 ordered=sorted(events,key=lambda x:(x['at'],x['end']))
 groups=[];cur=[ordered[0]];cur_end=ordered[0]['end']
 for ev in ordered[1:]:
  if ev['at']<=cur_end+window:
   cur.append(ev);cur_end=max(cur_end,ev['end'])
  else:
   groups.append(cur);cur=[ev];cur_end=ev['end']
 groups.append(cur)
 clusters=[]
 for g in groups:
  titles=[];channels=[]
  for ev in g:
   t=ev['title']
   if t not in titles:titles.append(t)
   ch=_CHANNEL_MAP.get(t,'动作')
   if ch not in channels:channels.append(ch)
  if len(channels)<2:continue
  start=round(min(ev['at'] for ev in g),2)
  end=round(max(ev['end'] for ev in g),2)
  clusters.append(dict(
   at=start,end=end,titles=titles,channels=channels,
   title='并发 · '+' + '.join(titles[:3]),
   detail=f'同一时段同时出现{"、".join(titles)}（涉及{"与".join(channels)}），信息变化较集中，建议结合当时原话回看，不能单独视为说谎证据。'
  ))
 return sorted(clusters,key=lambda x:(x['at'],x['end']))
