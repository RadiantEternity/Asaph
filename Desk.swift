// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

let lilac=deskColor(0x5342BA,0xC1B5FF)
let tile=deskColor(0xEBEDF4,0x272A34)
let edge=Color.primary.opacity(0.115)
let amber=deskColor(0x884411,0xFFCB69)

struct AboutAsaph:View {
    @Environment(\.dismiss) private var dismiss
    var body:some View{
        VStack(spacing:16){
            AsaphMark().scaleEffect(1.8).frame(height:86)
            VStack(spacing:5){
                Text("Asaph").font(.system(size:32,weight:.bold))
                Text("Presentation software for churches.").font(.title3)
                Text("1.1.2 Alpha  ·  Build " + (Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "114")).fontWeight(.semibold).foregroundStyle(amber)
                Text("For rehearsal. Keep a backup ready.").foregroundStyle(muted)
            }
            Divider()
            Link("Developed by Radiant Eternity ↗",destination:developerURL).foregroundStyle(lilac)
            HStack{
                Button("License"){if let url=Bundle.main.url(forResource:"LICENSE",withExtension:"txt"){NSWorkspace.shared.open(url)}}
                Spacer()
                Link("Report a Bug ↗",destination:bugReportURL).help("Opens a public GitHub form. No logs are sent automatically.")
                Spacer()
                Button("Done"){dismiss()}.keyboardShortcut(.defaultAction)
            }
        }.padding(26).frame(width:400).background(surface)
    }
}

