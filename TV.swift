// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

extension Booth {
    var feeds:[String]{windows.values.map(\.feed.displayName).sorted() + (tvOn ? ["Blackmagic · "+tvFeed.displayName] : [])}
    func stopTV(){
        endOutputTest(redraw:false)
        videoReceipt=""
        tvGeneration+=1
        stageRefresh?.invalidate();stageRefresh=nil
        activePort=nil;activeRate=0
        tvOn=false;tvBusy=false;tvMessage="Off"
        mixer.invalidate();tvQueue.async{self.mixer.reset();tvStop()}
    }

    func startTV(_ port:VideoPort,_ feed:Feed,_ preferred:Int,restoring:Int?=nil){
        endOutputTest()
        guard !scanning,!tvOn,!tvBusy,devices.contains(port),!port.busy,
              let fallback=port.rates.first else{return}
        let rate=port.rates.contains(preferred) ? preferred : fallback
        activePort=port;activeRate=rate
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
                // A slide may have been taken while Desktop Video opened the device.
                if let restoring,restoring != self.launchAttempt || self.program != nil || self.mode != nil {
                    self.stopTV()
                    self.launchStatus="Check Blackmagic output. Automatic startup was interrupted."
                    return
                }
                self.tvOn=true
                self.tvMessage="Sending "+feed.displayName+" to "+self.tvDestination
                self.changeVideoFeed(feed)
                if restoring != nil {self.finishLaunch()}
            }
        }
    }
    func changeVideoFeed(_ feed:Feed) {
        guard tvOn else{return}
        stageRefresh?.invalidate();stageRefresh=nil
        endOutputTest(redraw:false)
        videoReceipt=""
        tvFeed=feed;lyricOverlay=nil
        tvMessage="Sending "+feed.displayName+" to "+tvDestination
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
        if sendsMovieToTV,let image=movies.image{sendMovie(image);return}
        let token=tvGeneration, item=routed(tvFeed),revision=mixer.invalidate(),pattern=outputTest
        let fade=tvFeed == .audience && item?.deck.videoFile==nil && mode != .countdown ? layers.fade : 0
        DispatchQueue.main.async{
            guard self.tvOn,token==self.tvGeneration,self.mixer.current(revision) else{return}
            let image=pattern ?? item.flatMap{cue -> CGImage? in
                if self.tvFeed == .audience {return Self.tvImage(cue)}
                let renderer=ImageRenderer(content:LiveView(b:self,feed:self.tvFeed).frame(width:1920,height:1080))
                renderer.scale=1;renderer.isOpaque=true
                return renderer.cgImage
            }
            if item != nil && image == nil{self.tvFailure(5);return}
            let receipt=pattern != nil ? "Color bars" : image == nil ? "Black" : "Slide"
            self.tvQueue.async{
                let code=self.mixer.draw(image,pattern == nil ? fade : 0,revision,send:tvSend)
                DispatchQueue.main.async{
                    guard token==self.tvGeneration,self.mixer.current(revision) else{return}
                    if code != 0 {self.tvFailure(5);return}
                    self.videoReceipt=receipt+" accepted by driver"
                }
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
    var hardwareID:Int64=0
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
                detail:([link]+outputs).joined(separator:" · "),rates:modes,busy:busy != 0,hardwareID:tvPersistentID(i)))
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
                self.restoreVideoIfPending()
            }
        }
    }
    func releaseScan(){
        guard pendingVideo==nil else{return}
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
                    ForEach(Feed.allCases){f in Text(f.displayName).tag(Optional(f))}
                }.labelsHidden().frame(width:174)
            }
        }.padding(12).background(tile,in:RoundedRectangle(cornerRadius:10))
    }
}
private struct OutputMemory:View {
    @ObservedObject var b:Booth
    @State private var reviewed:LaunchOutputs?
    @State private var replacing=false
    @State private var forgetting=false

