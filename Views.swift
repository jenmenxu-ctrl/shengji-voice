import SwiftUI
import UniformTypeIdentifiers
import AVFoundation
let ink=Color(red:0.048,green:0.065,blue:0.079)
let panel=Color(red:0.087,green:0.111,blue:0.129)
let pale=Color(red:0.63,green:0.69,blue:0.71)
let mint=Color(red:0.42,green:0.89,blue:0.76)
let gold=Color(red:1,green:0.76,blue:0.46)
let line=Color.white.opacity(0.10)
struct Action:ButtonStyle{
 var filled=false
 func makeBody(configuration c:Configuration)->some View {
  c.label.font(.system(size:13,weight:.medium)).padding(.horizontal,15).frame(height:34).foregroundColor(filled ? ink:.white).background(filled ? mint:Color.white.opacity(0.075),in:RoundedRectangle(cornerRadius:9)).opacity(c.isPressed ? 0.6:1)
 }
}
struct Emblem:View{
 var body:some View{
  HStack(spacing:3){ForEach(0..<7,id:\.self){i in Capsule().fill(i==3 ? gold:mint).frame(width:3,height:[7,14,25,12,30,18,8][i])}}
 }
}
struct Start:View{
 @ObservedObject var s:Session
 var body:some View{
  VStack(spacing:24){
   Spacer()
   ZStack{
    ForEach(0..<3,id:\.self){i in Circle().stroke(mint.opacity(0.15-Double(i)*0.035),lineWidth:1).frame(width:CGFloat(88+42*i))}
    Circle().fill(mint.opacity(0.06)).frame(width:88)
    Image(systemName:"film.stack").font(.system(size:34,weight:.light)).foregroundStyle(mint)
   }.frame(height:160)
   Text("把视频拖到这里").font(.system(size:30,weight:.semibold))
   Text("记录眉眼、手势、停顿与声音变化，由本机千问 4 离线转写并从心理学角度解读，绝不上传云端。").font(.system(size:15)).foregroundStyle(pale).multilineTextAlignment(.center).padding(.horizontal,40)
   HStack(spacing:12){
    Button{ s.choose() }label:{Label("选择视频",systemImage:"folder")}.buttonStyle(Action(filled:true))
    Button{ s.load(base.appendingPathComponent("示例/dario.mp4")) }label:{Label("回看达里奥示例",systemImage:"play.circle")}.buttonStyle(Action())
   }
   HStack(spacing:8){
    Image(systemName:"film").foregroundStyle(cyan)
    Text("示例  ·  dario.mp4").font(.system(size:13,design:.monospaced))
    Text("拖到上方试用").foregroundStyle(pale)
   }.padding(.horizontal,15).padding(.vertical,9)
    .background(Color.white.opacity(0.045),in:Capsule())
    .contentShape(Rectangle()).onDrag{NSItemProvider(object:base.appendingPathComponent("示例/dario.mp4") as NSURL)}
   Spacer()
   Text("全程在本机运行  ·  离线语音转写 + 本机千问 4 视觉模型  ·  千问不可用时不自动发云端").foregroundStyle(pale).font(.system(size:12)).padding(.bottom,28)
  }.frame(maxWidth:.infinity,maxHeight:.infinity)
   .background(RoundedRectangle(cornerRadius:20).fill(panel.opacity(0.48)))
   .overlay(RoundedRectangle(cornerRadius:20).strokeBorder(mint.opacity(0.28),style:StrokeStyle(lineWidth:1,dash:[7,7]))).padding(.horizontal,30).padding(.bottom,27).padding(.top,8)
 }
}
struct Signal:View {
 let tr:Track; @ObservedObject var live:Live; let s:Session
 let fields=[(2,"唇间距",mint),(3,"嘴宽",mint),(4,"闭眼",mint),(5,"提眉",mint),(7,"嘴角",mint),(6,"头倾角",mint),(8,"音高",gold),(9,"响度",gold)]
 @State var face=2
 @State var sound=8
 func graph(_ width:CGFloat,_ height:CGFloat,_ index:Int)->Path {
  let vs=tr.rows.compactMap{$0[index]}
  let low=vs.min() ?? 0, high=vs.max() ?? 1
  return Path{p in
   var begin=true
   for row in tr.rows {
    guard let v=row[index] else{begin=true;continue}
    let pt=CGPoint(x:(row[0] ?? 0)/tr.duration*width,y:height-3-(v-low)/max(0.01,high-low)*(height-6))
    if begin{p.move(to:pt);begin=false}else{p.addLine(to:pt)}
   }
  }
 }
 func value(_ i:Int)->String{
  guard live.t >= Double(tr.start),live.t < Double(tr.start)+tr.duration, let x=tr.at(live.t)[i] else{return "—"}
  let u = (i==2 || i==3) ? "%" : i==8 ? " Hz" : i==9 ? " dBFS" : i==6 ? "°":""
  return String(format:i==8 ? "%.0f":"%.1f",x)+u
 }
 func metric(_ selection:Binding<Int>,_ isFace:Bool)->some View {
  HStack(spacing:4){
   Circle().fill(isFace ? mint:gold).frame(width:6,height:6)
   Picker("",selection:selection){ForEach(fields.filter{($0.0<8)==isFace},id:\.0){f in Text(f.1).tag(f.0)}}.labelsHidden().frame(width:85)
   Text(value(selection.wrappedValue)).font(.system(size:12,weight:.medium,design:.monospaced)).foregroundStyle(isFace ? mint:gold).frame(minWidth:65,alignment:.leading)
  }
 }
 var body:some View {
  VStack(alignment:.leading,spacing:11){
   HStack{metric($face,true); Spacer();metric($sound,false); Spacer();Text(stamp(live.t)).monospacedDigit().foregroundStyle(pale)}
   GeometryReader{g in
    let w=g.size.width,h=g.size.height
    let x=(live.t-Double(tr.start))/tr.duration*w
    ZStack(alignment:.topLeading){
     Rectangle().fill(ink).frame(width:w,height:h)
     ForEach(0..<11,id:\.self){i in Rectangle().fill(line).frame(width:0.6,height:h).offset(x:w*Double(i)/10)}
     ForEach(tr.pauses.indices,id:\.self){i in
      let p=tr.pauses[i]
      Rectangle().fill(gold.opacity(0.12)).frame(width:max(1,w*(p[1]-p[0])/tr.duration),height:h).offset(x:p[0]*w/tr.duration)
     }
     graph(w,h*0.45,face).stroke(mint,lineWidth:1.4)
     graph(w,h*0.45,sound).stroke(gold,lineWidth:1.4).offset(y:h*0.53)
     Rectangle().fill(line).frame(width:w,height:1).offset(y:h*0.5)
     if x>=0 && x<=w {Rectangle().fill(.white).frame(width:1.4,height:h).offset(x:x)}
    }.clipped().contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged{v in s.seek(Double(tr.start)+min(1,max(0,v.location.x/w))*tr.duration)})
   }.frame(height:86)
   HStack{Text(stamp(Double(tr.start)));Spacer();Text("浅黄区间为低音量  ·  拖动曲线定位");Spacer();Text(stamp(Double(tr.start)+tr.duration))}.font(.system(size:11)).monospacedDigit().foregroundStyle(pale)
  }
 }
}
struct ReviewRow:View{
 let m:Moment;let tr:Track;let s:Session;var accent:Color=mint
 @State var over=false
 var body:some View{
  Button{s.seek(Double(tr.start)+max(0,m.at-0.6),play:true)} label:{
   VStack(alignment:.leading,spacing:7){
    HStack(spacing:9){
     Image(systemName:"play.fill").font(.system(size:9)).foregroundStyle(accent)
     Text(stamp(m.at+Double(tr.start))).font(.system(size:13,weight:.medium,design:.monospaced)).foregroundStyle(accent)
     Text(m.title).font(.system(size:14,weight:.semibold)); Spacer()
    }
    Text(m.detail).multilineTextAlignment(.leading).font(.system(size:13)).foregroundStyle(pale).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
   }.padding(.vertical,11).contentShape(Rectangle()).background(over ? accent.opacity(0.06):Color.clear)
  }.buttonStyle(.plain).onHover{over=$0}.help("从此处稍前开始播放")
 }
}
struct SpanRow:View{
 let at:Double;let end:Double;let span:String;let title:String;let detail:String;let tr:Track;let s:Session;var accent:Color=mint
 @State var over=false
 var body:some View{
  Button{s.seek(Double(tr.start)+max(0,at-0.5),play:true)} label:{
   VStack(alignment:.leading,spacing:7){
    HStack(spacing:8){
     Image(systemName:"play.fill").font(.system(size:9)).foregroundStyle(accent)
     Text("\(stamp(at+Double(tr.start)))–\(stamp(end+Double(tr.start)))").font(.system(size:12,weight:.medium,design:.monospaced)).foregroundStyle(accent)
     Text(span).font(.system(size:11,design:.monospaced)).padding(.horizontal,6).padding(.vertical,2).background(Color.white.opacity(0.07),in:Capsule()).foregroundStyle(pale)
     Text(title).font(.system(size:14,weight:.semibold)); Spacer()
    }
    Text(detail).multilineTextAlignment(.leading).font(.system(size:13)).foregroundStyle(pale).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
   }.padding(.vertical,10).contentShape(Rectangle()).background(over ? accent.opacity(0.06):Color.clear)
  }.buttonStyle(.plain).onHover{over=$0}.help("跳至该动作开始前播放")
 }
}
struct Notes:View{
 @ObservedObject var s:Session
 let tr:Track
 var body:some View{
  ScrollView{
   VStack(alignment:.leading,spacing:16){
    if let review=tr.review{
     HStack{Text("千问 4 · 本机心理观察").font(.system(size:19,weight:.semibold));Spacer();Button{s.report()}label:{Label("打开报告",systemImage:"doc.text")}.buttonStyle(.plain).foregroundStyle(mint)}
     Text(review.summary).font(.system(size:15,weight:.medium)).lineSpacing(5).textSelection(.enabled)
     Text(review.judgment).lineSpacing(5).foregroundStyle(Color.white.opacity(0.84)).textSelection(.enabled).padding(.leading,13).overlay(alignment:.leading){Rectangle().fill(gold).frame(width:2)}
     VStack(alignment:.leading,spacing:6){
      Text("对照前后说法").font(.system(size:12,weight:.semibold)).foregroundStyle(mint)
      Text(review.check).font(.system(size:13.5)).lineSpacing(4).foregroundStyle(Color.white.opacity(0.9)).textSelection(.enabled)
     }.padding(12).frame(maxWidth:.infinity,alignment:.leading).background(Color.white.opacity(0.045),in:RoundedRectangle(cornerRadius:10))
     if let reps=review.repairs,!reps.isEmpty{
      Text("语言核实点（停顿改口 / 口径变化）").foregroundStyle(gold).font(.system(size:12,weight:.semibold))
      VStack(spacing:0){ForEach(reps){rp in Divider();ReviewRow(m:rp,tr:tr,s:s,accent:gold)}}
     }
     VStack(alignment:.leading,spacing:5){
      Text("核实细节的追问").foregroundStyle(gold).font(.system(size:13,weight:.semibold))
      Text(review.question).lineSpacing(4).textSelection(.enabled)
     }
     if !review.moments.isEmpty{
      Divider()
      Text("关键观察时刻（现象与多种解释）").foregroundStyle(pale).font(.system(size:12,weight:.semibold))
      VStack(spacing:0){ForEach(review.moments){m in Divider();ReviewRow(m:m,tr:tr,s:s,accent:mint)}}
     }
     if let cs=tr.clusters,!cs.isEmpty{
      Divider()
      Text("多信号并发片段（\(cs.count) 处）").foregroundStyle(gold).font(.system(size:12,weight:.semibold))
      VStack(spacing:0){ForEach(cs){c in Divider();SpanRow(at:c.at,end:c.end,span:c.spanText,title:c.title,detail:c.detail,tr:tr,s:s,accent:gold)}}
     }
     if let mvs=tr.moves,!mvs.isEmpty{
      Divider()
      Text("本机动作与声音记录（含持续时间，\(mvs.count) 条）").foregroundStyle(pale).font(.system(size:12,weight:.semibold))
      VStack(spacing:0){ForEach(mvs){mv in Divider();SpanRow(at:mv.at,end:mv.end,span:mv.spanText,title:mv.title,detail:mv.detail,tr:tr,s:s,accent:mint)}}
     }
    }else{
     HStack{Text("本机动作与声音测量").font(.system(size:19,weight:.semibold));Spacer();Button{s.report()}label:{Label("导出记录",systemImage:"doc.text")}.buttonStyle(.plain).foregroundStyle(mint)}
     Text("共采样 \(tr.rows.count) 次，单脸检出 \(tr.coverage)%，手部检出 \(tr.handCoverage)%。"+(tr.audio ? "低音量停顿 \(tr.pauses.count) 段，并发片段 \(tr.clusters?.count ?? 0) 处。":"该片段无音轨，仅分析画面。")).lineSpacing(5)
     if tr.coverage<80{Text("有多个人或面部被遮挡的时刻不显示面部数值。").foregroundStyle(gold)}
     Divider()
     Text("千问 4 · 35B（纯本机离线）").font(.system(size:16,weight:.semibold))
     Text("先离线转写语音，再结合眉眼、手势（含遮挡复核）、音高与停顿做心理学解读，并核对前后说法是否一致。").lineSpacing(5)
     if !s.busy{
      Button{s.run(true)}label:{Label("用本机千问 4 离线解读",systemImage:"cpu")}.buttonStyle(Action(filled:true))
     }
     Text("仅访问本机 127.0.0.1:8000 的千问模型与本地 speech.bin，千问不可用时不会发往云端。").font(.system(size:12)).lineSpacing(4).foregroundStyle(pale)
     if let cs=tr.clusters,!cs.isEmpty{
      Divider();Text("多信号并发片段（\(cs.count) 处）").fontWeight(.semibold).foregroundStyle(gold)
      VStack(spacing:0){ForEach(cs){c in Divider();SpanRow(at:c.at,end:c.end,span:c.spanText,title:c.title,detail:c.detail,tr:tr,s:s,accent:gold)}}
     }
     if let mvs=tr.moves,!mvs.isEmpty{
      Divider();Text("本机动作记录（含持续时间，\(mvs.count) 条）").fontWeight(.medium)
      VStack(spacing:0){ForEach(mvs){mv in Divider();SpanRow(at:mv.at,end:mv.end,span:mv.spanText,title:mv.title,detail:mv.detail,tr:tr,s:s,accent:mint)}}
     }
    }
   }.font(.system(size:14)).frame(maxWidth:.infinity,alignment:.leading).padding(24)
  }
 }
}
