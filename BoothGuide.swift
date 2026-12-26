// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

extension LaunchOutputs {
    var routes:[Self] {
        screens.map{Self(screens:[$0],video:nil)} + (video.map{[Self(screens:[],video:$0)]} ?? [])
    }
    // Consume every active route once, including when two adapters report the same name.
    func difference(from active:Self)->(removed:[Self],added:[Self]){
        var added=active.routes
        var removed=[Self]()
        for old in routes {
            if let i=added.firstIndex(where:{old.matchesActive($0)}){added.remove(at:i)}
            else{removed.append(old)}
        }
        return (removed,added)
    }
    var descriptionLine:String {
        if let s=screens.first {
            let rate=s.rate>0 ? " · "+VideoPort.hz(s.rate):""
            return summary+" · \(s.width)×\(s.height)"+rate+(s.key.isEmpty ? "":" · "+String(s.key.suffix(6)))
        }
        if let v=video,v.id != 0{return summary+" · "+String(String(v.id).suffix(6))}
        return summary
    }
    func comparison(to active:Self)->String {
        let change=difference(from:active)
        let lines=change.removed.map{"Remove · "+$0.descriptionLine}+change.added.map{"Add · "+$0.descriptionLine}
        return lines.isEmpty ? "Saved routes are unchanged.":lines.joined(separator:"\n")
    }
}

struct DestinationStatus {
    let feed:Feed
    let name:String
    let detail:String
    let attention:Bool
}

extension Booth {
    var outputChange:String {
        guard let current=currentOutputs else{return "Wait for connections to finish and check display assignments."}
        guard let saved=launchProfile else{return current.summary}
        return saved.comparison(to:current)
    }
    var recoveryInstruction:String {
        if tvBusy || pendingVideo != nil{return "Connecting. Wait for the driver before making changes."}
        if outputTest != nil{return "Stop the color bars before saving or restoring."}
        if locked{return "Saving is disabled. Open Check → Library recovery."}
        guard let current=currentOutputs else{return "Check the console and mirroring settings. Refresh displays."}
        guard let saved=launchProfile else{return feeds.isEmpty ? "Assign a feed off air, test it, then save for launch.":"Unsaved setup. Test each destination and save for launch."}
        if saved.matchesActive(current){return "Active routes match the saved setup. Check the actual screens."}
        if volunteer{return "Leave Volunteer mode in Check before restoring."}
        if mode != nil{return "Stop the timer or loop in Service controls before restoring."}
        if program != nil{return "Switch away first. Clear Program before restoring."}
        if !saved.includes(current){return "Routes conflict. Switch away before closing all outputs, then restore. Closing can reveal the desktop."}
        return "Reconnect missing devices, refresh and restore off air. Matching routes stay open."
    }

    var destinations:[DestinationStatus] {
        let screens=NSScreen.screens
        var rows=[DestinationStatus]()
        for s in screens {
            guard let active=windows[s.outputID] else{continue}
            let status=windowHealth(s)
            rows.append(.init(feed:active.feed,name:s.setupName+" · "+s.localizedName,
                              detail:status.detail,attention:!status.visible))
        }
        for (id,item) in windows where !screens.contains(where:{$0.outputID==id}){
            rows.append(.init(feed:item.feed,name:"Mac display",detail:"Disconnected",attention:true))
        }
        if tvOn || tvBusy {
            let receipt=tvBusy ? "Connecting…":videoReceipt.isEmpty ? "Waiting for first frame":videoReceipt
            rows.append(.init(feed:tvFeed,name:tvDestination,detail:receipt,attention:tvBusy || videoReceipt.isEmpty))
        }
        if let saved=launchProfile,let active=currentOutputs {
            for absent in saved.difference(from:active).removed {
                if let s=absent.screens.first {
                    let match=screens.filter{s.matches($0)}
                    let info=match.count>1 ? "Multiple matches · assign manually":
                        match.isEmpty ? "Check cable and display mode":
                        !canRoute(match[0]) ? "Console or mirrored · extend display":"Saved route inactive"
                    rows.append(.init(feed:s.feed,name:s.name,detail:info,attention:true))
                }else if let v=absent.video {
                    rows.append(.init(feed:v.feed,name:v.model,detail:"Saved route inactive · check Desktop Video and "+VideoPort.hz(v.rate),attention:true))
                }
            }
        }
        if !tvBusy && !tvOn && tvMessage != "Off" {
            rows.append(.init(feed:tvFeed,name:"Blackmagic",detail:tvMessage,attention:true))
        }
        return rows
    }
    func saveReviewed(_ reviewed:LaunchOutputs?,defaults:UserDefaults = .standard)->Bool {
        guard let reviewed,reviewed==currentOutputs,!volunteer else{
            launchStatus="Check outputs. Assignments changed during review. Review again before saving."
            return false
        }
        return saveLaunchOutputs(defaults:defaults)
    }
}

