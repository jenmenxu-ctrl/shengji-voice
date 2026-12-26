import SwiftUI
struct Rank:Codable {let value:Double?;let lead:String}
struct Phrase:Codable {
 let at:Double
 let caption:String
}
extension Report{
 func phrase(at t:Double)->Phrase?{
  guard let ps=phrases,!ps.isEmpty else{return nil}
  for idx in ps.indices.reversed(){
   let cur=ps[idx]
   let nextAt=idx+1<ps.count ? ps[idx+1].at : cur.at+6.0
   if t>=cur.at && t<nextAt {return cur}
  }
  return nil
 }
}
extension Track{
 func index(_ t:Double)->Int?{
  let v=t-Double(start)
  if v<0 || v>=duration {return nil}
  return min(rows.count-1,Int(v*10))
 }
}
func pulseColor(_ v:Double?)->Color{
 guard let x=v else{return pale}
 if x < 55{return Color(red:0.31,green:0.9,blue:1)}
 if x < 85{return Color(red:1,green:0.53,blue:0.14)}
 return Color(red:1,green:0.15,blue:0.25)
}
let handBones=[(0,1),(1,2),(2,3),(3,4),(0,5),(5,6),(6,7),(7,8),(5,9),(9,10),(10,11),(11,12),(9,13),(13,14),(14,15),(15,16),(13,17),(17,18),(18,19),(19,20),(0,17)]
struct Trace:View{
 let tr:Track;@ObservedObject var live:Live
 var body:some View {
  Canvas{ctx,size in
   guard let i=tr.index(live.t) else{return}
   let w=min(size.width,size.height*tr.aspect),h=w/tr.aspect,d=max(w,h)
   let rankVal=tr.ranks.indices.contains(i) ? tr.ranks[i].value : nil
   let color=pulseColor(rankVal)
   if tr.marks.indices.contains(i),tr.marks[i].count>=68{
    let points=tr.marks[i]
    func loc(_ j:Int)->CGPoint {CGPoint(x:size.width/2+(points[j*2]-0.5)*d,y:size.height/2+(points[j*2+1]-0.5)*d)}
    for range in [0...4,5...9,10...15,16...21,22...29]{
     var p=Path();p.move(to:loc(range.lowerBound))
     for j in range.dropFirst(){p.addLine(to:loc(j))}
     if range.lowerBound>=10{p.closeSubpath()}
     ctx.stroke(p,with:.color(.black.opacity(0.52)),lineWidth:1.9)
     ctx.stroke(p,with:.color(color),lineWidth:0.85)
    }
    for j in 0...33{
     let pt=loc(j)
     ctx.fill(Path(ellipseIn:CGRect(x:pt.x-1.1,y:pt.y-1.1,width:2.2,height:2.2)),with:.color(.white))
     if j>=32{ctx.stroke(Path(ellipseIn:CGRect(x:pt.x-5,y:pt.y-5,width:10,height:10)),with:.color(color),lineWidth:1.2)}
    }
   }
   if let allHands=tr.hands,allHands.indices.contains(i){
    for hPts in allHands[i] where hPts.count>=42{
     func hloc(_ j:Int)->CGPoint {CGPoint(x:size.width/2+(hPts[j*2]-0.5)*d,y:size.height/2+(hPts[j*2+1]-0.5)*d)}
     for (a,b) in handBones{
      var line=Path();line.move(to:hloc(a));line.addLine(to:hloc(b))
      ctx.stroke(line,with:.color(mint.opacity(0.8)),lineWidth:1.1)
     }
     for j in [0,4,8,12,16,20]{
      let pt=hloc(j)
      ctx.fill(Path(ellipseIn:CGRect(x:pt.x-2,y:pt.y-2,width:4,height:4)),with:.color(.white))
     }
    }
   }
  }.allowsHitTesting(false)
 }
}
struct Dial:View{
 let time:Double;let rank:Rank?;let sound:[Double]
 var body:some View{
  let estimate=rank?.value
  let col=pulseColor(estimate)
  let f=(estimate ?? 0)/100
  ZStack{
   Circle().fill(RadialGradient(colors:[col.opacity(0.025),col.opacity(0.14),Color.clear],center:.center,startRadius:40,endRadius:128))
   Canvas{ctx,size in
    let r=min(size.width,size.height)/2
    ctx.translateBy(x:size.width/2,y:size.height/2)
    func pt(_ t:Double,_ l:Double)->CGPoint{CGPoint(x:l*r*sin(t),y:-l*r*cos(t))}
    for j in 0..<100 {
     let a=Double(j)*Double.pi/50
     var tick=Path();tick.move(to:pt(a,0.958));tick.addLine(to:pt(a,j%5==0 ? 1:0.98))
     ctx.stroke(tick,with:.color(col.opacity(Double(j)<f*100 ? 0.96:0.24)),lineWidth:j%5==0 ? 1.6:1)
    }
    ctx.drawLayer { glow in
     glow.addFilter(.blur(radius:8))
     for k in 0...2{
      var path=Path()
      let phase=Double(k)*1.65
      for j in 0...90 {
       let a=Double.pi*Double(j)/45
       let wave=0.826+(0.042+0.028*f)*sin(a*3+time*1.6+phase)
       if j==0{path.move(to:pt(a,wave))}else{path.addLine(to:pt(a,wave))}
      }
      glow.stroke(path,with:.color(col.opacity(0.44)),lineWidth:9)
     }
    }
    for k in 0..<27{
     var path=Path()
     let step=Double(k)/27
     for j in 0...144 {
      let a=Double.pi*Double(j)/72
      let u=0.80+(0.045+0.037*f)*sin(a*3+time*1.6+step*3.4)
      let v=u+0.03*cos(a*6-time*1.75+step*1.5)+step*0.045
      if j==0{path.move(to:pt(a,v))}else{path.addLine(to:pt(a,v))}
     }
     ctx.stroke(path,with:.color(col.opacity(0.22+step*0.62)),lineWidth:0.75)
    }
    var arc=Path()
    arc.addArc(center:.zero,radius:r*0.937,startAngle:.degrees(-90),endAngle:.degrees(f*360-90),clockwise:false)
    ctx.stroke(arc,with:.color(col),lineWidth:1.6)
    let q=pt(f*2*Double.pi,0.937)
    ctx.drawLayer{ glow in glow.addFilter(.blur(radius:4));glow.fill(Path(ellipseIn:CGRect(x:q.x-9,y:q.y-9,width:18,height:18)),with:.color(col)) }
    ctx.fill(Path(ellipseIn:CGRect(x:q.x-3,y:q.y-3,width:6,height:6)),with:.color(.white))
   }.shadow(color:col.opacity(0.45),radius:4)
   VStack(spacing:5){
    Text("动作与声音波动").font(.system(size:12,weight:.medium,design:.monospaced)).foregroundStyle(col)
    HStack(alignment:.firstTextBaseline,spacing:3){
     if let v=estimate{
      Text(String(Int(v.rounded()))).font(.system(size:54,weight:.bold,design:.rounded)).monospacedDigit()
      Text("%").foregroundStyle(col).font(.system(size:29,weight:.bold))
     }else{
      Text("缺测").font(.system(size:28,weight:.semibold)).frame(height:62)
     }
    }.minimumScaleFactor(0.58).lineLimit(1)
    Text(rank?.lead ?? "面部缺测").tracking(1.6).font(.system(size:17,weight:.semibold)).foregroundStyle(col)
    Canvas{c,size in
     for i in 0..<min(36,sound.count){
      let h=max(1,min(size.height,1+sqrt(sound[i])*size.height*1.4))
      c.fill(Path(CGRect(x:Double(i)*size.width/36,y:(size.height-h)/2,width:1.45,height:h)),with:.color(.white.opacity(0.78)))
     }
    }.frame(width:76,height:14)
   }
  }.aspectRatio(1,contentMode:.fit).accessibilityElement(children:.combine)
 }
}
