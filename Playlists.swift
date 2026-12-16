// SPDX-License-Identifier: GPL-3.0-only
import Foundation

struct Playlist:Identifiable,Codable {
    var id=UUID()
    var name:String
    var order:[UUID]
}
struct Library:Codable {
    var looks:[String:Layers]?=nil
    var styles:[String:Design]?=nil
    var decks:[Deck]
    var lists:[Playlist]
    var current:UUID
    var index:Int{lists.firstIndex{$0.id==current} ?? 0}
    var name:String{lists[index].name}
    var order:[UUID]{
        get{lists[index].order}
        set{lists[index].order=newValue}
    }
    var service:[Deck]{
        let lookup=Dictionary(decks.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        return order.compactMap{lookup[$0]}
    }
    init(_ decks:[Deck]){
        self.decks=decks
        let first=Playlist(name:"Sunday service",order:decks.map(\.id))
        lists=[first];current=first.id
    }
    enum CodingKeys:String,CodingKey{case decks,lists,current,styles,looks}
    enum Legacy:String,CodingKey{case order}
    init(from decoder:Decoder)throws{
        let c=try decoder.container(keyedBy:CodingKeys.self)
        let all=try c.decode([Deck].self,forKey:.decks)
        self.init(all)
        looks=try c.decodeIfPresent([String:Layers].self,forKey:.looks)
        styles=try c.decodeIfPresent([String:Design].self,forKey:.styles)
        if c.contains(.lists){
            lists=try c.decode([Playlist].self,forKey:.lists)
            current=try c.decode(UUID.self,forKey:.current)
            guard lists.contains(where:{$0.id==current}) else{throw ImportError.unreadable}
        }else{
            let old=try decoder.container(keyedBy:Legacy.self)
            order=try old.decode([UUID].self,forKey:.order)
        }
        let ids=Set(all.map(\.id))
        guard ids.count==all.count,lists.allSatisfy({$0.order.allSatisfy{ids.contains($0)}}) else{throw ImportError.unreadable}
    }
    mutating func create(_ name:String,_ ids:[UUID]){
        let p=Playlist(name:name,order:ids)
        lists.insert(p,at:0);current=p.id
    }
}
extension String {
    func replacePattern(_ regex:String,_ replacement:String="")->String{
        replacingOccurrences(of:regex,with:replacement,options:.regularExpression)
    }
    var songKey:String{
        folding(options:[.diacriticInsensitive,.caseInsensitive],locale:Locale(identifier:"en_US")).replacePattern("[^\\p{L}\\p{N}]")
    }
    var unnumbered:String{replacePattern(#"^\s*(?:\d+\s*[.)\-–:]\s*|[•*]\s+)"#).clean}
}
struct SetEntry:Identifiable {
    let id=UUID()
    var title:String
    var imported:Deck?
    var selected:UUID?
    init(_ title:String,_ chart:Deck?,_ library:[Deck]){
        self.title=title;imported=chart
        let key=title.songKey
        let matches=library.filter{!key.isEmpty && $0.title.songKey==key}
        if matches.count==1{selected=matches.first?.id}
        else if matches.isEmpty{selected=chart?.id}
    }
}
enum SetError:LocalizedError{
    case invalid(String)
    var errorDescription:String?{switch self{case .invalid(let msg):return msg}}
}
enum OnSong {
    static let types=["onsong","chordpro","cho","chopro","crd","pro","txt"]
    static func chart(_ source:String,_ filename:String)throws -> Deck{
        guard !source.contains("\0"), !source.clean.isEmpty else{throw SetError.invalid("Unreadable chart: "+filename)}
        var title=filename.unnumbered,header=true,explicit=false,section="Lyrics"
        var lyrics=[String](),slides=[Slide]()
        func flush(){if !lyrics.isEmpty{slides.append(Slide(section,lyrics.joined(separator:"\n")));lyrics=[]}}
        let chord = #"[A-G](?:#|b|♯|♭)?(?:maj|min|sus|dim|aug|add|m|M|Δ|°|ø|[0-9#+()b-])*(?:/[A-G][#b]?)?"#
        for (i,raw) in source.lines.replacingOccurrences(of:"\u{feff}",with:"").clean.components(separatedBy:"\n").enumerated(){
            var line=raw.clean
            if line.isEmpty{flush();header=false;continue}
            if line.hasPrefix("#") || line.hasPrefix(";") || line.hasPrefix("!"){continue}
            if line.range(of:#"(?i)^\{?(?:title|t|song title)\s*:"# ,options:.regularExpression) != nil{
                guard !explicit else{throw SetError.invalid("Export one chart per file. Multiple titles in "+filename)}
                title=line.replacePattern("^[^:]+:").replacePattern("}$").clean;explicit=true;continue
            }
            if line.hasPrefix("{"){
                flush()
                let tag=line.lowercased()
                if tag.hasPrefix("{soc") || tag.hasPrefix("{start_of_chorus"){section="Chorus"}
                if tag.hasPrefix("{sov") || tag.hasPrefix("{start_of_verse"){section="Verse"}
                if tag.hasPrefix("{eoc") || tag.hasPrefix("{end_of_"){section="Lyrics"}
                if tag.hasPrefix("{comment:") || tag.hasPrefix("{c:"){section=line.replacePattern("^[^:]+:").replacePattern("}$").clean}
                header=false;continue
            }
            if line.range(of:#"(?i)^(artist|key|capo|tempo|time|ccli.*?|author|copyright|book|flow|duration|number|subtitle|keywords|composer|pitch|midi|notes?|transpos\w*|original key|tags|written by|bpm|arrangement)\s*:"# ,options:.regularExpression) != nil{continue}
            if line.hasSuffix(":") || line.range(of:#"(?i)^\[?(verse|chorus|pre[ -]?chorus|bridge|intro|ending|outro|tag|refrain|interlude|instrumental)( *[0-9]+)?\]?$"#,options:.regularExpression) != nil{
                flush();header=false;section=line.trimmingCharacters(in:CharacterSet(charactersIn:"[]:"));continue
            }
            if header && i==0 && !explicit && !line.contains("["){title=line;continue}
            if header && i==1 && !explicit && !line.contains("["){continue}
            header=false
            line=line.replacePattern(#"\[(?:"# + chord + #"|N\.C\.)\]"#).clean
            let tokens=line.components(separatedBy:CharacterSet(charactersIn:" \t|%")).filter{!$0.isEmpty}
            if tokens.allSatisfy({$0.range(of:"^"+chord+"$",options:.regularExpression) != nil}){continue}
            if !line.isEmpty{lyrics.append(line)}
            if lyrics.count==4{flush()}
        }
        flush()
        return Deck(title:title.isEmpty ? filename.unnumbered : title,slides:slides)
    }
    static func unzip(_ url:URL,_ file:String?=nil)throws -> Data{
        let p=Process(),pipe=Pipe()
        p.executableURL=URL(fileURLWithPath:"/usr/bin/unzip")
        p.arguments=file.map{["-p",url.path,$0]} ?? ["-Z1",url.path]
        p.standardOutput=pipe;p.standardError=FileHandle.nullDevice;p.standardInput=FileHandle.nullDevice
        p.environment=["PATH":"/usr/bin:/bin","LANG":"en_US.UTF-8"]
        try p.run()
        let timeout=DispatchWorkItem{if p.isRunning{p.terminate()}}
        DispatchQueue.global().asyncAfter(deadline:.now()+15,execute:timeout)
        defer{timeout.cancel();if p.isRunning{p.terminate()};p.waitUntilExit()}
        var data=Data()
        while let part=try pipe.fileHandleForReading.read(upToCount:65536),!part.isEmpty{
            data.append(part)
            if data.count>1_000_000{throw SetError.invalid("Chart or archive index exceeds 1 MB.")}
        }
        p.waitUntilExit()
        guard p.terminationStatus==0 else{throw SetError.invalid("Could not read ZIP. Expand it and select individual charts.")}
        return data
    }
    static func files(_ urls:[URL],_ library:[Deck])throws -> [SetEntry]{
        var sources=[(String,URL,Bool)]()
        guard urls.count<=100 else{throw SetError.invalid("Select up to 100 files.")}
        var remaining=12_000_000
        for url in urls{
            let info=try url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey])
            guard info.isRegularFile==true,(info.fileSize ?? Int.max)<=32_000_000 else{throw SetError.invalid("Choose local chart files or ZIPs up to 32 MB.")}
            if url.pathExtension.lowercased()=="zip"{
                let list=String(decoding:try unzip(url),as:UTF8.self).lines.components(separatedBy:"\n")
                for name in list where !name.isEmpty && !name.hasSuffix("/") && !name.hasPrefix("__MACOSX/") && !(name as NSString).lastPathComponent.hasPrefix("."){
                    guard types.contains((name as NSString).pathExtension.lowercased()),!name.hasPrefix("-"),name.rangeOfCharacter(from:CharacterSet(charactersIn:"*?[]\\"))==nil else{throw SetError.invalid("Select individual text charts instead. Unsupported ZIP entry: "+name)}
                    guard sources.count<100 else{throw SetError.invalid("Select up to 100 charts.")}
                    sources.append((name,url,true))
                }
            }else{sources.append((url.lastPathComponent,url,false))}
        }
        guard (1...100).contains(sources.count),Set(sources.map{$0.0}).count==sources.count else{throw SetError.invalid("Choose 1–100 uniquely named OnSong or ChordPro text charts.")}
        return try sources.sorted{$0.0.localizedStandardCompare($1.0) == .orderedAscending}.map{name,url,zipped in
            guard zipped || ((try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? Int.max) <= 1000000 else{throw SetError.invalid("Chart exceeds 1 MB.")}
            let data=try zipped ? unzip(url,name) : importBytes(url,limit:1_000_000)
            remaining-=data.count
            guard remaining>=0 else{throw SetError.invalid("Choose up to 12 MB of expanded charts.")}
            guard let text=String(data:data,encoding:.utf8) else{throw SetError.invalid("Use UTF-8 OnSong or ChordPro text files.")}
            let d=try chart(text,((name as NSString).lastPathComponent as NSString).deletingPathExtension)
            return SetEntry(d.title,d.slides.isEmpty ? nil : d,library)
        }
    }
}
