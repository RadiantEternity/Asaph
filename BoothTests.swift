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
    @MainActor static func checkOutputs(_ b:Booth){
        b.selected=samples[0].id
        for feed in Feed.allCases {
            let w=NSWindow(contentRect:NSRect(x:0,y:0,width:1280,height:720),styleMask:[.borderless],backing:.buffered,defer:false)
            w.isReleasedWhenClosed=false
            w.alphaValue=0
            b.installFeed(feed,in:w)
            b.windows[0]=(feed,w)
            w.orderFront(nil)
            func hasLight()->Bool {
                RunLoop.main.run(until:Date().addingTimeInterval(0.25))
                let view=w.contentView!
                view.layoutSubtreeIfNeeded()
                let bitmap=view.bitmapImageRepForCachingDisplay(in:view.bounds)!
                view.cacheDisplay(in:view.bounds,to:bitmap)
                for y in stride(from:0,to:bitmap.pixelsHigh,by:12){
                    for x in stride(from:0,to:bitmap.pixelsWide,by:12){
                        if (bitmap.colorAt(x:x,y:y)?.usingColorSpace(.deviceRGB)?.redComponent ?? 0)>0.6{return true}
                    }
                }
                return false
            }
            precondition(!hasLight())
            b.beginOutputTest(identify:true)
            precondition(!b.saveLaunchOutputs())
            precondition(w.contentView is NSImageView && hasLight())
            b.testTimer?.fire()
            precondition(b.outputTest==nil && !hasLight())
            b.beginOutputTest()
            b.clickSlide(0)
            precondition(!b.canTestOutputs && b.testTimer==nil && w.contentView is NSHostingView<Output> && hasLight())
            let content=w.contentView
            w.orderOut(nil)
            b.reconcileWindows { _,window in window.frame }
            precondition(w.isVisible && w.contentView === content && hasLight())
            b.clear()
            precondition(!hasLight())
            b.reconcileWindows { _,_ in nil }
            precondition(b.windows.isEmpty && !w.isVisible && !b.error.isEmpty)
            b.error=""
        }
        b.selected=samples[1].id
        print("Audience, Stage and Stream windows passed slide, color bars, timeout and clear checks")
    }
    @MainActor static func checkTransfer(_ pages:Deck,_ parent:URL)throws{
        let desk=Booth()
        let id=pages.slides[0].pageFile!
        let original=MediaBin.folder.appendingPathComponent(id)
        let content=try Data(contentsOf:original)
        let item=MediaItem(name:"Guest slides",file:id,movie:false,favorite:true,groups:["Week"])
        precondition(desk.bin.store(Catalog(items:[item],collections:["Week"])))
        desk.add(pages)
        desk.library.create("Sunday transfer",[pages.id,pages.id])
        let folder=try Vault.export(parent)
        let review=try LibraryTransfer.inspect(folder)
        precondition(review.verified && review.library.order==[pages.id,pages.id])
        let manifest=folder.appendingPathComponent(LibraryTransfer.manifestName)
        let record=try Data(contentsOf:manifest)
        try FileManager.default.removeItem(at:manifest)
        let legacy=try LibraryTransfer.inspect(folder)
        precondition(!legacy.verified)
        try record.write(to:manifest)
        desk.library.create("Previous week",[])
        precondition(desk.bin.store(Catalog(collections:["Old"])))
        let incoming=folder.appendingPathComponent("Media/"+id)
        try Data("different".utf8).write(to:incoming,options:.atomic)
        precondition((try? LibraryTransfer.inspect(folder))==nil)
        try Data("local".utf8).write(to:original,options:.atomic)
        precondition((try? review.install(libraryRevision:desk.fileRevision,catalogRevision:desk.bin.revision))==nil)
        precondition(Booth().library.name=="Previous week")
        try content.write(to:incoming,options:.atomic)
        precondition((try? review.install(libraryRevision:Data(),catalogRevision:desk.bin.revision))==nil)
        precondition(Booth().library.name=="Previous week")
        desk.take(0)
        precondition(!desk.canTransfer)
        desk.clear()
        desk.volunteer=true
        precondition(!desk.canTransfer)
        desk.volunteer=false
        precondition(desk.canTransfer)
        let route=desk.launchProfile
        let installed=try review.install(libraryRevision:desk.fileRevision,catalogRevision:desk.bin.revision)
        desk.finishTransfer(installed)
        let reopened=Booth()
        precondition(reopened.library.name=="Sunday transfer" && reopened.library.order==[pages.id,pages.id])
        let mapped=desk.bin.catalog.items[0]
        precondition(mapped.file != id && mapped.favorite && mapped.groups==["Week"])
        let copied=try Data(contentsOf:mapped.url),retained=try Data(contentsOf:original)
        precondition(copied==content && retained==Data("local".utf8))
        precondition(reopened.deck.slides[0].pageFile==mapped.file && reopened.bin.catalog.items==[mapped])
        precondition(desk.launchProfile==route && desk.program==nil && desk.queued==nil)
        let previous=try LibraryTransfer.inspect(installed.backup)
        precondition(previous.library.name=="Previous week")
        desk.finishTransfer(try previous.install(libraryRevision:desk.fileRevision,catalogRevision:desk.bin.revision))
        precondition(Booth().library.name=="Previous week" && MediaBin().catalog.collections==["Old"])
        desk.openTransfer=true
        try snap(Checkup(b:desk),610,630,"Transfer120")
        // Simulate a new installation with no Media folder or catalog.
        let oldMedia=Vault.home.appendingPathComponent("Test old media")
        try FileManager.default.moveItem(at:MediaBin.folder,to:oldMedia)
        let fresh=Booth()
        fresh.library=Library(samples)
        let firstImport=try legacy.install(libraryRevision:fresh.fileRevision,catalogRevision:fresh.bin.revision)
        fresh.finishTransfer(firstImport)
        precondition(Booth().library.name=="Sunday transfer" && MediaBin().catalog.items==[item])
        precondition(Vault.missing(fresh.library.service).isEmpty)
        precondition(fresh.bin.store(fresh.bin.catalog))
        let incomingMedia=folder.appendingPathComponent("Media")
        let originalMedia=folder.appendingPathComponent("Physical media")
        try FileManager.default.moveItem(at:incomingMedia,to:originalMedia)
        try FileManager.default.createSymbolicLink(at:incomingMedia,withDestinationURL:originalMedia)
        precondition((try? LibraryTransfer.inspect(folder))==nil)
        print("Transfer integrity, fresh install, legacy backups, stale writes, collisions, round trip and undo passed")
    }
    @MainActor static func main()throws{
        _=NSApplication.shared
        let b=Booth()
        precondition(Booth.file.path.contains("AsaphTests"))
        let suite="AsaphTests."+UUID().uuidString
        let prefs=UserDefaults(suiteName:suite)!
        defer{prefs.removePersistentDomain(forName:suite)}
        let preset=LaunchOutputs.booth
        #if !BOOTH_LOCAL
        precondition(LaunchOutputs.load(defaults:prefs)==nil)
        #endif
        let wizard=Booth()
        wizard.launchProfile=nil
        precondition(wizard.offerSetup(prefs) && wizard.guidedSetup && wizard.outputs && wizard.feeds.isEmpty)
        try snap(SetupAssistant(b:wizard),650,605,"SetupWelcome")
        try snap(SetupAssistant(b:wizard,step:1,layout:.three),650,632,"SetupAssign",.light)
        try snap(SetupAssistant(b:wizard,step:2,layout:.three),650,585,"SetupReview")
        wizard.dismissSetup(prefs)
        precondition(!wizard.guidedSetup && !wizard.outputs && !wizard.offerSetup(prefs))
        wizard.openSetup()
        precondition(wizard.guidedSetup)
        wizard.dismissSetup(prefs)
        prefs.removeObject(forKey:Booth.setupKey)
        wizard.launchProfile=preset
        precondition(!wizard.offerSetup(prefs))
        wizard.launchProfile=nil
        wizard.take(0)
        precondition(!wizard.offerSetup(prefs))
        wizard.clear()
        precondition(BoothLayout.three.remaining([.audience,.stream])==nil)
        precondition(BoothLayout.three.remaining([.audience,.audience]) != nil)
        precondition(BoothLayout.four.remaining([.audience,.stream]) != nil)
        precondition(BoothLayout.four.remaining(Feed.allCases)==nil)
        precondition(BoothLayout.custom.remaining([]) != nil && BoothLayout.custom.remaining([.stage])==nil)
        precondition(BoothLayout.pair.remaining([.audience])==nil)
        precondition(BoothLayout.suggested(2) == .three && BoothLayout.suggested(3) == .four)
        let bars=Booth.colorBars()!
        let label=Booth.labeledBars(bars,"Display 2",.audience)!
        precondition(label.width==1920 && label.height==1080)
        try NSBitmapImageRep(cgImage:label).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/SetupBars.png"))
        print("First launch, skip, reopen, existing profile, layout and identification passed")
        preset.store(prefs)
        precondition(LaunchOutputs.load(defaults:prefs)==preset)
        LaunchOutputs(screens:[],video:nil).store(prefs)
        precondition(LaunchOutputs.load(defaults:prefs)==nil)
        let port=VideoPort(index:1,generation:1,name:"UltraStudio Monitor 3G #2",detail:"HDMI",rates:[5994,3000],busy:false,hardwareID:19)
        let busy=VideoPort(index:2,generation:1,name:"UltraStudio Monitor 3G #3",detail:"HDMI",rates:[3000],busy:true)
        let wrong=VideoPort(index:0,generation:1,name:"UltraStudio Monitor 3G #1",detail:"HDMI",rates:[5994],busy:false)
        let video=preset.video!
        precondition(video.match([port])==port && video.match([busy])==nil && video.match([wrong])==nil)
        precondition(video.match([])==nil && video.match([port,wrong])==nil)
        let pinned=LaunchOutputs.Video(model:port.model,id:19,feed:.audience,rate:3000)
        precondition(pinned.match([port,wrong])==port && pinned.match([wrong])==nil)
        precondition(preset.screens.first?.feed == .stream && preset.screens.first?.rate==3000)
        let memory=Booth()
        memory.launchProfile=nil
        precondition(!memory.needsOutputSave && !memory.saveLaunchOutputs(defaults:prefs))
        memory.tvOn=true
        memory.activePort=port
        memory.activeRate=3000
        memory.tvFeed = .audience
        precondition(memory.needsOutputSave && memory.saveLaunchOutputs(defaults:prefs))
        let saved=LaunchOutputs(screens:[],video:pinned)
        precondition(LaunchOutputs.load(defaults:prefs)==saved && !memory.needsOutputSave)
        memory.tvDestination="Monitor 3G"
        precondition(memory.destinations.first?.attention==true)
        memory.videoReceipt="Black accepted by driver"
        precondition(memory.destinations.first?.attention==false)
        let reviewed=memory.currentOutputs
        memory.tvFeed = .stage
        precondition(!memory.saveReviewed(reviewed,defaults:prefs))
        precondition(memory.outputChange.contains("Remove · Audience") && memory.outputChange.contains("Add · Stage"))
        precondition(memory.recoveryInstruction.contains("conflict"))
        memory.volunteer=true
        memory.forgetLaunchOutputs(defaults:prefs)
        precondition(memory.launchProfile==saved && !memory.saveLaunchOutputs(defaults:prefs))
        memory.volunteer=false
        precondition(memory.needsOutputSave && !memory.canRetryOutputs)
        memory.retrySavedOutputs()
        precondition(memory.tvFeed == .stage && LaunchOutputs.load(defaults:prefs)==saved)
        memory.tvOn=false
        memory.activePort=nil
        precondition(memory.canRetryOutputs && !memory.needsOutputSave)
        precondition(memory.destinations.first?.attention==true && memory.recoveryInstruction.contains("Reconnect"))
        memory.volunteer=true
        precondition(memory.recoveryInstruction.contains("Volunteer"))
        precondition(!memory.canRetryOutputs)
        memory.volunteer=false
        memory.take(0)
        precondition(!memory.canRetryOutputs)
        precondition(memory.recoveryInstruction.contains("Clear Program"))
        memory.clear()
        memory.forgetLaunchOutputs(defaults:prefs)
        precondition(!memory.canRetryOutputs && LaunchOutputs.load(defaults:prefs)==nil)
        let stage=LaunchOutputs.Screen(key:"stage",name:"Stage TV",feed:.stage,width:1920,height:1080,rate:6000)
        let both=LaunchOutputs(screens:preset.screens+[stage],video:pinned)
        precondition(both.includes(saved) && !both.matchesActive(saved))
        precondition(both.matchesActive(.init(screens:both.screens.reversed(),video:pinned)))
        precondition(!both.includes(.init(screens:[stage,stage],video:nil)))
        precondition(!both.includes(.init(screens:[],video:video)))
        precondition(both.difference(from:saved).removed.count==2)
        precondition(both.difference(from:both).added.isEmpty)
        precondition(both.comparison(to:saved).contains("Stage TV"))
        memory.launchProfile=both
        try snap(Checkup(b:memory),620,625,"Readiness119")
        try snap(Routing(b:memory),590,655,"Route119")
        memory.volunteer=true
        try snap(Routing(b:memory),520,520,"VolunteerOutputs119")
        memory.cueFirst=true
        try snap(Console(b:memory),1090,680,"Volunteer119")
        try snap(BoothHelp(b:memory),430,420,"Guide119",.light)
        print("Driver status, stale review, output changes, recovery guidance and volunteer guards passed")
        print("Output save, partial restore, conflicts, reordering and forget passed")
        let desk=Booth()
        desk.pendingVideo=video
        desk.take(0)
        precondition(desk.pendingVideo==nil)
        desk.clear()
        desk.selected=samples[1].id;desk.take(2);desk.previewFeed = .stage;desk.binOpen=true;desk.bin.filter="Videos"
        desk.rememberDesk(manual:true)
        desk.take(3);desk.rememberDesk()
        let reopened=Booth()
        reopened.recallDesk()
        precondition(reopened.queued==3 && reopened.program==nil && reopened.mode==nil && reopened.selected==desk.selected)
        precondition(reopened.binOpen && reopened.bin.filter=="Videos" && reopened.previewFeed == .stage)
        reopened.recallDesk(manual:true)
        precondition(reopened.queued==2 && reopened.program==nil)
        reopened.forward()
        precondition(reopened.program?.index==2)
        reopened.recallDesk()
        precondition(reopened.program?.index==2)
        try Data("broken".utf8).write(to:Booth.stateURL(false))
        let clean=Booth();clean.recallDesk()
        precondition(clean.program==nil && clean.queued==nil && !clean.locked)
        print("Launch matching, off-air state recovery and manual checkpoint passed")
        checkOutputs(b)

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
        let loopDeadline=Date().addingTimeInterval(4)
        while b.program?.index==0 && Date()<loopDeadline {
            RunLoop.main.run(until:Date().addingTimeInterval(0.025))
        }
        precondition(!b.updateSafe && b.program?.index==1)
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
        precondition(!b.updateSafe && b.sound.audio != nil && b.sound.playing && b.sound.position>0)
        b.clear();precondition(!b.sound.playing && b.sound.position==0)
        try snap(ServicePanel(b:b),470,590,"Service")
        print("Loop, manual override, stage timer, countdown, silent audio and clear passed")
        try Vault.snapshot()
        let prior=Vault.saves.first!,good=b.library
        precondition(b.updateSafe)
        b.tvOn=true;precondition(!b.updateSafe);b.tvOn=false
        b.saveFailed=true;precondition(!b.updateSafe);b.saveFailed=false
        b.showCheck=true;precondition(!b.updateSafe);b.showCheck=false
        b.outputs=true;precondition(!b.updateSafe);b.outputs=false
        b.add(Deck(title:"Later",slides:[Slide("Later","Test")]))
        b.volunteer=true
        precondition(!b.updateSafe && !b.safeToRestore)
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
        precondition(b.importing && !b.updateSafe && !b.safeToRestore)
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
        func projectedPixels(_ scheme:ColorScheme,_ cue:Cue?=nil)->Data {
            let frame=Frame(cue:cue ?? damaged.program).environment(\.colorScheme,scheme).frame(width:640,height:360)
            let image=ImageRenderer(content:frame).cgImage!
            // Compare only the pixels in a fixed format, excluding provider padding.
            let ctx=CGContext(data:nil,width:640,height:360,bitsPerComponent:8,bytesPerRow:640*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(image,in:CGRect(x:0,y:0,width:640,height:360))
            return Data(bytes:ctx.data!,count:640*360*4)
        }
        let initialFrame=projectedPixels(.light),light=projectedPixels(.light),dark=projectedPixels(.dark),control=projectedPixels(.dark),again=projectedPixels(.light)
        func delta(_ a:Data,_ b:Data)->Int{
            zip(a,b).reduce(0){max($0,abs(Int($1.0)-Int($1.1)))}
        }
        // Compare initial and warmed-up gradients separately from a scheme switch.
        let differences=[delta(initialFrame,light),delta(light,dark),delta(dark,control),delta(control,again)]
        print("Repeat light, switch, repeat dark, switch back:",differences)
        try String(describing:differences).write(toFile:".build/render-deltas.txt",atomically:true,encoding:.utf8)
        precondition(differences.allSatisfy{$0<=2})
        // The gradient can round differently even across repeated draws.
        // Require exact equality on an identical lyric with a solid black background.
        let flat=Cue(deck:samples[3],index:0)
        let flatLight=projectedPixels(.light,flat)
        precondition(flatLight==projectedPixels(.dark,flat) && flatLight==projectedPixels(.light,flat))
        print("Console appearance isolation passed")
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
        try checkTransfer(pages,tmp)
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
