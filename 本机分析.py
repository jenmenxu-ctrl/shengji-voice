# Adapted pause, eye-line and lip separation measurements from Interview Scope,
# src/metrics.ts and src/face.ts (Apache-2.0). Python port with timestamp sampling,
# dynamic ranges, signal gaps, local pitch tracking, and local Qwen4 analysis.
import os,sys,math,json,tempfile,subprocess as sp,hashlib,signal,wave,statistics,datetime
from pathlib import Path
root=Path(__file__).parent.resolve()
tools=Path.home()/'.local/bin'
def clock(t):return '%02d:%02d.%d'%(int(round(t*10))//600,int(round(t*10))//10%60,int(round(t*10))%10)
def save(path,obj):
 tmp=path.with_suffix('.tmp'+str(os.getpid()))
 tmp.write_text(json.dumps(obj,ensure_ascii=False,allow_nan=False) if not isinstance(obj,str) else obj)
 tmp.replace(path)
def run(*a):
 return sp.run([str(tools/a[0]),*a[1:]],capture_output=True,check=True,timeout=95).stdout
def emit(msg): print(json.dumps(msg,ensure_ascii=False),flush=True)
def extract(src,start,length,wd,hasAudio):
 args=['ffmpeg','-y','-nostdin','-loglevel','error','-ss',str(start),'-i',str(src),'-t',str(length)]
 wav=wd/'voice.wav'
 if hasAudio:
  run(*args,'-vn','-ac','1','-ar','16000','-af','aresample=async=1:first_pts=0',str(wav))
 return args,wav

def _hand_bbox(landmarks):
 if not landmarks:return None
 xs=[pt.x for h in landmarks for pt in h]
 ys=[pt.y for h in landmarks for pt in h]
 x0=max(0,int(math.floor((min(xs)-.04)*640)))
 x1=min(640,int(math.ceil((max(xs)+.04)*640)))
 y0=max(0,int(math.floor((min(ys)-.04)*640)))
 y1=min(640,int(math.ceil((max(ys)+.04)*640)))
 if x1-x0<8 or y1-y0<8:return None
 return x0,y0,x1,y1

def local(src,start,dur,wd,audio):
 import numpy as np,cv2,mediapipe as mp,parselmouth as pm
 args,wav=extract(src,start,dur,wd,audio)
 pauses=[];freq=np.array([]);times=np.array([]);s=np.array([])
 if wav.exists() and wav.stat().st_size>128:
  a=pm.Sound(str(wav));s=a.values[0]
  if len(s)>1600:
   pitch=a.to_pitch(time_step=.01,pitch_floor=75,pitch_ceiling=430)
   times=pitch.xs();freq=pitch.selected_array['frequency']
  quiet=None
  for i in range(0,len(s),320):
   t=i/16000
   low=np.mean(s[i:i+320]**2)<.0001
   if low and quiet is None:quiet=t
   if quiet!=None and (not low or i+320>=len(s)):
    end=t if not low else len(s)/16000
    if end-quiet>=.25:pauses.append([round(quiet,2),round(end,2)])
    quiet=None
 v=mp.tasks.vision
 cfg=v.FaceLandmarkerOptions(base_options=mp.tasks.BaseOptions(model_asset_path=str(root/'face.task')),running_mode=v.RunningMode.VIDEO,output_face_blendshapes=True,num_faces=2)
 rows=[];marks=[];hands=[];face=[];hand_energy=[]
 prev_gray=None;last_box=None;miss_streak=0
 hcfg=v.HandLandmarkerOptions(base_options=mp.tasks.BaseOptions(model_asset_path=str(root/'hand.task')),running_mode=v.RunningMode.VIDEO,num_hands=2,min_hand_detection_confidence=.45,min_hand_presence_confidence=.48,min_tracking_confidence=.5)
 cmd=[str(tools/args[0]),*args[1:],'-an','-vf','fps=10,scale=640:640:force_original_aspect_ratio=decrease,pad=640:640:(ow-iw)/2:(oh-ih)/2','-pix_fmt','rgb24','-f','rawvideo','pipe:1']
 with v.FaceLandmarker.create_from_options(cfg) as model,v.HandLandmarker.create_from_options(hcfg) as tracker,sp.Popen(cmd,stdout=sp.PIPE,stderr=sp.DEVNULL) as dec:
  try:
   while True:
    raw=dec.stdout.read(640*640*3)
    if len(raw)<640*640*3:break
    i=len(rows);t=i/10
    rgb=np.frombuffer(raw,dtype=np.uint8).reshape(640,640,3)
    gray=rgb.mean(axis=2)
    im=mp.Image(image_format=mp.ImageFormat.SRGB,data=rgb)
    det=model.detect_for_video(im,i*100)
    hd=tracker.detect_for_video(im,i*100)
    hands.append([[round(v,5) for pt in h for v in (pt.x,pt.y)] for h in hd.hand_landmarks])
    box=_hand_bbox(hd.hand_landmarks)
    if box is not None:
     use_box=box;last_box=box;miss_streak=0
    elif last_box is not None and miss_streak<2:
     use_box=last_box;miss_streak+=1
    else:
     use_box=None;last_box=None
    if use_box is not None and prev_gray is not None:
     x0,y0,x1,y1=use_box
     eng=float(np.mean(np.abs(gray[y0:y1,x0:x1]-prev_gray[y0:y1,x0:x1]))/255.0)
     hand_energy.append(round(eng,4))
    else:
     hand_energy.append(0.0)
    prev_gray=gray
    n=len(det.face_landmarks)
    vals=[None]*6
    if n==1:
     pts=det.face_landmarks[0]
     def dist(u,w):return math.hypot(pts[u].x-pts[w].x,pts[u].y-pts[w].y)
     a={c.category_name:c.score for c in det.face_blendshapes[0]}
     def pair(k):return (a[k+'Left']+a[k+'Right'])/2
     width=max(dist(33,263),.001)
     vals=[round(x,2) for x in [dist(13,14)*100/width,dist(61,291)*100/width,100*pair('eyeBlink'),100*a['browInnerUp'],math.degrees(math.atan2(pts[263].y-pts[33].y,pts[263].x-pts[33].x)),100*pair('mouthSmile')]]
    face.append([round(100*pair(k),1) for k in ('browOuterUp','browDown','eyeWide','mouthPress')] if n==1 else [None]*4)
    left,right=np.searchsorted(times,[t,t+.1]);p=freq[left:right];p=p[p>0]
    samples=s[i*1600:i*1600+1600]
    db=max(-90,round(10*np.log10(1e-12+np.mean(samples**2)),1)) if len(samples) else None
    hz=int(np.median(p)) if len(p)>2 and db!=None and db>-48 else None
    mark=[]
    if n==1:
     for pid in [70,63,105,66,107,336,296,334,293,300,33,160,158,133,153,144,362,385,387,263,373,380,61,37,0,267,291,314,17,84,13,14,468,473,469,470,471,472,474,475,476,477,1,10,152,234,454,50,280,101,330,205,425,93,323,187,411,200,199,175,57,287,212,432]:
      mark.extend((round(pts[pid].x,5),round(pts[pid].y,5)))
    marks.append(mark)
    rows.append([t,n,*vals,hz,db])
    if i%25==0:emit({'progress':min(.99,t/dur)})
  finally:
   dec.stdout.close()
   if dec.wait(timeout=5):raise ValueError('视频解码未完成，请检查文件。')
 if not rows:raise ValueError('视频过短或解码失败。')
 from dynamics import dynamics
 envelope=[round(float(np.max(np.abs(s[k:k+320]))),4) for k in range(0,len(s),320)]
 centers=[m[84] for m in marks if len(m)>84]
 center=statistics.median(centers) if centers else .5
 from motion import detect,extra,find_clusters
 moves=extra(rows,hands,face,marks,pauses,detect(rows,hands,face,hand_energy))
 clusters=find_clusters(moves)
 return dict(hands=hands,moves=moves,clusters=clusters,waveform=envelope,center=center,marks=marks,ranks=[dict(value=v,lead=n) for v,n in dynamics(rows)],rows=rows,pauses=pauses,audio=bool(len(s)))

def main():
 src=Path(sys.argv[1]).resolve();start=max(0,int(sys.argv[2]));mode=sys.argv[3]
 meta=json.loads(run('ffprobe','-v','error','-show_entries','format=duration:stream=codec_type,duration','-of','json',str(src)))
 streams=meta['streams'];vs=next((i for i in streams if i['codec_type']=='video'),None)
 if not vs: raise ValueError('没有可读的视频画面。')
 total=float(vs.get('duration') or meta['format']['duration']);dur=min(90,total-start)
 if dur<.1:raise ValueError('没有足够长的可读画面。')
 key=hashlib.sha256(f'v4|{src}|{src.stat().st_mtime_ns}|{src.stat().st_size}|{start}'.encode()).hexdigest()[:15]
 folder=root/'报告'/key;folder.mkdir(mode=0o700,exist_ok=True)
 f=folder/'动作轨迹-v3.json';report=folder/'千问心理观察-v1.json'
 with tempfile.TemporaryDirectory() as temp:
  wd=Path(temp)
  if not f.exists() or 'clusters' not in json.loads(f.read_text()):
   data=local(src,start,dur,wd,any(i['codec_type']=='audio' for i in streams))
   dimensions=json.loads(run('ffprobe','-v','error','-select_streams','v:0','-show_entries','stream=width,height:stream_side_data=rotation','-of','json',str(src)))['streams'][0]
   ratio=dimensions['width']/dimensions['height']
   if any(abs(x.get('rotation',0))%180==90 for x in dimensions.get('side_data_list',[])):ratio=1/ratio
   data['aspect']=ratio
   data.update(duration=dur,total=total,start=start,folder=str(folder))
   save(f,data)
  else:data=json.loads(f.read_text())
  if mode=='qwen' and not report.exists():
   emit({'progress':-1})
   from qwen_local import review
   args,wav=extract(src,start,dur,wd,data['audio'])
   ans=review(args,wav,dur,wd,data,run)
   save(report,ans)
  if report.exists():
   ans=json.loads(report.read_text());data['review']=ans
   lines=['声迹   /   千问 4 · 35B · 本机分析',src.name+'   '+clock(start)+' – '+clock(start+dur),ans['summary'],ans['judgment']]
   lines += [clock(m['at']+start)+'   '+m['title']+'\n'+m['detail'] for m in ans['moments']]
   lines+=['对照前后说法\n'+ans['check']]
   lines+=[clock(m['at']+start)+'   '+m['title']+'\n'+m['detail'] for m in ans.get('repairs',[])]
   lines+=['可以这样问\n'+ans['question']]
  else:
   lines=['声迹   /   本机动作记录',src.name+'   '+clock(start)+' – '+clock(start+dur)]
  if data.get('clusters'):
   lines+=['多信号并发片段   /   时间为原片位置']
   lines+=[f"{clock(start+c['at'])} – {clock(start+c['end'])}（持续 {c['end']-c['at']:.1f}秒）    {c['title']}\n{c['detail']}" for c in data['clusters']]
  lines+=['动作记录与可能的解释   /   时间为原片位置']
  lines+=[f"{clock(start+m['at'])} – {clock(start+m['end'])}（持续 {m['end']-m['at']:.1f}秒）    {m['title']}\n{m['detail']}" for m in data['moves']]
  lines+=['可见动作不能单独证明内心状态。紧张、犹豫、停顿或单个动作都不代表说谎；手掌轨迹只表示画面中的相对位置，遮挡可能造成漏检。']
  out=folder/('千问动作与心理观察.txt' if report.exists() else '本机动作记录.txt')
  save(out,'\n\n'.join(lines))
  emit({'done':data})
def interrupt(*a):raise TimeoutError()
signal.signal(signal.SIGTERM,interrupt);signal.signal(signal.SIGALRM,interrupt);signal.alarm(180)
try:main()
except TimeoutError:emit({'error':'本次处理超时。请重试，已完成的本地记录会保留。'})
except sp.CalledProcessError:emit({'error':'无法读取音视频，请试用能正常播放的本地 MP4 或 MOV。'})
except Exception as e:
 import traceback;traceback.print_exc()
 emit({'error':('本机千问未完成解读。' if len(sys.argv)>3 and sys.argv[3]=='qwen' else '未完成分析，请检查视频。')+' '+str(e)[:125]})
