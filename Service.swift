// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

enum RunMode:String{case countdown="Countdown",announcements="Announcements",speaker="Speaker timer"}
// Register and fire on the main run loop. A false result cancels the timer.
@MainActor func mainTimer(_ interval:TimeInterval,mode:RunLoop.Mode = .default,
                          action:@escaping @MainActor @Sendable ()->Bool)->Timer {
    let timer=Timer(timeInterval:interval,repeats:true){ timer in
        if !MainActor.assumeIsolated({action()}) {timer.invalidate()}
    }
    RunLoop.main.add(timer,forMode:mode)
    return timer
}
@MainActor final class SoundDesk:ObservableObject{
    @Published var track=""
    @Published var playing=false
    @Published var level=0.55{didSet{audio?.volume=Float(level)}}
    @Published var repeatTrack=false{didSet{audio?.numberOfLoops=repeatTrack ? -1 : 0}}
    @Published var issue=""
    var audio:AVAudioPlayer?
    var progress:Timer?
    @Published var position=0.0
    func select(){
        let p=NSOpenPanel();p.allowedContentTypes=[.mp3,.wav,.aiff,UTType(filenameExtension:"m4a")!]
        if p.runModal() == .OK,let url=p.url{load(url)}
    }
    func load(_ url:URL){
        do{
            let next=try AVAudioPlayer(contentsOf:url)
            stop();audio=next;next.volume=Float(level);next.numberOfLoops=repeatTrack ? -1 : 0
            track=url.lastPathComponent;issue=""
        }catch{issue="Unable to load audio. Check the file format."}
    }
    func toggle(){
        guard let audio else{return}
        if audio.isPlaying{audio.pause();playing=false;progress?.invalidate();return}
        if audio.currentTime>=audio.duration{audio.currentTime=0}
        guard audio.play() else{issue="Playback failed.";return}
        playing=true
        progress?.invalidate()
        progress=mainTimer(0.25){[weak self] in
            guard let self,let audio=self.audio else{return false}
            self.position=audio.currentTime
            self.playing=audio.isPlaying
            return self.playing
        }
    }
    func stop(){progress?.invalidate();audio?.stop();audio?.currentTime=0;position=0;playing=false}
}
extension Booth{
    static func clockString(_ s:Int)->String{String(format:"%02d:%02d",max(0,s)/60,max(0,s)%60)}
    func haltRun(){
        runTimer?.invalidate();runTimer=nil;mode=nil;runTitle=""
    }
    func clear(){
        haltRun();sound.stop();program=nil
    }
    func timedCue(_ cue:Cue?){
        automatic=true;program=cue;automatic=false
    }
    func run(_ kind:RunMode,_ seconds:Int,_ title:String="Service begins in"){
        guard seconds>0 else{return}
        let current=deck
        if kind == .announcements && !Vault.missing([current]).isEmpty{
            showService=false;error="Missing announcement media. Run Booth check before starting the loop.";return
        }
        if mode == .countdown && kind == .speaker{endRun()}
        haltRun();mode=kind
        if kind == .announcements{
            var i=0
            runTitle="Loop • "+current.title
            timedCue(Cue(deck:current,index:i))
            runTimer=mainTimer(Double(seconds)){[weak self] in
                guard let self,self.mode == .announcements else{return false}
                i=(i+1)%current.slides.count
                self.timedCue(Cue(deck:current,index:i))
                return true
            }
            return
        }
        let deadline=ProcessInfo.processInfo.systemUptime+Double(seconds)
        var countdown=Deck(title:"Countdown",slides:[Slide("Timer","")],theme:1)
        var before = -1
        func tick(_ owner:Booth){
            let remaining=max(0,Int(ceil(deadline-ProcessInfo.processInfo.systemUptime)))
            guard before != remaining else{return}
            before=remaining
            owner.runTitle=Self.clockString(remaining)
            if kind == .countdown{
                countdown.slides[0].text=title+"\n"+owner.runTitle
                owner.timedCue(Cue(deck:countdown,index:0))
            }
            if remaining==0{owner.runTimer?.invalidate();owner.runTimer=nil}
        }
        tick(self)
        runTimer=mainTimer(0.2){[weak self] in
            guard let self,self.mode==kind else{return false}
            tick(self)
            return self.runTimer != nil
        }
    }
    func endRun(){
        let wasTimer=mode == .countdown
        haltRun()
        if wasTimer{program=nil}
    }
}
struct MusicControls:View{
    @ObservedObject var sound:SoundDesk
    var body:some View{
        VStack(alignment:.leading,spacing:9){
            HStack{Text("Music").font(.headline);Spacer();Button("Load audio…"){sound.select()}}
            if !sound.issue.isEmpty{Text(sound.issue).foregroundStyle(.orange)}
            if let player=sound.audio{
                Text(sound.track).lineLimit(1)
                HStack{
                    Button(sound.playing ? "Pause" : "Play"){sound.toggle()}
                    Button("Stop"){sound.stop()}
                    Toggle("Repeat",isOn:$sound.repeatTrack)
                    Slider(value:$sound.level,in:0...1){Image(systemName:"speaker.wave.2")}
                }
                HStack{
                    Text(Booth.clockString(Int(sound.position))).monospacedDigit()
                    Slider(value:Binding(get:{sound.position},set:{sound.position=$0;player.currentTime=$0}),in:0...max(1,player.duration))
                    Text(Booth.clockString(Int(player.duration))).monospacedDigit()
                }
            }
        }
    }
}
struct VideoSound:View{
    @ObservedObject var bus:MovieBus
    var body:some View{
        HStack{
            Toggle("Clip sound",isOn:$bus.audible)
            Toggle("Loop",isOn:$bus.repeating)
            Slider(value:$bus.volume,in:0...1){Image(systemName:"speaker.wave.2")}
        }
    }
}
struct ServicePanel:View{
    @ObservedObject var b:Booth
    @AppStorage("countdownSeconds") var seconds=300
    @AppStorage("announcementSeconds") var interval=8
    @AppStorage("countdownLabel") var title="Service begins in"
    var body:some View{
        VStack(alignment:.leading,spacing:13){
            HStack{
                Text("Service controls").font(.title2.bold())
                Spacer()
                if b.mode != nil{Button("Stop timer / loop"){b.endRun()}}
            }
            if let mode=b.mode{Text(mode.rawValue+"  •  "+b.runTitle).foregroundStyle(mint).lineLimit(1)}
            Divider()
            HStack{
                Text("Timer").font(.headline)
                Spacer()
                TextField("Seconds",value:$seconds,format:.number.grouping(.never)).frame(width:72)
                Text("seconds")
            }
            TextField("Countdown title",text:$title).textFieldStyle(.roundedBorder)
            HStack{
                Button("Live now · Countdown"){b.run(.countdown,seconds,title)}
                Button("Live now · Stage timer"){b.run(.speaker,seconds)}
            }.disabled(!(1...86400).contains(seconds))
            Text("Countdown replaces program. Stage timer runs alongside manual slides. Only one timer or loop runs at a time.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            Divider()
            Text("Announcement loop").font(.headline)
            Text(b.deck.title+" • "+String(b.deck.slides.count)+" slides").lineLimit(1)
            HStack{
                Stepper("Every \(interval) seconds",value:$interval,in:2...120)
                Spacer()
                Button("Live now · Loop"){b.run(.announcements,interval)}.disabled(b.deck.slides.count<2)
            }
            Divider()
            MusicControls(sound:b.sound)
            if b.program?.deck.asset != nil && b.program?.deck.videoFile != nil{
                Divider()
                VideoSound(bus:b.movies)
            }
            Text("Sound uses the Mac’s current audio output. Background videos stay muted. Clear all stops audio and timers.").foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
            HStack{Spacer();Button("Done"){b.showService=false}.keyboardShortcut(.cancelAction)}
        }.padding(20).frame(width:435)
    }
}
struct ServiceButton:View{
    @ObservedObject var b:Booth
    @ObservedObject var sound:SoundDesk
    var body:some View{
        Button{b.showService=true}label:{
            Label(b.mode==nil ? (sound.playing ? "Music playing" : "Service controls") : b.mode == .announcements ? "Loop running" : b.runTitle,systemImage:"timer").foregroundStyle(b.mode != nil || sound.playing ? mint : Color.primary)
        }.buttonStyle(.plain).popover(isPresented:$b.showService){ServicePanel(b:b)}
    }
}
