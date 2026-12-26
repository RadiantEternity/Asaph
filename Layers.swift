// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import os
extension Booth{
    func routed(_ feed:Feed)->Cue?{
        if feed == .stream && mode == .countdown{return nil}
        if feed == .stage && layers.stage && mode == .speaker && program==nil{
            return Cue(deck:Deck(title:"Timer",slides:[Slide("Timer","")],theme:3),index:0)
        }
        guard var c=program else{return nil}
        if feed == .stream {
            guard layers.atem else{return nil}
            if c.deck.standaloneMovie {
                guard layers.background else{return nil}
            }else if !layers.text{return nil}
        }
        if feed == .stage && !layers.stage{return nil}
        if feed == .audience{c.layers=layers}
        return c
    }
    func updateRouting(){
        lyricOverlay=nil
        sendTV()
    }
}
struct LayerPanel:View{
    @ObservedObject var b:Booth
    @State var name=""
    var body:some View{
        VStack(alignment:.leading,spacing:12){
            HStack{
                Text("Live layers").font(.title2.bold())
                Spacer()
                Menu("Presets"){
                    ForEach(Layers.presets.keys.sorted(),id:\.self){key in Button(key){b.layers=Layers.presets[key]!}}
                    Divider()
                    ForEach((b.library.looks ?? [:]).keys.sorted(),id:\.self){key in
                        Button(key){if let setting=b.library.looks?[key]{b.layers=setting}}
                    }
                }.fixedSize()
            }
            Text("Changes take effect immediately and stay active across slides.").fixedSize(horizontal:false,vertical:true).foregroundStyle(muted)
            Divider()
            Toggle("Audience and stream text",isOn:$b.layers.text)
            Toggle("Audience background and standalone video",isOn:$b.layers.background)
            Toggle("Audience logo, images and captions",isOn:$b.layers.branding)
            Toggle("Stream text and video",isOn:$b.layers.atem)
            Toggle("Stage display",isOn:$b.layers.stage)
            Picker("Slide transition",selection:$b.layers.fade){
                Text("Cut").tag(0.0);Text("0.3 s").tag(0.3);Text("0.5 s").tag(0.5);Text("1 s").tag(1.0)
            }.pickerStyle(.segmented)
            if !b.volunteer {HStack{
                TextField("Custom preset name",text:$name).textFieldStyle(.roundedBorder)
                Button("Save"){
                    var looks=b.library.looks ?? [:];looks[name.clean]=b.layers;b.library.looks=looks;name=""
                }.disabled(b.volunteer || name.clean.isEmpty || b.library.looks?[name.clean] != nil || Layers.presets[name.clean] != nil)
            }}
            HStack{
                Button("Show all layers"){b.layers=Layers()}
                Spacer()
                Button("Done"){b.showLayers=false}.keyboardShortcut(.cancelAction)
            }
        }.toggleStyle(.switch).padding(20).frame(width:384)
    }
}
struct LiveView:View{
    @ObservedObject var b:Booth
    let feed:Feed
    var body:some View{
        let cue=b.routed(feed)
        ZStack{
            Color.black
            ProgramView(cue:cue,feed:feed,movies:b.movies)
                .id(b.revision).transition(.opacity)
            if feed == .stage && b.layers.stage && b.mode == .speaker{
                GeometryReader{g in
                    Text(b.runTitle).font(.system(size:g.size.width*0.055,weight:.bold,design:.monospaced)).foregroundStyle(b.runTitle=="00:00" ? Color.red : screenMint).frame(width:g.size.width,height:g.size.height*0.14).background(.black)
                }
            }
        }.animation(cue == nil || feed == .stage || b.mode == .countdown ? nil : .easeInOut(duration:b.layers.fade),value:b.revision)
    }
}

// Only the video queue accesses the previous rendered still.
// The video queue owns rendering. Main-actor cancellation must not wait for a fade.
final class StillMixer:Sendable {
    private let revision=OSAllocatedUnfairLock(initialState:0)
    private let lastFrame=OSAllocatedUnfairLock<CGImage?>(initialState:nil)
    @discardableResult func invalidate()->Int{
        revision.withLock{ $0 += 1; return $0 }
    }
    func current(_ id:Int)->Bool{revision.withLock{$0==id}}
    func reset(){lastFrame.withLock{$0=nil}}
    func draw(_ image:CGImage?,_ duration:Double,_ id:Int,send:(UnsafePointer<UInt8>?)->Int32)->Int32{
        guard current(id) else{return 0}
        guard let image else{reset();return send(nil)}
        let previous=lastFrame.withLock{$0}
        let flags=CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let ctx=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:7680,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:flags) else{return 5}
        let rect=CGRect(x:0,y:0,width:1920,height:1080)
        let start=ProcessInfo.processInfo.systemUptime
        while current(id){
            let elapsed=ProcessInfo.processInfo.systemUptime-start
            let a=(previous==nil || duration<=0) ? 1 : min(1,elapsed/duration)
            if let previous,a<1{ctx.setAlpha(1);ctx.draw(previous,in:rect)}
            ctx.setAlpha(a);ctx.draw(image,in:rect)
            if !current(id){return 0}
            let status=send(ctx.data?.assumingMemoryBound(to:UInt8.self))
            if status != 0{return status}
            if a>=1{lastFrame.withLock{$0=image};break}
            Thread.sleep(forTimeInterval:0.012)
        }
        return 0
    }
}

// Use the same logical canvas at every preview size, including small thumbnails.
extension View{
    func boothCanvas()->some View{
        GeometryReader{g in
            self.frame(width:1920,height:1080)
                .scaleEffect(min(g.size.width/1920,g.size.height/1080),anchor:.topLeading)
        }.aspectRatio(16/9,contentMode:.fit).clipped()
    }
}
