// SPDX-License-Identifier: GPL-3.0-only
import Foundation
import CryptoKit

/// A transfer folder is also a readable Asaph backup. Only referenced assets travel.
struct LibraryTransfer:Sendable {
    struct Manifest:Codable {
        let version:Int
        let hashes:[String:String]
    }
    static let manifestName="Asaph-transfer.json"
    static var backups:URL {Vault.home.appendingPathComponent("Transfers",isDirectory:true)}
    let folder:URL
    let library:Library
    let catalog:Catalog
    let hashes:[String:String]
    let verified:Bool
    var summary:String {
        "\(library.lists.count) playlists · \(library.decks.count) presentations · \(catalog.items.count) media bin items\nOpens on “\(library.name)”."
    }
    static func names(_ library:Library,_ catalog:Catalog)->Set<String>{
        var result=Set(catalog.items.map(\.file))
        for deck in library.decks {
            result.formUnion(([deck.asset,deck.motion]+deck.slides.map(\.pageFile)).compactMap{$0})
        }
        return result
    }
    static func digest(_ data:Data)->String {
        SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
    }
    // Stream large motion backgrounds. Do not follow file links or copy metadata.
    static func stream(_ url:URL,to target:URL?=nil)throws->String {
        let fd=open(url.path,O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd>=0 else{throw PassageError("Cannot open "+url.lastPathComponent+". Copy the entire transfer folder and retry.")}
        let input=FileHandle(fileDescriptor:fd,closeOnDealloc:true)
        defer{try? input.close()}
        var info=stat()
        guard fstat(fd,&info)==0,(info.st_mode & S_IFMT)==S_IFREG,info.st_size>0 else{throw ImportError.unreadable}
        var output:FileHandle?
        if let target {
            let dest=open(target.path,O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC,0o600)
            guard dest>=0 else{throw PassageError("Unable to create a new media file. Check permissions and disk space.")}
            output=FileHandle(fileDescriptor:dest,closeOnDealloc:true)
        }
        var complete=false
        defer{if !complete,output != nil,let target{try? output?.close();try? Vault.fm.removeItem(at:target)}}
        var hash=SHA256(),left=info.st_size
        while left>0 {
            guard let chunk=try input.read(upToCount:Int(min(left,1_048_576))),!chunk.isEmpty else{throw ImportError.unreadable}
            hash.update(data:chunk)
            try output?.write(contentsOf:chunk)
            left-=Int64(chunk.count)
        }
        try output?.close()
        complete=true
        return hash.finalize().map{String(format:"%02x",$0)}.joined()
    }

    static func inspect(_ folder:URL)throws->Self {
        let media=folder.appendingPathComponent("Media",isDirectory:true)
        guard folder.isFileURL,LocalStore.directory(folder),LocalStore.directory(media),
              Vault.fm.fileExists(atPath:media.path) else{
            throw PassageError("Choose the Asaph backup folder containing library.json and Media.")
        }
        let data=try importBytes(folder.appendingPathComponent("library.json"),limit:512_000_000)
        let library=try Library.validated(data)
        var hashes=["library.json":digest(data)]
        var catalog=Catalog()
        let index=media.appendingPathComponent("catalog.json")
        guard LocalStore.plain(index) else{throw ImportError.unreadable}
        if Vault.fm.fileExists(atPath:index.path) {
            let raw=try importBytes(index,limit:64_000_000)
            catalog=try JSONDecoder().decode(Catalog.self,from:raw)
            try MediaBin.check(catalog)
            hashes["Media/catalog.json"]=digest(raw)
        }
        for name in names(library,catalog) {
            guard LocalStore.media(name) else{throw ImportError.unreadable}
            for part in [name,name+".jpg"] {
                let source=media.appendingPathComponent(part)
                guard LocalStore.plain(source) else{throw ImportError.unreadable}
                if part != name && !Vault.fm.fileExists(atPath:source.path){continue}
                hashes["Media/"+part]=try stream(source)
            }
        }
        let manifest=folder.appendingPathComponent(manifestName)
        guard LocalStore.plain(manifest) else{throw ImportError.unreadable}
        let verified=Vault.fm.fileExists(atPath:manifest.path)
        if verified {
            let record=try JSONDecoder().decode(Manifest.self,from:importBytes(manifest,limit:64_000_000))
            guard record.version==1,record.hashes==hashes else{
                throw PassageError("Transfer contents changed or are incomplete. Copy the original folder again.")
            }
        }
        return Self(folder:folder,library:library,catalog:catalog,hashes:hashes,verified:verified)
    }
    static func seal(_ folder:URL)throws{
        let checked=try inspect(folder)
        let record=Manifest(version:1,hashes:checked.hashes)
        try JSONEncoder().encode(record).write(to:folder.appendingPathComponent(manifestName),options:.withoutOverwriting)
    }
    struct Installed:Sendable {
        let library:Library
        let catalog:Catalog
        let data:Data
        let index:Data
        let backup:URL
    }
    // Never overwrite a file used by an earlier library snapshot.
    func install(libraryRevision:Data?,catalogRevision:Data?)throws->Installed {
        let fm=Vault.fm
        guard LocalStore.directory(Vault.home),LocalStore.directory(MediaBin.folder),
              LocalStore.directory(Self.backups),libraryRevision != nil else{throw ImportError.unreadable}
        guard try LocalStore.read(Booth.file)==libraryRevision,try LocalStore.read(MediaBin.index)==catalogRevision else{
            throw PassageError("This Mac’s library changed. Reopen Asaph and review the transfer again.")
        }
        try fm.createDirectory(at:MediaBin.folder,withIntermediateDirectories:true)
        try fm.createDirectory(at:Self.backups,withIntermediateDirectories:true)
        let backup=try Vault.export(Self.backups,internalBackup:true)
        var imported=library,bin=catalog,renamed=[String:String]()
        var created=[URL](),committed=false
        defer{if !committed {for file in created{try? fm.removeItem(at:file)}}}
        let source=folder.appendingPathComponent("Media")
        guard LocalStore.directory(folder),LocalStore.directory(source) else{throw ImportError.unreadable}
        for name in Self.names(library,catalog) {
            var newName=name
            let existing=MediaBin.folder.appendingPathComponent(name)
            let thumbnail=existing.appendingPathExtension("jpg")
            if fm.fileExists(atPath:existing.path) || fm.fileExists(atPath:thumbnail.path) {
                let posterHash=try fm.fileExists(atPath:thumbnail.path) ? Self.stream(thumbnail):nil
                if posterHash==hashes["Media/"+name+".jpg"],fm.fileExists(atPath:existing.path),
                   try Self.stream(existing)==hashes["Media/"+name]{continue}
                newName=UUID().uuidString+"."+existing.pathExtension
                renamed[name]=newName
            }
            for suffix in ["",".jpg"] {
                guard let expected=hashes["Media/"+name+suffix] else{continue}
                let target=MediaBin.folder.appendingPathComponent(newName+suffix)
                let actual=try Self.stream(source.appendingPathComponent(name+suffix),to:target)
                created.append(target)
                guard actual==expected else{throw PassageError("Media changed after review. Select the folder again.")}
            }
        }
        func remap(_ file:String?)->String?{file.map{renamed[$0] ?? $0}}
        for i in imported.decks.indices {
            imported.decks[i].asset=remap(imported.decks[i].asset)
            imported.decks[i].motion=remap(imported.decks[i].motion)
            for j in imported.decks[i].slides.indices {
                imported.decks[i].slides[j].pageFile=remap(imported.decks[i].slides[j].pageFile)
            }
        }
        for i in bin.items.indices {let key=bin.items[i].file;bin.items[i].file=renamed[key] ?? key}
        let data=try JSONEncoder().encode(imported),index=try JSONEncoder().encode(bin)
        try MediaBin.check(bin)
        _=try Library.validated(data)
        try LocalStore.withRevision(Booth.file,libraryRevision){
            try LocalStore.withRevision(MediaBin.index,catalogRevision){
                // Stage both writes before changing either live file. Keep the old catalog
                // on the same volume so a failed library rename needs no extra disk space.
                let stage=Vault.home.appendingPathComponent(UUID().uuidString,isDirectory:true)
                try fm.createDirectory(at:stage,withIntermediateDirectories:false)
                defer{try? fm.removeItem(at:stage)}
                let a=stage.appendingPathComponent("library.json"),b=stage.appendingPathComponent("catalog.json")
                try data.write(to:a);try index.write(to:b)
                let result=catalogRevision==nil ? renamex_np(b.path,MediaBin.index.path,UInt32(RENAME_EXCL)) :
                    renamex_np(b.path,MediaBin.index.path,UInt32(RENAME_SWAP))
                guard result==0 else{throw PassageError("Cannot update the media catalog. Check local disk access.")}
                guard rename(a.path,Booth.file.path)==0 else{
                    let undone=catalogRevision==nil ? unlink(MediaBin.index.path):rename(b.path,MediaBin.index.path)
                    if undone != 0 {committed=true;throw PassageError("Catalog rollback failed. Recover from "+backup.path)}
                    throw PassageError("Cannot update the library. The previous catalog was restored.")
                }
                committed=true
            }
        }
        return Installed(library:imported,catalog:bin,data:data,index:index,backup:backup)
    }
}

extension Booth {
    var canTransfer:Bool {safeToRestore && !locked && !saveFailed && !bin.locked && outputTest==nil && pendingVideo==nil}
    func finishTransfer(_ result:LibraryTransfer.Installed){
        fileRevision=result.data
        bin.acceptTransfer(result.catalog,result.index)
        temporary=nil;loadingLibrary=true;activate(result.library);loadingLibrary=false
        selected=library.order.first ?? library.decks[0].id
        lastDeskState=nil;rememberDesk()
    }
}
