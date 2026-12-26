import SwiftUI
import AppKit
import UniformTypeIdentifiers
struct Main:View {
 @ObservedObject var s:Session
 @State private var over=false
 @State private var trace=true
 var body:some View{
  Group{
  if let tr=s.track,!s.detailed { Studio(s:s,tr:tr,live:s.live).id(tr.folder) }else{
  VStack(spacing:0){
   HStack(spacing:15){
    Emblem();Text("声迹").font(.system(size:21,weight:.semibold))
    Divider().frame(height:18)
    Text("面部、手势与声音分析").foregroundStyle(pale)
    Spacer()
    Text("千问 4 · 纯本机离线").foregroundStyle(mint).font(.system(size:12,weight:.medium))
    if s.file != nil {
     if s.track != nil {Button("实时追踪"){s.detailed=false}.buttonStyle(Action(filled:true))}
     Button{s.choose()}label:{Label("换个视频",systemImage:"folder")}.buttonStyle(Action())
     Button{s.clear()}label:{Image(systemName:"xmark.circle").font(.system(size:18))}.buttonStyle(.plain).help("返回首页")
    }
   }.padding(.horizontal,28).frame(height:68)
   if let file=s.file{
    GeometryReader{g in
     HStack(alignment:.top,spacing:22){
      VStack(alignment:.leading,spacing:14){
       HStack{
        Text(file.lastPathComponent).fontWeight(.medium).truncationMode(.middle).lineLimit(1)
        Spacer()
        if let tr=s.track,tr.total>90 {
         Picker("",selection:Binding(get:{s.offset},set:{s.part($0)})){
          ForEach(0..<Int(ceil(tr.total/90)),id:\.self){i in Text(stamp(Double(i*90))+" 起").tag(i*90)}
         }.labelsHidden().frame(width:126).disabled(s.busy)
        }
        Toggle("面部与手部标记",isOn:$trace).toggleStyle(.switch).controlSize(.small)
        Picker("",selection:Binding(get:{s.speed},set:{s.applySpeed($0)})){Text("0.25×").tag(Float(0.25));Text("0.5×").tag(Float(0.5));Text("1×").tag(Float(1))}.pickerStyle(.segmented).labelsHidden().frame(width:148)
       }
       Player(player:s.player).frame(maxWidth:.infinity,maxHeight:.infinity).background(.black).overlay{if trace,let tr=s.track{Trace(tr:tr,live:s.live)}}.clipShape(RoundedRectangle(cornerRadius:12))
       if let tr=s.track{
        Signal(tr:tr,live:s.live,s:s)
        Text("唇间距与嘴宽按两眼外眼角间距换算。眉眼、嘴角为动作值，范围 0–100。音轨包含全场声音。").font(.system(size:11)).foregroundStyle(pale).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
       }
      }.frame(width:g.size.width*0.556)
      VStack(alignment:.leading,spacing:0){
       if s.busy{
        VStack(alignment:.leading,spacing:14){
         HStack{ProgressView().controlSize(.small);Text(s.status);Spacer();Button("取消"){s.stop();if s.track==nil{s.clear()}}}
         if s.track == nil{ProgressView(value:s.progress).tint(mint)}else{Text("全程使用本机离线转写与千问 4 模型，完成后自动缓存。").font(.caption).foregroundStyle(pale)}
        }.padding(20)
       }
       if !s.issue.isEmpty{
        VStack(alignment:.leading,spacing:12){
         Text(s.issue).foregroundStyle(gold).fixedSize(horizontal:false,vertical:true)
         Button("重试"){s.run(s.track != nil)}.buttonStyle(Action())
        }.padding(20)
       }
       if let tr=s.track,!s.busy,s.issue.isEmpty{Notes(s:s,tr:tr).id(tr.folder)}
       Spacer(minLength:0)
      }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).background(panel,in:RoundedRectangle(cornerRadius:16))
     }
    }.padding(.horizontal,28)
    HStack{
     Text("紧张、犹豫、停顿或单个动作不能证明说谎 · 全程本机处理，不上传云端").foregroundStyle(pale)
     Spacer()
     if file == base.appendingPathComponent("示例/dario.mp4") {Link("示例来源 ↗",destination:URL(string:"https://x.com/kimmonismus/status/1899444649317527927")!).foregroundStyle(mint)}
     if s.track?.review != nil {Button("打开报告"){s.report()}.buttonStyle(.plain).foregroundStyle(mint)}
     if s.track != nil{Button("查看本地数据"){NSWorkspace.shared.open(URL(fileURLWithPath:s.track!.folder))}.buttonStyle(.plain).foregroundStyle(mint)}
    }.font(.system(size:12)).padding(.horizontal,28).frame(height:46)
   }else{Start(s:s)}
  }}}.frame(minWidth:970,minHeight:s.detailed ? 666:550).background(ink).preferredColorScheme(.dark)
   .overlay{if over{RoundedRectangle(cornerRadius:18).stroke(mint,lineWidth:4).allowsHitTesting(false)}}
   .onDrop(of:[UTType.fileURL],isTargeted:$over){items in
    guard let item=items.first else{return false}
    item.loadDataRepresentation(forTypeIdentifier:UTType.fileURL.identifier){data,_ in
     if let data=data,let url=URL(dataRepresentation:data,relativeTo:nil){DispatchQueue.main.async{s.load(url)}}
    };return true
   }
 }
}
class Delegate:NSObject,NSApplicationDelegate{
 let state=Session()
 var win:NSWindow!
 func applicationDidFinishLaunching(_ note:Notification){
  let menu=NSMenu(),appMenu=NSMenu(),fileMenu=NSMenu(),edit=NSMenu()
  menu.addItem(withTitle:"声迹",action:nil,keyEquivalent:"").submenu=appMenu
  appMenu.addItem(withTitle:"退出声迹",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
  menu.addItem(withTitle:"文件",action:nil,keyEquivalent:"").submenu=fileMenu
  fileMenu.addItem(withTitle:"打开视频…",action:#selector(choose),keyEquivalent:"o").target=self
  fileMenu.addItem(withTitle:"关闭",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
  menu.addItem(withTitle:"编辑",action:nil,keyEquivalent:"").submenu=edit
  edit.addItem(withTitle:"复制",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
  NSApp.mainMenu=menu
  let rect=NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1200,height:800)
  win=NSWindow(contentRect:NSRect(x:0,y:0,width:min(1170,rect.width-40),height:min(676,rect.height-42)),styleMask:[.titled,.resizable,.closable,.miniaturizable],backing:.buffered,defer:false)
  win.title="声迹";win.titleVisibility = .hidden; win.titlebarAppearsTransparent=true;win.appearance=NSAppearance(named:.darkAqua)
  win.backgroundColor=NSColor(red:0.048,green:0.065,blue:0.079,alpha:1)
  win.contentView=NSHostingView(rootView:Main(s:state))
  win.contentMinSize=NSSize(width:970,height:550);win.center();win.makeKeyAndOrderFront(nil)
  NSApp.activate(ignoringOtherApps:true)
 }
 @objc func choose(){state.choose()}
 func application(_ app:NSApplication,open urls:[URL]){if let u=urls.first{state.load(u);win?.makeKeyAndOrderFront(nil)}}
 func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
 func applicationWillTerminate(_ note:Notification){state.stop()}
}
let app=NSApplication.shared
let delegate=Delegate()
app.setActivationPolicy(.regular)
app.delegate=delegate
app.run()