    var body:some View {
        VStack(alignment:.leading,spacing:6){
            HStack {
                Button("Save for launch"){
                    if b.launchProfile == nil {b.saveLaunchOutputs()} else {reviewed=b.currentOutputs;replacing=true}
                }.disabled(!b.needsOutputSave)
                .alert("Replace saved outputs?",isPresented:$replacing){
                    Button("Replace",role:.destructive){_ = b.saveReviewed(reviewed)}
                    Button("Cancel",role:.cancel){}
                } message:{Text(b.outputChange+"\nOnly active routes will reopen.")}
                Button("Restore saved outputs"){b.retrySavedOutputs()}
                    .disabled(!b.canRetryOutputs)
                Spacer()
                Button("Forget saved outputs"){forgetting=true}
                    .disabled(b.launchProfile==nil || b.tvBusy || b.locked)
                    .alert("Forget saved outputs?",isPresented:$forgetting){
                        Button("Forget",role:.destructive){b.forgetLaunchOutputs()}
                        Button("Cancel",role:.cancel){}
                    } message:{Text("Active outputs stay on. Next time Asaph will start with outputs off.")}
            }
            Text(b.recoveryInstruction).font(.caption).foregroundStyle(b.needsOutputSave ? Color.orange:muted)
                .fixedSize(horizontal:false,vertical:true)
            if let profile=b.launchProfile {
                Text("Saved · "+profile.summary).font(.caption).lineLimit(2).help(profile.summary)
            }
        }
    }
}

struct RoutePicker:View {
    @ObservedObject var b:Booth
    var guided=false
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
            if !guided {
                OutputMemory(b:b)
                Text("Off air only · Assignments take effect immediately.").font(.caption.bold()).foregroundStyle(amber)
            }
            if !b.launchStatus.isEmpty {
                Text(b.launchStatus).font(.caption).fixedSize(horizontal:false,vertical:true)
            }

            ScrollView{
                VStack(alignment:.leading,spacing:9){
                    if !guided {
                        DestinationList(b:b)
                        if b.launchProfile != nil && b.needsOutputSave {
                            Text(b.outputChange).font(.caption).foregroundStyle(amber).fixedSize(horizontal:false,vertical:true)
                        }
                        Text("Verify actual screens with labeled bars. If bars are missing, check input, cable and video mode.").font(.caption).foregroundStyle(muted)
                    }
                    Text("MAC DISPLAYS").captionStyle()
                    ForEach(NSScreen.screens,id:\.outputID){screen in
                        RouteRow(key:screen.labelKey,name:screen.localizedName,detail:screen.routeName(b.connections)+b.windowStatus(screen),
                                 status:screen.isMirrored ? "Mirrored" : b.canRoute(screen) ? nil : "Console",
                                 current:b.windows[screen.outputID]?.feed){b.route($0,to:screen)}
                    }
                    if !NSScreen.screens.contains(where:b.canRoute){
                        Text("Connect another display and select Extended Display in macOS Displays settings.").font(.callout).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                    }
                    Text("BLACKMAGIC VIDEO").captionStyle().padding(.top,6)
                    if b.tvOn || b.tvBusy {
                        RouteRow(key:b.tvLabelKey,name:b.tvDestination,detail:"1080p · "+(b.videoReceipt.isEmpty ? "Waiting for frame" : b.videoReceipt),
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
                }.disabled(b.volunteer).padding(.trailing,6).frame(maxWidth:.infinity,alignment:.leading)
            }.frame(minHeight:180,idealHeight:guided ? 300:250,maxHeight:guided ? 300:250)
            if !guided {
            Divider()
            if !b.feeds.isEmpty && !b.volunteer {
                HStack {
                    Button(b.outputTest == nil ? "Test all outputs · 10s" : "Stop test"){
                        if b.outputTest == nil {b.beginOutputTest(identify:true)} else {b.endOutputTest()}
                    }.disabled(b.outputTest == nil && !b.canTestOutputs)
                    Text(b.canTestOutputs || b.outputTest != nil ? "Off air only. Sends color bars to all active outputs." : "Clear Program and stop timers before testing.").font(.caption).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                }
            }
            Text("Stream sends standalone videos full screen and lyrics as lower thirds. Bypass the switcher key for video.").font(.callout).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            }
        }
        .onAppear{b.cancelLaunch();b.scanDisplays();b.scanPorts()}
        .onChange(of:b.currentOutputs){
            if let current=b.currentOutputs,b.launchProfile?.matchesActive(current)==true {b.launchStatus=""}
        }
        .onDisappear{b.endOutputTest();b.releaseScan()}
        .onReceive(Timer.publish(every:6,on:.main,in:.default).autoconnect()){_ in
            if !b.tvOn && !b.tvBusy {b.scanPorts()}
        }
    }
}

