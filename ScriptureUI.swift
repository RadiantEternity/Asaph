// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers

extension Booth{
    func insertReading(_ deck:Deck,show:Bool){
        if let saved=library.decks.first(where:{$0.scripture==true && $0.title==deck.title && $0.slides==deck.slides && $0.theme==deck.theme && $0.photo==nil && $0.motion==nil}){
            if !library.order.contains(saved.id){library.order.append(saved.id)}
            selected=saved.id
        }else{add(deck)}
        browsing=false;query="";bibleOpen=false
        if show{take(0)}
    }
}
struct ScripturePanel:View{
    @ObservedObject var b:Booth
    @AppStorage("bibleEdition") var version="WEB"
    @State var second=""
    @State var editions=[LocalEdition]()
    @State var managing=false
    @State var prepared:Deck?
    @State var comparisonError=""
    var root:URL { Booth.file.deletingLastPathComponent().appendingPathComponent("Bibles") }
    func translation(_ code:String)throws -> Bible {
        if code == "WEB" {
            if let db=b.bible{return db}
            guard let path=Bundle.main.path(forResource:"Bible",ofType:"sqlite") else{throw PassageError("Bible resource missing. Open the complete Asaph app.")}
            let bible=try Bible(path)
            b.bible=bible
            return bible
        }
        guard let item=editions.first(where:{$0.code==code}) else {throw PassageError("Select an installed Bible.")}
        return try item.open(root)
    }
    func prepare(){
        prepared=nil; comparisonError=""; page=0
        guard !matches.isEmpty else{return}
        do {
            if second.isEmpty { prepared=reading.deck(version,theme) }
            else { prepared=try reading.parallel(version,second,translation(second),theme) }
            if reference,let first=prepared?.slides.firstIndex(where:{$0.label.hasPrefix(matches[selected].id+"  · ")}) {page=first}
        }catch{comparisonError=error.localizedDescription}
    }
    @AppStorage("verseTheme") var theme=3
    @State var input="John 3:16–18"
    @State var matches=[Verse]()
    @State var reference=false
    @State var selected=0
    @State var page=0
    @State var notice=""
    @State var audience:Feed = .audience
    @FocusState var typing:Bool
    var reading:Reading{
        Reading(verses:reference ? matches : Array(matches.dropFirst(selected).prefix(1)))
    }
    func lookup(){
        matches=[];notice="";selected=0;page=0;prepared=nil;comparisonError=""
        do{
            let result=try translation(version).search(input,version)
            reference=result.reference;matches=result.verses;notice=result.notice
            b.lastReference=input;prepare()
        }catch{notice=error.localizedDescription}
    }
    func select(_ index:Int){
        selected=index
        prepare()
    }
    var body:some View{
        VStack(alignment:.leading,spacing:15){
            HStack{
                Label("Bible",systemImage:"book.closed.fill").font(.title2.bold())
                Spacer()
                Text("OFFLINE").captionStyle()
                Picker("Translation",selection:$version){
                    Text("World English Bible · WEB").tag("WEB")
                    ForEach(editions){item in Text(item.title+" · "+item.code).tag(item.code)}
                }.labelsHidden().frame(width:250)
                if !editions.isEmpty {
                    Picker("Compare",selection:$second){
                        Text("Off").tag("")
                        if version != "WEB" {Text("WEB").tag("WEB")}
                        ForEach(editions.filter{$0.code != version}){item in Text(item.code).tag(item.code)}
                    }.frame(width:184)
                }
                if !b.volunteer {Button("Manage Bibles…"){managing=true}}
            }
            HStack{
                HStack{
                    Image(systemName:"magnifyingglass").foregroundStyle(muted)
                    TextField("John 3:16–18, Psalm 23 or keywords",text:$input).focused($typing).textFieldStyle(.plain).onSubmit{lookup()}
                        .onChange(of:input){_,value in if value != b.lastReference{matches=[];notice="";prepared=nil;comparisonError=""}}
                    Button{input="";typing=true}label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain)
                }.padding(10).background(base,in:RoundedRectangle(cornerRadius:8))
                Tool("Search","arrow.right",true){lookup()}
            }
            HStack(spacing:20){
                VStack(alignment:.leading,spacing:10){
                    Text(matches.isEmpty ? "SEARCH" : reference ? "PASSAGE  •  \(matches.count) VERSES" : "MATCHES  •  \(matches.count)").captionStyle()
                    if !notice.isEmpty{Text(notice).foregroundStyle(.orange).fixedSize(horizontal:false,vertical:true)}
                    if matches.isEmpty{
                        Text("Enter a chapter or verse range. Search for words in any order, or use quotation marks for an exact phrase.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                        ForEach(["Psalm 23","1 Cor 13:4–7","faith hope love","\"good shepherd\""],id:\.self){example in
                            Button(example){input=example;lookup()}.buttonStyle(.plain).foregroundStyle(mint)
                        }
                        Spacer()
                    }else{
                        ScrollView{
                            LazyVStack(spacing:6){
                                ForEach(matches.indices,id:\.self){i in
                                    Button{select(i)}label:{
                                        VStack(alignment:.leading,spacing:5){
                                            Text(matches[i].id).fontWeight(.semibold).foregroundStyle(mint)
                                            Text(matches[i].body).lineLimit(4).lineSpacing(2).multilineTextAlignment(.leading)
                                        }.padding(10).frame(maxWidth:.infinity,alignment:.leading).background(i==selected ? mint.opacity(0.13) : base,in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())
                                    }.buttonStyle(.plain)
                                }
                            }
                        }.id(input+version)
                    }
                }.frame(width:329)
                Divider()
                if let prepared {preview(prepared)}
                else if !comparisonError.isEmpty {Text(comparisonError).foregroundStyle(.orange).frame(maxWidth:.infinity)}
                else{Text("Preview a passage before adding it to your service.").foregroundStyle(muted).frame(maxWidth:.infinity)}
            }.frame(height:390)
            Divider()
            HStack{
                Button("Close"){b.bibleOpen=false}.keyboardShortcut(.cancelAction)
                Spacer()
                if let d=prepared {
                    if b.volunteer{
                        Tool("Live now · Show passage","play.fill"){b.temporary=d;b.selected=d.id;b.take(0);b.bibleOpen=false}
                    }else{
                    Tool("Add to playlist","plus",true){b.insertReading(d,show:false)}
                    Tool("Live now · Add & show first slide","play.fill"){b.insertReading(d,show:true)}
                    }
                }
            }
        }.padding(22).frame(width:890)
        .onAppear{
            input=b.lastReference
            do {
                editions=try LocalEdition.list(root)
                if !editions.contains(where:{$0.code==version}){version="WEB"}
                lookup();typing=true
            } catch {notice=error.localizedDescription}
        }
        .onChange(of:version){_,value in
            if second==value {second=""}
            lookup()
        }
        .onChange(of:second){_,_ in prepare()}
        .onChange(of:theme){_,_ in prepared?.theme=theme}
        .sheet(isPresented:$managing){BibleManager(root:root,editions:$editions,version:$version,second:$second)}
    }
    func preview(_ d:Deck)->some View{
        VStack(alignment:.leading,spacing:12){
            HStack{
                Text(d.title).font(.headline).lineLimit(1)
                Spacer()
                Picker("Screen",selection:$audience){
                    Text("Audience").tag(Feed.audience)
                    Text("Stream").tag(Feed.stream)
                }.labelsHidden().pickerStyle(.segmented).frame(width:168)
            }
            Frame(cue:Cue(deck:d,index:min(page,d.slides.count-1)),feed:audience).boothCanvas().clipShape(RoundedRectangle(cornerRadius:9))
            HStack{
                Button{page-=1}label:{Image(systemName:"chevron.left")}.disabled(page<=0)
                Text("Slide \(page+1) of \(d.slides.count)").monospacedDigit()
                Button{page+=1}label:{Image(systemName:"chevron.right")}.disabled(page+1>=d.slides.count)
                Spacer()
                Picker("Theme",selection:$theme){ForEach(themes.indices,id:\.self){i in Text(themes[i]).tag(i)}}.fixedSize()
            }
            Text(reference ? "The whole passage will be added in verse order." : "Only the selected verse will be added.").foregroundStyle(muted)
        }.frame(maxWidth:.infinity,alignment:.topLeading)
    }
}
struct ScriptureText:View{
    let cue:Cue
    let lower:Bool
    func column(_ text:String,_ width:CGFloat)->some View{
        Text(text).font(.system(size:width*(lower ? 0.022 : 0.032),weight:.semibold))
            .multilineTextAlignment(.center).lineLimit(lower ? 7 : 12).minimumScaleFactor(0.4)
            .frame(maxWidth:.infinity)
    }
    var body:some View{
        GeometryReader{g in
            let w=g.size.width,h=g.size.height
            VStack(spacing:h*0.028){
                if lower{Spacer(minLength:0)}
                if let other=cue.slide.parallelText {
                    HStack(spacing:w*0.04){
                        column(cue.slide.text,w)
                        column(other,w)
                    }.frame(maxHeight:h*(lower ? 0.33 : 0.68))
                }else{
                Text(cue.slide.text).font(.system(size:w*(lower ? 0.027 : 0.042),weight:.semibold)).lineLimit(lower ? 4 : 8).minimumScaleFactor(0.45).multilineTextAlignment(.center).frame(maxHeight:h*(lower ? 0.235 : 0.62),alignment:lower ? .bottom : .center)
                }
                Text(cue.slide.label).font(.system(size:w*(lower ? 0.019 : 0.023),weight:.bold)).lineLimit(1).minimumScaleFactor(0.6)
            }.padding(.horizontal,w*0.07).padding(.bottom,lower ? h*0.075 : 0).frame(width:w,height:h).shadow(color:lower ? .clear : .black.opacity(0.9),radius:w*0.004)
        }
    }
}

