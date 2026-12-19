// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
@main struct BoothTests{
    @MainActor static func snap<V:View>(_ view:V,_ width:Int,_ height:Int,_ name:String,_ scheme:ColorScheme = .dark)throws{
        let root=view.environment(\.colorScheme,scheme).frame(width:CGFloat(width),height:CGFloat(height)).background(surface)
        let v=NSHostingView(rootView:root)
        let w=NSWindow(contentRect:NSRect(x:0,y:0,width:width,height:height),styleMask:[.borderless],backing:.buffered,defer:false)
        w.appearance=NSAppearance(named:scheme == .dark ? .darkAqua : .aqua);w.contentView=v;w.alphaValue=0;w.orderFront(nil)
        RunLoop.main.run(until:Date().addingTimeInterval(0.25))
        v.layoutSubtreeIfNeeded()
        let rep=v.bitmapImageRepForCachingDisplay(in:v.bounds)!
        v.cacheDisplay(in:v.bounds,to:rep)
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/"+name+".png"))
        w.orderOut(nil)
    }
    @MainActor static func main()throws{
        _=NSApplication.shared
        let b=Booth()
        precondition(Booth.file.path.contains("AsaphTests"))
        var box=CanvasBox(x:1,y:0,width:0.8,height:0.3)
        box.fit();precondition(box.x==0.6 && box.y==0.15)
        var d=samples[0]
        d.slides[0].text="Welcome home"
        d.design=Design(main:CanvasBox(y:0.45,height:0.24,font:"Georgia",size:0.083),theme:1)
        d.slides[0].boxes=[CanvasBox(y:0.64,height:0.13,size:0.027,rgb:[0.65,1,0.94],text:"S U N D A Y   •   W O R S H I P")]
        b.library.styles=["Welcome":d.design!];b.add(d);b.take(0)
        let restored=Booth()
        precondition(restored.library.styles==b.library.styles && restored.deck==d)
        try snap(Studio(b:b,original:.constant(d),d:d,i:0),940,600,"Studio")
        b.layers=Layers.presets["Prayer"]!
        precondition(b.routed(.stream)==nil && b.routed(.stage) != nil && b.routed(.audience)?.layers.text==false)
        b.library.looks=["Quiet":b.layers]
        precondition(Booth().library.looks?["Quiet"]==b.layers)
        let mix=StillMixer(),img=Booth.tvImage(b.program!)!
        var frames=0
        let send:(UnsafePointer<UInt8>?)->Int32={_ in frames+=1;return 0}
        _=mix.draw(img,0,mix.invalidate(),send:send)
        _=mix.draw(img,0.1,mix.invalidate(),send:send)
        precondition(frames>=3)
        let old=mix.invalidate();mix.invalidate()
        _=mix.draw(img,0,old,send:{_ in fatalError("Stale frame")})
        try snap(LayerPanel(b:b),410,485,"Layers")
        b.layers=Layers()
        print("Output isolation, preset persistence, fade and cancellation passed")
        b.selected=samples[1].id
        b.run(.announcements,1)
        RunLoop.main.run(until:Date().addingTimeInterval(1.2))
        precondition(b.program?.index==1)
        b.take(3);precondition(b.mode==nil && b.program?.index==3)
        b.run(.speaker,60);b.take(2)
        precondition(b.mode == .speaker && b.runTitle=="01:00")
        b.run(.countdown,1)
        precondition(b.routed(.stream)==nil && b.runTitle=="00:01")
        RunLoop.main.run(until:Date().addingTimeInterval(1.4))
        precondition(b.runTitle=="00:00" && b.runTimer==nil)
        b.clear();precondition(b.mode==nil && b.program==nil)
        let wav=URL(fileURLWithPath:".build/silent.wav")
        b.sound.level=0;b.sound.load(wav);b.sound.toggle()
        RunLoop.main.run(until:Date().addingTimeInterval(0.35))
        precondition(b.sound.audio != nil && b.sound.playing && b.sound.position>0)
        b.clear();precondition(!b.sound.playing && b.sound.position==0)
        try snap(ServicePanel(b:b),470,590,"Service")
        print("Loop, manual override, stage timer, countdown, silent audio and clear passed")
        try Vault.snapshot()
        let prior=Vault.saves.first!,good=b.library
        b.add(Deck(title:"Later",slides:[Slide("Later","Test")]))
        b.volunteer=true
        precondition(!b.safeToRestore)
        b.volunteer=false
        try b.restore(prior)
        precondition(b.library.decks==good.decks)
        let tmp=Vault.home.deletingLastPathComponent()
        let pageURL=Vault.home.appendingPathComponent("Pages.pdf")
        var rect=CGRect(x:0,y:0,width:1024,height:576)
        let pdf=CGContext(pageURL as CFURL,mediaBox:&rect,nil)!
        for shade in [0.2,0.75]{
            pdf.beginPDFPage(nil);pdf.setFillColor(gray:shade,alpha:1);pdf.fill(rect);pdf.endPDFPage()
        }
        pdf.closePDF()
        let pages=try Booth.pdf(pageURL)
        precondition(pages.slides.count==2 && Vault.missing([pages]).isEmpty)
        b.add(pages);b.take(0)
        let extra=MediaBin.folder.appendingPathComponent("unlisted.jpg")
        try Data("private".utf8).write(to:extra)
        let export=try Vault.export(tmp)
        precondition(!FileManager.default.fileExists(atPath:export.appendingPathComponent("Media/unlisted.jpg").path))
        let originalList=b.library.current
        let oldCount=b.library.decks.count
        b.startImport([pageURL])
        precondition(b.importing && !b.safeToRestore)
        b.library.create("While importing",[])
        b.queued=1
        let deadline=Date().addingTimeInterval(10)
        while b.importing && Date()<deadline{RunLoop.main.run(until:Date().addingTimeInterval(0.05))}
        precondition(!b.importing && b.library.decks.count==oldCount+1)
        precondition(b.library.order.isEmpty && b.queued==1 && b.program?.deck==pages)
        precondition(b.library.lists.first(where:{$0.id==originalList})?.order.last==b.library.decks.last?.id)
        b.library.current=originalList
        print("Selective export, background PDF import, cue preservation and playlist isolation passed")
        precondition(FileManager.default.fileExists(atPath:export.appendingPathComponent("Media").appendingPathComponent(pages.slides[0].pageFile!).path))
        let unavailable=Deck(title:"Offline",slides:[Slide("File","")],asset:"missing.png")
        b.add(unavailable);b.take(0)
        precondition(!b.error.isEmpty && b.program?.deck==pages && Vault.missing([unavailable])==["Offline"])
        b.clear();b.error=""
        try Data("broken".utf8).write(to:Booth.file)
        let damaged=Booth()
        precondition(damaged.locked)
        try damaged.restore(prior)
        precondition(!damaged.locked && damaged.library.decks==good.decks)
        try snap(Checkup(b:damaged),620,625,"Recovery")
        damaged.selected=samples[1].id;damaged.take(1)
        try snap(Console(b:damaged),1370,850,"Asaph1")
        damaged.cueFirst=true;damaged.clickSlide(3)
        precondition(damaged.program?.index==1 && damaged.queued==3)
        damaged.browseCue(1)
        precondition(damaged.queued==4 && damaged.program?.index==1)
        damaged.forward()
        precondition(damaged.program?.index==4 && damaged.queued==nil)
        damaged.clickSlide(5)
        func projectedPixels(_ scheme:ColorScheme)->Data {
            let frame=Frame(cue:damaged.program).environment(\.colorScheme,scheme).frame(width:640,height:360)
            return ImageRenderer(content:frame).cgImage!.dataProvider!.data! as Data
        }
        precondition(projectedPixels(.light)==projectedPixels(.dark))
        print("Identical audience pixels in light and dark mode passed")
        let profiler = #"{"SPDisplaysDataType":[{"spdisplays_ndrvs":[{"_spdisplays_displayID":"2","spdisplays_connection_type":"spdisplays_hdmi"},{"_spdisplays_displayID":"3","spdisplays_connection_type":"spdisplays_thunderbolt"}]}]}"#
        precondition(MonitorLinks.parse(Data(profiler.utf8)) == [2:"HDMI",3:"Thunderbolt"])
        precondition(MonitorLinks.parse(Data()).isEmpty)
        if let primary=NSScreen.screens.first {precondition(!damaged.canRoute(primary))}
        let missing=VideoPort(index:0,generation:-1,name:"Demo",detail:"HDMI",rates:[5994],busy:false)
        damaged.startTV(missing,.stage,5994)
        precondition(!damaged.tvOn && !damaged.tvBusy && damaged.windows.isEmpty)
        try snap(Routing(b:damaged),590,655,"StreamSetup")
        try snap(Console(b:damaged),1430,890,"Cued")
        try snap(Console(b:damaged),1430,890,"Daylight",.light)
        precondition(bugReportURL.absoluteString == "https://github.com/RadiantEternity/Asaph/issues/new?template=bug.yml")
        try snap(AboutAsaph(),400,390,"About",.light)
        precondition(damaged.program?.index==4 && damaged.queued==5)
        damaged.selected=samples[0].id
        precondition(damaged.queued==nil)
        damaged.binOpen=true
        try snap(Console(b:damaged),1090,680,"Compact")
        damaged.cueFirst=false;damaged.binOpen=false
        damaged.selected=samples[1].id;damaged.clickSlide(1)
        precondition(damaged.program?.index==1)
        print("Direct click, private cue, navigation and Take passed")
        damaged.volunteer=true
        let count=damaged.library.decks.count
        damaged.temporary=Deck(title:"Test",slides:[Slide("","First"),Slide("","Last")])
        damaged.selected=damaged.temporary!.id;damaged.take(0);damaged.advance(1)
        precondition(damaged.program?.index==1 && damaged.library.decks.count==count)
        damaged.volunteer=false
        for n in 0..<120{
            autoreleasepool{
                damaged.selected=samples[n%samples.count].id
                damaged.take(n%damaged.deck.slides.count)
                if n%10==0{damaged.layers=Layers.presets["Prayer"]!}
                if n%10==1{damaged.layers=Layers()}
                precondition(Booth.tvImage(damaged.routed(.audience)!) != nil)
                if n%8==0{damaged.clear();precondition(damaged.routed(.audience)==nil)}
            }
        }
        print("Volunteer passage and 120 offscreen presentation changes passed")
        print("Recovery, PDF pages, missing file protection and export passed")
        let stale=Booth()
        damaged.library.lists[0].name="Current"
        precondition(!damaged.saveFailed)
        stale.library.lists[0].name="Older"
        precondition(stale.saveFailed && Booth().library.lists[0].name=="Current")
        let first=MediaBin(),second=MediaBin()
        first.store(Catalog(collections:["Week"]))
        second.store(Catalog(collections:["Stale"]))
        precondition(MediaBin().catalog.collections==["Week"] && !second.message.isEmpty)
        let bad=Catalog(items:[MediaItem(name:"Invalid",file:"../outside.jpg",movie:false)])
        try JSONEncoder().encode(bad).write(to:MediaBin.index)
        precondition(MediaBin().locked)
        try FileManager.default.createSymbolicLink(at:MediaBin.folder.appendingPathComponent("linked.jpg"),withDestinationURL:Booth.file)
        precondition(!LocalStore.media("linked.jpg"))
        let unrelated=Vault.root.appendingPathComponent("Library personal.json")
        try Data().write(to:unrelated)
        precondition(!Vault.saves.contains(unrelated))
        print("Stale saves, catalog validation, linked media and backup filtering passed")
        print("Design geometry, theme persistence and rendering passed")
    }
}
