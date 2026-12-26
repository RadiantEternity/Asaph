// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import PDFKit

enum LocalStore {
    static func directory(_ url:URL)->Bool {
        var info=stat()
        if lstat(url.path,&info) != 0 {return errno == ENOENT}
        return (info.st_mode & S_IFMT)==S_IFDIR
    }
    static func plain(_ url:URL)->Bool {
        var info=stat()
        if lstat(url.path,&info) != 0 { return errno == ENOENT }
        return (info.st_mode & S_IFMT) == S_IFREG
    }
    static func media(_ name:String)->Bool {
        let ext=(name as NSString).pathExtension.lowercased()
        guard !name.hasPrefix("."), !name.contains("/"), !name.utf8.contains(0),
              MediaItem.isMovie(name) || ["jpg","jpeg","png","heic","tiff","tif"].contains(ext) else{return false}
        let folder=MediaBin.folder
        return directory(Vault.home) && directory(folder) &&
            plain(folder.appendingPathComponent(name)) && plain(folder.appendingPathComponent(name+".jpg"))
    }
    static func read(_ url:URL)throws->Data? {
        guard directory(Vault.home),directory(url.deletingLastPathComponent()),plain(url) else{throw PassageError("Expected a local data file.")}
        do{return try Data(contentsOf:url)}
        catch CocoaError.fileReadNoSuchFile{return nil}
    }
    static func commit(_ data:Data,to url:URL,revision:inout Data?)throws {
        guard directory(Vault.home),directory(url.deletingLastPathComponent()) else{throw ImportError.unreadable}
        let fd=open(url.path+".lock",O_CREAT | O_RDWR | O_NOFOLLOW,0o600)
        guard fd >= 0 else{throw PassageError("Cannot open the save lock.")}
        defer{close(fd)}
        guard flock(fd,LOCK_EX | LOCK_NB)==0, try read(url)==revision else{
            throw PassageError("Another session changed this file or is saving. Your changes are unsaved. Keep a separate copy of your edits and reopen Asaph.")
        }
        try data.write(to:url,options:.atomic)
        revision=data
    }
}