private struct BibleManager: View {
    let root: URL
    @Binding var editions: [LocalEdition]
    @Binding var version: String
    @Binding var second: String
    @Environment(\.dismiss) private var dismiss
    @State private var removing: LocalEdition?
    @State private var progress = ""
    @State private var reports = [String]()
    @State private var stop = false

    private func pick() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.xml]
        panel.allowsMultipleSelection = true
        panel.message = "Choose XMLBIBLE files you have permission to use."
        guard panel.runModal() == .OK else { return }
        let files = panel.urls
        progress = "Preparing…"; reports = []; stop = false
        Task {
            for (i,url) in files.enumerated() {
                if stop { break }
                progress = "\(i+1) of \(files.count) · \(url.lastPathComponent)"
                do {
                    let edition = try await Task.detached(priority:.utility) { [root] in
                        try BibleXML.install(url,in:root)
                    }.value
                    editions.append(edition)
                    reports.append("\(edition.title) · \(edition.code) · \(edition.summary)")
                } catch {
                    reports.append("\(url.lastPathComponent) — \(error.localizedDescription)")
                }
            }
            editions.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
            progress = ""
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("Bible translations").font(.title2.bold())
                Spacer()
                Button("Import XML…"){ pick() }.disabled(!progress.isEmpty)
            }
            Text("Choose one or more plain XMLBIBLE files up to 32 MB each. Use only translations you have permission to present. Imported Bibles stay on this Mac.").foregroundStyle(muted)
            List {
                Text("World English Bible · WEB     Built in").foregroundStyle(muted)
                ForEach(editions) { edition in
                    HStack {
                        VStack(alignment:.leading,spacing:4) {
                            Text(edition.title+" · "+edition.code).fontWeight(.semibold)
                            Text(edition.language+" · "+edition.summary).font(.caption).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                        }
                        Spacer()
                        Button(version == edition.code ? "Selected" : "Use") {
                            if second == edition.code { second = "" }
                            version = edition.code
                            dismiss()
                        }.disabled(version == edition.code)
                        Button { removing = edition } label: {Image(systemName:"trash")}.help("Remove local translation")
                    }.padding(.vertical,4)
                }
            }.buttonStyle(.borderless).disabled(!progress.isEmpty)
            if !reports.isEmpty {
                ScrollView {
                    Text(reports.joined(separator:"\n")).font(.callout).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)
                }.frame(maxHeight:96)
            }
            HStack {
                if !progress.isEmpty {
                    ProgressView().controlSize(.small)
                    Text(progress).lineLimit(1)
                    Button("Stop after file"){stop = true}.disabled(stop)
                }
                Spacer()
                Button("Done"){dismiss()}.keyboardShortcut(.defaultAction).disabled(!progress.isEmpty)
            }
        }.padding(22).frame(width:660,height:500)
        .interactiveDismissDisabled(!progress.isEmpty)
        .alert("Remove \(removing?.title ?? "")?",isPresented:Binding(get:{removing != nil},set:{if !$0 {removing=nil}}),presenting:removing) { item in
            Button("Cancel",role:.cancel){}
            Button("Remove",role:.destructive) {
                do {
                    try FileManager.default.removeItem(at:item.folder(root))
                    editions.removeAll{$0.id == item.id}
                    if version == item.code {version = "WEB"; second = ""}
                    if second == item.code {second = ""}
                } catch {reports = [error.localizedDescription]}
            }
        } message: { _ in Text("Only the local search index is removed. Your original XML and saved slides will stay intact.") }
    }
}
