// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers

struct CanvasLayer:View{
    let box:CanvasBox
    let size:CGSize
    var body:some View{
        let alignment:Alignment=box.align==0 ? .leading : box.align==2 ? .trailing : .center
        let px=size.width*box.size
        Group{
            if let bytes=box.picture,let picture=NSImage(data:bytes){
                Image(nsImage:picture).resizable().scaledToFit()
            }else{
                Text(box.text).font(box.font=="System" ? .system(size:px) : .custom(box.font,size:px))
                    .fontWeight(box.bold ? .bold : .regular)
                    .foregroundStyle(Color(red:box.rgb[0],green:box.rgb[1],blue:box.rgb[2]))
                    .multilineTextAlignment(box.align==0 ? .leading : box.align==2 ? .trailing : .center)
                    .minimumScaleFactor(0.15).lineLimit(24).shadow(color:.black.opacity(0.75),radius:size.width*0.004)
            }
        }.frame(width:box.width*size.width,height:box.height*size.height,alignment:alignment).clipped()
            .position(x:box.x*size.width,y:box.y*size.height)
    }
}
struct CanvasContent:View{
    let c:Cue
    var extrasOnly=false
    var body:some View{
        GeometryReader{g in
            let design=c.deck.design ?? Design()
            let extras=c.layers.branding ? c.slide.boxes ?? [] : []
            if !extrasOnly{CanvasLayer(box:primary(design),size:g.size)}
            ForEach(extras.indices,id:\.self){n in CanvasLayer(box:extras[n],size:g.size)}
            if c.layers.branding,let logo=design.logo{CanvasLayer(box:logo,size:g.size)}
        }
    }
    func primary(_ d:Design)->CanvasBox{var box=d.main;box.text=c.slide.text;return box}
}
struct Studio:View{
    @ObservedObject var b:Booth
    @Binding var original:Deck
    @State var d:Deck
    let i:Int
    @State var layer = -1
    @State var drag:CanvasBox?
    @State var undo=[Deck]()
    @State var redo=[Deck]()
    @State var name=""
    @State var warning=""
    @Environment(\.dismiss) var dismiss
    var look:Design{d.design ?? Design(theme:d.theme)}
    var extras:[CanvasBox]{d.slides[i].boxes ?? []}
    var box:CanvasBox{
        if layer == -2,let logo=look.logo{return logo}
        if extras.indices.contains(layer){return extras[layer]}
        var main=look.main;main.text=d.slides[i].text;return main
    }
    func checkpoint(){if undo.last != d{undo.append(d);if undo.count>50{undo.removeFirst()}};redo=[]}
    func apply(_ value:CanvasBox){
        var v=value;v.fit()
        var style=look
        if layer == -2{style.logo=v}
        else if extras.indices.contains(layer){d.slides[i].boxes?[layer]=v}
        else{d.slides[i].text=v.text;v.text="";style.main=v}
        d.design=style
    }
    func bind<T>(_ key:WritableKeyPath<CanvasBox,T>)->Binding<T>{
        Binding(get:{box[keyPath:key]},set:{value in
            if drag==nil{checkpoint()}
            var v=box;v[keyPath:key]=value;apply(v)
        })
    }
    func picture(_ branded:Bool){
        let p=NSOpenPanel();p.allowedContentTypes=[.png,.jpeg,.heic]
        guard p.runModal() == .OK,let url=p.url else{return}
        guard let cg=MediaBin.still(url,branded ? 600 : 1600),let bytes=NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:]) else{warning="Unable to read image";return}
        checkpoint()
        var v=CanvasBox();v.picture=bytes
        if branded{layer = -2;v.x=0.88;v.y=0.14;v.width=0.18;v.height=0.17;apply(v)}
        else{v.width=0.42;v.height=0.48;append(v)}
    }
    func append(_ v:CanvasBox){
        var next=extras;next.append(v);d.slides[i].boxes=next;layer=next.count-1
    }
    func resetLayer(){layer = d.scripture==true ? (look.logo != nil ? -2 : 0) : -1}
    var active:Bool{layer == -1 ? d.scripture != true : layer == -2 ? look.logo != nil : extras.indices.contains(layer)}
    var body:some View{
        VStack(alignment:.leading,spacing:15){
            HStack{
                Text("Slide design").font(.title2.bold())
                Text("•  Slide \(i+1)").foregroundStyle(muted)
                Spacer()
                Tool("Undo","arrow.uturn.backward"){if let last=undo.popLast(){redo.append(d);d=last;resetLayer()}}.disabled(undo.isEmpty)
                Tool("Redo","arrow.uturn.forward"){if let last=redo.popLast(){undo.append(d);d=last;resetLayer()}}.disabled(redo.isEmpty)
            }
            HStack{
                Tool("Text","textformat"){checkpoint();append(CanvasBox(y:0.8,width:0.66,height:0.18,size:0.035,text:"Additional text"))}
                Tool("Image","photo"){picture(false)}
                Tool("Logo","seal"){picture(true)}
                Spacer()
                Menu("Apply style"){
                    Button("Default"){checkpoint();d.design=nil;resetLayer()}
                    ForEach((b.library.styles ?? [:]).keys.sorted(),id:\.self){key in
                        Button(key){checkpoint();d.design=b.library.styles?[key];d.theme=look.theme;resetLayer()}
                    }
                }.fixedSize()
                TextField("New style name",text:$name).frame(width:130)
                Button("Save style"){
                    var styles=b.library.styles ?? [:];var style=look;style.theme=d.theme;styles[name.clean]=style
                    b.library.styles=styles;warning="Style saved to library.";name=""
                }.disabled(name.clean.isEmpty || b.library.styles?[name.clean] != nil)
            }
            HStack(alignment:.top,spacing:20){
                VStack(alignment:.leading,spacing:12){
                    canvas
                    Text("Drag the outlined box to move it. Drag its lower corner to resize.").foregroundStyle(muted)
                    Text("Primary formatting and logo apply to all slides. Additional text and images stay on this slide.").font(.caption).foregroundStyle(muted)
                }.frame(width:592)
                inspector.frame(width:258)
            }
            HStack{
                Text(warning).foregroundStyle(mint)
                Spacer();Button("Cancel"){dismiss()}.keyboardShortcut(.cancelAction)
                Tool("Apply to draft","checkmark",true){original=d;dismiss()}
            }
        }.padding(22).frame(width:916).onAppear{resetLayer()}
    }
    var canvas:some View{
        GeometryReader{g in
            let w=g.size.width,h=g.size.height
            ZStack{
                Frame(cue:Cue(deck:d,index:i))
                if active{
                    Rectangle().stroke(mint,style:StrokeStyle(lineWidth:1.5,dash:[5,4]))
                        .frame(width:w*box.width,height:h*box.height).contentShape(Rectangle())
                        .gesture(DragGesture().onChanged{p in
                            if drag==nil{checkpoint();drag=box}
                            guard var v=drag else{return};v.x+=p.translation.width/w;v.y+=p.translation.height/h;apply(v)
                        }.onEnded{_ in drag=nil})
                        .position(x:w*box.x,y:h*box.y)
                    Circle().fill(mint).frame(width:15,height:15).gesture(DragGesture().onChanged{p in
                        if drag==nil{checkpoint();drag=box}
                        guard var v=drag else{return}
                        let left=v.x-v.width/2,top=v.y-v.height/2
                        v.width=min(1-left,max(0.06,v.width+p.translation.width/w))
                        v.height=min(1-top,max(0.06,v.height+p.translation.height/h))
                        v.x=left+v.width/2;v.y=top+v.height/2;apply(v)
                    }.onEnded{_ in drag=nil}).position(x:w*(box.x+box.width/2),y:h*(box.y+box.height/2))
                }
            }
        }.aspectRatio(16/9,contentMode:.fit)
    }
    var inspector:some View{
        VStack(alignment:.leading,spacing:11){
            Text("LAYER").captionStyle()
            if d.scripture==true && !active{Text("Scripture text uses a fixed layout. Add a logo, image or caption.").foregroundStyle(muted)}
            else{
                Picker("Layer",selection:$layer){
                    if d.scripture != true{Text("Primary text").tag(-1)}
                    ForEach(extras.indices,id:\.self){n in Text((extras[n].picture==nil ? "Text " : "Image ")+String(n+1)).tag(n)}
                    if look.logo != nil{Text("Church logo").tag(-2)}
                }.labelsHidden()
            }
            if active{
                if box.picture==nil{
                    TextEditor(text:bind(\.text)).frame(height:76).id(layer)
                    Picker("Font",selection:bind(\.font)){
                        Text("System").tag("System")
                        ForEach(NSFontManager.shared.availableFontFamilies.sorted(),id:\.self){font in Text(font).tag(font)}
                    }
                    HStack{
                        Toggle("Bold",isOn:bind(\.bold))
                        ColorPicker("Ink",selection:Binding(get:{Color(red:box.rgb[0],green:box.rgb[1],blue:box.rgb[2])},set:{color in
                            if let c=NSColor(color).usingColorSpace(.sRGB){checkpoint();var v=box;v.rgb=[c.redComponent,c.greenComponent,c.blueComponent];apply(v)}
                        }),supportsOpacity:false)
                    }
                    Picker("Align",selection:bind(\.align)){Text("Left").tag(0);Text("Center").tag(1);Text("Right").tag(2)}.pickerStyle(.segmented)
                    Slider(value:bind(\.size),in:0.012...0.14){Text("Size")}
                }
                Slider(value:bind(\.width),in:0.06...1){Text("Width")}
                Slider(value:bind(\.height),in:0.06...1){Text("Height")}
                if layer != -1{Button("Remove layer"){
                    checkpoint()
                    if layer == -2{d.design?.logo=nil}else{d.slides[i].boxes?.remove(at:layer)}
                    resetLayer()
                }}
            }
        }
    }
}
