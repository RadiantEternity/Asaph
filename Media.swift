// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import AVKit
import UniformTypeIdentifiers
import CoreImage

struct MediaItem:Identifiable,Codable,Equatable {
    var id=UUID()
    var name:String
    var file:String
    var movie:Bool
    var favorite=false
    var groups=[String]()
    var url:URL{MediaBin.folder.appendingPathComponent(file)}
    var poster:URL{MediaBin.folder.appendingPathComponent(file+".jpg")}
    var deck:Deck{Deck(title:name,slides:[Slide(movie ? "Video" : "Image","")],theme:3,asset:file)}
    static func isMovie(_ file:String)->Bool{["mov","m4v","mp4"].contains((file as NSString).pathExtension.lowercased())}
}
struct Catalog:Codable{
    var items=[MediaItem]()
    var collections=[String]()
}
@MainActor final class MediaBin:ObservableObject{
    nonisolated static var folder:URL{Booth.file.deletingLastPathComponent().appendingPathComponent("Media",isDirectory:true)}
    nonisolated static var index:URL{folder.appendingPathComponent("catalog.json")}
    @Published var catalog=Catalog()
    @Published var selected:UUID?
    @Published var filter="All media"
    @Published var search=""
    @Published var busy=false
    @Published var message=""
    var locked=false
    nonisolated static let builtins=["All media","Favorites","Images","Videos"]
    private(set) var revision:Data?
    func acceptTransfer(_ value:Catalog,_ data:Data){
        revision=data;catalog=value;filter="All media";search=""
        selected=value.items.first?.id;message=""
    }
    var defaults:[String]{Self.builtins}
    nonisolated static func check(_ c:Catalog)throws{
        let groups=Set(c.collections)
        guard groups.count==c.collections.count,groups.isDisjoint(with:builtins),
              Set(c.items.map(\.id)).count==c.items.count,
              Set(c.items.map{$0.file.lowercased()}).count==c.items.count,
              c.items.allSatisfy({LocalStore.media($0.file) && $0.movie==MediaItem.isMovie($0.file) && groups.isSuperset(of:$0.groups)})
        else{throw PassageError("Invalid media catalog.")}
    }
    init(){
        guard LocalStore.directory(Self.folder) else{locked=true;message="Check the local media folder.";return}
        if FileManager.default.fileExists(atPath:Self.index.path){
            do{
                guard let data=try LocalStore.read(Self.index) else{throw ImportError.unreadable}
                let c=try JSONDecoder().decode(Catalog.self,from:data)
                try Self.check(c);revision=data;catalog=c
            }
            catch{locked=true;message="Media catalog unreadable. Saving disabled."}
        }
        selected=catalog.items.first?.id
    }
    @discardableResult func store(_ value:Catalog)->Bool{
        guard !locked else{return false}
        do{
            guard LocalStore.directory(Self.folder) else{throw ImportError.unreadable}
            try FileManager.default.createDirectory(at:Self.folder,withIntermediateDirectories:true)
            try Self.check(value)
            try LocalStore.commit(JSONEncoder().encode(value),to:Self.index,revision:&revision)
            catalog=value
            return true
        }catch{message=error.localizedDescription;return false}
    }
    var visible:[MediaItem]{
        catalog.items.filter{item in
            guard search.isEmpty || item.name.localizedCaseInsensitiveContains(search) else{return false}
            switch filter{
            case "All media":return true
            case "Favorites":return item.favorite
            case "Images":return !item.movie
            case "Videos":return item.movie
            default:return item.groups.contains(filter)
            }
        }
    }
    func change(_ id:UUID,_ edit:(inout MediaItem)->Void){
        var value=catalog
        guard let i=value.items.firstIndex(where:{$0.id==id}) else{return}
        edit(&value.items[i]);store(value)
    }
    func pick(){
        let panel=NSOpenPanel()
        panel.allowedContentTypes=[.png,.jpeg,.heic,.tiff,.quickTimeMovie,.mpeg4Movie,UTType(filenameExtension:"m4v")!]
        panel.allowsMultipleSelection=true
        if panel.runModal() == .OK{load(panel.urls)}
    }
    nonisolated static func prepare(_ original:URL)throws -> MediaItem{
        let ext=original.pathExtension.lowercased()
        let movie=MediaItem.isMovie(original.lastPathComponent)
        guard movie || ["jpg","jpeg","png","heic","tiff","tif"].contains(ext),original.isFileURL,LocalStore.plain(original) else{throw ImportError.unreadable}
        let item=MediaItem(name:original.deletingPathExtension().lastPathComponent,file:UUID().uuidString+"."+ext,movie:movie)
        let cg:CGImage
        if movie{
            let asset=AVURLAsset(url:original)
            let generator=AVAssetImageGenerator(asset:asset)
            generator.appliesPreferredTrackTransform=true
            generator.maximumSize=CGSize(width:480,height:480)
            cg=try generator.copyCGImage(at:.zero,actualTime:nil)
        }else{
            guard let img=still(original,480) else{throw ImportError.unreadable}
            cg=img
        }
        guard let thumb=NSBitmapImageRep(cgImage:cg).representation(using:.jpeg,properties:[.compressionFactor:0.83]) else{throw ImportError.unreadable}
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        guard LocalStore.media(item.file) else{throw ImportError.unreadable}
        try FileManager.default.copyItem(at:original,to:item.url)
        do{try thumb.write(to:item.poster,options:.withoutOverwriting)}
        catch{try? FileManager.default.removeItem(at:item.url);throw error}
        return item
    }
    nonisolated static func still(_ url:URL,_ max:Int=2160)->CGImage?{
        guard let src=CGImageSourceCreateWithURL(url as CFURL,nil) else{return nil}
        return CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:max] as CFDictionary)
    }
    static let cache=NSCache<NSString,NSImage>()
    static func image(_ file:String)->NSImage?{
        if let cached=cache.object(forKey:file as NSString){return cached}
        guard LocalStore.media(file),let cg=still(folder.appendingPathComponent(file)) else{return nil}
        let image=NSImage(cgImage:cg,size:.zero)
        cache.countLimit=32;cache.setObject(image,forKey:file as NSString)
        return image
    }
    func load(_ urls:[URL]){
        guard !busy,!locked,!urls.isEmpty else{return}
        busy=true;message=""
        let group=catalog.collections.contains(filter) ? filter : nil
        DispatchQueue.global(qos:.userInitiated).async{
            var incoming=[MediaItem](),failed=[String]()
            for url in urls{
                autoreleasepool{
                    do{
                        var item=try Self.prepare(url)
                        if let group{item.groups=[group]}
                        incoming.append(item)
                    }catch{failed.append(url.lastPathComponent)}
                }
            }
            let added=incoming,errors=failed
            DispatchQueue.main.async{
                self.busy=false
                var c=self.catalog;c.items.insert(contentsOf:added,at:0)
                if !added.isEmpty && !self.store(c){
                    // Only discard files freshly generated by this import.
                    for item in added where LocalStore.media(item.file){
                        try? FileManager.default.removeItem(at:item.url)
                        try? FileManager.default.removeItem(at:item.poster)
                    }
                    return
                }
                if let first=added.first{self.filter=group ?? "All media";self.search="";self.selected=first.id}
                if !errors.isEmpty{self.message="Could not import "+errors.joined(separator:", ")}
            }
        }
    }
}

