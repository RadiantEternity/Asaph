// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

extension Booth {
    var feeds:[String]{windows.values.map(\.feed.rawValue).sorted() + (tvOn ? ["Blackmagic · "+tvFeed.rawValue] : [])}
    func stopTV(){
        tvGeneration+=1
        stageRefresh?.invalidate();stageRefresh=nil
        tvOn=false;tvBusy=false;tvMessage="Off"
        mixer.invalidate();tvQueue.async{self.mixer.reset();tvStop()}
    }

    func startTV(_ port:VideoPort,_ feed:Feed,_ preferred:Int){
        guard !scanning,!tvOn,!tvBusy,devices.contains(port),!port.busy,
              let fallback=port.rates.first else{return}
        let rate=port.rates.contains(preferred) ? preferred : fallback
        tvFeed=feed
        tvLabelKey="video-"+port.name
        tvDestination=port.name+" · "+VideoPort.hz(rate)
        tvGeneration+=1
        let token=tvGeneration
        tvBusy=true;tvMessage="Opening output…"
        tvQueue.async{
            let code=tvStart(port.index,Int32(rate))
            DispatchQueue.main.async{
                guard token==self.tvGeneration else{return}
                self.tvBusy=false
                if code != 0{self.tvFailure(code);return}
                self.tvOn=true
                self.tvMessage="Sending "+feed.rawValue+" to "+self.tvDestination
                self.changeVideoFeed(feed)
            }
        }
    }
    func changeVideoFeed(_ feed:Feed) {
        guard tvOn else{return}
        stageRefresh?.invalidate();stageRefresh=nil
        tvFeed=feed;lyricOverlay=nil
        tvMessage="Sending "+feed.rawValue+" to "+tvDestination
        if feed == .stage {
            stageRefresh=mainTimer(1){[weak self] in
                guard let self,self.tvOn,self.tvFeed == .stage else{return false}
                self.sendTV();return true
            }
        }
        sendTV()
    }
    func tvFailure(_ code:Int32){
        stopTV()
        switch code{
        case 1:tvMessage="Desktop Video unavailable. Check the Blackmagic driver on the booth Mac."
        case 2:tvMessage="Device unavailable. Refresh outputs and check Desktop Video Setup."
        case 3:tvMessage="Cannot open video mode. Release the device in other apps and check the rate."
        case 6:tvMessage="A Blackmagic output is already active."
        default:tvMessage="TV frame failed. Check the device and reopen output."
        }
        if !outputs{error=tvMessage}
    }
    @MainActor static func tvImage(_ cue:Cue)->CGImage?{
        let renderer=ImageRenderer(content:Frame(cue:cue).frame(width:1920,height:1080))
        renderer.scale=1
        renderer.isOpaque=true
        return renderer.cgImage
    }
    func sendTV(){
        guard tvOn else{return}
        if tvFeed == .audience,layers.background,program?.deck.videoFile != nil,let image=movies.image{sendMovie(image);return}
        let token=tvGeneration, item=routed(tvFeed),revision=mixer.invalidate()
        let fade=tvFeed == .audience && item?.deck.videoFile==nil && mode != .countdown ? layers.fade : 0
        DispatchQueue.main.async{
            guard self.tvOn,token==self.tvGeneration,self.mixer.current(revision) else{return}
            let image=item.flatMap{cue -> CGImage? in
                if self.tvFeed == .audience {return Self.tvImage(cue)}
                let renderer=ImageRenderer(content:LiveView(b:self,feed:self.tvFeed).frame(width:1920,height:1080))
                renderer.scale=1;renderer.isOpaque=true
                return renderer.cgImage
            }
            if item != nil && image == nil{self.tvFailure(5);return}
            self.tvQueue.async{
                let code=self.mixer.draw(image,fade,revision,send:tvSend)
                if code != 0{DispatchQueue.main.async{if token==self.tvGeneration{self.tvFailure(5)}}}
            }
        }
    }
}

struct VideoPort:Identifiable,Equatable,Sendable {
    let index:Int32
    let generation:Int
    let name:String
    let detail:String
    let rates:[Int]
    let busy:Bool
    var id:Int32 {index}
    static let modes=[5994,6000,5000,2997,3000,2500,2400,2398]
    static func hz(_ rate:Int)->String { String(format:"%.2f Hz",Double(rate)/100) }
    static func scan(_ generation:Int)->(Bool,[Self]) {
        let count=tvScan()
        guard count>=0 else{return (false,[])}
        var ports=[Self]()
        for i in 0..<count {
            var name=[CChar](repeating:0,count:512)
            var connections:Int32=0,bus:Int32=0,busy:Int32=0
            guard tvDescribe(i,&name,512,&connections,&bus,&busy)==1 else{continue}
            let text=String(decoding:name.prefix(while:{$0 != 0}).map{UInt8(bitPattern:$0)},as:UTF8.self)
            let outputs=["SDI","HDMI","Optical SDI","Component","Composite","S-Video"].enumerated()
                .compactMap{(connections & (1 << $0.offset)) != 0 ? $0.element : nil}
            let link=["Blackmagic","Thunderbolt","PCIe","USB"][Int(bus)]
            let modes=Self.modes.filter{tvSupports(i,Int32($0))==1}
            let label=text.isEmpty ? "Blackmagic" : text
            ports.append(Self(index:i,generation:generation,name:"\(label) #\(i+1)",
                detail:([link]+outputs).joined(separator:" · "),rates:modes,busy:busy != 0))
        }
        return (true,ports)
    }
}

