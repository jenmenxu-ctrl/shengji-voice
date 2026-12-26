import SwiftUI
import AVKit
import UniformTypeIdentifiers

let base = URL(fileURLWithPath:"/Users/ovo/Desktop/ChatGPT/软件与网页/声迹",isDirectory:true)
func stamp(_ time:Double)->String {
 let t = max(0, Int((time*10).rounded()))
 return String(format:"%02d:%02d.%d",t/600,(t/10)%60,t%10)
}
struct Moment: Codable, Identifiable {
 let at:Double; let title,detail:String
 var id:String {"\(at)-\(title)"}
}
struct Move: Codable, Identifiable {
 let at,end:Double; let title,detail:String
 var id:String {"\(at)-\(end)-\(title)"}
 var spanText:String {String(format:"%.1f秒",max(0.1,end-at))}
}
struct Cluster: Codable, Identifiable {
 let at,end:Double; let titles,channels:[String]; let title,detail:String
 var id:String {"\(at)-\(end)-\(title)"}
 var spanText:String {String(format:"%.1f秒",max(0.1,end-at))}
}
struct Report: Codable {
 let summary,judgment,check,question:String
 let moments:[Moment]
 let repairs:[Moment]?
 let phrases:[Phrase]?
 let engine:String?
}
struct Track: Codable {
 let rows:[[Double?]], pauses:[[Double]], duration,total:Double, start:Int, folder:String, audio:Bool
 let review:Report?; let marks:[[Double]], ranks:[Rank], aspect:Double, waveform:[Double], center:Double
 let hands:[[[Double]]]?; let moves:[Move]?; let clusters:[Cluster]?
 func at(_ t:Double)->[Double?] {rows[max(0,min(rows.count-1,Int((t-Double(start))*10)))]}
 var coverage:Int {Int((100 * Double(rows.filter{$0[1]==1}.count)/Double(max(rows.count,1))).rounded())}
 var handCoverage:Int {
  guard let h=hands, !h.isEmpty else {return 0}
  return Int((100 * Double(h.filter{!$0.isEmpty}.count)/Double(h.count)).rounded())
 }
}
struct Response: Decodable {let done:Track?;let progress:Double?;let error:String?}
final class Live: ObservableObject {
 @Published var t:Double=0
 @Published var playing=false
}
final class Session:ObservableObject {
 @Published var file:URL?
 @Published var track:Track?
 @Published var status = ""
 @Published var issue = ""
 @Published var progress=0.0
 @Published var detailed=false
 @Published var offset=0
 @Published var speed:Float=1
 let player=AVPlayer(),live=Live()
 var observation:Any?
 var job:Process?
 var id=UUID()
 var busy:Bool{!status.isEmpty}
 init(){
  player.preventsDisplaySleepDuringVideoPlayback=false
  observation=player.addPeriodicTimeObserver(forInterval:CMTime(seconds:0.05,preferredTimescale:600),queue:.main){[weak self] t in
   guard let self=self,t.seconds.isFinite else{return}
   self.live.t=t.seconds;self.live.playing=self.player.rate>0
  }
 }
 func choose(){
  let p=NSOpenPanel()
  p.allowedContentTypes=[.movie,.mpeg4Movie,.quickTimeMovie,.video];p.allowsMultipleSelection=false
  p.message="选择一段本地视频。全程仅在本机分析，不上传云端。"
  if p.runModal() == .OK,let url=p.url{load(url)}
 }
 func stop(){
  id=UUID()
  if let p=job,p.isRunning {p.terminate()}
  job=nil; status="";progress=0
 }
 func clear(){
  stop(); player.pause();player.replaceCurrentItem(with:nil)
  detailed=false;track=nil;file=nil;issue="";offset=0;live.t=0
 }
 func load(_ url:URL){
  guard url.isFileURL else{return}
  clear(); file=url
  player.replaceCurrentItem(with:AVPlayerItem(url:url))
  speed=1;player.defaultRate=1
  run(false)
 }
 func part(_ t:Int){
  stop();track=nil;offset=t;seek(Double(t));run(false)
 }
 func seek(_ t:Double, play:Bool=false){
  player.pause();live.t=t
  player.seek(to:CMTime(seconds:t,preferredTimescale:600),toleranceBefore:.zero,toleranceAfter:.zero)
  if play {player.playImmediately(atRate:speed)}
 }
 func applySpeed(_ s:Float){speed=s;player.defaultRate=s;if player.rate>0 {player.rate=s}}
 func report(){
  guard let track=track else{return}
  let dir=URL(fileURLWithPath:track.folder,isDirectory:true)
  let name=track.review == nil ? "本机动作记录.txt":"千问动作与心理观察.txt"
  let target=dir.appendingPathComponent(name)
  NSWorkspace.shared.open(FileManager.default.fileExists(atPath:target.path) ? target:dir)
 }
 func run(_ withQwen:Bool){
  guard let url=file,!busy else{return}
  issue="";progress=0;status=withQwen ? "正在用本机千问 4 离线转写并解读":"正在本机提取眉眼、手势与声音轨迹"
  let task=Process(),pipe=Pipe(),token=UUID()
  id=token;job=task
  task.executableURL=base.appendingPathComponent("v/bin/python")
  task.arguments=[base.appendingPathComponent("本机分析.py").path,url.path,String(offset),withQwen ? "qwen":"local"]
  task.currentDirectoryURL=base
  var env=ProcessInfo.processInfo.environment
  env["PATH"]="/Users/ovo/.local/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
  env["PYTHONUTF8"]="1";env["PYTHONNOUSERSITE"]="1"
  task.environment=env;task.standardOutput=pipe;task.standardInput=FileHandle.nullDevice;task.standardError=FileHandle.nullDevice
  do{try task.run()}catch{issue="分析程序未能启动。请检查桌面的声迹工程目录。";status="";job=nil;return}
  DispatchQueue.global(qos:.userInitiated).async { [weak self] in
   var buf=Data()
   while true{
    let d=pipe.fileHandleForReading.availableData
    if d.isEmpty {break}
    buf.append(d)
    while let end=buf.firstIndex(of:10){
     let line=Data(buf.prefix(upTo:end));buf.removeSubrange(...end)
     guard let r=try? JSONDecoder().decode(Response.self,from:line) else{continue}
     DispatchQueue.main.async { [weak self] in
      guard let s=self,s.id==token else{return}
      if let x=r.progress{s.progress=x}
      if let x=r.done{s.track=x;s.status="";s.job=nil}
      if let x=r.error{s.issue=x;s.status="";s.job=nil}
     }
    }
   }
   task.waitUntilExit()
   DispatchQueue.main.async { [weak self] in
    if let s=self,s.id==token,s.busy{s.issue="处理意外结束，请检查视频或本机千问服务后重试。";s.status="";s.job=nil}
   }
  }
 }
}
struct Player:NSViewRepresentable {
 let player:AVPlayer
 func makeNSView(context:Context)->AVPlayerView{
  let v=AVPlayerView();v.player=player;v.controlsStyle = .floating;v.videoGravity = .resizeAspect;v.showsFullScreenToggleButton=true
  return v
 }
 func updateNSView(_ v:AVPlayerView,context:Context){v.player=player}
}