// A single decoder feeds the operator preview, audience window and Monitor 3G.
@MainActor final class MovieBus:ObservableObject{
    @Published var image:CGImage?
    @Published var paused=false
    @Published var audible=false{didSet{player?.isMuted = !audible}}
    @Published var repeating=true
    @Published var volume=0.55{didSet{player?.volume=Float(volume)}}
    private(set) var playingFile:String?
    private(set) var loops=0
    private let ci=CIContext(options:[.cacheIntermediates:false])
    private var output:AVPlayerItemVideoOutput?
    private var player:AVPlayer?
    private var timer:Timer?
    private var end:Any?
    private var transform=CGAffineTransform.identity
    func stop(){
        playingFile=nil;audible=false;repeating=true
        timer?.invalidate();timer=nil
        if let end{NotificationCenter.default.removeObserver(end)}
        end=nil;player?.pause();player=nil;output=nil;image=nil;paused=false
    }
    func toggle(){
        paused.toggle()
        if paused{player?.pause()}else{player?.play()}
    }
    func start(_ file:String,_ booth:Booth){
        stop()
        guard LocalStore.media(file) else{booth.error="Invalid video reference.";return}
        playingFile=file;loops=0
        let asset=AVURLAsset(url:MediaBin.folder.appendingPathComponent(file))
        transform = .identity
        let item=AVPlayerItem(asset:asset)
        let sink=AVPlayerItemVideoOutput(pixelBufferAttributes:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA])
        item.add(sink);output=sink
        let p=AVPlayer(playerItem:item);p.isMuted=true;p.volume=Float(volume);player=p
        end=NotificationCenter.default.addObserver(forName:.AVPlayerItemDidPlayToEndTime,object:item,queue:.main){[weak self] _ in
            // The observer is registered on OperationQueue.main.
            MainActor.assumeIsolated {
                guard let self,!self.paused else{return}
                if !self.repeating{self.paused=true;self.player?.seek(to:.zero);return}
                self.loops+=1;self.player?.seek(to:.zero);self.player?.play()
            }
        }
        Task { @MainActor [weak self,weak p] in
            let track=try? await asset.loadTracks(withMediaType:.video).first
            let orientation=try? await track?.load(.preferredTransform)
            guard let self,let p,self.player===p else{return}
            self.transform=orientation ?? .identity
            if !self.paused{p.play()}
        }
        timer=mainTimer(1.0/30,mode:.common){[weak self,weak booth] in
            guard let self,let booth,let output=self.output else{return false}
            if self.player?.currentItem?.status == .failed{
                if booth.program?.deck.motion != nil{
                    self.stop();booth.sendTV();booth.error="Motion unavailable. Keeping lyrics on the still background."
                }else{booth.program=nil;booth.error="Unable to play this video. Try an H.264 MP4."}
                return false
            }
            let t=output.itemTime(forHostTime:CACurrentMediaTime())
            guard output.hasNewPixelBuffer(forItemTime:t),let buffer=output.copyPixelBuffer(forItemTime:t,itemTimeForDisplay:nil) else{return true}
            let input=CIImage(cvPixelBuffer:buffer).transformed(by:self.transform)
            let scale=min(1,min(1920/input.extent.width,1080/input.extent.height))
            let frame=input.transformed(by:CGAffineTransform(scaleX:scale,y:scale))
            if let img=self.ci.createCGImage(frame,from:frame.extent){
                self.image=img
                if booth.tvOn && booth.sendsMovieToTV && !booth.videoPending{booth.sendMovie(img)}
            }
            return true
        }
    }
}
extension Deck{
    var standaloneMovie:Bool{asset.map(MediaItem.isMovie) ?? false}
    var canStyle:Bool{asset==nil && !slides.contains(where:{$0.pageFile != nil})}
    mutating func chooseTheme(_ index:Int){
        guard canStyle,themes.indices.contains(index) else{return}
        theme=index;design?.theme=index;motion=nil;photo=nil;dim=nil
    }
    mutating func chooseBackground(_ item:MediaItem)throws{
        guard canStyle,LocalStore.media(item.file),FileManager.default.isReadableFile(atPath:item.url.path) else{throw ImportError.unreadable}
        if item.movie{motion=item.file;return}
        guard let image=MediaBin.still(item.url),let bytes=NSBitmapImageRep(cgImage:image).representation(using:.jpeg,properties:[.compressionFactor:0.9]) else{throw ImportError.unreadable}
        motion=nil;dim=nil;photo=bytes
    }
    var videoFile:String?{
        if let asset{return MediaItem.isMovie(asset) ? asset : nil}
        return motion
    }
}
extension Booth{
    var sendsMovieToTV:Bool{
        guard let cue=routed(tvFeed),cue.layers.background else{return false}
        return tvFeed == .audience ? cue.deck.videoFile != nil : tvFeed == .stream && cue.deck.standaloneMovie
    }
    func refreshMedia(){
        lyricOverlay=nil
        if let file=program?.deck.videoFile{
            if program?.deck.motion != nil{movies.audible=false;movies.repeating=true}
            if program?.deck.motion==nil || movies.playingFile != file {movies.start(file,self)}
        }else{movies.stop()}
        sendTV()
    }
    @MainActor static func renderOverlay(_ cue:Cue)->CGImage?{
        let r=ImageRenderer(content:Frame(cue:cue,lyricsOnly:true).frame(width:1920,height:1080))
        r.scale=1;r.isOpaque=false
        return r.cgImage
    }
    nonisolated static func composite(_ image:CGImage,_ overlay:CGImage?,_ ctx:CGContext){
        let bounds=CGRect(x:0,y:0,width:1920,height:1080)
        ctx.setFillColor(CGColor(gray:0,alpha:1));ctx.fill(bounds)
        let x=1920/CGFloat(image.width),y=1080/CGFloat(image.height)
        let factor=overlay==nil ? min(x,y) : max(x,y)
        let w=CGFloat(image.width)*factor,h=CGFloat(image.height)*factor
        ctx.draw(image,in:CGRect(x:(1920-w)/2,y:(1080-h)/2,width:w,height:h))
        if let overlay{ctx.draw(overlay,in:bounds)}
    }
    func sendMovie(_ image:CGImage){
        if tvFeed == .audience,let cue=routed(.audience),cue.deck.motion != nil,lyricOverlay==nil{
            lyricOverlay=Self.renderOverlay(cue)
            guard lyricOverlay != nil else{tvFailure(5);return}
        }
        let token=tvGeneration,overlay=tvFeed == .audience ? lyricOverlay : nil,revision=mixer.invalidate()
        videoPending=true
        tvQueue.async{
            guard self.mixer.current(revision) else{DispatchQueue.main.async{self.videoPending=false};return}
            self.mixer.reset()
            var ok=false
            let flags=CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
            if let ctx=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:7680,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:flags){
                Self.composite(image,overlay,ctx)
                ok=tvSend(ctx.data?.assumingMemoryBound(to:UInt8.self))==0
            }
            let success=ok
            DispatchQueue.main.async{
                self.videoPending=false
                if self.tvGeneration==token {
                    if !success {self.tvFailure(5)}
                    else if self.mixer.current(revision),self.videoReceipt != "Video accepted by driver"{self.videoReceipt="Video accepted by driver"}
                }
            }
        }
    }
}
struct ProgramView:View{
    let cue:Cue?
    let feed:Feed
    @ObservedObject var movies:MovieBus
    var body:some View{
        if feed == .audience,let cue,cue.layers.background, cue.deck.motion != nil,let image=movies.image{
            GeometryReader{g in
                ZStack{
                    Image(decorative:image,scale:1).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped()
                    Frame(cue:cue,lyricsOnly:true)
                }
            }
        }else if feed != .stage,cue?.layers.background==true,cue?.deck.standaloneMovie==true{
            ZStack{
                Color.black
                if let image=movies.image{Image(decorative:image,scale:1).resizable().scaledToFit()}
            }
        }else{Frame(cue:cue,feed:feed)}
    }
}
struct ClipControls:View{
    @ObservedObject var movies:MovieBus
    var body:some View{
        HStack{Button(movies.paused ? "Resume" : "Pause"){movies.toggle()};Text((movies.repeating ? "Loop" : "Once")+(movies.audible ? " • Sound" : " • Muted")).foregroundStyle(muted)}
    }
}
// Keep the local preview independent of Program. Avoid the SwiftUI VideoPlayer
// metadata crash in _AVKit_SwiftUI on the booth Mac.
struct BoothPreviewPlayer:NSViewRepresentable {
    let player:AVPlayer
    func makeNSView(context:Context)->AVPlayerView {
        let view=AVPlayerView()
        view.controlsStyle = .inline
        view.player=player
        return view
    }
    func updateNSView(_ view:AVPlayerView,context:Context) {
        if view.player !== player {view.player=player}
    }
    static func dismantleNSView(_ view:AVPlayerView,coordinator:()) {
        view.player=nil
    }
}
struct LocalPreview:View{