extension Booth {
    func installFeed(_ feed:Feed,in window:NSWindow){
        let view=NSHostingView(rootView:Output(b:self,feed:feed))
        view.sizingOptions=[]
        view.frame=window.contentLayoutRect
        view.autoresizingMask=[.width,.height]
        window.contentView=view
    }
    func windowHealth(_ screen:NSScreen)->(visible:Bool,detail:String){
        guard let w=windows[screen.outputID]?.window else{return (false,"Inactive")}
        guard w.screen?.outputID==screen.outputID else{return (false,"Wrong screen")}
        guard w.isVisible,let view=w.contentView,!view.bounds.isEmpty else{return (false,"Window hidden")}
        return w.occlusionState.contains(.visible) ? (true,"Window visible") : (false,"Window covered")
    }
    func windowStatus(_ screen:NSScreen)->String {
        windows[screen.outputID]==nil ? "":" · "+windowHealth(screen).detail
    }
    var canTestOutputs:Bool {
        program == nil && mode == nil && !tvBusy && !feeds.isEmpty && outputTest == nil
    }
    static func colorBars()->CGImage? {
        guard let ctx=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:7680,
            space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{return nil}
        for i in 0..<8 {
            ctx.setFillColor(red:i & 2 == 0 ? 1:0,green:i & 4 == 0 ? 1:0,blue:i & 1 == 0 ? 1:0,alpha:1)
            ctx.fill(CGRect(x:i*240,y:0,width:240,height:1080))
        }
        return ctx.makeImage()
    }
    func beginOutputTest(identify:Bool=false){
        guard canTestOutputs,let bars=Self.colorBars() else{return}
        outputTest=identify && tvOn ? Self.labeledBars(bars,"Blackmagic",tvFeed) ?? bars : bars
        // Bypass slide layout, media and SwiftUI transitions on both paths.
        for (feed,w) in windows.values {
            let pattern=identify ? Self.labeledBars(bars,w.screen?.setupName ?? "Mac display",feed) ?? bars : bars
            let view=NSImageView(frame:w.contentLayoutRect)
            view.image=NSImage(cgImage:pattern,size:NSSize(width:1920,height:1080))
            view.imageScaling = .scaleProportionallyUpOrDown
            view.autoresizingMask=[.width,.height]
            w.contentView=view;w.orderFrontRegardless();w.displayIfNeeded()
        }
        sendTV()
        testTimer=mainTimer(10,mode:.common){[weak self] in self?.endOutputTest();return false}
    }
    func endOutputTest(redraw:Bool=true){
        guard outputTest != nil else{return}
        testTimer?.invalidate();testTimer=nil;outputTest=nil
        for (feed,w) in windows.values {installFeed(feed,in:w);w.displayIfNeeded()}
        if redraw{sendTV()}
    }
}

