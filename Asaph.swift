// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import AppKit
import UniformTypeIdentifiers

// Dynamic colors are restricted to operator controls. The video feeds stay fixed.
func deskColor(_ day:Int,_ night:Int)->Color {
    Color(nsColor:NSColor(name:nil){appearance in
        let rgb=appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ? night : day
        return NSColor(srgbRed:CGFloat(rgb>>16)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
    })
}
let mint=deskColor(0x006951,0x63E6C0)
let screenMint=Color(red:0.38,green:0.91,blue:0.77)
let surface=deskColor(0xFFFFFF,0x181A21)
let base=deskColor(0xF2F3F7,0x0F1015)
let muted=deskColor(0x545A6B,0xB7BBC9)
let bugReportURL=URL(string:"https://github.com/RadiantEternity/Asaph/issues/new?template=bug.yml")!
let developerURL=URL(string:"https://www.radianteternity.org/")!
let themes=["Dusk","Ocean","Ember","Black"]
let samples=[
    Deck(title:"Welcome",slides:[Slide("Opening","Welcome\nWe're glad you're here")],theme:1),
    Deck(title:"Amazing Grace",slides:[
        Slide("Verse 1","Amazing grace! How sweet the sound\nThat saved a wretch like me!"),
        Slide("Verse 1","I once was lost, but now am found\nWas blind, but now I see."),
        Slide("Verse 2","’Twas grace that taught my heart to fear,\nAnd grace my fears relieved."),
        Slide("Verse 2","How precious did that grace appear\nThe hour I first believed!"),
        Slide("Verse 3","Through many dangers, toils and snares\nI have already come."),
        Slide("Verse 3","’Tis grace hath brought me safe thus far,\nAnd grace will lead me home.")]),
    Deck(title:"Psalm 23",slides:[Slide("Psalm 23:1 · WEB","A Psalm by David. The LORD is my shepherd;\nI shall lack nothing."),Slide("Psalm 23:2 · WEB","He makes me lie down in green pastures.\nHe leads me beside still waters.")],theme:2),
    Deck(title:"Prayer",slides:[Slide("Prayer","Let us pray")],theme:3),
    Deck(title:"Announcements",slides:[Slide("Closing","Join us next Sunday")],theme:1)]
struct Cue {
    let deck:Deck
    let index:Int
    var layers=Layers()
    var slide:Slide{deck.slides[index]}
    var next:String{deck.slides.indices.contains(index+1) ? deck.slides[index+1].text : "End of presentation"}
}
enum Feed:String,CaseIterable,Identifiable,Codable{
    case audience="Audience",stage="Stage",stream="Stream · Lower third"
    // Keep raw values stable for build 115 presets and session files.
    var displayName:String{self == .stream ? "Stream · Text + video" : rawValue}
    var id:String{rawValue}
}
@MainActor final class Booth:ObservableObject {
    #if ASAPH_TESTS
    nonisolated static let file=FileManager.default.temporaryDirectory.appendingPathComponent("AsaphTests/"+UUID().uuidString+"/library.json")
    #else
    nonisolated static let file=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Asaph Community/library.json")
    #endif
    var loadingLibrary=false
    @Published var library=Library(samples){didSet{queued=nil;if !loadingLibrary{save()}}}
    @Published var selected=samples[1].id{didSet{queued=nil}}
    let bin=MediaBin()
    let movies=MovieBus()
    var videoPending=false
    var lyricOverlay:CGImage?
    @Published var binOpen=false
    @Published var queued:Int?
    @Published var cueFirst=false{didSet{queued=nil}}
    let mixer=StillMixer()
    var revision=0
    @Published var showLayers=false
    @Published var layers=Layers(){didSet{updateRouting()}}
    let sound=SoundDesk()
    @Published var showService=false
    @Published var mode:RunMode?
    @Published var runTitle=""
    var runTimer:Timer?
    var automatic=false
    @Published var program:Cue?{didSet{
        if !automatic{queued=nil}
        if !automatic && mode != .speaker{haltRun()}
        cancelLaunch()
        endOutputTest(redraw:false);revision+=1;refreshMedia()
    }}
    let tvQueue=DispatchQueue(label:"church.asaph.video",qos:.userInitiated)
    var tvGeneration=0
    @Published var tvFeed:Feed = .audience
    @Published var tvDestination=""
    var tvLabelKey=""
    var stageRefresh:Timer?
    var testTimer:Timer?
    @Published var outputTest:CGImage?
    @Published var videoReceipt=""
    @Published var scanning=false
    @Published var devices=[VideoPort]()
    @Published var driverReady=false
    @Published var connections=[UInt32:String]()
    @Published var scanGeneration=0
    @Published var tvOn=false
    @Published var tvBusy=false
    @Published var tvMessage="Off"
    @Published var error=""
    @Published var editing:Deck?
    @Published var importing=false
    @Published var guidedSetup=false
    @Published var outputs=false {didSet{if !outputs {guidedSetup=false}}}
    private var firstLibrary=false
    @Published var listAction:ListAction?
    @Published var songs=false
    @Published var bibleOpen=false
    var bible:Bible?
    var lastReference="John 3:16–18"
    @Published var browsing=false
    @Published var query=""
    @Published var windows=[CGDirectDisplayID:(feed:Feed,window:NSWindow)]()
    @Published var result=""
    @Published var checking=false
    var openTransfer=false
    var outputsAfterCheck=false
    @Published var showCheck=false
    @Published var temporary:Deck?
    @Published var volunteer=false{didSet{if !volunteer{temporary=nil;syncSelection()}}}
    @Published var about=false
    @Published var saveFailed=false
    var lastBackup=Date.distantPast
    var fileRevision:Data?
    var locked=false
    var monitor:Any?
    @Published var launchProfile=LaunchOutputs.load()
    @Published var launchStatus=""
    var activePort:VideoPort?
    var activeRate=0
    @Published var pendingVideo:LaunchOutputs.Video?
    var launchAttempt=0
    var stateTimer:Timer?
    var lastDeskState:DeskState?
    @Published var previewFeed:Feed = .stream
    @Published var stateNotice=""


    var deck:Deck{if let temporary,temporary.id==selected{return temporary};return library.decks.first{$0.id==selected} ?? library.decks[0]}
    init(){
        if FileManager.default.fileExists(atPath:Self.file.path){
            do{
                guard let data=try LocalStore.read(Self.file) else{throw ImportError.unreadable}
                fileRevision=data
                let l=try Library.validated(data)
                let backup=Self.file.deletingLastPathComponent().appendingPathComponent("before-playlists.json")
                if let object=try JSONSerialization.jsonObject(with:data) as? [String:Any],object["order"] != nil,!FileManager.default.fileExists(atPath:backup.path){
                    try data.write(to:backup,options:.withoutOverwriting)
                }
                guard !l.decks.isEmpty,l.decks.allSatisfy({!$0.slides.isEmpty && themes.indices.contains($0.theme)}) else{throw ImportError.unreadable}
                do{try Vault.snapshot();lastBackup=Date()}catch{self.error="Backup failed. "+error.localizedDescription}
                loadingLibrary=true;library=l;loadingLibrary=false;selected=l.service.first?.id ?? l.decks[0].id
            }catch{locked=true;self.error="Library unavailable. Saving disabled to preserve the original file. \(error.localizedDescription)"}
        }else{firstLibrary=true;save()}
        NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main){[weak self] _ in
            // This notification is explicitly delivered by OperationQueue.main.
            MainActor.assumeIsolated {
                guard let self else{return}
                self.connections=[:]
                if self.outputs { self.scanDisplays() }
                self.refreshOutputWindows()
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.activeSpaceDidChangeNotification,object:nil,queue:.main){[weak self] _ in
            MainActor.assumeIsolated { self?.refreshOutputWindows() }
        }
    }

    // A Space change can leave every physical connection intact. Never retarget
    // an existing output to another display, even if macOS reuses its number.
    func refreshOutputWindows() {
        guard !windows.isEmpty else{return}
        let screens=NSScreen.screens
        reconcileWindows { id,window in
            guard let screen=screens.first(where:{$0.outputID==id}),canRoute(screen),
                  window.identifier?.rawValue==screen.labelKey else{return nil}
            return screen.frame
        }
    }
    func reconcileWindows(_ frame:(CGDirectDisplayID,NSWindow)->NSRect?) {
        var removed=false
        for (id,item) in windows {
            let window=item.window
            guard let target=frame(id,window) else {
                windows.removeValue(forKey:id)
                window.close()
                removed=true
                continue
            }
            if window.frame != target {window.setFrame(target,display:true)}
            window.orderFrontRegardless()
            window.displayIfNeeded()
        }
        if removed {
            endOutputTest()
            error="A display changed or became unavailable. Check affected routes in Outputs."
        }
    }
    func save(){
        guard !locked else{saveFailed=true;error="Saving is disabled. Restore a valid library in Check before editing.";return}
        do{
            try FileManager.default.createDirectory(at:Self.file.deletingLastPathComponent(),withIntermediateDirectories:true)
            if Date().timeIntervalSince(lastBackup)>900{
                do{try Vault.snapshot();lastBackup=Date()}catch{self.error="Backup failed. "+error.localizedDescription}
            }
            try LocalStore.commit(JSONEncoder().encode(library),to:Self.file,revision:&fileRevision)
            saveFailed=false
        }catch{saveFailed=true;self.error="Save failed. \(error.localizedDescription)"}
    }
    func add(_ d:Deck){
        var l=library
        if let i=l.decks.firstIndex(where:{$0.id==d.id}){l.decks[i]=d}
        else{l.decks.append(d);l.order.append(d.id)}
        library=l;selected=d.id;query=""
    }
    func syncSelection(){
        if !browsing && !library.order.contains(selected),let first=library.order.first{selected=first}
    }
    func take(_ i:Int){
        guard deck.slides.indices.contains(i) else{return}
        if let file=deck.asset ?? deck.slides[i].pageFile,!LocalStore.media(file) || !FileManager.default.isReadableFile(atPath:MediaBin.folder.appendingPathComponent(file).path){
            error="Missing media for "+deck.title+". Current output retained.";return
        }
        program=Cue(deck:deck,index:i)
    }
    func advance(_ offset:Int){
        guard temporary?.id==selected || browsing || !library.order.isEmpty else{return}
        if let p=program,p.deck.id==selected {
            if p.deck != deck{if offset>0{take(0)};return}
            take(p.index+offset)
        }else if offset>0{take(0)}
    }
    var legacy:URL{Self.file.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Selah/library.json")}
    func copyLibrary(){
        do{
            let all=try selahDecks(legacy)
            let fresh=all.filter{d in !library.decks.contains{$0.title==d.title && $0.slides==d.slides}}
            library.decks.append(contentsOf:fresh)
            query=""
            error="Copied \(fresh.count) presentations to Library. Service unchanged. Check lyrics and add any required credits before use."
        }catch{self.error=error.localizedDescription}
    }
    func pick(){
        let panel=NSOpenPanel()
        panel.allowsMultipleSelection=true
        panel.allowedContentTypes=["pro","txt","rtf","pdf"].compactMap{UTType(filenameExtension:$0)}
        guard !importing,!locked,!volunteer,panel.runModal() == .OK else{return}
        startImport(panel.urls)
    }
    func startImport(_ urls:[URL]) {
        guard !importing,!locked,!volunteer,!urls.isEmpty else{return}
        let original=selected,destination=library.current
        importing=true
        Task { await importFiles(urls,original:original,destination:destination) }
    }
    private func importFiles(_ urls:[URL],original:UUID,destination:UUID) async {
        defer{importing=false}
        var failed=[String]()
        var incoming=[Deck]()
        for url in urls{
            do{
                let deck=try await Task.detached(priority:.userInitiated){
                    try url.pathExtension.lowercased()=="pdf" ? Self.pdf(url) : loadDeck(url)
                }.value
                incoming.append(deck)
            }catch{failed.append(url.lastPathComponent)}
        }
        if let last=incoming.last {
            var updated=library
            updated.decks.append(contentsOf:incoming)
            if let index=updated.lists.firstIndex(where:{$0.id==destination}){
                updated.lists[index].order.append(contentsOf:incoming.map(\.id))
            }
            let pending=queued
            library=updated
            queued=pending
            if selected==original && program==nil && pending==nil && library.current==destination {selected=last.id;browsing=false}
        }
        if !failed.isEmpty && !saveFailed{error="Could not read \(failed.joined(separator:", ")). Check the format, file size and available disk space. PDFs must be unlocked, up to 128 MB and 150 pages."}
    }
    func closeAll(){
        cancelLaunch()
        endOutputTest(redraw:false)
        stopTV()
        for item in windows.values { item.window.close() }
        windows.removeAll()
    }
    func canRoute(_ screen:NSScreen)->Bool {
        NSScreen.screens.contains(screen) && !screen.isMirrored &&
        screen != NSApp.mainWindow?.screen && screen != NSScreen.screens.first
    }
    func route(_ feed:Feed?,to screen:NSScreen){
        endOutputTest()
        let id=screen.outputID
        guard let feed else {windows.removeValue(forKey:id)?.window.close();return}
        guard canRoute(screen) else{error="Display unavailable. Refresh Outputs and check the console and mirroring settings.";return}
        let w=windows[id]?.window ?? NSWindow(contentRect:screen.frame,styleMask:[.borderless],backing:.buffered,defer:false)
        w.isReleasedWhenClosed=false;w.backgroundColor = .black
        w.ignoresMouseEvents=true;w.level = .screenSaver
        w.identifier=NSUserInterfaceItemIdentifier(screen.labelKey)
        w.hidesOnDeactivate=false
        w.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.stationary,.ignoresCycle]
        installFeed(feed,in:w)
        w.setFrame(screen.frame,display:true);windows[id]=(feed,w);w.orderFrontRegardless()
        w.displayIfNeeded()
    }
    func check(_ ip:String){
        guard IPv4Address(ip) != nil else{result="Enter the switcher’s IPv4 address.";return}
        checking=true;result="Checking ATEM…"
        DispatchQueue.global().async{
            let p=Process(),pipe=Pipe()
            p.executableURL=Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("ATEM")
            p.arguments=[ip];p.standardOutput=pipe
            try? p.run()
            for _ in 0..<150 where p.isRunning{Thread.sleep(forTimeInterval:0.1)}
            if p.isRunning{p.terminate()}
            pipe.fileHandleForWriting.closeFile()
            let message=String(decoding:pipe.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self).clean
            DispatchQueue.main.async{self.result=message.isEmpty ? "ATEM check failed or timed out." : message;self.checking=false}
        }
    }
}
import Network
struct Artwork:View {
    let d:Deck
    var body:some View{
        GeometryReader{g in
            let w=g.size.width,h=g.size.height
            if let file=d.asset{
                if let img=MediaBin.image(MediaItem.isMovie(file) ? file+".jpg" : file){
                    Image(nsImage:img).resizable().scaledToFit().frame(width:w,height:h)
                }else{Color.black}
            }else if let file=d.motion{
                if let poster=MediaBin.image(file+".jpg"){
                    Image(nsImage:poster).resizable().scaledToFill().frame(width:w,height:h).clipped().overlay(.black.opacity(d.darkness))
                }else{Color.black}
            }else if let data=d.photo,let img=NSImage(data:data){
                Image(nsImage:img).resizable().scaledToFill().frame(width:w,height:h).clipped().overlay(.black.opacity(d.dim ?? 0.4))
            }else if d.theme==3{Color.black}
            else{
                let backdrop=Color(red:0.057,green:0.064,blue:0.09)
                let tint=[Color(red:0.37,green:0.36,blue:0.9),Color(red:0.25,green:0.77,blue:0.86),Color(red:1,green:0.62,blue:0.04)][d.theme]
                ZStack{
                    LinearGradient(colors:[Color(red:0.05,green:0.07,blue:0.18),tint.opacity(0.62),[Color(red:1,green:0.21,blue:0.37),Color(red:0.39,green:0.82,blue:1),Color(red:1,green:0.84,blue:0.04)][d.theme].opacity(0.8)],startPoint:.top,endPoint:.bottom)
                    Circle().fill(.white.opacity(0.23)).frame(width:w*0.105).position(x:w*0.74,y:h*0.67)
                    ForEach(0..<4){j in
                        Path{p in
                            p.move(to:CGPoint(x:0,y:h))
                            for i in 0...90 {
                                let x=Double(i)/90,k=Double(j)
                                let wave=sin(x*8+k*2)*0.085+sin(x*20+k)*0.025+sin(x*56+k)*0.009
                                p.addLine(to:CGPoint(x:w*x,y:h*(0.69+k*0.08+wave)))
                            }
                            p.addLine(to:CGPoint(x:w,y:h));p.closeSubpath()
                        }.fill(backdrop.opacity(0.42+Double(j)*0.16))
                    }
                }.background(backdrop)
            }
        }
    }
}
struct Frame:View{
    let cue:Cue?
    var feed:Feed = .audience
    var lyricsOnly=false
    var body:some View{
        GeometryReader{g in
            let w=g.size.width,h=g.size.height
            ZStack{
                if lyricsOnly{Color.black.opacity(cue?.deck.darkness ?? 0)}else{Color.black}
                if let c=cue {
                    if feed == .audience && !lyricsOnly && c.layers.background{
                        if let file=c.slide.pageFile,let image=MediaBin.image(file){
                            Image(nsImage:image).resizable().scaledToFit().frame(width:w,height:h)
                        }else{Artwork(d:c.deck)}
                    }
                    if feed == .stage{
                        VStack(spacing:h*0.04){
                            Text(Date(),style:.time).foregroundStyle(screenMint).font(.system(size:w*0.035))
                            words(c.slide.text,w*0.061).frame(height:h*0.43)
                            Divider().overlay(.gray)
                            words(c.next,w*0.042).foregroundStyle(screenMint).frame(height:h*0.28)
                        }
                    }else if !c.layers.text{if c.layers.branding{CanvasContent(c:c,extrasOnly:true)}}else if c.deck.scripture==true{ScriptureText(cue:c,lower:feed == .stream)}else if feed == .stream{
                        VStack{Spacer();words(c.slide.text,w*0.033).frame(height:h*0.23,alignment:.bottom).padding(.bottom,h*0.09)}
                    }else if c.deck.design != nil || c.slide.boxes != nil{CanvasContent(c:c)}else{words(c.slide.text,w*0.053).shadow(color:.black.opacity(0.75),radius:w*0.005).frame(height:h*0.81)}
                    if feed == .audience,c.layers.text,c.layers.branding,c.deck.scripture==true{CanvasContent(c:c,extrasOnly:true)}
                }
            }.frame(width:w,height:h).clipped()
        }.foregroundStyle(.white).environment(\.colorScheme,.dark)
    }
    func words(_ text:String,_ size:CGFloat)->some View{
        Text(text).font(.system(size:size,weight:.semibold)).multilineTextAlignment(.center).minimumScaleFactor(0.1).lineLimit(14).padding(.horizontal,size*1.4)
    }
}
struct Output:View{
    @ObservedObject var b:Booth
    let feed:Feed
    var body:some View{LiveView(b:b,feed:feed).boothCanvas().frame(maxWidth:.infinity,maxHeight:.infinity).background(.black).ignoresSafeArea()}
}
struct Tool:View{
    var title:String
    var icon:String
    var primary=false
    var action:()->Void
    @State private var hover=false
    init(_ title:String,_ icon:String,_ primary:Bool=false,action:@escaping()->Void){self.title=title;self.icon=icon;self.primary=primary;self.action=action}
    var body:some View{
        Button(action:action){
            HStack(spacing:6){Image(systemName:icon);if !title.isEmpty{Text(title)}}
                .font(.system(size:13,weight:.medium)).padding(.horizontal,11).frame(height:35)
                .foregroundStyle(primary ? base : Color.primary)
                .background(primary ? mint : hover ? Color.primary.opacity(0.13) : tile,in:RoundedRectangle(cornerRadius:10))
        }.buttonStyle(Touch()).onHover{hover=$0}.accessibilityLabel(title.isEmpty ? (icon=="chevron.left" ? "Previous slide" : "Next slide") : title)
    }
}
extension Text{
    func captionStyle()->some View{self.font(.system(size:11,weight:.bold)).tracking(1.1).foregroundStyle(muted)}
}
struct Console:View{
    @ObservedObject var b:Booth
    var body:some View{
        VStack(spacing:0){
            DeskHeader(b:b)
            Divider()
            HStack(spacing:0){
                DeskSidebar(b:b).frame(width:252).background(surface)
                Divider()
                if b.library.order.isEmpty && !b.browsing && b.temporary?.id != b.selected{
                    VStack(spacing:15){
                        Image(systemName:"music.note.list").font(.largeTitle).foregroundStyle(mint)
                        Text(b.library.name).font(.title2.bold())
                        Text("Add songs or presentations to get started.").foregroundStyle(muted)
                        Tool("Browse library","books.vertical",true){b.browsing=true;b.query=""}
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                }else{SlideWall(b:b)}
                Divider()
                ProgramRail(b:b).frame(minWidth:305,idealWidth:326,maxWidth:358).background(surface)
            }
            Divider()
            if b.binOpen{BinView(b:b,bin:b.bin);Divider()}
            DeskFooter(b:b)
        }.background(base).frame(minWidth:1090,minHeight:680)
        .sheet(isPresented:$b.about){AboutAsaph()}
        .sheet(isPresented:$b.showCheck,onDismiss:{
            if b.outputsAfterCheck{b.outputsAfterCheck=false;b.outputs=true}
        }){Checkup(b:b)}
        .sheet(item:$b.editing){d in Editor(b:b,d:d)}
        .sheet(isPresented:$b.outputs){Routing(b:b)}
        .sheet(item:$b.listAction){action in SetSheet(b:b,action:action)}
        .sheet(isPresented:$b.bibleOpen){ScripturePanel(b:b)}
        .sheet(isPresented:$b.songs){Songs(b:b)}
        .alert("Asaph",isPresented:Binding(get:{!b.error.isEmpty},set:{if !$0{b.error=""}})){Button("OK"){b.error=""}}message:{Text(b.error)}
    }
}
struct Editor:View{
    @ObservedObject var b:Booth
    @State var d:Deck
    @State var i=0
    @State var warning=""
    @State var studio=false
    var body:some View{
        VStack(alignment:.leading,spacing:16){
            HStack{Text("Presentation editor").font(.title2.bold());Spacer()
                Tool("Design slide","paintbrush",true){studio=true}
            }.sheet(isPresented:$studio){Studio(b:b,original:$d,d:d,i:i)}
            TextField("Presentation title",text:$d.title).textFieldStyle(.roundedBorder)
            if d.motion != nil{
                HStack{
                    Text("Motion • Dim \(Int(d.darkness*100))%")
                    Slider(value:Binding(get:{d.darkness},set:{d.dim=$0}),in:0...0.9,step:0.05)
                    Tool("Remove motion","xmark"){d.motion=nil;d.dim=nil}
                }
            }else{
            HStack{
                Picker("Background",selection:$d.theme){ForEach(themes.indices,id:\.self){i in Text(themes[i]).tag(i)}}.pickerStyle(.segmented).disabled(d.photo != nil)
                Tool(d.photo==nil ? "Photo" : "Remove photo","photo"){
                    if d.photo != nil{d.photo=nil;return}
                    let panel=NSOpenPanel();panel.allowedContentTypes=[.png,.jpeg,.heic]
                    if panel.runModal() == .OK,let url=panel.url{
                        guard let data=try? importBytes(url,limit:7_999_999),NSImage(data:data) != nil else{warning="Choose a photo smaller than 8 MB.";return}
                        d.photo=data;warning=""
                    }
                }
            }
            }
            HStack(spacing:20){
                VStack{
                    TextField("Section",text:Binding(get:{d.slides[i].label},set:{d.slides[i].label=$0})).textFieldStyle(.roundedBorder)
                    TextEditor(text:Binding(get:{d.slides[i].text},set:{d.slides[i].text=$0})).font(.title3).scrollContentBackground(.hidden).padding(6).background(base,in:RoundedRectangle(cornerRadius:8))
                }.id(i)
                Frame(cue:Cue(deck:d,index:i)).aspectRatio(16/9,contentMode:.fit).frame(width:340)
            }.frame(height:195)
            HStack{
                Tool("","chevron.left"){i-=1}.disabled(i==0)
                Text("\(i+1) / \(d.slides.count)").monospacedDigit()
                Tool("","chevron.right"){i+=1}.disabled(i==d.slides.count-1)
                Tool("Insert slide","plus"){d.slides.insert(Slide(d.slides[i].label,""),at:i+1);i+=1}
                Tool("Delete slide","trash"){let old=i;i=max(0,i-1);d.slides.remove(at:old)}.disabled(d.slides.count==1)
                Spacer()
            }
            Text(warning.isEmpty ? "Saved changes appear on output the next time you select a slide." : warning).foregroundStyle(muted)
            HStack{Spacer();Button("Cancel"){b.editing=nil}.keyboardShortcut(.cancelAction);Tool("Save","checkmark",true){b.add(d);b.editing=nil}.disabled(d.title.clean.isEmpty)}
        }.padding(24).frame(width:770)
    }
}
struct Songs:View{
    @ObservedObject var b:Booth
    @State var title=""
    @State var lyrics=""
    var body:some View{
        VStack(alignment:.leading,spacing:14){
            Text("SongSelect").font(.title.bold())
            Text("Sign in with your church account in your browser. Download lyrics as text or paste authorized lyrics below. Check credits and slide breaks before presenting.").fixedSize(horizontal:false,vertical:true)
            HStack{
                Link("Open SongSelect ↗",destination:URL(string:"https://songselect.ccli.com/")!)
                Spacer()
                Tool("Import text file","square.and.arrow.down"){b.songs=false;DispatchQueue.main.async{b.pick()}}
            }
            TextField("Song title",text:$title).textFieldStyle(.roundedBorder)
            Text("Use Verse 1, Chorus or Bridge on separate lines. Blank lines start new slides.").foregroundStyle(muted)
            TextEditor(text:$lyrics).font(.body).frame(height:200)
            HStack{Spacer();Button("Cancel"){b.songs=false}.keyboardShortcut(.cancelAction)
                Tool("Add to service","plus",true){
                    do{var d=try readText(lyrics,title);d.title=title;b.add(d);b.browsing=false;b.songs=false}
                    catch{b.songs=false;b.error=error.localizedDescription}
                }.disabled(title.clean.isEmpty || lyrics.clean.isEmpty)
            }
        }.padding(24).frame(width:540)
    }
}
struct Routing:View{
    @ObservedObject var b:Booth
    @AppStorage("atemIP") var ip=""
    @State private var promptSave=false
    @State private var reviewed:LaunchOutputs?
    @State private var initialRoutes:LaunchOutputs?
    private var shouldOfferSave:Bool {
        guard b.needsOutputSave,let current=b.currentOutputs else{return false}
        return initialRoutes?.matchesActive(current) != true
    }
    var body:some View{
        if b.volunteer {VolunteerOutputs(b:b)}
        else if b.guidedSetup {SetupAssistant(b:b)}
        else {manual}
    }
    private var manual:some View{
        VStack(alignment:.leading,spacing:16){
            RoutePicker(b:b)
            if Bundle.main.url(forAuxiliaryExecutable:"ATEM") != nil {
            Text("Blackmagic ATEM status").font(.headline)
            HStack{
                TextField("Switcher IPv4 address",text:$ip).textFieldStyle(.roundedBorder)
                Tool("Check status","network"){b.check(ip.clean)}.disabled(b.checking)
            }
            Text(b.result.isEmpty ? "Optional one-time status check. No switching commands." : b.result).foregroundStyle(mint)
            }
            HStack{
                Button("Setup Assistant"){b.openSetup()}.disabled(!b.setupReady)
                    .help("Clear Program and stop timers before starting setup.")
                Button("Close all outputs"){b.closeAll()}.disabled(b.volunteer).help("Switch away first. Closing can expose the desktop.");Spacer();Tool("Done","checkmark",true){
                    b.endOutputTest()
                    if shouldOfferSave {reviewed=b.currentOutputs;promptSave=true} else {b.outputs=false}
                }.keyboardShortcut(.cancelAction).disabled(b.tvBusy)}
        }
        .onAppear{initialRoutes=b.currentOutputs}
        .onChange(of:b.launchProfile){initialRoutes=b.currentOutputs}
        .interactiveDismissDisabled(shouldOfferSave || b.tvBusy)
        .alert("Save these outputs for next time?",isPresented:$promptSave){
            Button("This session only"){b.outputs=false}
            Button(b.launchProfile==nil ? "Save for launch":"Replace saved outputs"){
                if b.saveReviewed(reviewed){b.outputs=false}
            }
            Button("Cancel",role:.cancel){}
        } message:{
            Text(b.launchProfile==nil ? "This session only leaves automatic startup off." : b.outputChange+"\nThis session only keeps your previous setup.")
        }
        .padding(22).frame(width:586)
    }
}
extension Booth {
    var updateSafe: Bool {
        canTransfer && !showCheck && !showService && !showLayers && !about && !bibleOpen &&
        !outputs && !songs && editing == nil && listAction == nil && temporary == nil && error.isEmpty
    }
}
#if !ASAPH_TESTS
@main struct Asaph:App{
    @StateObject var b=Booth()
    #if ASAPH_UPDATES
    @ObservedObject private var updates = Updates.shared
    @AppStorage("checkAsaphUpdates") private var automatic = true
    #endif
    @AppStorage("appearance") var appearance="Dark"
    private var updateInProgress: Bool {
        #if ASAPH_UPDATES
        updates.reviewing
        #else
        false
        #endif
    }
    var body:some Scene{
        Window("Asaph • Presentation console",id:"console"){
            Console(b:b).preferredColorScheme(appearance=="System" ? nil : appearance=="Light" ? .light : .dark).onAppear{
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps:true)
                guard b.monitor==nil else{return}
                b.beginSession()
                b.monitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){e in
                    #if ASAPH_UPDATES
                    if updates.reviewing { return e }
                    #endif
                    if e.modifierFlags.contains([.command,.shift]),e.charactersIgnoringModifiers?.lowercased()=="k"{if !b.volunteer{b.closeAll()};return nil}
                    guard !b.about,!b.showCheck,!b.showService,!b.showLayers,!b.bibleOpen,b.listAction==nil,!b.outputs,!b.songs,b.editing==nil,b.error.isEmpty,NSApp.keyWindow?.attachedSheet==nil,!(NSApp.keyWindow?.firstResponder is NSTextView),e.modifierFlags.intersection([.command,.option,.control]).isEmpty else{return e}
                    switch e.keyCode{
                    case 124:if !e.isARepeat{b.browseCue(1)}
                    case 49:if !e.isARepeat{b.forward()}
                    case 123:if !e.isARepeat{b.browseCue(-1)}
                    case 53:b.clear()
                    default:return e
                    }
                    return nil
                }
            }.onReceive(NotificationCenter.default.publisher(for:NSApplication.willTerminateNotification)){_ in b.endSession()}.onDisappear{b.endSession();b.clear();b.closeAll();if let m=b.monitor{NSEvent.removeMonitor(m);b.monitor=nil}}
            #if ASAPH_UPDATES
            .disabled(updates.reviewing)
            .task(id:automatic) {
                updates.start(b)
                while automatic && !Task.isCancelled {
                    updates.probe()
                    try? await Task.sleep(for:.seconds(60))
                }
            }
            #endif
        }.defaultSize(width:1370,height:850).windowResizability(.contentMinSize)
        .commands{
            CommandGroup(replacing:.saveItem){
                Button("Transfer Library…"){b.openTransfer=true;b.showCheck=true}
                    .disabled(updateInProgress || b.volunteer || b.showCheck || b.outputs || b.editing != nil || b.bibleOpen || b.listAction != nil || b.songs || b.about || b.showService || b.showLayers)
                Divider()
                Button("Save State"){b.rememberDesk(manual:true)}.keyboardShortcut("s")
                    .disabled(updateInProgress || b.locked || b.saveFailed || b.editing != nil || b.temporary != nil)
                Button("Restore Saved State"){b.recallDesk(manual:true)}
                    .disabled(updateInProgress || b.program != nil || b.mode != nil || b.volunteer || b.editing != nil || b.locked || b.saveFailed)
            }
            CommandGroup(replacing:.appInfo){

                Button("About Asaph"){b.about=true}.disabled(updateInProgress || b.showCheck || b.showService || b.bibleOpen || b.outputs || b.songs || b.editing != nil || b.listAction != nil)
            }
            #if ASAPH_UPDATES
            CommandGroup(after:.appInfo) {
                Button(b.updateSafe ? "Check for Updates…" : "Updates paused — go off air and close panels") { updates.check() }
                    .disabled(!b.updateSafe || !updates.ready || updates.reviewing)
                Toggle("Check for Updates Automatically",isOn:$automatic)
                    .disabled(updateInProgress || b.volunteer)
            }
            #endif
            CommandGroup(after:.toolbar){
                Picker("Appearance",selection:$appearance){
                    ForEach(["System","Light","Dark"],id:\.self){Text($0)}
                }
            }
            CommandGroup(replacing:.help){
                Button("Output Setup Assistant…"){b.openSetup()}
                    .disabled(updateInProgress || !b.setupReady || b.outputs || b.about || b.showCheck || b.bibleOpen || b.songs || b.editing != nil || b.listAction != nil)
                Menu("Setup videos and guide"){
                    ForEach(SetupFiles.allCases){file in Button(file.title){file.open()}}
                }
                Link("Report a Bug on GitHub…",destination:bugReportURL)
                Link("Radiant Eternity",destination:developerURL)
                Button("Asaph Features"){
                    if let url=Bundle.main.url(forResource:"Asaph Features",withExtension:"pdf"){NSWorkspace.shared.open(url)}
                }
            }
        }
    }
}
#endif

