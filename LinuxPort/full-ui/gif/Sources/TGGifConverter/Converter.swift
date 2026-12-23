import Foundation
import PlatformServices
import Glibc

public struct TGGifConverterFrame {
    public let image: PlatformBitmap
    public let duration: TimeInterval
    public init(image: PlatformBitmap, duration: TimeInterval) {
        self.image = image
        self.duration = duration
    }
}

public enum TGGifConverter {
    public static func convertFrames(count: UInt, size: CGSize, exportPath: String,
        frameProvider: (UInt) -> TGGifConverterFrame?, completionHandler: (String) -> Void,
        errorHandler: () -> Void, cancelHandler: () -> Bool) {
        guard !Thread.isMainThread, (1...4096).contains(count),
              let w = Int(exactly: size.width), let h = Int(exactly: size.height),
              (1...8192).contains(w), (1...8192).contains(h), w*h <= 16777216,
              !exportPath.isEmpty, !exportPath.utf8.contains(0) else { errorHandler(); return }
        guard !cancelHandler() else { return }
        let output = URL(fileURLWithPath: exportPath)
        let dir = output.deletingLastPathComponent().appendingPathComponent(".frames-"+UUID().uuidString)
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            defer { try? fm.removeItem(at: dir) }
            // Only generated, relative file names are admitted to this private concat list.
            var manifest = "ffconcat version 1.0\n"
            var elapsed = 0.0, end = 0, last = 0
            let header = Data("P7\nWIDTH \(w)\nHEIGHT \(h)\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n".utf8)
            for i in 0..<count {
                guard !cancelHandler() else { return }
                guard let frame = frameProvider(i), frame.image.width == w, frame.image.height == h,
                      (0...655.35).contains(frame.duration) else { if !cancelHandler() { errorHandler() }; return }
                elapsed += frame.duration < 0.011 ? 0.1 : frame.duration
                guard elapsed <= 3600 else { errorHandler(); return }
                let tick = Int((elapsed*600).rounded())
                last = tick-end
                end = tick
                let name = "\(i).pam"
                let path = dir.appendingPathComponent(name)
                try header.write(to: path)
                let file = try FileHandle(forWritingTo: path)
                defer { try? file.close() }
                try file.seekToEnd()
                try file.write(contentsOf: frame.image.rgba8)
                manifest += "file \(name)\noption framerate 600\nduration \(Double(last)/600)\n"
            }
            try manifest.write(to: dir.appendingPathComponent("frames"), atomically: true, encoding: .utf8)
            guard !cancelHandler() else { return }
            let task = Process()
            task.currentDirectoryURL = dir
            task.executableURL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["LOOM_FFMPEG"] ?? "/usr/bin/ffmpeg")
            task.arguments = ["-nostdin","-v","error","-protocol_whitelist","file","-f","concat","-safe","0","-i","frames",
                "-an","-fps_mode","passthrough","-enc_time_base","1:600","-c:v","libx264","-bf","0","-b:v","512k",
                "-pix_fmt",w%2==0 && h%2==0 ? "yuv420p" : "yuv444p",
                "-video_track_timescale","600","-bsf:v","setts=duration=\(last)","-movflags","+faststart","video.mp4"]
            try task.run()
            let deadline = ProcessInfo.processInfo.systemUptime + 15
            while task.isRunning {
                let cancelled = cancelHandler()
                if cancelled || ProcessInfo.processInfo.systemUptime > deadline {
                    task.terminate()
                    for _ in 0..<25 where task.isRunning { Thread.sleep(forTimeInterval: 0.02) }
                    if task.isRunning { kill(task.processIdentifier, SIGKILL) }
                    task.waitUntilExit()
                    if !cancelled { errorHandler() }
                    return
                }
                Thread.sleep(forTimeInterval: 0.02)
            }
            guard !cancelHandler() else { return }
            guard task.terminationStatus == 0,
                  rename(dir.appendingPathComponent("video.mp4").path,output.path) == 0 else { errorHandler(); return }
        } catch { if !cancelHandler() { errorHandler() }; return }
        completionHandler(exportPath)
    }
}
