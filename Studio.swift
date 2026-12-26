import SwiftUI
import AVKit
let night=Color(red:0.022,green:0.04,blue:0.051)
let cyan=Color(red:0.34,green:0.9,blue:1)
struct Footage:NSViewRepresentable{
 let player:AVPlayer
 func makeNSView(context:Context)->NSView{
  let v=NSView()
  let layer=AVPlayerLayer(player:player);layer.videoGravity = .resizeAspect
  v.layer=layer;v.wantsLayer=true
  return v
 }
 func updateNSView(_ v:NSView,context:Context){}
}
struct Sweep:View {
 let p:[Double],hands:[[Double]],col:Color,handCol:Color,d:Double,cx:Double
 var body:some View{
  ZStack{
   Canvas{ctx,size in
    if p.count>=128{
     func at(_ j:Int)->CGPoint{CGPoint(x:cx+(p[2*j]-0.5)*d,y:360+(p[2*j+1]-0.5)*d)}
     func circle(_ pt:CGPoint,_ r:Double)->Path{Path(ellipseIn:CGRect(x:pt.x-r,y:pt.y-r,width:2*r,height:2*r))}
     for j in 0..<64{
      let size:Double = j<32 ? 1.55:1.15
      ctx.fill(circle(at(j),size+0.8),with:.color(.black.opacity(0.25)))
      ctx.fill(circle(at(j),size),with:.color(j%3==0 ? col:.white.opacity(0.87)))
     }
     for bounds in [0...4,5...9,10...15,16...21,22...29]{
      var path=Path();path.move(to:at(bounds.lowerBound))
      for j in bounds.dropFirst(){path.addLine(to:at(j))}
      if bounds.lowerBound>=10{path.closeSubpath()}
      ctx.stroke(path,with:.color(col.opacity(0.9)),lineWidth:1.1)
     }
     for j in 32...33 {
      let center=at(j)
      let r=max(4,abs(at(34+(j-32)*4).x-center.x))
      ctx.stroke(circle(center,r),with:.color(col),lineWidth:1)
      ctx.stroke(circle(center,r+4),with:.color(.white.opacity(0.72)),lineWidth:0.7)
      for k in 0..<4{
       let a=Double.pi*Double(k)/2
       var tick=Path();tick.move(to:CGPoint(x:center.x+(r+2)*cos(a),y:center.y+(r+2)*sin(a)))
       tick.addLine(to:CGPoint(x:center.x+(r+9)*cos(a),y:center.y+(r+9)*sin(a)))
       ctx.stroke(tick,with:.color(col),lineWidth:1)
      }
     }
     if at(10).x>232{
      var path=Path();path.move(to:CGPoint(x:196,y:260));path.addLine(to:CGPoint(x:at(10).x-43,y:260));path.addLine(to:at(10))
      ctx.stroke(path,with:.color(col.opacity(0.66)),lineWidth:1)
     }
     if at(9).x<613{
      var path=Path();path.move(to:at(9));path.addLine(to:CGPoint(x:613,y:169));path.addLine(to:CGPoint(x:655,y:169))
      ctx.stroke(path,with:.color(col.opacity(0.8)),lineWidth:0.9)
     }
    }
   }
   Canvas{ctx,size in
    for h in hands where h.count>=42{
     func hat(_ j:Int)->CGPoint{CGPoint(x:cx+(h[2*j]-0.5)*d,y:360+(h[2*j+1]-0.5)*d)}
     for (a,b) in handBones{
      var path=Path();path.move(to:hat(a));path.addLine(to:hat(b))
      ctx.stroke(path,with:.color(.black.opacity(0.42)),lineWidth:2.1)
      ctx.stroke(path,with:.color(handCol.opacity(0.86)),lineWidth:1.15)
     }
     for j in 0..<21{
      let pt=hat(j);let tip=(j==0 || j%4==0)
      let r=tip ? 2.1:1.2
      ctx.fill(Path(ellipseIn:CGRect(x:pt.x-r,y:pt.y-r,width:r*2,height:r*2)),with:.color(tip ? .white:handCol.opacity(0.9)))
     }
    }
   }.mask(LinearGradient(stops:[.init(color:.black,location:0),.init(color:.black,location:0.72),.init(color:.clear,location:0.81)],startPoint:.top,endPoint:.bottom))
  }.allowsHitTesting(false)
 }
}
struct Eyes:View {
 let tr:Track;let i:Int;let col:Color
 func pupil(_ index:Int,_ eye:Int)->CGPoint?{
  let p=tr.marks[index]
  guard p.count>=84 else{return nil}
  let a=eye==0 ? 10:16,b=a+3,c=32+eye
  let w=max(0.005,abs(p[b*2]-p[a*2]))
  let dx=(p[c*2]-(p[b*2]+p[a*2])*0.5)/w
  let dy=(p[c*2+1]-(p[b*2+1]+p[a*2+1])*0.5)/w
  return CGPoint(x:max(-1,min(1,dx*4)),y:max(-1,min(1,dy*4)))
 }
 func iris(_ eye:Int)->some View{
  Canvas{c,size in
   let gaze=pupil(i,eye),r=38.0
   c.translateBy(x:41,y:41)
   for j in 0..<60{
    let a=Double(j)*Double.pi/30
    let h=j%5==0 ? 5.0:2.0
    var l=Path();l.move(to:CGPoint(x:cos(a)*r,y:sin(a)*r));l.addLine(to:CGPoint(x:cos(a)*(r-h),y:sin(a)*(r-h)))
    c.stroke(l,with:.color(col),lineWidth:1)
    if j%2==0{var m=Path();m.move(to:.zero);m.addLine(to:CGPoint(x:29*cos(a),y:29*sin(a)));c.stroke(m,with:.color(col.opacity(0.38)),lineWidth:0.8)}
   }
   for radius in [39.0,31.0,20.0,11.0] {c.stroke(Path(ellipseIn:CGRect(x:-radius,y:-radius,width:radius*2,height:radius*2)),with:.color(col.opacity(0.83)),lineWidth:0.75)}
   if let q=gaze{
    c.translateBy(x:q.x*17,y:q.y*17)
    c.fill(Path(ellipseIn:CGRect(x:-8,y:-8,width:16,height:16)),with:.color(.black))
    c.stroke(Path(ellipseIn:CGRect(x:-8,y:-8,width:16,height:16)),with:.color(col),lineWidth:1.5)
    c.fill(Path(ellipseIn:CGRect(x:-2,y:-2,width:4,height:4)),with:.color(.white))
   }
  }.frame(width:82,height:82).shadow(color:col.opacity(0.6),radius:4)
 }
 var body:some View {
  VStack(alignment:.leading,spacing:10){
   Text("虹 膜 位 置").tracking(1.2);Divider()
   HStack(spacing:14){ForEach(0...1,id:\.self){e in VStack(spacing:3){iris(e);Text(e==0 ? "右":"左")}}}
   HStack{Text("唇间距");Spacer();Text(tr.rows[i][2].map{String(format:"%.1f%%",$0)} ?? "—").foregroundStyle(col).font(.system(size:18,weight:.medium,design:.monospaced))}
   Divider()
   Text("眼 部 轨 迹").tracking(1)
   Canvas{c,size in
    for x in 0...12{for y in 0...4{c.fill(Path(ellipseIn:CGRect(x:Double(x)*14,y:Double(y)*14,width:1.6,height:1.6)),with:.color(pale.opacity(0.44)))}}
    for eye in 0...1{
     var line=Path(),first=true
     for j in max(0,i-36)...i{
      guard let q=pupil(j,eye) else{first=true;continue}
      let pt=CGPoint(x:Double(j+36-i)*size.width/36,y:16+Double(eye)*26+q.x*13)
      if first{line.move(to:pt);first=false}else{line.addLine(to:pt)}
     }
     c.stroke(line,with:.color(eye==0 ? col:.white.opacity(0.82)),lineWidth:1.4)
    }
   }.frame(height:56)
   Divider()
   HStack{Image(systemName:"chevron.right");Text(tr.ranks[i].value == nil ? "跟踪暂停":tr.ranks[i].lead+" · 追踪中")}.foregroundStyle(col)
  }.font(.system(size:14,weight:.medium,design:.monospaced)).frame(width:178).shadow(color:.black,radius:3)
 }
}
struct SceneVideo:View{
 let tr:Track;let s:Session;let index:Int;let rel:Double;let col:Color;let marks:Bool
 var handActiveColor:Color{
  let hot=(tr.moves ?? []).contains{$0.at<=rel && rel<=$0.end && ($0.title.contains("搓手") || $0.title.contains("靠近脸部"))}
  return hot ? gold:mint
 }
 var body:some View{
  let w=tr.aspect>1.12 ? 720*tr.aspect:812*tr.aspect
  let h=w/tr.aspect
  let d=max(w,h)
  let cx=423-(tr.center-0.5)*d
  let curHands=(tr.hands?.indices.contains(index) ?? false) ? tr.hands![index]:[]
  ZStack(alignment:.topLeading){
   Footage(player:s.player).frame(width:w,height:h).position(x:cx,y:360)
    .frame(width:1280,height:720).mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.black,location:0.22),.init(color:.black,location:0.47),.init(color:.clear,location:0.68)],startPoint:.leading,endPoint:.trailing))
   LinearGradient(stops:[.init(color:night.opacity(0.94),location:0),.init(color:night.opacity(0.74),location:0.135),.init(color:.clear,location:0.29),.init(color:.clear,location:0.455),.init(color:night,location:0.67)],startPoint:.leading,endPoint:.trailing)
   LinearGradient(stops:[.init(color:night.opacity(0.86),location:0),.init(color:.clear,location:0.19),.init(color:.clear,location:0.58),.init(color:night.opacity(0.95),location:0.85),.init(color:night,location:1)],startPoint:.top,endPoint:.bottom)
   if marks{Sweep(p:tr.marks[index],hands:curHands,col:col,handCol:handActiveColor,d:d,cx:cx)}
  }.frame(width:1280,height:720).clipped()
 }
}
struct Head:View {
 let s:Session;let tr:Track;let col:Color
 var body:some View {
  HStack(spacing:18){
   Emblem()
   Text("声迹").font(.system(size:23,weight:.semibold))
   Divider().frame(height:24)
   Text("千问 4 · 纯本机行为与说法观察").font(.system(size:18,weight:.medium)).foregroundStyle(Color.white.opacity(0.88))
   Spacer()
   Text(tr.review == nil ? (s.busy ? "千问解读中":"本机测量"):"本机千问已解读 · 离线同步").foregroundStyle(pale).font(.system(size:14))
   Button{s.detailed=true}label:{Label(tr.review == nil ? "分析详情":"查看解读",systemImage:"shield.lefthalf.filled").tracking(1).font(.system(size:13,weight:.medium)).padding(.horizontal,15).padding(.vertical,8).overlay(Capsule().stroke(.white.opacity(0.3)))}.buttonStyle(.plain)
   Button{s.choose()}label:{Image(systemName:"folder").font(.system(size:17))}.help("换个视频").buttonStyle(.plain)
   Button{s.clear()}label:{Image(systemName:"xmark").font(.system(size:15))}.help("返回首页").buttonStyle(.plain)
  }.frame(width:1196,height:48)
 }
}
struct FeedItem:Identifiable {
 let at:Double; let span:String; let badge:String; let title:String; let highlight:Bool
 var id:String {"\(at)-\(badge)-\(title)"}
}
struct LiveFeed:View {
 let s:Session;let tr:Track;let rel:Double;let col:Color
 var items:[FeedItem]{
  var list=[FeedItem(at:0,span:stamp(Double(tr.start)),badge:"起点",title:"面部、手势与声音追踪开始",highlight:false)]
  if let r=tr.review{
   for m in r.moments where m.at<=rel+0.2{
    list.append(FeedItem(at:m.at,span:stamp(Double(tr.start)+m.at),badge:"千问",title:m.title,highlight:true))
   }
   for rp in (r.repairs ?? []) where rp.at<=rel+0.2{
    list.append(FeedItem(at:rp.at,span:stamp(Double(tr.start)+rp.at),badge:"核实",title:rp.title,highlight:true))
   }
  }
  for c in (tr.clusters ?? []) where c.at<=rel+0.2{
   list.append(FeedItem(at:c.at,span:"\(stamp(Double(tr.start)+c.at)) · \(c.spanText)",badge:"并发",title:c.title,highlight:true))
  }
  for mv in (tr.moves ?? []) where mv.at<=rel+0.2{
   if list.contains(where:{abs($0.at-mv.at)<0.25 && $0.title.contains(mv.title)}){continue}
   list.append(FeedItem(at:mv.at,span:"\(stamp(Double(tr.start)+mv.at)) · \(mv.spanText)",badge:"动作",title:mv.title,highlight:false))
  }
  return Array(list.sorted{$0.at<$1.at}.suffix(3))
 }
 var body:some View{
  VStack(alignment:.leading,spacing:0){
   ForEach(items){m in
    Button{s.seek(Double(tr.start)+max(0,m.at-0.4),play:true)}label:{
     HStack(spacing:11){
      Text(m.span).font(.system(size:12,design:.monospaced)).foregroundStyle(pale)
      Text(m.badge).font(.system(size:11,weight:.semibold)).padding(.horizontal,6).padding(.vertical,2)
       .foregroundStyle(m.highlight ? ink:pale).background(m.highlight ? (m.badge=="并发" || m.badge=="核实" ? gold:col):Color.white.opacity(0.08),in:Capsule())
      Text(m.title).font(.system(size:16,weight:.medium)).foregroundStyle(m.highlight ? (m.badge=="并发" || m.badge=="核实" ? gold:col):.white).lineLimit(1)
      Spacer()
     }.frame(height:44).contentShape(Rectangle())
    }.buttonStyle(.plain)
   }
   Spacer(minLength:0)
  }.frame(width:435,height:136,alignment:.topLeading)
 }
}
struct Captions:View {
 let s:Session;let tr:Track;let rel:Double;let col:Color
 var body:some View{
  let name=(s.file?.deletingPathExtension().lastPathComponent ?? "视频")
  let demo=s.file==base.appendingPathComponent("示例/dario.mp4")
  let phrase=tr.review?.phrase(at:rel)?.caption
  let sentence=phrase ?? (tr.review==nil ? (tr.audio ? "已提取动作轨迹 · 点右侧用本机千问 4 解读":"无声画面 · 点右侧用本机千问 4 看动作"):"当前无语音语句")
  let suffix=sentence.suffix(max(2,sentence.count*2/5))
  VStack(alignment:.leading,spacing:18){
   HStack(spacing:14){
    Image(systemName:"waveform").foregroundStyle(col).font(.system(size:22))
    Text(demo ? "达里奥·阿莫代伊":name).lineLimit(1).truncationMode(.middle).font(.system(size:16,weight:.semibold))
    Divider().frame(height:16)
    Text(demo ? "ANTHROPIC  /  示例录像":(phrase==nil ? "本机轨迹":"离线转写分句")).font(.system(size:13,design:.monospaced)).foregroundStyle(pale)
   }
   Text("\(Text(String(sentence.dropLast(suffix.count))))\(Text(String(suffix)).foregroundColor(col))").font(.system(size:34,weight:.semibold)).minimumScaleFactor(0.55).lineLimit(1).frame(height:49)
  }.frame(width:733,alignment:.leading)
 }
}
struct Studio:View{
 @ObservedObject var s:Session;let tr:Track;@ObservedObject var live:Live
 @State private var marks=true
 @State private var scrubbing=false
 func toggle(){
  if s.player.rate>0{s.player.pause();live.playing=false}
  else{if tr.index(live.t)==nil || live.t>Double(tr.start)+tr.duration-0.12 {s.seek(Double(tr.start),play:true)}else{s.player.playImmediately(atRate:s.speed)};live.playing=true}
 }
 func samples(_ t:Double)->[Double]{
  let j=Int(t*50)
  return (0..<36).map{let k=j-35+$0;return tr.waveform.indices.contains(k) ? tr.waveform[k]:0}
 }
 func timeline(_ rel:Double,_ col:Color)->some View{
  let frac=max(0,min(1,rel/tr.duration))
  return HStack(spacing:15){
   Button{toggle()}label:{Image(systemName:live.playing ? "pause.fill":"play.fill").frame(width:18,height:26)}.buttonStyle(.plain).keyboardShortcut(.space,modifiers:[])
   ZStack(alignment:.leading){
    Capsule().fill(.white.opacity(0.25)).frame(width:506,height:2)
    Capsule().fill(col).frame(width:506*frac,height:2)
    Circle().fill(.white).frame(width:7,height:7).shadow(color:col,radius:4).shadow(color:col,radius:8).offset(x:506*frac-3.5)
   }.frame(width:506,height:25).contentShape(Rectangle())
    .gesture(DragGesture(minimumDistance:0).onChanged{p in
     if s.player.rate>0{scrubbing=true};s.seek(Double(tr.start)+tr.duration*min(1,max(0,p.location.x/506)))
    }.onEnded{_ in if scrubbing{s.player.playImmediately(atRate:s.speed)};scrubbing=false})
   Text(stamp(live.t)).font(.system(size:14,design:.monospaced)).foregroundStyle(.white)
   Button{marks.toggle()}label:{Image(systemName:marks ? "viewfinder":"viewfinder.circle").foregroundStyle(marks ? col:pale)}.help("开关面部与手部追踪标记").buttonStyle(.plain)
   Button{s.applySpeed(s.speed==1 ? 0.5:s.speed==0.5 ? 0.25:1)}label:{Text(s.speed==1 ? "1×":s.speed==0.5 ? "0.5×":"0.25×").font(.system(size:14,weight:.medium)).frame(width:48)}.buttonStyle(.plain)
  }
 }
 @ViewBuilder func action(_ col:Color)->some View {
  if s.busy {
   HStack{ProgressView().controlSize(.small);Text(s.status);Button("取消"){s.stop()}}.font(.system(size:14))
  }else if !s.issue.isEmpty{
   Button("解读未完成 · 查看详情"){s.detailed=true}.foregroundStyle(gold)
  }else if tr.review == nil{
   Button{s.run(true)}label:{Label("用本机千问 4 离线解读",systemImage:"cpu").font(.system(size:15,weight:.semibold)).foregroundStyle(col)}.buttonStyle(.plain)
  }else{
   Button{s.detailed=true}label:{Text("查看完整心理与说法核实  ›").font(.system(size:14,weight:.medium)).foregroundStyle(pale)}.buttonStyle(.plain)
  }
 }
 func dashboard(_ i:Int,_ t:Double,_ col:Color,_ rank:Rank?)->some View{
  let demo=s.file==base.appendingPathComponent("示例/dario.mp4")
  return ZStack(alignment:.topLeading){
   night
   SceneVideo(tr:tr,s:s,index:i,rel:t,col:col,marks:marks).allowsHitTesting(false)
   Color.clear.frame(width:795,height:470).contentShape(Rectangle()).onTapGesture{toggle()}.position(x:398,y:320)
   Head(s:s,tr:tr,col:col).position(x:640,y:42)
   Eyes(tr:tr,i:i,col:col).position(x:132,y:338).allowsHitTesting(false)
   if marks && !tr.marks[i].isEmpty{
    VStack(alignment:.leading,spacing:4){
     Text(demo ? "Dario Amodei":"单人画面").font(.system(size:17,weight:.semibold))
     Text(tr.rows[i][8].map{String(format:"%.0f Hz",$0)} ?? "音高缺测").font(.system(size:14,weight:.medium,design:.monospaced)).foregroundStyle(col)
    }.frame(width:152,alignment:.leading).shadow(color:.black,radius:3).position(x:738,y:158).allowsHitTesting(false)
   }
   Dial(time:t,rank:rank,sound:samples(t)).frame(width:390,height:390).position(x:1009,y:274)
   Text("随面部动作与声音变化 · 仅表段内波动，不代表说谎").font(.system(size:13)).foregroundStyle(pale).position(x:1009,y:483)
   LiveFeed(s:s,tr:tr,rel:t,col:col).position(x:1020,y:577)
   Captions(s:s,tr:tr,rel:t,col:col).position(x:409,y:608)
   timeline(t,col).position(x:405,y:677)
   action(col).position(x:1009,y:677)
   if !live.playing && t<0.08{
    Button{toggle()}label:{Image(systemName:"play.fill").font(.system(size:21)).padding(18).background(.black.opacity(0.66),in:Circle()).overlay(Circle().stroke(col.opacity(0.65)))}.buttonStyle(.plain).position(x:430,y:496)
   }
  }.frame(width:1280,height:720).clipped()
 }
 var body:some View{
  GeometryReader{g in
   let scale=min(g.size.width/1280,g.size.height/720)
   let t=max(0,min(tr.duration,live.t-Double(tr.start)))
   let i=min(tr.rows.count-1,Int(t*10))
   let rank=tr.ranks.indices.contains(i) ? tr.ranks[i]:nil
   dashboard(i,t,pulseColor(rank?.value),rank).scaleEffect(scale).position(x:g.size.width/2,y:g.size.height/2)
  }.background(night).onChange(of:live.t){_,v in
   if v>=Double(tr.start)+tr.duration && s.player.rate>0{s.player.pause();live.playing=false}
  }
 }
}