struct Touch:ButtonStyle{
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View{
        configuration.label.opacity(enabled ? (configuration.isPressed ? 0.68 : 1) : 0.43)
    }
}
struct AsaphMark:View{
    var body:some View{
        if let image=Self.art{
            Image(nsImage:image).resizable().scaledToFit().frame(width:49,height:49).accessibilityHidden(true)
        }else{Image(systemName:"music.note").accessibilityHidden(true)}
    }
    static var art:NSImage?{
        if let url=Bundle.main.url(forResource:"AsaphMark",withExtension:"png"){return NSImage(contentsOf:url)}
        return NSImage(contentsOfFile:"AsaphMark.png")
    }
}
extension Booth{
    var isEmpty:Bool{!browsing && library.order.isEmpty && temporary?.id != selected}
    var currentIndex:Int?{program?.deck==deck ? program?.index : nil}
    var upcoming:Int?{
        guard !isEmpty else{return nil}
        let i=queued ?? ((currentIndex ?? -1)+1)
        return deck.slides.indices.contains(i) ? i : nil
    }
    func clickSlide(_ i:Int){
        guard deck.slides.indices.contains(i) else{return}
        if cueFirst{queued=i}else{take(i)}
    }
    func forward(){
        if let i=upcoming{take(i)}
    }
    func browseCue(_ step:Int){
        guard !isEmpty else{return}
        if cueFirst{
            let start=queued ?? currentIndex ?? (step>0 ? -1 : deck.slides.count)
            let target=start+step
            if deck.slides.indices.contains(target){queued=target}
        }else{advance(step)}
    }
}
struct DeskHeader:View{
    @ObservedObject var b:Booth
    var body:some View{
        HStack(spacing:9){
            AsaphMark()
            VStack(alignment:.leading,spacing:0){
                HStack(spacing:4){
                    Text("Asaph").font(.system(size:20,weight:.bold))
                    Text("ALPHA").font(.system(size:9,weight:.bold)).foregroundStyle(amber).padding(.horizontal,4).padding(.vertical,2).background(amber.opacity(0.14),in:Capsule())
                }
                Text("Radiant Eternity").font(.system(size:11,weight:.medium)).foregroundStyle(muted)
            }.fixedSize()
            Divider().frame(height:22).padding(.horizontal,8)
            if !b.volunteer{
                Tool("New","plus"){b.editing=Deck(title:"",slides:[Slide("Slide","")])}.keyboardShortcut("n").disabled(b.locked)
                Menu{
                    Button("Presentation or PDF…"){b.pick()}.keyboardShortcut("i")
                    Button("OnSong set…"){b.listAction = .songs}
                    Button("SongSelect lyrics…"){b.songs=true}
                    Button("Media files…"){b.binOpen=true;b.bin.pick()}
                }label:{Label(b.importing ? "Importing…" : "Import",systemImage:"square.and.arrow.down")}.disabled(b.importing || b.locked).menuStyle(.borderlessButton).fixedSize().padding(.horizontal,12).frame(height:35).background(tile,in:RoundedRectangle(cornerRadius:10))
            }
            Tool("Bible","book.closed"){b.bibleOpen=true}.keyboardShortcut("b")
            Tool("Media","photo.stack",b.binOpen){b.binOpen.toggle()}.keyboardShortcut("m",modifiers:[.command,.shift])
            Spacer()
            ServiceButton(b:b,sound:b.sound).padding(.horizontal,12).frame(height:35).background(tile,in:RoundedRectangle(cornerRadius:10))
            Tool(b.volunteer ? "Volunteer" : "Check",b.volunteer ? "lock.fill" : "checkmark.shield"){b.showCheck=true}
            Divider().frame(height:22).padding(.horizontal,3)
            Tool(b.feeds.isEmpty ? "Outputs off" : "Outputs • \(b.feeds.count)","display.2",!b.feeds.isEmpty){b.outputs=true}
        }.padding(.horizontal,20).frame(height:70).background(surface)
    }
}
struct DeskFooter:View{
    @ObservedObject var b:Booth
    var body:some View{
        HStack(spacing:9){
            Image(systemName:b.feeds.isEmpty ? "display" : "dot.radiowaves.left.and.right")
            Text(b.feeds.isEmpty ? "Rehearsal" : "Outputs on").bold()
            Text(b.feeds.isEmpty ? "No external screens" : b.feeds.joined(separator:" · ")).foregroundStyle(muted).lineLimit(1)
            Spacer()
            if b.locked || b.saveFailed{
                Button(b.locked ? "Saving disabled" : "Unsaved changes"){b.showCheck=true}.foregroundStyle(.orange)
            }
            hint("← →",b.cueFirst ? "Cue" : "Slides")
            hint("Space",b.queued==nil ? "Next" : "Take")
            hint("Esc","Clear")
            hint("⇧⌘K","Close outputs")
            Divider().frame(height:16).padding(.horizontal,6)
            Text(Date(),style:.time).monospacedDigit().fontWeight(.semibold)
        }.font(.system(size:12)).padding(.horizontal,18).frame(height:40).background(surface)
    }
    func hint(_ key:String,_ label:String)->some View{
        HStack(spacing:6){Text(key).fontWeight(.medium).padding(.horizontal,6).frame(height:21).background(tile,in:RoundedRectangle(cornerRadius:5));Text(label).foregroundStyle(muted)}.padding(.leading,5)
    }
}
struct DeskSidebar:View{
    @ObservedObject var b:Booth
    @FocusState var searching:Bool
    var body:some View{
        VStack(alignment:.leading,spacing:14){
            SetBar(b:b).disabled(b.volunteer)
            HStack(spacing:4){
                tab("Service",false,"list.number")
                tab("Library",true,"books.vertical")
            }.padding(3).background(base,in:RoundedRectangle(cornerRadius:11))
            HStack{
                Image(systemName:"magnifyingglass")
                TextField(b.browsing ? "Search library" : "Find in service",text:$b.query).textFieldStyle(.plain).focused($searching).onSubmit{searching=false}
                if !b.query.isEmpty{Button{b.query="";searching=false}label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain).accessibilityLabel("Clear search")}
            }.foregroundStyle(muted).padding(.horizontal,10).frame(height:35).background(base,in:RoundedRectangle(cornerRadius:9)).overlay(RoundedRectangle(cornerRadius:9).stroke(searching ? lilac : edge))
            let items=b.browsing ? b.library.decks : b.library.service
            let rows=Array(items.enumerated()).filter{b.query.isEmpty || $0.element.title.localizedCaseInsensitiveContains(b.query)}
            HStack{Text(b.browsing ? "PRESENTATIONS" : "SERVICE ORDER").captionStyle();Spacer();Text("\(rows.count)").monospacedDigit().foregroundStyle(muted)}
            ScrollView{
                LazyVStack(spacing:4){
                    ForEach(rows,id:\.offset){i,d in row(d,i)}
                    if rows.isEmpty{Text(b.query.isEmpty ? "Open Library and use + to add a presentation." : "No presentations found.").foregroundStyle(muted).padding(.top,14)}
                }
            }
            if !b.volunteer{
                Divider()
                if b.browsing && FileManager.default.fileExists(atPath:b.legacy.path){
                    Tool("Copy Selah library","square.on.square"){b.copyLibrary()}
                }else{
                    Button{b.listAction = .songs}label:{Label("Import OnSong set",systemImage:"music.note.list").fontWeight(.medium).foregroundStyle(lilac).frame(maxWidth:.infinity,alignment:.leading).frame(height:28)}.buttonStyle(.plain)
                }
            }
        }.padding(16)
    }
    func tab(_ title:String,_ library:Bool,_ icon:String)->some View{
        Button{b.query="";searching=false;b.browsing=library;b.syncSelection()}label:{
            Label(title,systemImage:icon).font(.system(size:13,weight:.medium)).frame(maxWidth:.infinity).frame(height:31).foregroundStyle(b.browsing==library ? Color.primary : muted).background(b.browsing==library ? tile : .clear,in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())
        }.buttonStyle(Touch()).accessibilityAddTraits(b.browsing==library ? .isSelected : [])
    }
    func row(_ d:Deck,_ i:Int)->some View{
        let chosen=b.selected==d.id
        let showing=b.program?.deck.id==d.id
        return HStack(spacing:6){
            Button{
                b.selected=d.id;searching=false
            }label:{
                HStack(spacing:10){
                    ZStack{
                        RoundedRectangle(cornerRadius:9).fill(chosen ? lilac.opacity(0.17) : Color.primary.opacity(0.055))
                        if showing{Image(systemName:"play.fill").foregroundStyle(mint)}
                        else if b.browsing{Image(systemName:d.scripture==true ? "book.closed" : d.asset != nil ? "film" : "rectangle.stack")}
                        else{Text(String(format:"%02d",i+1)).font(.system(size:12,weight:.semibold,design:.rounded)).monospacedDigit()}
                    }.frame(width:32,height:32).foregroundStyle(chosen ? lilac : muted)
                    VStack(alignment:.leading,spacing:3){
                        Text(d.title).font(.system(size:14,weight:chosen ? .semibold : .medium)).lineLimit(1)
                        Text(showing ? "In program" : "\(d.slides.count) slide\(d.slides.count==1 ? "" : "s")").font(.system(size:12)).foregroundStyle(showing ? mint : muted)
                    }
                    Spacer(minLength:0)
                }.contentShape(Rectangle())
            }.accessibilityAddTraits(chosen ? .isSelected : [])
            if !b.volunteer{
                if b.browsing{
                    Button{b.library.order.append(d.id)}label:{Image(systemName:"plus.circle").frame(width:24,height:32)}.accessibilityLabel("Add \(d.title) to service")
                }else{
                    Menu{
                        Button("Move up"){b.library.order.swapAt(i,i-1)}.disabled(i==0)
                        Button("Move down"){b.library.order.swapAt(i,i+1)}.disabled(i+1>=b.library.order.count)
                        Button("Remove from service"){b.library.order.remove(at:i);b.syncSelection()}
                    }label:{Image(systemName:"ellipsis").frame(width:23,height:30)}.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel("Options for \(d.title)")
                }
            }
        }.buttonStyle(.plain).padding(9).background(chosen ? lilac.opacity(0.14) : .clear,in:RoundedRectangle(cornerRadius:11)).overlay(RoundedRectangle(cornerRadius:11).stroke(chosen ? lilac.opacity(0.32) : .clear))
    }
}
struct SlideWall:View{
    @ObservedObject var b:Booth
    @State private var columns=2
    var body:some View{
        VStack(alignment:.leading,spacing:16){
            HStack{
                VStack(alignment:.leading,spacing:5){
                    Text(b.deck.title).font(.system(size:25,weight:.bold)).lineLimit(1)
                    Text("\(b.deck.slides.count) slide\(b.deck.slides.count==1 ? "" : "s")   ·   \(backgroundName)").foregroundStyle(muted)
                }
                Spacer()
                if !b.volunteer{Tool("Edit","pencil"){b.editing=b.deck}.keyboardShortcut("e").disabled(b.deck.asset != nil || b.deck.slides.first?.pageFile != nil)}
                Menu{
                    Button("Large slides"){columns=2}
                    Button("Small slides"){columns=3}
                    Button("Text list"){columns=1}
                }label:{Image(systemName:columns==1 ? "list.bullet" : columns==2 ? "square.grid.2x2" : "square.grid.3x3")}.fixedSize().menuStyle(.borderlessButton).padding(8).background(tile,in:RoundedRectangle(cornerRadius:9)).accessibilityLabel("Slide layout")
            }
            HStack{
                Label(b.cueFirst ? "Click to cue" : "Click to show",systemImage:b.cueFirst ? "eye" : "play.circle").foregroundStyle(b.cueFirst ? amber : muted)
                Spacer()
                Toggle("Cue first",isOn:$b.cueFirst).toggleStyle(.switch).controlSize(.small).help("Check a slide before showing it with Space or Take")
            }.font(.system(size:13,weight:.medium))
            ScrollViewReader{reader in
                ScrollView{
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:15),count:columns),spacing:15){
                        ForEach(b.deck.slides.indices,id:\.self){i in slide(i).id(i)}
                    }.padding(3)
                }.onChange(of:b.queued ?? b.currentIndex){_,i in if let i{reader.scrollTo(i)}}.onChange(of:b.selected){_,_ in reader.scrollTo(0,anchor:.top)}
            }
        }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
    }
    var backgroundName:String{
        let d=b.deck
        if d.asset != nil{return d.videoFile != nil ? "Video" : "Image"}
        if d.slides.first?.pageFile != nil{return "PDF"}
        return d.motion != nil ? "Motion" : d.photo != nil ? "Photo" : themes[d.theme]
    }
    func slide(_ i:Int)->some View{
        let on=b.currentIndex==i,ready=b.queued==i
        let color=ready ? amber : on ? mint : muted
        let s=b.deck.slides[i]
        return Button{
            NSApp.keyWindow?.makeFirstResponder(nil)
            b.clickSlide(i)
        }label:{
            VStack(alignment:.leading,spacing:0){
                if columns != 1{Frame(cue:Cue(deck:b.deck,index:i)).boothCanvas()}
                HStack(spacing:8){
                    Text(String(format:"%02d",i+1)).font(.system(size:12,weight:.medium,design:.monospaced)).foregroundStyle(color)
                    Text(s.label).fontWeight(.medium).lineLimit(1)
                    Spacer(minLength:0)
                    if on || ready{
                        Image(systemName:ready ? "eye.fill" : "play.fill").foregroundStyle(color)
                        if columns != 3{Text(ready ? "Cued" : "Program").foregroundStyle(color).font(.caption.bold())}
                    }
                }.font(.system(size:13)).padding(.horizontal,12).frame(height:34)
                if columns==1{Text(s.text.isEmpty ? backgroundName : s.text).font(.system(size:16,weight:.medium)).multilineTextAlignment(.leading).padding(.horizontal,12).padding(.bottom,14)}
            }.frame(maxWidth:.infinity,alignment:.leading).background((ready || on) ? color.opacity(0.13) : surface).clipShape(RoundedRectangle(cornerRadius:12,style:.continuous)).overlay(RoundedRectangle(cornerRadius:12,style:.continuous).stroke(ready || on ? color : edge,lineWidth:ready || on ? 2 : 1)).contentShape(Rectangle())
        }.buttonStyle(Touch()).accessibilityLabel("Slide \(i+1), \(s.label), \(s.text)").accessibilityValue(ready ? "Cued" : on ? "In program" : "").accessibilityHint(b.cueFirst ? "Cue for review" : "Show this slide")
    }
}
struct ProgramRail:View{
    @ObservedObject var b:Booth
    @State var view:Feed = .audience
    var body:some View{
        GeometryReader{g in
            let compact=g.size.height<565
            VStack(alignment:.leading,spacing:compact ? 8 : 14){
                HStack{
                    Text("Program").font(.system(size:19,weight:.bold))
                    Spacer()
                    Button{b.showLayers=true}label:{Label(b.layers.summary,systemImage:"square.3.layers.3d").foregroundStyle(b.layers.summary=="Layers" ? lilac : amber).padding(.horizontal,9).frame(height:29).background(tile,in:Capsule())}.buttonStyle(.plain).popover(isPresented:$b.showLayers){LayerPanel(b:b)}
                }
                Picker("Program preview",selection:$view){
                    Text("Audience").tag(Feed.audience);Text("Stream").tag(Feed.stream);Text("Stage").tag(Feed.stage)
                }.labelsHidden().pickerStyle(.segmented)
                LiveView(b:b,feed:view).boothCanvas().clipShape(RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(b.routed(view)==nil ? edge : mint.opacity(0.55)))
                HStack{
                    Circle().fill(b.routed(view)==nil ? muted : mint).frame(width:7,height:7)
                    Text(b.routed(view).map{"\($0.deck.title)  ·  \($0.index+1)/\($0.deck.slides.count)"} ?? (b.program==nil ? "Screen clear" : "Hidden on this feed")).lineLimit(1).fontWeight(.medium)
                }.foregroundStyle(muted)
                HStack(spacing:8){
                    Button{b.advance(-1)}label:{Image(systemName:"chevron.left").frame(width:40,height:compact ? 36 : 43).background(tile,in:RoundedRectangle(cornerRadius:11))}.accessibilityLabel("Previous program slide").help("Previous slide").disabled((b.currentIndex ?? 0)<1)
                    Button{b.forward()}label:{
                        HStack{Image(systemName:"play.fill");Text(b.queued != nil ? "Take slide" : b.currentIndex==nil ? "Start" : "Next slide");Spacer();Image(systemName:"space").font(.body)}.font(.system(size:15,weight:.semibold)).padding(.horizontal,14).frame(height:compact ? 36 : 43).foregroundStyle(base).background(b.queued != nil ? amber : mint,in:RoundedRectangle(cornerRadius:11))
                    }.disabled(b.upcoming==nil)
                }.buttonStyle(Touch())
                Button{b.clear()}label:{
                    HStack{Image(systemName:"xmark.rectangle");Text("Clear all screens").fontWeight(.medium);Spacer();Text("Esc").font(.caption)}.padding(.horizontal,13).frame(height:compact ? 33 : 39).foregroundStyle(deskColor(0xA51A30,0xFF9EA1)).background(Color.red.opacity(0.12),in:RoundedRectangle(cornerRadius:10))
                }.buttonStyle(Touch())
                if b.program?.deck.videoFile != nil{ClipControls(movies:b.movies)}
                Divider()
                ScrollView{
                    VStack(alignment:.leading,spacing:9){
                        HStack{
                            Text(b.queued != nil ? "CUED" : "UP NEXT").captionStyle()
                            Spacer()
                            if b.queued != nil{Button("Cancel cue"){b.queued=nil}.buttonStyle(.plain).foregroundStyle(amber)}
                        }
                        if let i=b.upcoming{
                            Text("\(b.deck.title)  ·  \(i+1) of \(b.deck.slides.count)").font(.system(size:13,weight:.medium)).foregroundStyle(b.queued==nil ? lilac : amber)
                            if b.queued != nil || b.deck.slides[i].text.isEmpty{Frame(cue:Cue(deck:b.deck,index:i)).boothCanvas().clipShape(RoundedRectangle(cornerRadius:9))}
                            else{Text(b.deck.slides[i].text).font(.system(size:17,weight:.medium)).lineSpacing(4)}
                        }else{Text(b.isEmpty ? "Choose a presentation" : "End of presentation").foregroundStyle(muted)}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }.padding(.horizontal,16).padding(.vertical,compact ? 10 : 18)
        }
    }
}