struct DestinationList:View {
    @ObservedObject var b:Booth
    var body:some View {
        TimelineView(.periodic(from:.now,by:2)){_ in
            let rows=b.destinations
            VStack(alignment:.leading,spacing:7){
                if rows.isEmpty {Label("Rehearsal · No active destinations",systemImage:"display").foregroundStyle(muted)}
                ForEach(rows.indices,id:\.self){i in
                    let item=rows[i]
                    HStack(alignment:.firstTextBaseline,spacing:8){
                        Image(systemName:item.attention ? "exclamationmark.triangle.fill":"display")
                            .foregroundStyle(item.attention ? amber:mint)
                        VStack(alignment:.leading,spacing:2){
                            Text(item.feed.displayName+" → "+item.name).fontWeight(.medium)
                            Text(item.detail).font(.caption).foregroundStyle(item.attention ? amber:muted)
                        }
                    }.fixedSize(horizontal:false,vertical:true)
                }
                if b.currentOutputs==nil && !b.tvBusy {Text("Check display assignments.").foregroundStyle(amber)}
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }
}

struct SignalButton:View {
    @ObservedObject var b:Booth
    @State private var open=false
    var body:some View {
        TimelineView(.periodic(from:.now,by:2)){_ in
            let rows=b.destinations.filter{$0.feed==b.previewFeed}
            let problem=rows.contains{$0.attention}
            Button{open=true}label:{
                Label(problem ? "Check":rows.isEmpty ? "Preview":"\(rows.count) routed",systemImage:problem ? "exclamationmark.triangle.fill":"display")
                    .font(.caption.bold()).foregroundStyle(problem ? amber:muted)
            }.buttonStyle(.plain).help("View all destinations and driver status")
        }.popover(isPresented:$open){
            VStack(alignment:.leading,spacing:12){
                Text("Output status").font(.headline)
                ScrollView{DestinationList(b:b)}.frame(height:165)
                Text("Check the actual TVs and switcher. A driver receipt only confirms that Asaph handed off a frame.").foregroundStyle(muted)
                Button("Open Outputs"){open=false;b.outputs=true}
            }.padding(18).frame(width:360)
        }
    }
}

struct BoothHelp:View {
    @ObservedObject var b:Booth
    @State private var page=0
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            Text("Booth guide").font(.title2.bold())
            Picker("Guide",selection:$page){
                Text("Present").tag(0);Text("Black screen").tag(1);Text("Recover").tag(2)
            }.pickerStyle(.segmented).labelsHidden()
            let steps=page==0 ? [
                "Select the service item and check Program before changing slides.",
                b.cueFirst ? "Click or use arrows to cue. Verify the amber slide, then press Space to take it.":"Click or use arrows to change Program immediately. Enable Cue first to preview.",
                "Actions labeled Live now bypass Cue first, including Previous, media, Bible and timed shows.",
                "Clear all screens stops playback and sends black. Click Clear if a text field captures Esc."
            ]:page==1 ? [
                b.program==nil ? "Program is clear. Check for an amber cue before taking a slide.":"Check the Program tab for the affected feed and inspect hidden layers. Countdown blanks Stream.",
                "Open output status. If the picture is wrong, cut away at the switcher first.",
                "Off air, clear Program, stop timers and use Outputs to test labeled bars. Check each TV and switcher input.",
                "No bars? Check the cable, input and mode. Bars visible? Stop the test and take a known slide."
            ]:[
                "Outputs → Restore saved outputs retries missing routes. "+b.recoveryInstruction,
                "File → Restore Saved State recalls the console position. Clear Program, stop timers and leave Volunteer mode first.",
                "Check → Library recovery replaces presentations and playlists. Keep a media backup.",
                "Close all outputs can expose the desktop. Switch away before closing."
            ]
            ForEach(steps.indices,id:\.self){i in
                HStack(alignment:.top){Text(String(i+1)).bold().foregroundStyle(lilac).frame(width:20);Text(steps[i])}
            }
            Divider()
            HStack{
                Menu("Videos and checklist"){ForEach(SetupFiles.allCases){file in Button(file.title){file.open()}}}.fixedSize()
                Spacer()
                Button("Done"){dismiss()}.keyboardShortcut(.cancelAction)
            }
        }.fixedSize(horizontal:false,vertical:true).padding(20).frame(width:420)
    }
}

