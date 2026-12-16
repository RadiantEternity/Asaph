// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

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
    let version="WEB"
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
        matches=[];notice="";selected=0;page=0
        do{
            if b.bible==nil{
                guard let path=Bundle.main.path(forResource:"Bible",ofType:"sqlite") else{throw PassageError("Bible resource missing. Open the complete Asaph app.")}
                b.bible=try Bible(path)
            }
            guard let result=try b.bible?.search(input,version) else{return}
            reference=result.reference;matches=result.verses;notice=result.notice
            b.lastReference=input
        }catch{notice=error.localizedDescription}
    }
    func select(_ index:Int){
        selected=index
        page=reference ? matches.prefix(index).reduce(0){$0+$1.pages(version).count} : 0
    }
    var body:some View{
        VStack(alignment:.leading,spacing:15){
            HStack{
                Label("Bible",systemImage:"book.closed.fill").font(.title2.bold())
                Spacer()
                Text("OFFLINE").captionStyle()
                Text("World English Bible")
            }
            HStack{
                HStack{
                    Image(systemName:"magnifyingglass").foregroundStyle(muted)
                    TextField("John 3:16–18, Psalm 23 or keywords",text:$input).focused($typing).textFieldStyle(.plain).onSubmit{lookup()}
                        .onChange(of:input){_,value in if value != b.lastReference{matches=[];notice=""}}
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
                if !matches.isEmpty{preview(reading.deck(version,theme))}
                else{Text("Preview a passage before adding it to your service.").foregroundStyle(muted).frame(maxWidth:.infinity)}
            }.frame(height:390)
            Divider()
            HStack{
                Button("Close"){b.bibleOpen=false}.keyboardShortcut(.cancelAction)
                Spacer()
                if !matches.isEmpty{
                    let d=reading.deck(version,theme)
                    if b.volunteer{
                        Tool("Show passage","play.fill"){b.temporary=d;b.selected=d.id;b.take(0);b.bibleOpen=false}
                    }else{
                    Tool("Add to playlist","plus",true){b.insertReading(d,show:false)}
                    Tool("Add & show first slide","play.fill"){b.insertReading(d,show:true)}
                    }
                }
            }
        }.padding(22).frame(width:890)
        .onAppear{input=b.lastReference;lookup();typing=true}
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
    var body:some View{
        GeometryReader{g in
            let w=g.size.width,h=g.size.height
            VStack(spacing:h*0.028){
                if lower{Spacer(minLength:0)}
                Text(cue.slide.text).font(.system(size:w*(lower ? 0.027 : 0.042),weight:.semibold)).lineLimit(lower ? 4 : 8).minimumScaleFactor(0.45).multilineTextAlignment(.center).frame(maxHeight:h*(lower ? 0.235 : 0.62),alignment:lower ? .bottom : .center)
                Text(cue.slide.label).font(.system(size:w*(lower ? 0.019 : 0.023),weight:.bold)).lineLimit(1).minimumScaleFactor(0.6)
            }.padding(.horizontal,w*0.07).padding(.bottom,lower ? h*0.075 : 0).frame(width:w,height:h).shadow(color:lower ? .clear : .black.opacity(0.9),radius:w*0.004)
        }
    }
}