extension Library {
    static func validated(_ data:Data)throws -> Library{
        let l=try JSONDecoder().decode(Library.self,from:data)
        func boxOK(_ box:CanvasBox)->Bool{
            (0...1).contains(box.x) && (0...1).contains(box.y) && (0...2).contains(box.align) && box.rgb.count==3 && box.rgb.allSatisfy{(0...1).contains($0)} && box.width>0 && box.width<=1 && box.height>0 && box.height<=1 && box.size>0 && box.size<=1
        }
        func designOK(_ design:Design)->Bool{
            themes.indices.contains(design.theme) && boxOK(design.main) && (design.logo.map(boxOK) ?? true)
        }
        guard !l.decks.isEmpty,Set(l.lists.map(\.id)).count==l.lists.count,
              l.looks?.values.allSatisfy({(0...10).contains($0.fade)}) ?? true,
              l.styles?.values.allSatisfy(designOK) ?? true else{throw PassageError("Invalid presentation library.")}
        for deck in l.decks{
            guard (0...1).contains(deck.darkness),!deck.slides.isEmpty,themes.indices.contains(deck.theme),deck.design.map(designOK) ?? true,
                  deck.slides.allSatisfy({$0.boxes?.allSatisfy(boxOK) ?? true}) else{throw PassageError("Invalid design in "+deck.title)}
            for file in ([deck.asset,deck.motion]+deck.slides.map(\.pageFile)).compactMap({$0}){
                guard LocalStore.media(file) else{throw PassageError("Invalid media reference.")}
            }
        }
        return l
    }
}
enum Vault{
    static var home:URL{Booth.file.deletingLastPathComponent()}
    static var root:URL{home.appendingPathComponent("Backups",isDirectory:true)}
    static var fm:FileManager{FileManager.default}
    static func dated(_ prefix:String)->String{
        let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="yyyy-MM-dd HH.mm.ss.SSS"
        return prefix+" "+f.string(from:Date())+" "+UUID().uuidString.prefix(5)
    }
    static var saves:[URL]{
        guard LocalStore.directory(home),LocalStore.directory(root) else{return []}
        let urls=(try? fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil)) ?? []
        return urls.filter{LocalStore.plain($0) && $0.lastPathComponent.range(of:#"^Library \d{4}-\d{2}-\d{2} \d{2}\.\d{2}\.\d{2}\.\d{3} [A-F0-9]{5}\.json$"#,options:.regularExpression) != nil}.sorted{$0.lastPathComponent>$1.lastPathComponent}
    }
    static func snapshot()throws{
        guard LocalStore.directory(root) else{throw ImportError.unreadable}
        guard let data=try LocalStore.read(Booth.file) else{return}
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        if let latest=saves.first,let prior=try? Data(contentsOf:latest),prior==data{return}
        try data.write(to:root.appendingPathComponent(dated("Library")+".json"),options:.atomic)
        for old in saves.dropFirst(15){try? fm.removeItem(at:old)}
    }
    static func export(_ directory:URL)throws->URL{
        let folder=directory.resolvingSymlinksInPath()
        let base=home.resolvingSymlinksInPath().path
        guard folder.path != base,!folder.path.hasPrefix(base+"/") else{throw PassageError("Choose a folder outside Asaph’s data directory.")}
        guard let data=try LocalStore.read(Booth.file) else{throw ImportError.unreadable}
        let library=try Library.validated(data)
        let rawCatalog=try LocalStore.read(MediaBin.index)
        let catalog=try rawCatalog.map{try JSONDecoder().decode(Catalog.self,from:$0)} ?? Catalog()
        try MediaBin.check(catalog)
        var names=Set(catalog.items.map(\.file))
        for d in library.decks {
            names.formUnion(([d.asset,d.motion]+d.slides.map(\.pageFile)).compactMap{$0})
        }
        let dest=folder.appendingPathComponent(dated("Asaph backup"),isDirectory:true)
        try fm.createDirectory(at:dest,withIntermediateDirectories:false)
        var finished=false
        defer{if !finished{try? fm.removeItem(at:dest)}}
        let media=dest.appendingPathComponent("Media",isDirectory:true)
        try fm.createDirectory(at:media,withIntermediateDirectories:false)
        for name in names {
            guard LocalStore.media(name) else{throw ImportError.unreadable}
            for part in [name,name+".jpg"] {
                let source=MediaBin.folder.appendingPathComponent(part)
                if part != name && !fm.fileExists(atPath:source.path){continue}
                let target=media.appendingPathComponent(part)
                guard LocalStore.plain(source) else{throw ImportError.unreadable}
                try fm.copyItem(at:source,to:target)
                guard LocalStore.plain(target) else{throw ImportError.unreadable}
            }
        }
        guard try LocalStore.read(Booth.file)==data,try LocalStore.read(MediaBin.index)==rawCatalog else{
            throw PassageError("Library changed during export. Please retry.")
        }
        try rawCatalog?.write(to:media.appendingPathComponent("catalog.json"),options:.atomic)
        try data.write(to:dest.appendingPathComponent("library.json"),options:.atomic)
        finished=true
        return dest
    }
    static func missing(_ decks:[Deck])->[String]{
        decks.compactMap{deck in
            for file in ([deck.asset,deck.motion]+deck.slides.map(\.pageFile)).compactMap({$0}){
                if !LocalStore.media(file) || !fm.isReadableFile(atPath:MediaBin.folder.appendingPathComponent(file).path){return deck.title}
            }
            return nil
        }
    }
}
extension Booth {
    var safeToRestore:Bool{!volunteer && !importing && !bin.busy && feeds.isEmpty && !tvBusy && program==nil && mode==nil && !sound.playing}
    func restore(_ url:URL)throws{
        guard safeToRestore else{throw PassageError("Clear program, close outputs and turn off volunteer mode before restoring.")}
        guard LocalStore.directory(Vault.root),let data=try LocalStore.read(url) else{throw ImportError.unreadable}
        let recovered=try Library.validated(data)
        if FileManager.default.fileExists(atPath:Self.file.path){
            try FileManager.default.createDirectory(at:Vault.root,withIntermediateDirectories:true)
            try FileManager.default.copyItem(at:Self.file,to:Vault.root.appendingPathComponent(Vault.dated("Before restore")+".json"))
        }
        try LocalStore.commit(data,to:Self.file,revision:&fileRevision)
        locked=false;lastBackup=Date();saveFailed=false;loadingLibrary=true;library=recovered;loadingLibrary=false
        selected=recovered.order.first ?? recovered.decks[0].id
        query="";browsing=false
    }
    nonisolated static func pdf(_ url:URL)throws->Deck{
        let data=try importBytes(url,limit:128_000_000)
        guard let doc=PDFDocument(data:data),!doc.isLocked,(1...150).contains(doc.pageCount) else{throw PassageError("Choose an unlocked PDF with 1–150 pages.")}
        let title=url.deletingPathExtension().lastPathComponent
        var slides=[Slide]()
        var created=[URL]()
        var complete=false
        defer{if !complete{for path in created{try? FileManager.default.removeItem(at:path)}}}
        var remaining=256_000_000
        for i in 0..<doc.pageCount{
            try Task.checkCancellation()
            let slide:Slide=try autoreleasepool{
                guard let page=doc.page(at:i) else{throw ImportError.unreadable}
                let bounds=page.bounds(for:.cropBox)
                guard bounds.width.isFinite,bounds.height.isFinite,bounds.width>0,bounds.height>0 else{throw ImportError.unreadable}
                let img=page.thumbnail(of:NSSize(width:1920,height:1080),for:.cropBox)
                guard let cg=img.cgImage(forProposedRect:nil,context:nil,hints:nil),let bytes=NSBitmapImageRep(cgImage:cg).representation(using:.jpeg,properties:[.compressionFactor:0.92]) else{throw ImportError.unreadable}
                let item=MediaItem(name:title+" "+String(i+1),file:UUID().uuidString+".jpg",movie:false)
                try FileManager.default.createDirectory(at:MediaBin.folder,withIntermediateDirectories:true)
                guard LocalStore.media(item.file) else{throw ImportError.unreadable}
                guard bytes.count<=remaining else{throw ImportError.unreadable}
                remaining-=bytes.count
                try bytes.write(to:item.url,options:.withoutOverwriting)
                created.append(item.url)
                var slide=Slide("Page "+String(i+1),"")
                slide.pageFile=item.file
                return slide
            }
            slides.append(slide)
        }
        complete=true
        return Deck(title:title,slides:slides,theme:3)
    }
}
struct Checkup:View{
    @ObservedObject var b:Booth
    @State var backups=Vault.saves
    @State var restoreURL:URL?
    @State var status=""
    @State var working=false
    @State var missing=[String]()
    @State var manual:[URL]=[]
    func refresh(){
        backups=Vault.saves
        manual=((try? FileManager.default.contentsOfDirectory(at:Vault.root,includingPropertiesForKeys:nil)) ?? []).filter{$0.lastPathComponent.hasPrefix("Before restore")}.sorted{$0.lastPathComponent>$1.lastPathComponent}
        missing=Vault.missing(b.library.service)
    }
    func export(){
        let p=NSOpenPanel();p.canChooseDirectories=true;p.canChooseFiles=false;p.canCreateDirectories=true
        guard p.runModal() == .OK,let dir=p.url else{return}
        working=true;status="Copying library and media…"
        DispatchQueue.global(qos:.utility).async{
            let result=Result{try Vault.export(dir)}
            DispatchQueue.main.async{
                working=false
                do{let dest=try result.get();status="Saved "+dest.lastPathComponent;NSWorkspace.shared.activateFileViewerSelecting([dest])}
                catch{status=error.localizedDescription}
            }
        }
    }
    var body:some View{
        VStack(alignment:.leading,spacing:14){
            HStack{Text("Booth check").font(.title.bold());Spacer();Text("ASAPH 1.1.4 ALPHA").captionStyle()}
            Toggle("Volunteer mode",isOn:$b.volunteer).toggleStyle(.switch).disabled(working || b.importing)
            Text("Locks editing, media changes and playlist management. Live controls and Bible search stay available.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            Divider()
            Text(b.library.name+"  •  "+String(b.library.order.count)+" items").font(.headline)
            Label(b.locked || b.saveFailed ? "Library needs attention" : "Library available • "+String(b.library.decks.count)+" presentations",systemImage:b.locked || b.saveFailed ? "exclamationmark.triangle" : "checkmark.circle")
            Label(missing.isEmpty ? "No missing files in this playlist" : "Missing media • "+missing.joined(separator:", "),systemImage:missing.isEmpty ? "checkmark.circle" : "exclamationmark.triangle").foregroundStyle(missing.isEmpty ? mint : .orange).lineLimit(3)
            Label("\(NSScreen.screens.count) macOS display(s) • Blackmagic: \(b.tvMessage)",systemImage:"display.2").lineLimit(2)
            Text("Confirm TV picture, lower thirds and audio at the booth before service.").foregroundStyle(muted)
            Divider()
            HStack{
                Text("Library recovery").font(.headline)
                Spacer()
                Button("Save snapshot"){do{try Vault.snapshot();refresh();status="Library snapshot is current."}catch{status=error.localizedDescription}}.disabled(working || b.locked || b.saveFailed || b.volunteer)
                Button("Export with media…"){export()}.disabled(working || b.importing || b.bin.busy || b.locked || b.saveFailed || b.volunteer)
            }
            ScrollView{
                VStack(alignment:.leading,spacing:8){
                    ForEach(backups+manual,id:\.self){url in
                        HStack{
                            Text(url.deletingPathExtension().lastPathComponent).monospacedDigit()
                            Spacer()
                            Button("Restore…"){restoreURL=url}.disabled(working || !b.safeToRestore)
                        }
                    }
                    if backups.isEmpty{Text("Save your first snapshot after preparing the library.").foregroundStyle(muted)}
                }
            }.frame(height:112)
            Text("Local snapshots cover presentations and playlists. Export with media also copies the Media folder. Restore requires clear screens, closed outputs and editing enabled.").font(.caption).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            HStack{
                if working{ProgressView().controlSize(.small)}
                Text(status).lineLimit(2)
                Spacer()
                Button("Done"){b.showCheck=false}.keyboardShortcut(.cancelAction).disabled(working)
            }
        }.padding(22).frame(width:595).onAppear{refresh()}
        .interactiveDismissDisabled(working)
        .alert("Restore this library?",isPresented:Binding(get:{restoreURL != nil},set:{if !$0{restoreURL=nil}}),presenting:restoreURL){url in
            Button("Cancel",role:.cancel){}
            Button("Restore",role:.destructive){do{try b.restore(url);refresh();status="Library restored."}catch{status=error.localizedDescription}}
        }message:{url in Text(url.lastPathComponent+" will replace your current library. A copy of the current file will be saved first.")}
    }
}