struct ReadinessPanel:View {
    @ObservedObject var b:Booth
    @ObservedObject var bin:MediaBin
    let missing:[String]
    let refresh:()->Void
    @State private var picture=false
    @State private var sound=false
    @State private var backup=false

    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12){
                HStack{
                    Text(b.library.name+" · "+String(b.library.order.count)+" items").font(.headline).lineLimit(1)
                    Spacer()
                    Button("Recheck files"){refresh()}
                }
                row(b.locked || b.saveFailed ? "Library needs attention · See Library recovery":"Library available",!b.locked && !b.saveFailed)
                if b.importing || bin.busy {row("Import in progress · Wait for completion",false)}
                else if b.library.order.isEmpty {row("Playlist empty · Add a service item",false)}
                else {row(missing.isEmpty ? "Playlist files found":"Missing media · "+missing.joined(separator:", "),missing.isEmpty)}
                if b.layers.summary != "Layers" {row(b.layers.summary+" · Check Layers before presenting",false)}
                if let mode=b.mode {row(mode.rawValue+" running · Stop before testing",false)}
                Divider()
                HStack{
                    Text("Destinations").font(.headline)
                    Spacer()
                    Button(b.volunteer ? "View outputs":"Open outputs"){
                        b.outputsAfterCheck=true;b.showCheck=false
                    }
                }
                DestinationList(b:b)
                Text(b.recoveryInstruction).font(.callout).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true)
                Divider()
                HStack{
                    Text("Confirm in the room").font(.headline)
                    Spacer()
                    Button("Rehearsal video"){SetupFiles.check.open()}
                }
                Toggle("I checked the picture at every destination.",isOn:$picture).disabled(b.feeds.isEmpty)
                Toggle("I tested sound through the service audio path.",isOn:$sound)
                Toggle("I have a backup ready.",isOn:$backup)
                Text("These reminders reset when you close Check. Verify picture and sound again after any change.").font(.caption).foregroundStyle(muted)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.trailing,8)
        }.onChange(of:b.currentOutputs){picture=false;sound=false}
        .onChange(of:b.importing){refresh()}.onChange(of:bin.busy){refresh()}
    }
    private func row(_ title:String,_ ok:Bool)->some View {
        Label(title,systemImage:ok ? "checkmark.circle":"exclamationmark.triangle")
            .foregroundStyle(ok ? mint:amber).fixedSize(horizontal:false,vertical:true)
    }
}

struct OutputButton:View {
    @ObservedObject var b:Booth
    var body:some View {
        TimelineView(.periodic(from:.now,by:2)){_ in
            let issue=b.destinations.contains{$0.attention} || b.currentOutputs==nil || b.launchStatus.hasPrefix("Check")
            let title=b.feeds.isEmpty ? "Outputs off":"Outputs • \(b.feeds.count)"
            Tool(issue ? "Check outputs":title,issue ? "exclamationmark.triangle.fill":"display.2",!issue && !b.feeds.isEmpty){
                b.outputs=true
            }.overlay(RoundedRectangle(cornerRadius:10).stroke(issue ? amber:Color.clear))
        }
    }
}

struct VolunteerOutputs:View {
    @ObservedObject var b:Booth
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            Label("Output status",systemImage:"lock.fill").font(.title2.bold())
            Text("View only · To change assignments, close this panel and turn off Volunteer mode in the toolbar.").foregroundStyle(muted)
            ScrollView{DestinationList(b:b)}.frame(height:190)
            Divider()
            Text("If the screen is black").font(.headline)
            Text("Check the Program preview and hidden layers first. Verify the TV input and switcher preview. If a destination is missing, switch away and ask the booth operator to restore it off air.")
            HStack{Spacer();Button("Done"){dismiss()}.keyboardShortcut(.cancelAction)}
        }.fixedSize(horizontal:false,vertical:true).padding(22).frame(width:500)
    }
}
