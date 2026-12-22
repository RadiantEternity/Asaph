// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import AVFoundation
import AVKit
func makeMovie(_ url:URL)throws{
    let writer=try AVAssetWriter(outputURL:url,fileType:.mov)
    let input=AVAssetWriterInput(mediaType:.video,outputSettings:[AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:320,AVVideoHeightKey:180])
    let adaptor=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,kCVPixelBufferWidthKey as String:320,kCVPixelBufferHeightKey as String:180])
    writer.add(input);precondition(writer.startWriting());writer.startSession(atSourceTime:.zero)
    for frame in 0..<30{
        while !input.isReadyForMoreMediaData{Thread.sleep(forTimeInterval:0.01)}
        var buf:CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil,adaptor.pixelBufferPool!,&buf)
        CVPixelBufferLockBaseAddress(buf!,[])
        let pixels=CVPixelBufferGetBaseAddress(buf!)!.assumingMemoryBound(to:UInt8.self)
        for row in 0..<180{
            for col in 0..<320{
                let i=row*CVPixelBufferGetBytesPerRow(buf!)+4*col
                pixels[i]=180;pixels[i+1]=UInt8(row);pixels[i+2]=UInt8(frame*7);pixels[i+3]=255
            }
        }
        CVPixelBufferUnlockBaseAddress(buf!,[])
        precondition(adaptor.append(buf!,withPresentationTime:CMTime(value:Int64(frame),timescale:30)))
    }
    input.markAsFinished()
    let done=DispatchSemaphore(value:0);writer.finishWriting{done.signal()};done.wait()
    precondition(writer.status == .completed)
}
@main struct Review{
    @MainActor static func main() throws{
        _=NSApplication.shared
        let b=Booth()
        func pixels(_ feed:Feed)->Data {
            let renderer=ImageRenderer(content:ProgramView(cue:b.routed(feed),feed:feed,movies:b.movies).frame(width:640,height:360))
            let image=renderer.cgImage!
            return NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!
        }
        func verifyStreams()throws{
            let video=pixels(.stream)
            precondition(video==pixels(.audience))
            try video.write(to:URL(fileURLWithPath:".build/stream-video.png"))
            b.tvFeed = .stream
            precondition(b.sendsMovieToTV)
            b.layers.atem=false
            precondition(!b.sendsMovieToTV && b.routed(.stream)==nil && video != pixels(.stream))
            b.layers=Layers();b.tvFeed = .audience
            precondition(b.sendsMovieToTV)
            print("Both feeds have matching video pixels. Stream blanking passed.")
        }
        let tmp=Booth.file.deletingLastPathComponent()
        precondition(tmp.path.contains("AsaphTests"))
        let clip=tmp.appendingPathComponent("Motion.mov")
        try makeMovie(clip)
        var c=Catalog()
        for i in 0...2{
            let url=tmp.appendingPathComponent(["Dusk","Ocean","Ember"][i]+".png")
            let d=Deck(title:"Test",slides:[Slide("","")],theme:i)
            let img=Booth.tvImage(Cue(deck:d,index:0))!
            try NSBitmapImageRep(cgImage:img).representation(using:.png,properties:[:])!.write(to:url)
            c.items.append(try MediaBin.prepare(url))
        }
        let movie=try MediaBin.prepare(clip)
        for _ in 0..<2 {
            let preview=NSHostingView(rootView:LocalPreview(item:movie))
            let window=NSWindow(contentRect:NSRect(x:0,y:0,width:700,height:450),styleMask:.borderless,backing:.buffered,defer:false)
            window.isReleasedWhenClosed=false;window.alphaValue=0;window.contentView=preview;window.orderFront(nil)
            RunLoop.main.run(until:Date().addingTimeInterval(0.65))
            func containsPlayer(_ view:NSView)->Bool{
                if let player=view as? AVPlayerView{return player.player?.currentItem != nil}
                return view.subviews.contains(where:{containsPlayer($0)})
            }
            precondition(containsPlayer(preview) && b.program==nil)
            window.contentView=nil;window.close()
        }
        print("Opened and closed native movie preview twice without changing Program")
        if let path=ProcessInfo.processInfo.environment["ASAPH_TEST_CLIP"] {
            let actual=try MediaBin.prepare(URL(fileURLWithPath:path))
            let preview=NSHostingView(rootView:LocalPreview(item:actual))
            let w=NSWindow(contentRect:NSRect(x:0,y:0,width:700,height:450),styleMask:.borderless,backing:.buffered,defer:false)
            w.isReleasedWhenClosed=false;w.alphaValue=0;w.contentView=preview;w.orderFront(nil)
            RunLoop.main.run(until:Date().addingTimeInterval(1.5))
            w.contentView=nil;w.close()
            b.program=Cue(deck:actual.deck,index:0)
            let deadline=Date().addingTimeInterval(8)
            while b.movies.image==nil && Date()<deadline{RunLoop.main.run(until:Date().addingTimeInterval(0.05))}
            precondition(b.movies.image != nil && b.movies.repeating)
            try verifyStreams()
            let startFrame=pixels(.stream)
            RunLoop.main.run(until:Date().addingTimeInterval(1.1))
            precondition(startFrame != pixels(.stream))
            try verifyStreams()
            b.clear()
            print("External clip preview, playback and clear passed")
        }
        c.items.insert(movie,at:1)

        c.collections=["Sunday"]
        b.bin.store(c);b.bin.selected=c.items.first!.id
        b.bin.change(c.items[0].id){$0.favorite=true;$0.groups=["Sunday"]}
        let reopened=MediaBin()
        reopened.filter="Sunday";precondition(reopened.visible.count==1)
        reopened.filter="Videos";precondition(reopened.visible.count==1)
        reopened.filter="Favorites";precondition(reopened.visible.count==1)
        b.selected=samples[1].id;b.take(0)
        let bin=BinView(b:b,bin:b.bin)
        bin.add(movie)
        precondition(b.program?.deck.title=="Amazing Grace" && b.library.service.last?.asset==movie.file)
        b.take(0)
        let until=Date().addingTimeInterval(4)
        while b.movies.image==nil && Date()<until{RunLoop.main.run(until:Date().addingTimeInterval(0.05))}
        precondition(b.movies.image != nil)
        let loopDeadline=Date().addingTimeInterval(5)
        while b.movies.loops<1 && Date()<loopDeadline{RunLoop.main.run(until:Date().addingTimeInterval(0.05))}
        precondition(b.movies.loops>0)
        try verifyStreams()
        b.movies.toggle();precondition(b.movies.paused)
        b.program=nil;precondition(b.movies.image==nil)
        b.selected=samples[1].id;b.take(0)
        bin.background(movie)
        precondition(b.program?.deck.motion==nil && b.deck.motion==movie.file)
        b.take(0)
        let endTime=Date().addingTimeInterval(5)
        while b.movies.loops<1 && Date()<endTime{RunLoop.main.run(until:Date().addingTimeInterval(0.05))}
        precondition(b.movies.loops>0 && b.movies.image != nil)
        b.movies.toggle()
        b.tvFeed = .stream
        precondition(!b.sendsMovieToTV && pixels(.stream) != pixels(.audience))
        let key=pixels(.stream)
        b.tvFeed = .audience
        precondition(b.sendsMovieToTV)
        let frame=b.movies.image!
        b.movies.image=nil
        precondition(pixels(.stream)==key)
        b.movies.image=frame
        b.advance(1)
        precondition(b.movies.paused && b.movies.image === frame && b.program?.index==1 && b.movies.loops>0)
        b.movies.toggle()
        RunLoop.main.run(until:Date().addingTimeInterval(0.35))
        precondition(!b.movies.paused && b.movies.image !== frame)
        let sample=try MediaBin.prepare(URL(fileURLWithPath:"Evening Tide.mp4"))
        var updated=b.bin.catalog;updated.items.insert(sample,at:0);b.bin.store(updated);b.bin.selected=sample.id
        bin.background(sample);b.take(1)
        RunLoop.main.run(until:Date().addingTimeInterval(1.1))
        guard let bg=b.movies.image,let overlay=Booth.renderOverlay(b.program!) else{fatalError("Missing motion frame")}
        let ctx=CGContext(data:nil,width:1920,height:1080,bitsPerComponent:8,bytesPerRow:7680,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        Booth.composite(bg,overlay,ctx)
        try NSBitmapImageRep(cgImage:ctx.makeImage()!).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/lyric.png"))
        let stream=ImageRenderer(content:ProgramView(cue:b.program,feed:.stream,movies:b.movies).frame(width:1920,height:1080)).cgImage!
        try NSBitmapImageRep(cgImage:stream).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/key.png"))
        let restored=Booth()
        precondition(restored.library.decks.first{$0.id==b.selected}?.motion==sample.file)
        print("Motion loop, uninterrupted slide change, resume, compositing and persistence passed")
        b.binOpen=true
        let root=Console(b:b).environment(\.colorScheme,.dark).frame(width:1370,height:850)
        let v=NSHostingView(rootView:root)
        let w=NSWindow(contentRect:NSRect(x:0,y:0,width:1370,height:850),styleMask:[.borderless],backing:.buffered,defer:false)
        w.contentView=v
        v.layoutSubtreeIfNeeded()
        let rep=v.bitmapImageRepForCachingDisplay(in:v.bounds)!
        v.cacheDisplay(in:v.bounds,to:rep)
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/bin.png"))
        bin.background(c.items[2]);precondition(b.deck.photo != nil && b.program?.deck.photo==nil)
        b.take(0);precondition(b.movies.playingFile==nil && b.movies.image==nil)
        var style=b.deck
        try style.chooseBackground(movie)
        precondition(style.motion==movie.file && style.photo != nil)
        style.chooseTheme(2)
        precondition(style.photo==nil && style.motion==nil && style.theme==2 && b.program?.deck.photo != nil)
        b.add(style)
        precondition(Booth().library.decks.first{$0.id==style.id}?.theme==2 && b.program?.deck.photo != nil)
        b.take(0)
        precondition(b.program?.deck.theme==2 && b.program?.deck.photo==nil)
        let pane=NSHostingView(rootView:ThemePanel(b:b,bin:b.bin,draft:style,slide:0).environment(\.colorScheme,.dark).background(surface))
        pane.frame.size=pane.fittingSize
        pane.layoutSubtreeIfNeeded()
        let capture=pane.bitmapImageRepForCachingDisplay(in:pane.bounds)!
        pane.cacheDisplay(in:pane.bounds,to:capture)
        try capture.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/themes.png"))
        print("Theme changes persisted and stayed off air until take")
        print("Media library, filters, playlist, movie decoding, pause, clear and background isolation passed")
    }
}