extension NSScreen {
    var outputID:CGDirectDisplayID { (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0 }
    var labelKey:String {
        guard let uuid=CGDisplayCreateUUIDFromDisplayID(outputID)?.takeRetainedValue() else{return "display-\(outputID)"}
        return "display-"+(CFUUIDCreateString(nil,uuid) as String)
    }
    var isMirrored:Bool { outputID==0 || CGDisplayIsInMirrorSet(outputID) != 0 }
    func routeName(_ connections:[UInt32:String])->String {
        let id=outputID
        let link=CGDisplayIsBuiltin(id) != 0 ? "Built-in" : connections[id] ?? "External"
        let mode=CGDisplayCopyDisplayMode(id)
        let rate=mode?.refreshRate ?? 0
        let hz=rate>0 ? String(format:" · %.2f Hz",rate) : ""
        let number=(NSScreen.screens.firstIndex(of:self) ?? 0)+1
        return "\(number). \(localizedName) · \(link) · \(mode?.pixelWidth ?? CGDisplayPixelsWide(id))×\(mode?.pixelHeight ?? CGDisplayPixelsHigh(id))"+hz
    }
}

enum MonitorLinks {
    static func parse(_ data:Data)->[UInt32:String] {
        guard let json=try? JSONSerialization.jsonObject(with:data) as? [String:Any],
              let cards=json["SPDisplaysDataType"] as? [[String:Any]] else{return [:]}
        var result=[UInt32:String]()
        for card in cards {
            for display in card["spdisplays_ndrvs"] as? [[String:Any]] ?? [] {
                guard let key=display["_spdisplays_displayID"] as? String,let id=UInt32(key),
                      let kind=(display["spdisplays_connection_type"] as? String)?.lowercased() else{continue}
                if kind.contains("hdmi"){result[id]="HDMI"}
                else if kind.contains("thunderbolt"){result[id]="Thunderbolt"}
                else if kind.contains("displayport"){result[id]="DisplayPort"}
                else if kind.contains("usb"){result[id]="USB"}
                else if kind.contains("airplay"){result[id]="AirPlay"}
            }
        }
        return result
    }
    static func read()->[UInt32:String] {
        let task=Process(),pipe=Pipe()
        task.executableURL=URL(fileURLWithPath:"/usr/sbin/system_profiler")
        task.arguments=["SPDisplaysDataType","-json","-timeout","5"]
        task.standardOutput=pipe;task.standardError=FileHandle.nullDevice
        guard (try? task.run()) != nil else{return [:]}
        let data=pipe.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        return parse(data)
    }
}
extension Booth {
    func scanDisplays(){
        let ids=NSScreen.screens.map(\.outputID)
        Task {
            let links=await Task.detached(priority:.utility){MonitorLinks.read()}.value
            if ids==NSScreen.screens.map(\.outputID){connections=links}
        }
    }
    func scanPorts(){
        guard !scanning,!tvOn,!tvBusy else{return}
        scanning=true;scanGeneration+=1
        let generation=scanGeneration
        tvQueue.async {
            let (ready,ports)=VideoPort.scan(generation)
            DispatchQueue.main.async{
                guard self.scanGeneration==generation else{return}
                self.driverReady=ready;self.devices=ports;self.scanning=false
            }
        }
    }
    func releaseScan(){
        scanGeneration+=1;scanning=false;devices=[]
        tvQueue.async{tvForget()}
    }
}


private struct RouteRow:View {
    let key:String
    let name:String
    let detail:String
    let status:String?
    let current:Feed?
    let assign:@MainActor @Sendable (Feed?)->Void
    @State private var editing=false
    @State private var draft=""
    @AppStorage("outputLabels") private var labels=Data()
    private var names:[String:String]{(try? JSONDecoder().decode([String:String].self,from:labels)) ?? [:]}
    var body:some View {
        HStack(spacing:10) {
            VStack(alignment:.leading,spacing:3) {
                HStack(spacing:6) {
                    Text(names[key] ?? name).fontWeight(.semibold).lineLimit(1)
                    Button {draft=names[key] ?? "";editing=true} label:{Image(systemName:"pencil")}
                        .buttonStyle(.plain).foregroundStyle(muted).help("Name this output")
                        .popover(isPresented:$editing){
                            VStack(alignment:.leading,spacing:10){
                                Text("Output name").font(.headline)
                                TextField("Main TVs or switcher",text:$draft).textFieldStyle(.roundedBorder)
                                HStack{
                                    Button("Cancel"){editing=false}
                                    Spacer()
                                    Button("Save"){
                                        var next=names
                                        next[key]=draft.clean.isEmpty ? nil : String(draft.clean.prefix(40))
                                        if let data=try? JSONEncoder().encode(next){labels=data}
                                        editing=false
                                    }.keyboardShortcut(.defaultAction)
                                }
                            }.padding(15).frame(width:265)
                        }
                }
                Text(detail).font(.caption).foregroundStyle(muted).lineLimit(2)
            }
            Spacer()
            if let status {Text(status).foregroundStyle(muted)}
            else {
                Picker("Feed for "+name,selection:Binding<Feed?>(get:{current},set:{ value in assign(value) })){
                    Text("Off").tag(Feed?.none)
                    ForEach(Feed.allCases){f in Text(f.rawValue).tag(Optional(f))}
                }.labelsHidden().frame(width:174)
            }
        }.padding(12).background(tile,in:RoundedRectangle(cornerRadius:10))
    }
}
struct RoutePicker:View {
    @ObservedObject var b:Booth
    @AppStorage("tvRate") var rate=5994
    @State private var advanced=false
    var ports:[VideoPort]{b.devices.filter{!$0.busy && !$0.rates.isEmpty}}
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            HStack{
                Text("Outputs").font(.title.bold())
                Spacer()
                if b.scanning && b.devices.isEmpty {ProgressView().controlSize(.small)}
                Button("Refresh"){b.scanDisplays();b.scanPorts()}.disabled(b.scanning)
            }
            Text("Choose what each screen shows. Changes go live immediately.").foregroundStyle(muted)
            ScrollView{
                VStack(alignment:.leading,spacing:9){
                    Text("MAC DISPLAYS").captionStyle()
                    ForEach(NSScreen.screens,id:\.outputID){screen in
                        RouteRow(key:screen.labelKey,name:screen.localizedName,detail:screen.routeName(b.connections),
                                 status:screen.isMirrored ? "Mirrored" : b.canRoute(screen) ? nil : "Console",
                                 current:b.windows[screen.outputID]?.feed){b.route($0,to:screen)}
                    }
                    if !NSScreen.screens.contains(where:b.canRoute){
                        Text("Connect another display and select Extended Display in macOS Displays settings.").font(.callout).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                    }
                    Text("BLACKMAGIC VIDEO").captionStyle().padding(.top,6)
                    if b.tvOn || b.tvBusy {
                        RouteRow(key:b.tvLabelKey,name:b.tvDestination,detail:"1080p · Video only",
                                 status:b.tvBusy ? "Connecting…" : nil,current:b.tvFeed){feed in
                            if let feed {b.changeVideoFeed(feed)} else {b.stopTV();b.scanPorts()}
                        }
                        if b.tvBusy {Button("Cancel connection"){b.stopTV();b.scanPorts()}}
                    }else{
                        ForEach(b.devices){port in
                            let choice=port.rates.contains(rate) ? rate : port.rates.first
                            let hz=choice.map(VideoPort.hz) ?? ""
                            RouteRow(key:"video-"+port.name,name:port.name,detail:port.detail+(hz.isEmpty ? "" : " · 1080p "+hz),
                                     status:port.busy ? "In use" : choice==nil ? "No 1080p mode" : nil,current:nil){feed in
                                if let feed {b.startTV(port,feed,rate)}
                            }
                        }
                        if b.devices.isEmpty {
                            Text(b.scanning ? "Checking devices…" : b.driverReady ? "No playback device connected." : "No playback device detected. Blackmagic devices require Desktop Video.").font(.callout).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                        }
                        if !ports.isEmpty {
                            DisclosureGroup("Advanced · 1080p video only",isExpanded:$advanced){
                                Picker("Preferred frame rate",selection:$rate){
                                    ForEach(VideoPort.modes.filter{r in ports.contains{$0.rates.contains(r)}} ,id:\.self){r in
                                        Text(VideoPort.hz(r)).tag(r)
                                    }
                                    if !ports.contains(where:{$0.rates.contains(rate)}){Text("Automatic").tag(rate)}
                                }.fixedSize()
                            }
                        }
                        if b.tvMessage != "Off" {Text(b.tvMessage).foregroundStyle(.orange)}
                    }
                }.padding(.trailing,6).frame(maxWidth:.infinity,alignment:.leading)
            }.frame(height:300)
            Divider()
            Text("Audience shows full slides. Stage shows current and next lines. Stream sends lower thirds on black to a switcher.").font(.callout).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
        }
        .onAppear{b.scanDisplays();b.scanPorts()}
        .onDisappear{b.releaseScan()}
        .onReceive(Timer.publish(every:6,on:.main,in:.default).autoconnect()){_ in
            if !b.tvOn && !b.tvBusy {b.scanPorts()}
        }
    }
}