struct DeskState:Codable,Equatable {
    let playlist:UUID
    let deck:UUID
    let slide:Int?
    let cueFirst:Bool
    let browsing:Bool
    let preview:Feed
    let mediaOpen:Bool
    let mediaID:UUID?
    let filter:String
    let search:String
    let query:String
}
extension Booth {
    var deskState:DeskState {
        DeskState(playlist:library.current,deck:selected,slide:queued ?? currentIndex,cueFirst:cueFirst,
                  browsing:browsing,preview:previewFeed,mediaOpen:binOpen,mediaID:bin.selected,
                  filter:bin.filter,search:bin.search,query:query)
    }
    static func stateURL(_ manual:Bool)->URL {
        file.deletingLastPathComponent().appendingPathComponent(manual ? "saved-state-v1.json" : "last-state-v1.json")
    }
    func rememberDesk(manual:Bool=false){
        guard !locked,!saveFailed,temporary==nil,!loadingLibrary else{return}
        let snapshot=deskState
        if !manual && snapshot==lastDeskState{return}
        do{
            let data=try JSONEncoder().encode(snapshot)
            try data.write(to:Self.stateURL(manual),options:.atomic)
            if manual{stateNotice="State saved";rememberDesk()}else{lastDeskState=snapshot}
        }catch{stateNotice="Could not save state";if manual{self.error=error.localizedDescription}}
    }
    func recallDesk(manual:Bool=false){
        guard !locked,program==nil,mode==nil,!volunteer,!saveFailed else{return}
        let file=Self.stateURL(manual)
        guard FileManager.default.fileExists(atPath:file.path) else{
            if manual{stateNotice="No saved state yet"};return
        }
        guard let data=try? LocalStore.read(file),let saved=try? JSONDecoder().decode(DeskState.self,from:data),
              let list=library.lists.first(where:{$0.id==saved.playlist}),
              let item=library.decks.first(where:{$0.id==saved.deck}),
              saved.browsing || list.order.isEmpty || list.order.contains(item.id),
              manual || library.current==saved.playlist else{
            stateNotice="Saved state unavailable";return
        }
        if library.current != list.id{library.current=list.id}
        selected=saved.deck;browsing=saved.browsing;cueFirst=saved.cueFirst
        previewFeed=saved.preview;binOpen=saved.mediaOpen;query=saved.query
        if (bin.defaults+bin.catalog.collections).contains(saved.filter){bin.filter=saved.filter}
        bin.search=saved.search
        bin.selected=bin.catalog.items.first(where:{$0.id==saved.mediaID})?.id
        if let i=saved.slide,item.slides.indices.contains(i){queued=i}
        stateNotice=manual ? "State restored" : "Session restored"
        rememberDesk()
    }
    func beginSession(){
        if stateTimer==nil{
            recallDesk()
            stateTimer=mainTimer(0.5,mode:.common){[weak self] in
                guard let self else{return false}
                self.rememberDesk()
                return true
            }
        }
        if firstLibrary {
            firstLibrary=false
            if offerSetup(){return}
        }
        scheduleLaunchOutputs()
    }
    func endSession(){
        guard let timer=stateTimer else{return}
        timer.invalidate();stateTimer=nil
        rememberDesk()
    }
}