// Stable identities only. Display and DeckLink enumeration order can change on reboot.
struct LaunchOutputs:Codable,Equatable {
    struct Screen:Codable,Equatable {
        let key:String
        let name:String
        let feed:Feed
        let width:Int
        let height:Int
        let rate:Int
        @MainActor func matches(_ screen:NSScreen)->Bool {
            guard screen.localizedName==name,screen.outputID != 0,
                  key.isEmpty || key==screen.labelKey,
                  let mode=CGDisplayCopyDisplayMode(screen.outputID) else{return false}
            return mode.pixelWidth==width && mode.pixelHeight==height &&
                (rate==0 || Int((mode.refreshRate*100).rounded())==rate)
        }
    }
    struct Video:Codable,Equatable {
        let model:String
        let id:Int64
        let feed:Feed
        let rate:Int
        func match(_ ports:[VideoPort])->VideoPort? {
            let candidates=ports.filter{$0.model==model && (id==0 || $0.hardwareID==id)}
            guard candidates.count==1,let port=candidates.first,!port.busy,port.rates.contains(rate) else{return nil}
            return port
        }
    }
    var screens:[Screen]
    var video:Video?
    var summary:String {
        var lines=screens.map{$0.feed.displayName+" → "+$0.name}
        if let video {lines.append(video.feed.displayName+" → "+video.model+" ("+VideoPort.hz(video.rate)+")")}
        return lines.joined(separator:"  ·  ")
    }
    // A partial restore must never replace an active route or depend on enumeration order.
    func includes(_ current:Self)->Bool {
        if let v=current.video {
            guard let video,video.model==v.model,video.rate==v.rate,video.feed==v.feed,
                  video.id==0 || video.id==v.id else{return false}
        }
        var remaining=screens
        for screen in current.screens {
            guard let index=remaining.firstIndex(where:{
                ($0.key.isEmpty || $0.key==screen.key) && $0.name==screen.name &&
                $0.feed==screen.feed && $0.width==screen.width && $0.height==screen.height &&
                ($0.rate==0 || $0.rate==screen.rate)
            }) else{return false}
            remaining.remove(at:index)
        }
        return true
    }
    func matchesActive(_ current:Self)->Bool {
        screens.count==current.screens.count && (video==nil)==(current.video==nil) && includes(current)
    }
    static let booth=Self(screens:[Screen(key:"",name:"BMD HDMI",feed:.stream,width:1920,height:1080,rate:3000)],
                          video:Video(model:"UltraStudio Monitor 3G",id:0,feed:.audience,rate:3000))
    static let key="launchOutputs.v1"
    static func load(defaults:UserDefaults = .standard)->Self? {
        if let data=defaults.data(forKey:key){
            guard let preset=try? JSONDecoder().decode(Self.self,from:data),
                  !preset.screens.isEmpty || preset.video != nil else{return nil}
            return preset
        }
        #if BOOTH_LOCAL
        return booth
        #else
        return nil
        #endif
    }
    func store(_ defaults:UserDefaults = .standard) {
        if let data=try? JSONEncoder().encode(self){defaults.set(data,forKey:Self.key)}
    }
}
extension VideoPort {
    var model:String {
        let suffix=" #"+String(index+1)
        return name.hasSuffix(suffix) ? String(name.dropLast(suffix.count)) : name
    }
}
extension Booth {
    var currentOutputs:LaunchOutputs? {
        var screens=[LaunchOutputs.Screen]()
        for screen in NSScreen.screens {
            guard let feed=windows[screen.outputID]?.feed,canRoute(screen),
                  let mode=CGDisplayCopyDisplayMode(screen.outputID) else{continue}
            screens.append(.init(key:screen.labelKey,name:screen.localizedName,feed:feed,
                                 width:mode.pixelWidth,height:mode.pixelHeight,rate:Int((mode.refreshRate*100).rounded())))
        }
        guard screens.count==windows.count,!tvBusy,!tvOn || activePort != nil else{return nil}
        let video:LaunchOutputs.Video? = tvOn ? activePort.map{
            .init(model:$0.model,id:$0.hardwareID,feed:tvFeed,rate:activeRate)
        } : nil
        return LaunchOutputs(screens:screens,video:video)
    }
    var needsOutputSave:Bool {
        guard !locked,!volunteer,pendingVideo==nil,!feeds.isEmpty,outputTest==nil,let current=currentOutputs else{return false}
        return launchProfile?.matchesActive(current) != true
    }
    var canRetryOutputs:Bool {
        guard setupReady,pendingVideo==nil,let saved=launchProfile,let current=currentOutputs else{return false}
        return saved.includes(current) && !saved.matchesActive(current)
    }
    @discardableResult func saveLaunchOutputs(defaults:UserDefaults = .standard)->Bool{
        guard !locked,!volunteer,pendingVideo==nil,!feeds.isEmpty,outputTest==nil,let profile=currentOutputs else{
            launchStatus="Check display assignments before saving.";return false
        }
        profile.store(defaults)
        guard LaunchOutputs.load(defaults:defaults)==profile else{
            launchStatus="Check settings. Outputs could not be saved.";return false
        }
        cancelLaunch()
        launchProfile=profile
        launchStatus=""
        return true
    }
    func cancelLaunch(){
        launchAttempt+=1;pendingVideo=nil
    }
    func forgetLaunchOutputs(defaults:UserDefaults = .standard){
        guard !locked,!volunteer else{return}
        cancelLaunch()
        LaunchOutputs(screens:[],video:nil).store(defaults)
        launchProfile=nil;launchStatus=""
    }
    func scheduleLaunchOutputs(){
        cancelLaunch()
        guard launchProfile != nil,!locked else{return}
        let token=launchAttempt
        DispatchQueue.main.asyncAfter(deadline:.now()+0.5){[weak self] in
            self?.launchWhenReady(token,remaining:40)
        }
    }
    func launchWhenReady(_ token:Int,remaining:Int){
        guard token==launchAttempt,let preset=launchProfile,program==nil,mode==nil,
              !outputs,windows.isEmpty,!tvOn,!tvBusy else{return}
        guard NSApp.mainWindow?.screen != nil else{
            if remaining>0 {
                DispatchQueue.main.asyncAfter(deadline:.now()+0.25){[weak self] in
                    self?.launchWhenReady(token,remaining:remaining-1)
                }
            }else{launchStatus="Check the console display before opening outputs."}
            return
        }
        applySavedOutputs(preset)
    }
    func retrySavedOutputs(){
        guard canRetryOutputs,let preset=launchProfile else{return}
        cancelLaunch()
        applySavedOutputs(preset)
    }
    private func applySavedOutputs(_ preset:LaunchOutputs){
        launchStatus=""
        for spec in preset.screens {
            let matches=NSScreen.screens.filter{spec.matches($0)}
            guard matches.count==1,let screen=matches.first,canRoute(screen) else{
                launchStatus+="Check \(spec.name) in Displays (\(spec.width)×\(spec.height), \(VideoPort.hz(spec.rate))). "
                continue
            }
            if let active=windows[screen.outputID] {
                if active.feed != spec.feed {launchStatus+="Check "+spec.name+". "}
                continue
            }
            route(spec.feed,to:screen)
        }
        if let video=preset.video,!tvOn {
            pendingVideo=video
            scanPorts()
        }else{finishLaunch()}
    }
    func restoreVideoIfPending(){
        guard let spec=pendingVideo else{return}
        pendingVideo=nil
        guard !tvOn,!tvBusy,program==nil,mode==nil else{return}
        guard let port=spec.match(devices) else{
            launchStatus+="Check \(spec.model) availability and \(VideoPort.hz(spec.rate)) support. "
            if !outputs{releaseScan()}
            return
        }
        UserDefaults.standard.set(spec.rate,forKey:"tvRate")
        startTV(port,spec.feed,spec.rate,restoring:launchAttempt)
        if !outputs{releaseScan()}
    }
    func finishLaunch(){
        guard let profile=launchProfile,launchStatus.isEmpty else{return}
        if let current=currentOutputs,profile.matchesActive(current){return}
        launchStatus="Check outputs. Some saved routes could not reopen."
    }
}