    let item:MediaItem
    @Environment(\.dismiss) var dismiss
    @State private var player=AVPlayer()
    var body:some View{
        VStack{
            HStack{Text(item.name).font(.title3.bold());Spacer();Text("Preview only").foregroundStyle(mint);Button("Done"){dismiss()}.keyboardShortcut(.cancelAction)}
            ZStack{
                Color.black
                if item.movie{BoothPreviewPlayer(player:player)}
                else if let img=MediaBin.image(item.file){Image(nsImage:img).resizable().scaledToFit()}
            }.frame(width:640,height:360)
        }.padding().onAppear{
            if item.movie{player.isMuted=true;player.replaceCurrentItem(with:AVPlayerItem(url:item.url));player.play()}
        }.onDisappear{player.pause();player.replaceCurrentItem(with:nil)}
    }
}
struct BinView:View{
    @ObservedObject var b:Booth
    @ObservedObject var bin:MediaBin
    @State var preview:MediaItem?
    @State var group=""
    @State var creating=false
    @State var hovering=false
    @State var removing:MediaItem?
    var body:some View{
        HStack(spacing:0){
            VStack(alignment:.leading,spacing:7){
                HStack{
                    Label("Media bin",systemImage:"photo.stack").font(.headline)
                    Spacer()
                    Button{creating=true}label:{Image(systemName:"plus.circle")}.help("Create collection").disabled(b.volunteer)
                }.buttonStyle(.plain)
                ScrollView{
                    VStack(spacing:2){
                        ForEach(bin.defaults+bin.catalog.collections,id:\.self){name in
                            Button{bin.filter=name;bin.search=""}label:{
                                HStack{
                                    Image(systemName:["All media":"square.grid.2x2","Favorites":"star","Videos":"film","Images":"photo"][name] ?? "folder").frame(width:17)
                                    Text(name).lineLimit(1);Spacer()
                                }.padding(.horizontal,8).frame(height:24).foregroundStyle(bin.filter==name ? mint : muted).background(bin.filter==name ? mint.opacity(0.13) : .clear,in:RoundedRectangle(cornerRadius:6)).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }.padding(.horizontal,15).padding(.vertical,12).frame(width:242)
            Divider()
            VStack(alignment:.leading,spacing:9){
                HStack(spacing:10){
                    HStack{Image(systemName:"magnifyingglass");TextField("Search media",text:$bin.search).textFieldStyle(.plain)}
                        .padding(7).frame(maxWidth:195).background(base,in:RoundedRectangle(cornerRadius:7))
                    Text("\(bin.visible.count)").foregroundStyle(muted)
                    Spacer()
                    if bin.busy{ProgressView().controlSize(.small)}
                    Tool("Import media","plus"){bin.pick()}.disabled(bin.busy || bin.locked || b.volunteer)
                    Button{b.binOpen=false}label:{Image(systemName:"chevron.down")}.buttonStyle(.plain).help("Collapse media bin")
                }
                if bin.visible.isEmpty{
                    Button{if !b.volunteer{bin.pick()}}label:{
                        VStack(spacing:7){
                            Image(systemName:"photo.on.rectangle.angled").font(.title2)
                            Text(bin.catalog.items.isEmpty ? "Drop photos or videos here, or click to import" : "No matching media • Click to import")
                        }.foregroundStyle(muted).frame(maxWidth:.infinity,maxHeight:.infinity).overlay(RoundedRectangle(cornerRadius:9).stroke(muted.opacity(0.4),style:StrokeStyle(lineWidth:1,dash:[5,5])))
                    }.buttonStyle(.plain)
                }else{
                    ScrollView(.horizontal){
                        LazyHStack(spacing:11){
                            ForEach(bin.visible){item in
                                Button{bin.selected=item.id}label:{
                                    VStack(alignment:.leading,spacing:5){
                                        ZStack(alignment:.bottomLeading){
                                            Color.black
                                            if let image=MediaBin.image(item.file+".jpg"){Image(nsImage:image).resizable().scaledToFit().frame(width:136,height:77)}
                                            HStack{
                                                Image(systemName:item.movie ? "play.fill" : "photo")
                                                Spacer()
                                                if item.favorite{Image(systemName:"star.fill").foregroundStyle(.yellow)}
                                            }.font(.caption).foregroundStyle(.white).padding(6).background(.black.opacity(0.5))
                                        }.frame(width:136,height:77).clipShape(RoundedRectangle(cornerRadius:7)).overlay(RoundedRectangle(cornerRadius:7).stroke(bin.selected==item.id ? mint : .clear,lineWidth:2))
                                        Text(item.name).lineLimit(1).frame(width:136,alignment:.leading).foregroundStyle(bin.selected==item.id ? mint : Color.primary)
                                    }.padding(2).contentShape(Rectangle())
                                }.buttonStyle(.plain).contextMenu{actions(item)}
                            }
                        }
                    }
                }
            }.padding(.horizontal,16).padding(.vertical,10)
            Divider()
            VStack(alignment:.leading,spacing:8){
                if let item=bin.visible.first(where:{$0.id==bin.selected}) ?? bin.visible.first{
                    HStack{
                        Text(item.name).font(.headline).lineLimit(1)
                        Spacer()
                        Button{bin.change(item.id){$0.favorite.toggle()}}label:{Image(systemName:item.favorite ? "star.fill" : "star")}.buttonStyle(.plain).disabled(b.volunteer)
                        Menu{actions(item)}label:{Image(systemName:"ellipsis.circle")}.menuStyle(.borderlessButton).fixedSize().menuIndicator(.hidden)
                    }
                    Text(item.movie ? "Video • Muted loop" : "Still image").foregroundStyle(muted)
                    HStack{
                        Tool("Preview","eye"){preview=item}
                        Tool("Live now","play.fill",true){b.program=Cue(deck:item.deck,index:0)}
                    }
                    if !b.volunteer{Button("Add to playlist"){add(item)}
                    Button(item.movie ? "Set motion background" : "Set as background"){background(item)}.disabled(b.deck.asset != nil || b.deck.slides.first?.pageFile != nil).help("Apply to "+b.deck.title+" on the next slide take")}
                }else{
                    Text("Media controls").font(.headline)
                    Text("Select a thumbnail to preview or show it.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                }
            }.frame(width:240,alignment:.leading).padding(.horizontal,15)
        }.frame(height:183).background(surface).overlay(Rectangle().stroke(hovering ? mint : Color.clear,lineWidth:2))
        .dropDestination(for:URL.self){urls,_ in guard !b.volunteer else{return false};bin.load(urls);return true}isTargeted:{hovering=$0 && !b.volunteer}
        .onChange(of:bin.filter){_,_ in bin.selected=bin.visible.first?.id}
        .sheet(item:$preview){item in LocalPreview(item:item)}
        .alert("New media collection",isPresented:$creating){
            TextField("Collection name",text:$group)
            Button("Create"){
                var c=bin.catalog;c.collections.append(group.clean);bin.store(c);bin.filter=group.clean;bin.search="";group=""
            }.disabled(group.clean.isEmpty || (bin.defaults+bin.catalog.collections).contains(group.clean))
            Button("Cancel",role:.cancel){group=""}
        }
        .alert("Media bin",isPresented:Binding(get:{!bin.message.isEmpty},set:{if !$0{bin.message=""}})){Button("OK"){bin.message=""}}message:{Text(bin.message)}
        .alert("Remove from media bin?",isPresented:Binding(get:{removing != nil},set:{if !$0{removing=nil}})){
            Button("Remove",role:.destructive){
                var c=bin.catalog;c.items.removeAll{$0.id==removing?.id};bin.store(c);removing=nil
            }
            Button("Cancel",role:.cancel){}
        }message:{Text("The stored file and any playlist entries will remain available.")}
    }
    func add(_ item:MediaItem){
        if let d=b.library.decks.first(where:{$0.asset==item.file}){
            b.library.order.append(d.id);b.selected=d.id
        }else{b.add(item.deck)}
        b.browsing=false;b.query=""
    }
    func background(_ item:MediaItem){
        guard !b.volunteer,!b.locked,b.deck.canStyle else{return}
        var deck=b.deck
        do{try deck.chooseBackground(item);b.add(deck)}
        catch{bin.message="Background unavailable. Check the media file."}
    }
    @ViewBuilder func actions(_ item:MediaItem)->some View{
        Button("Preview"){preview=item}
        if item.movie{Button("Live now · Play once with sound"){b.program=Cue(deck:item.deck,index:0);b.movies.repeating=false;b.movies.audible=true}}
        if !b.volunteer{
        Button("Add to playlist"){add(item)}
        Button("Set as background for "+b.deck.title){background(item)}.disabled(b.deck.asset != nil || b.deck.slides.first?.pageFile != nil)
        Divider()
        ForEach(bin.catalog.collections,id:\.self){group in
            Button((item.groups.contains(group) ? "Remove from " : "Add to ")+group){
                bin.change(item.id){i in if i.groups.contains(group){i.groups.removeAll{$0==group}}else{i.groups.append(group)}}
            }
        }
        Button("New collection…"){creating=true}
        Button("Reveal in Finder"){NSWorkspace.shared.activateFileViewerSelecting([item.url])}
        Button("Remove from bin…"){removing=item}
        }
    }
}
