import Foundation
import os

let saverLog = Logger(subsystem: "io.github.em0g.asciiss", category: "saver")

/// The engine: the same C# as on Windows and Linux (../core), built as asciiss.dylib, which
/// lies in the bundle's Frameworks folder. What each function does is in
/// ../unix/src/SaverLibrary.cs. Loaded once for the whole process, however many screens show it.
final class Library {
    static let shared: Library? = Library()

    private typealias StartFn = @convention(c) (UnsafePointer<CChar>?) -> Int32
    private typealias CreateFn = @convention(c) (Int32) -> UnsafeMutableRawPointer?
    private typealias DrawFn = @convention(c) (UnsafeMutableRawPointer?, Int32, Int32) -> Int32
    private typealias FpsFn = @convention(c) (UnsafeMutableRawPointer?) -> Int32
    private typealias HandleFn = @convention(c) (UnsafeMutableRawPointer?) -> Void
    private typealias MusicFn = @convention(c) () -> Float
    private typealias GetFn = @convention(c) (UnsafePointer<CChar>?, UnsafeMutablePointer<CChar>?, Int32) -> Int32
    private typealias SetFn = @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>?) -> Int32

    private let createFn: CreateFn
    private let drawFn: DrawFn
    private let fpsFn: FpsFn
    private let reloadFn: HandleFn
    private let destroyFn: HandleFn
    private let musicFn: MusicFn
    private let getFn: GetFn
    private let setFn: SetFn

    private init?() {
        let bundle = Bundle(for: Library.self)
        guard let url = bundle.privateFrameworksURL?.appendingPathComponent("asciiss.dylib") else { return nil }
        guard let handle = dlopen(url.path, RTLD_NOW | RTLD_LOCAL) else {
            let why = dlerror().map { String(cString: $0) } ?? "?"
            saverLog.error("cannot load \(url.path, privacy: .public): \(why, privacy: .public)")
            return nil
        }
        func symbol<T>(_ name: String, _ type: T.Type) -> T? {
            guard let p = dlsym(handle, name) else {
                saverLog.error("asciiss.dylib has no \(name, privacy: .public)")
                return nil
            }
            return unsafeBitCast(p, to: type)
        }
        guard let start = symbol("asciiss_start", StartFn.self),
              let create = symbol("asciiss_create", CreateFn.self),
              let draw = symbol("asciiss_draw", DrawFn.self),
              let fps = symbol("asciiss_fps", FpsFn.self),
              let reload = symbol("asciiss_reload", HandleFn.self),
              let destroy = symbol("asciiss_destroy", HandleFn.self),
              let music = symbol("asciiss_music", MusicFn.self),
              let get = symbol("asciiss_get", GetFn.self),
              let set = symbol("asciiss_set", SetFn.self)
        else { return nil }

        // in the screen saver's sandbox this is a folder of its container
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AsciiSS", isDirectory: true)
        guard folder.path.withCString({ start($0) }) == 1 else {
            saverLog.error("the engine would not start")
            return nil
        }
        createFn = create
        drawFn = draw
        fpsFn = fps
        reloadFn = reload
        destroyFn = destroy
        musicFn = music
        getFn = get
        setFn = set
        saverLog.info("engine loaded; settings in \(folder.path, privacy: .public)")
    }

    /// An engine for the OpenGL context current now.
    func create(thumbnail: Bool) -> UnsafeMutableRawPointer? { createFn(thumbnail ? 1 : 0) }

    /// A frame into framebuffer 0 of the current context; false if there was nothing to draw.
    func draw(_ engine: UnsafeMutableRawPointer, width: Int, height: Int) -> Bool {
        drawFn(engine, Int32(width), Int32(height)) != 0
    }

    func fps(_ engine: UnsafeMutableRawPointer) -> Int { Int(fpsFn(engine)) }

    /// The settings read again, after the options changed them.
    func reload(_ engine: UnsafeMutableRawPointer) { reloadFn(engine) }

    /// With the engine's context current.
    func destroy(_ engine: UnsafeMutableRawPointer) { destroyFn(engine) }

    /// The volume the music should have, or below 0 for none.
    var music: Float { musicFn() }

    func get(_ key: String) -> String? {
        var size = 4096
        while true {
            var buffer = [CChar](repeating: 0, count: size)
            let n = key.withCString { k in buffer.withUnsafeMutableBufferPointer { getFn(k, $0.baseAddress, Int32(size)) } }
            if n < 0 { return nil }
            if Int(n) < size { return buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) } }
            size = Int(n) + 1
        }
    }

    @discardableResult
    func set(_ key: String, _ value: String) -> Bool {
        key.withCString { k in value.withCString { v in setFn(k, v) } } == 1
    }

    /// The lines of a list from get: key and label, apart by a tab, or the same if there is no tab.
    func lines(_ key: String) -> [(key: String, label: String)] {
        (get(key) ?? "").split(separator: "\n").map { line in
            let parts = line.split(separator: "\t", maxSplits: 1)
            return (String(parts[0]), String(parts.count > 1 ? parts[1] : parts[0]))
        }
    }
}
