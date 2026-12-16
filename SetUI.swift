// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers

enum ListAction:String,Identifiable{
    case new="New playlist", duplicate="Duplicate playlist", rename="Rename playlist", songs="Import OnSong set"
    var id:String{rawValue}
}
extension Booth {
    func activate(_ l:Library){
        library=l;query="";browsing=false
        if let first=l.order.first{selected=first}
    }
    func choose(_ id:UUID){
        var l=library;l.current=id;activate(l)
    }
}
struct SetBar:View{
    @ObservedObject var b:Booth
    var body:some View{
        VStack(alignment:.leading,spacing:8){
            HStack{
                Text("Playlist").font(.system(size:18,weight:.bold))
                Spacer()
                Menu{
                    Button("New playlist…"){b.listAction = .new}
                    Button("Duplicate for another week…"){b.listAction = .duplicate}
                    Button("Rename…"){b.listAction = .rename}
                    Divider()
                    Button("Import OnSong set…"){b.listAction = .songs}
                }label:{Image(systemName:"plus.circle.fill").font(.title2).foregroundStyle(lilac)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Manage playlists").accessibilityLabel("Manage playlists")
            }
            Picker("Playlist",selection:Binding(get:{b.library.current},set:{b.choose($0)})){
                ForEach(b.library.lists){p in Text(p.name).tag(p.id)}
            }.labelsHidden().controlSize(.large).frame(maxWidth:.infinity)
        }
    }
}
struct SetSheet:View{
    @ObservedObject var b:Booth
    let action:ListAction
    @State var name=""
    @State var pasted=""
    @State var rows=[SetEntry]()
    @State var warning=""
    @State var append=false
    @State var focus:UUID?
    @State var lookup=""
    @State var busy=false
    var isImport:Bool{action == .songs}
    var canSave:Bool{
        if busy{return false}
        if !(isImport && append) && (name.clean.isEmpty || b.library.lists.contains(where:{$0.name.lowercased()==name.clean.lowercased() && !(action == .rename && $0.id==b.library.current)})){return false}
        return !isImport || (!rows.isEmpty && !rows.contains{$0.selected==nil})
    }
    func save(){
        var l=b.library
        switch action{
        case .new:l.create(name.clean,[])
        case .duplicate:l.create(name.clean,l.order)
        case .rename:l.lists[l.index].name=name.clean
        case .songs:
            var ids=[UUID]()
            for row in rows{
                guard let chosen=row.selected else{return}
                if let d=row.imported,d.id==chosen{
                    if let existing=l.decks.first(where:{$0.title==d.title && $0.slides==d.slides}){ids.append(existing.id);continue}
                    l.decks.append(d)
                }
                ids.append(chosen)
            }
            if append{l.order+=ids}else{l.create(name.clean,ids)}
        }
        b.activate(l);b.listAction=nil
    }
    func load(_ urls:[URL]){
        guard !urls.isEmpty else{return}
        busy=true;warning=""
        let decks=b.library.decks
        DispatchQueue.global(qos:.userInitiated).async{
            let result=Result{try OnSong.files(urls,decks)}
            DispatchQueue.main.async{
                busy=false
                switch result{
                case .success(let entries):rows=entries;focus=entries.first?.id
                case .failure(let err):warning=err.localizedDescription
                }
            }
        }
    }
    func pick(){
        let p=NSOpenPanel()
        p.allowedContentTypes=(OnSong.types+["zip"]).compactMap{UTType(filenameExtension:$0)}
        p.allowsMultipleSelection=true
        if p.runModal() == .OK{load(p.urls)}
    }
    var body:some View{
        VStack(alignment:.leading,spacing:15){
            Text(action.rawValue).font(.title2.bold())
            if isImport{
                Picker("Destination",selection:$append){
                    Text("New playlist").tag(false);Text("Append to current").tag(true)
                }.pickerStyle(.segmented).labelsHidden()
            }
            if append{Text(b.library.name).foregroundStyle(mint)}
            else{TextField("Unique playlist name",text:$name).textFieldStyle(.roundedBorder)}
            if isImport{
                if rows.isEmpty{source}else{review}
            }else{
                Text(action == .duplicate ? "Copies this week’s order. Presentations stay linked to the library, so edits apply across weeks." : "Use a different name for each service. You can switch playlists without changing the live slide.").fixedSize(horizontal:false,vertical:true).foregroundStyle(muted)
            }
            if !warning.isEmpty{Text(warning).foregroundStyle(.orange).fixedSize(horizontal:false,vertical:true)}
            if !append && !name.clean.isEmpty && b.library.lists.contains(where:{$0.name.lowercased()==name.clean.lowercased() && !(action == .rename && $0.id==b.library.current)}){Text("That name is taken. Enter a different date or service name.").foregroundStyle(.orange)}
            HStack{
                if isImport && !rows.isEmpty{Button("Back"){rows=[];focus=nil;warning=""}}
                Spacer()
                Button("Cancel"){b.listAction=nil}.keyboardShortcut(.cancelAction)
                Tool(isImport ? "Import set" : "Save","checkmark",true){save()}.disabled(!canSave)
            }
        }.padding(24).frame(width:isImport ? 760 : 450)
        .onAppear{
            let sunday=Calendar.current.nextDate(after:Calendar.current.startOfDay(for:Date()).addingTimeInterval(-1),matching:DateComponents(weekday:1),matchingPolicy:.nextTime) ?? Date()
            name=action == .rename ? b.library.name : sunday.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year())
        }
    }
    var source:some View{
        VStack(alignment:.leading,spacing:12){
            Text("Export the set from OnSong as individual OnSong text or ChordPro files. Keep numeric prefixes for song order. A ZIP of those files also works.").fixedSize(horizontal:false,vertical:true)
            HStack{Tool("Choose files or ZIP","folder"){pick()};if busy{ProgressView().controlSize(.small)}}
            Divider()
            Text("Or paste song titles in order, one per line").font(.headline)
            TextEditor(text:$pasted).font(.body).scrollContentBackground(.hidden).padding(10).frame(height:155).background(base,in:RoundedRectangle(cornerRadius:8))
            Tool("Match titles","magnifyingglass"){
                let titles=pasted.lines.components(separatedBy:"\n").map{$0.unnumbered}.filter{!$0.isEmpty}
                guard (1...100).contains(titles.count) else{warning="Use 1–100 titles.";return}
                rows=titles.map{SetEntry($0,nil,b.library.decks)}
                warning="";focus=rows.first?.id
            }.disabled(pasted.clean.isEmpty)
        }.disabled(busy)
    }
    func chosen(_ r:SetEntry)->Deck?{
        guard let id=r.selected else{return nil}
        return r.imported?.id==id ? r.imported : b.library.decks.first{$0.id==id}
    }
    var review:some View{
        VStack(alignment:.leading,spacing:10){
            Text("Review \(rows.count) songs • \(rows.filter{$0.selected==nil}.count) unresolved").bold()
            Text("Check the order, lyrics and credits. Select a row to change its match or remove it.").foregroundStyle(muted)
            HStack(alignment:.top,spacing:15){
                ScrollView{
                    VStack(spacing:4){
                        ForEach(rows){r in
                            Button{focus=r.id;lookup=""}label:{
                                HStack{
                                    Text("\((rows.firstIndex{$0.id==r.id} ?? 0)+1)").foregroundStyle(muted)
                                    VStack(alignment:.leading,spacing:4){
                                        Text(r.title).lineLimit(1)
                                        Text(r.selected==nil ? "Choose a song" : r.selected==r.imported?.id ? "New from chart" : "Library • "+(chosen(r)?.title ?? "")).lineLimit(1).font(.caption).foregroundStyle(r.selected==nil ? Color.orange : mint)
                                    }
                                    Spacer()
                                }.padding(9).background(focus==r.id ? mint.opacity(0.13) : base,in:RoundedRectangle(cornerRadius:7)).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                }.frame(width:300)
                Divider()
                if let i=rows.firstIndex(where:{$0.id==focus}){
                    VStack(alignment:.leading,spacing:9){
                        HStack{
                            Button("↑"){rows.swapAt(i,i-1)}.disabled(i==0)
                            Button("↓"){rows.swapAt(i,i+1)}.disabled(i+1==rows.count)
                            Button("Remove"){rows.remove(at:i);focus=rows.first?.id;lookup=""}
                            Spacer()
                            if let d=rows[i].imported{Button("Use chart"){rows[i].selected=d.id;lookup=""}}
                        }
                        TextField("Search library to change match",text:$lookup).textFieldStyle(.roundedBorder)
                        if !lookup.clean.isEmpty{
                            ScrollView{
                                LazyVStack(alignment:.leading){
                                    ForEach(b.library.decks.filter{$0.title.localizedCaseInsensitiveContains(lookup.clean)}){d in
                                        Button{rows[i].selected=d.id;lookup=""}label:{
                                            VStack(alignment:.leading){Text(d.title).foregroundStyle(mint);Text(d.slides.first?.text ?? "").lineLimit(1).font(.caption)}
                                        }.buttonStyle(.plain).padding(.vertical,3)
                                    }
                                }
                            }
                        }else if let d=chosen(rows[i]){
                            Text(d.title).font(.headline)
                            ScrollView{
                                VStack(alignment:.leading,spacing:10){
                                    ForEach(d.slides.indices,id:\.self){n in
                                        Text(d.slides[n].label).font(.caption).foregroundStyle(mint)
                                        Text(d.slides[n].text).frame(maxWidth:.infinity,alignment:.leading)
                                    }
                                }
                            }.id(d.id)
                        }else{Text("No unique title match. Search the library or remove this entry.").foregroundStyle(.orange)}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }.frame(height:325)
        }
    }
}
