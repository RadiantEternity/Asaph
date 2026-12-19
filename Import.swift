// SPDX-License-Identifier: GPL-3.0-only
import AppKit

struct CanvasBox:Codable,Equatable{
    var x=0.5,y=0.5,width=0.85,height=0.7
    var font="System",size=0.053,bold=true,align=1
    var rgb=[1.0,1.0,1.0]
    var text=""
    var picture:Data?=nil
    mutating func fit(){
        width=min(1,max(0.06,width));height=min(1,max(0.06,height))
        x=max(width/2,min(1-width/2,x));y=max(height/2,min(1-height/2,y))
    }
}
struct Design:Codable,Equatable{
    var main=CanvasBox()
    var logo:CanvasBox?
    var theme=0
}
struct Slide: Codable, Equatable {
    var parallelText:String?=nil
    var boxes:[CanvasBox]?=nil
    var pageFile:String?=nil
    var label:String
    var text:String
    init(_ label:String,_ text:String){self.label=label;self.text=text}
}
struct Deck: Identifiable, Codable, Equatable {
    var id=UUID()
    var title:String
    var slides:[Slide]
    var design:Design?=nil
    var theme=0
    var photo:Data?=nil
    var asset:String?=nil
    var motion:String?=nil
    var scripture:Bool?=nil
    var dim:Double?=nil
    var darkness:Double{dim ?? 0.45}
}
extension String {
    var clean:String { trimmingCharacters(in:.whitespacesAndNewlines) }
    var lines:String { replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n").replacingOccurrences(of:"\u{2028}",with:"\n") }
}
struct Fields {
    var fields=[Int:[Data]]()
    init(_ data:Data){
        var i=data.startIndex
        func number()->Int?{
            var result=0
            for shift in stride(from:0,through:63,by:7){
                guard i<data.endIndex else{return nil}
                let b=data[i]; i+=1
                result |= Int(b & 127)<<shift
                if b<128{return result}
            }
            return nil
        }
        while i<data.endIndex {
            guard let tag=number(),tag>=8 else{break}
            switch tag&7 {
            case 0:guard number() != nil else{return}
            case 1:i+=8
            case 5:i+=4
            case 2:
                guard let n=number(),n>=0,n<=data.endIndex-i else{return}
                fields[tag>>3,default:[]].append(data[i..<(i+n)])
                i+=n
            default:return
            }
        }
    }
    subscript(_ key:Int)->[Data]{fields[key] ?? []}
    func one(_ k:Int)->Data{self[k].first ?? Data()}
    func string(_ k:Int)->String{String(data:one(k),encoding:.utf8)?.clean ?? ""}
}
enum ImportError:LocalizedError{
    case unreadable
    var errorDescription:String?{"No readable slides. Try a ProPresenter plain text export or a smaller file."}
}
func readPro(_ data:Data,_ fallback:String)throws -> Deck {
    let root=Fields(data)
    let limit=10_000
    guard root[13].count<=limit,root[12].count<=limit else{throw ImportError.unreadable}
    var order=[Data](), cues=[Data:String]()
    for (i,raw) in root[13].enumerated() {
        let cue=Fields(raw)
        var id=cue.one(1)
        if id.isEmpty{id=Data("cue-\(i)".utf8)}
        let rtfs=cue[10].flatMap{Fields($0).pathFromSelf([23,2,1,1,1,13,5])}
        let text=rtfs.compactMap{(try? NSAttributedString(data:$0,options:[.documentType:NSAttributedString.DocumentType.rtf],documentAttributes:nil))?.string.lines.clean}.filter{!$0.isEmpty}.joined(separator:"\n")
        cues[id]=text;order.append(id)
    }
    var groups=root[12].map(Fields.init)
    let selected=root.one(10)
    if !selected.isEmpty,let a=root[11].map(Fields.init).first(where:{$0.one(1)==selected}){
        guard a[3].count<=limit else{throw ImportError.unreadable}
        let byID=Dictionary(groups.map{(Fields($0.one(1)).one(1),$0)},uniquingKeysWith:{first,_ in first})
        let arranged=a[3].compactMap{byID[$0]}
        if arranged.count==a[3].count && !arranged.isEmpty{groups=arranged}
    }
    var slides=[Slide]()
    var remaining=limit,bytes=32_000_000
    for group in groups {
        remaining-=group[2].count
        guard remaining>=0 else{throw ImportError.unreadable}
        let name=Fields(group.one(1)).string(2)
        for id in group[2] {
            if let t=cues[id]{
                bytes-=t.utf8.count+name.utf8.count
                guard bytes>=0 else{throw ImportError.unreadable}
                slides.append(Slide(name.isEmpty ? "Slide" : name,t))
            }
        }
    }
    if slides.isEmpty{slides=order.map{Slide("Slide",cues[$0] ?? "")}}
    guard slides.contains(where:{!$0.text.isEmpty}) else{throw ImportError.unreadable}
    return Deck(title:root.string(3).isEmpty ? fallback : root.string(3),slides:slides)
}
extension Fields {
    func pathFromSelf(_ keys:[Int])->[Data]{
        keys.dropFirst().reduce(self[keys[0]]){ result,k in result.flatMap{Fields($0)[k]} }
    }
}
func readText(_ input:String,_ fallback:String)throws -> Deck{
    var title=fallback, slides=[Slide](), label="Slide", buffer=[String]()
    func flush(){
        if !buffer.isEmpty{slides.append(Slide(label,buffer.joined(separator:"\n")));buffer=[]}
    }
    for raw in input.lines.replacingOccurrences(of:"\u{feff}",with:"").components(separatedBy:"\n"){
        let line=raw.clean
        if line.isEmpty{flush();continue}
        if line.hasPrefix("[") && line.hasSuffix("]"){
            flush();label=String(line.dropFirst().dropLast());continue
        }
        if line.range(of:"(?i)^(verse|chorus|pre[ -]?chorus|bridge|intro|ending|outro|tag|refrain|interlude|instrumental)( *[0-9]+)?[: ]*$",options:.regularExpression) != nil{
            if slides.isEmpty && buffer.count==1{title=buffer[0];buffer=[]}
            if slides.count==1 && slides[0].label=="Slide" && !slides[0].text.contains("\n"){title=slides.removeFirst().text}
            flush();label=line;continue
        }
        if line.lowercased().hasPrefix("ccli song"){flush();label="Credits"}
        buffer.append(line)
        if buffer.count==4{flush()}
    }
    flush()
    guard !slides.isEmpty else{throw ImportError.unreadable}
    return Deck(title:title,slides:slides)
}
// Check the opened regular file before allocating, and enforce the same bound
// during the read even if the selected file changes after the panel closes.
func importBytes(_ url:URL,limit:Int)throws -> Data {
    guard url.isFileURL,limit>0 else{throw ImportError.unreadable}
    let fd=open(url.path,O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    guard fd>=0 else{throw ImportError.unreadable}
    let file=FileHandle(fileDescriptor:fd,closeOnDealloc:true)
    defer{try? file.close()}
    var info=stat()
    guard fstat(fd,&info)==0,(info.st_mode & S_IFMT)==S_IFREG,
          info.st_size>=0,info.st_size<=limit else{throw ImportError.unreadable}
    var data=Data()
    while let chunk=try file.read(upToCount:min(1_048_576,limit-data.count+1)),!chunk.isEmpty {
        guard chunk.count<=limit-data.count else{throw ImportError.unreadable}
        data.append(chunk)
    }
    return data
}

func loadDeck(_ url:URL)throws -> Deck{
    let title=url.deletingPathExtension().lastPathComponent
    let data=try importBytes(url,limit:31_999_999)
    if url.pathExtension.lowercased()=="pro"{return try readPro(data,title)}
    if url.pathExtension.lowercased()=="rtf"{
        let rtf=try NSAttributedString(data:data,options:[.documentType:NSAttributedString.DocumentType.rtf],documentAttributes:nil)
        return try readText(rtf.string,title)
    }
    guard let text=String(data:data,encoding:.utf8) else{throw ImportError.unreadable}
    return try readText(text,title)
}
struct SelahSong:Decodable{
    struct Section:Decodable{
        struct Page:Decodable{let text:String}
        let id:String,name:String,slides:[Page]
    }
    let title:String,sections:[Section],arrangement:[String]
}
func selahDecks(_ url:URL)throws -> [Deck]{
    let songs=try JSONDecoder().decode([SelahSong].self,from:importBytes(url,limit:256_000_000))
    return songs.compactMap{song in
        let arranged=song.arrangement.compactMap{id in song.sections.first{$0.id==id}}
        let sections=arranged.count==song.arrangement.count && !arranged.isEmpty ? arranged : song.sections
        let slides=sections.flatMap{section in section.slides.map{Slide(section.name,$0.text.lines)}}
        guard slides.contains(where:{!$0.text.clean.isEmpty}) else{return nil}
        return Deck(title:song.title,slides:slides)
    }
}

struct Layers:Codable,Equatable{
    // Keep the original atem key for compatibility with saved Stream presets.
    var text=true,background=true,branding=true,atem=true,stage=true
    var fade=0.0
    static let presets:[String:Layers]=[
        "Worship":Layers(fade:0.3),
        "Prayer":Layers(text:false,branding:false,atem:false,fade:0.5),
        "Sermon":Layers(atem:false,fade:0.3),
        "Lyrics only":Layers(background:false,branding:false),
        "Full program":Layers()
    ]
    var summary:String{
        let hidden=[text ? nil : "Text",background ? nil : "Background",branding ? nil : "Graphics",atem ? nil : "Stream",stage ? nil : "Stage"].compactMap{$0}
        return hidden.isEmpty ? "Layers" : "\(hidden.count) hidden"
    }
}
