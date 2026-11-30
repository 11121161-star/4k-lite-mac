import Cocoa
import SwiftUI

// MARK: - Enums & Preferences

enum DownloadMode: String, CaseIterable, Identifiable {
    case videoMP4 = "mp4"
    case videoMKV = "mkv"
    case audioM4A = "m4a"
    case audioMP3 = "mp3"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .videoMP4: return "影片 MP4（兼容 Mac / iPad）"
        case .videoMKV: return "影片 MKV（原畫 8K / VP9 / AV1）"
        case .audioM4A: return "純音訊 M4A（高音質 AAC）"
        case .audioMP3: return "純音訊 MP3（通用格式）"
        }
    }

    var shortBadge: String {
        switch self {
        case .videoMP4: return "MP4"
        case .videoMKV: return "MKV"
        case .audioM4A: return "M4A"
        case .audioMP3: return "MP3"
        }
    }

    var isAudioOnly: Bool {
        self == .audioM4A || self == .audioMP3
    }
}

enum VideoQuality: String, CaseIterable, Identifiable {
    case best    = "best"
    case uhd4k   = "2160"
    case qhd2k   = "1440"
    case fhd1080 = "1080"
    case hd720   = "720"
    case sd480   = "480"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .best:    return "最高畫質（8K / 4K）"
        case .uhd4k:   return "4K Ultra HD（2160p）"
        case .qhd2k:   return "2K QHD（1440p）"
        case .fhd1080: return "Full HD（1080p）"
        case .hd720:   return "HD（720p）"
        case .sd480:   return "省位（480p）"
        }
    }

    var maxHeight: Int? {
        Int(rawValue)
    }
}

enum CookieBrowser: String, CaseIterable, Identifiable {
    case none    = "none"
    case safari  = "safari"
    case chrome  = "chrome"
    case brave   = "brave"
    case arc     = "arc"
    case firefox = "firefox"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .none:    return "免登入（公開影片）"
        case .safari:  return "Safari 登入狀態"
        case .chrome:  return "Chrome 登入狀態"
        case .brave:   return "Brave 登入狀態"
        case .arc:     return "Arc 登入狀態"
        case .firefox: return "Firefox 登入狀態"
        }
    }
}

enum ItemStatus: Equatable {
    case fetching
    case readyToDownload
    case downloading
    case processing
    case completed
    case cancelled
    case failed(String)

    var statusText: String {
        switch self {
        case .fetching:           return "解析緊影片資料…"
        case .readyToDownload:    return "已解析，準備下載"
        case .downloading:        return "高速下載緊…"
        case .processing:         return "FFmpeg 合併音畫緊…"
        case .completed:          return "下載完成"
        case .cancelled:          return "已取消"
        case .failed(let reason): return "失敗：\(reason)"
        }
    }

    var isActive: Bool {
        switch self {
        case .fetching, .downloading, .processing: return true
        default: return false
        }
    }
}

// MARK: - Download Item Model

final class DownloadItem: ObservableObject, Identifiable {
    let id = UUID()
    let url: String
    var mode: DownloadMode
    var quality: VideoQuality
    var embedSubs: Bool
    var allowPlaylist: Bool
    var cookieBrowser: CookieBrowser
    var useAria2: Bool
    let outputDir: String

    @Published var title: String
    @Published var uploader: String = ""
    @Published var durationText: String = ""
    @Published var resolutionBadge: String = ""
    @Published var thumbnailURL: URL? = nil
    @Published var progress: Double = 0.0
    @Published var totalSizeText: String = ""
    @Published var speedText: String = ""
    @Published var etaText: String = ""
    @Published var status: ItemStatus = .fetching
    @Published var savedFilePath: String? = nil

    fileprivate var process: Process? = nil

    init(
        url: String,
        mode: DownloadMode,
        quality: VideoQuality,
        embedSubs: Bool,
        allowPlaylist: Bool,
        cookieBrowser: CookieBrowser,
        useAria2: Bool,
        outputDir: String
    ) {
        self.url = url
        self.mode = mode
        self.quality = quality
        self.embedSubs = embedSubs
        self.allowPlaylist = allowPlaylist
        self.cookieBrowser = cookieBrowser
        self.useAria2 = useAria2
        self.outputDir = outputDir
        self.title = url
        self.resolutionBadge = mode.isAudioOnly ? mode.shortBadge : (quality == .best ? "4K+" : "\(quality.rawValue)p")
    }
}

// MARK: - Download Engine Manager

final class DownloadManager: ObservableObject {
    @Published var urlInput: String = ""
    @Published var smartMode: Bool {
        didSet { UserDefaults.standard.set(smartMode, forKey: "smartMode") }
    }
    @Published var mode: DownloadMode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "mode") }
    }
    @Published var quality: VideoQuality {
        didSet { UserDefaults.standard.set(quality.rawValue, forKey: "quality") }
    }
    @Published var embedSubs: Bool {
        didSet { UserDefaults.standard.set(embedSubs, forKey: "embedSubs") }
    }
    @Published var allowPlaylist: Bool {
        didSet { UserDefaults.standard.set(allowPlaylist, forKey: "allowPlaylist") }
    }
    @Published var cookieBrowser: CookieBrowser {
        didSet { UserDefaults.standard.set(cookieBrowser.rawValue, forKey: "cookieBrowser") }
    }
    @Published var useAria2: Bool {
        didSet { UserDefaults.standard.set(useAria2, forKey: "useAria2") }
    }
    @Published var outputDir: String {
        didSet { UserDefaults.standard.set(outputDir, forKey: "outputDir") }
    }

    @Published var items: [DownloadItem] = []
    @Published var bannerMessage: String? = nil
    @Published var engineReady: Bool = false
    @Published var engineStatusText: String = "檢查緊引擎…"

    private let toolSearchPaths = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "\(NSHomeDirectory())/.local/bin",
        "/usr/bin",
        "/bin"
    ]

    init() {
        let ud = UserDefaults.standard
        self.smartMode = ud.object(forKey: "smartMode") as? Bool ?? true
        self.mode = DownloadMode(rawValue: ud.string(forKey: "mode") ?? "") ?? .videoMP4
        self.quality = VideoQuality(rawValue: ud.string(forKey: "quality") ?? "") ?? .uhd4k
        self.embedSubs = ud.object(forKey: "embedSubs") as? Bool ?? false
        self.allowPlaylist = ud.object(forKey: "allowPlaylist") as? Bool ?? false
        self.cookieBrowser = CookieBrowser(rawValue: ud.string(forKey: "cookieBrowser") ?? "") ?? .none
        self.useAria2 = ud.object(forKey: "useAria2") as? Bool ?? false

        let defaultDownloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path
            ?? "\(NSHomeDirectory())/Downloads"
        self.outputDir = ud.string(forKey: "outputDir") ?? defaultDownloads

        checkEngines()
    }

    func resolveExecutable(_ name: String) -> String? {
        for dir in toolSearchPaths {
            let full = "\(dir)/\(name)"
            if FileManager.default.isExecutableFile(atPath: full) {
                return full
            }
        }
        return nil
    }

    func checkEngines() {
        let ytdlp = resolveExecutable("yt-dlp")
        let ffmpeg = resolveExecutable("ffmpeg")
        if ytdlp != nil && ffmpeg != nil {
            engineReady = true
            let aria = resolveExecutable("aria2c") != nil ? " · aria2c 就緒" : ""
            engineStatusText = "yt-dlp + FFmpeg 原生引擎就緒\(aria)"
        } else {
            engineReady = false
            var missing: [String] = []
            if ytdlp == nil { missing.append("yt-dlp") }
            if ffmpeg == nil { missing.append("ffmpeg") }
            engineStatusText = "缺少組件：\(missing.joined(separator: ", "))（請執行 brew install yt-dlp ffmpeg）"
        }
    }

    func pasteAndHandle() {
        var candidate = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if candidate.isEmpty, let clip = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) {
            candidate = clip
        }
        guard let validURL = extractFirstURL(from: candidate) else {
            showBanner("剪貼簿入面搵唔到有效網址（http:// 或 https://）")
            return
        }
        urlInput = ""
        enqueueURL(validURL, startImmediately: smartMode)
    }

    func submitTypedURL() {
        let candidate = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let validURL = extractFirstURL(from: candidate) else {
            showBanner("請輸入有效嘅影片網址（例如 YouTube / Bilibili / Vimeo / X）")
            return
        }
        urlInput = ""
        enqueueURL(validURL, startImmediately: smartMode)
    }

    private func extractFirstURL(from text: String) -> String? {
        let tokens = text.components(separatedBy: .whitespacesAndNewlines)
        for token in tokens {
            if (token.hasPrefix("https://") || token.hasPrefix("http://")),
               URL(string: token) != nil {
                return token
            }
        }
        return nil
    }

    private func showBanner(_ msg: String) {
        bannerMessage = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
            if self?.bannerMessage == msg {
                self?.bannerMessage = nil
            }
        }
    }

    func chooseOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "揀呢個資料夾"
        panel.directoryURL = URL(fileURLWithPath: outputDir)
        if panel.runModal() == .OK, let url = panel.url {
            outputDir = url.path
        }
    }

    func openOutputFolder() {
        try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: outputDir))
    }

    func enqueueURL(_ url: String, startImmediately: Bool) {
        checkEngines()
        guard engineReady else {
            showBanner(engineStatusText)
            return
        }

        try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

        let item = DownloadItem(
            url: url,
            mode: mode,
            quality: quality,
            embedSubs: embedSubs,
            allowPlaylist: allowPlaylist,
            cookieBrowser: cookieBrowser,
            useAria2: useAria2,
            outputDir: outputDir
        )
        items.insert(item, at: 0)

        if startImmediately {
            startDownload(item)
        } else {
            fetchPreviewMetadata(item)
        }
    }

    // MARK: - Preview Only (Smart Mode OFF)

    func fetchPreviewMetadata(_ item: DownloadItem) {
        guard let ytdlpPath = resolveExecutable("yt-dlp") else { return }
        item.status = .fetching

        var args = [
            "--no-warnings",
            "--no-playlist",
            "--print", "%(title)s\t%(uploader)s\t%(duration_string)s\t%(resolution)s\t%(thumbnail)s",
            item.url
        ]
        if item.cookieBrowser != .none {
            args.insert(contentsOf: ["--cookies-from-browser", item.cookieBrowser.rawValue], at: 0)
        }

        runProcess(executable: ytdlpPath, arguments: args, attachTo: item, onLine: { line in
            let parts = line.components(separatedBy: "\t")
            if parts.count >= 5 {
                DispatchQueue.main.async {
                    if !parts[0].isEmpty && parts[0] != "NA" { item.title = parts[0] }
                    if parts[1] != "NA" { item.uploader = parts[1] }
                    if parts[2] != "NA" { item.durationText = parts[2] }
                    if !item.mode.isAudioOnly && parts[3] != "NA" && !parts[3].isEmpty {
                        item.resolutionBadge = parts[3]
                    }
                    if let thumb = URL(string: parts[4]), parts[4].hasPrefix("http") {
                        item.thumbnailURL = thumb
                    }
                }
            }
        }, onExit: { code, lastError in
            DispatchQueue.main.async {
                if case .cancelled = item.status { return }
                if code == 0 {
                    item.status = .readyToDownload
                } else {
                    item.status = .failed(lastError.isEmpty ? "無法解析網址（代碼 \(code)）" : lastError)
                }
            }
        })
    }

    // MARK: - Full Download

    func startDownload(_ item: DownloadItem) {
        guard let ytdlpPath = resolveExecutable("yt-dlp") else {
            item.status = .failed("搵唔到 yt-dlp")
            return
        }

        // Sync current toolbar settings if starting from preview
        if item.status == .readyToDownload {
            item.mode = mode
            item.quality = quality
            item.embedSubs = embedSubs
            item.allowPlaylist = allowPlaylist
            item.cookieBrowser = cookieBrowser
            item.useAria2 = useAria2
        }

        item.progress = 0.0
        item.speedText = ""
        item.etaText = ""
        item.status = .fetching

        var args: [String] = [
            "--no-simulate",
            "--newline",
            "--progress",
            "--no-warnings",
            "--concurrent-fragments", "8",
            "--add-metadata",
            "--progress-template", "download:[4KLITE] %(progress._percent_str)s|%(progress._total_bytes_str,progress._total_bytes_estimate_str)s|%(progress._speed_str)s|%(progress._eta_str)s",
            "--print", "before_dl:[4KLITE_META] %(title)s\t%(uploader)s\t%(duration_string)s\t%(resolution)s\t%(thumbnail)s",
            "--print", "after_move:[4KLITE_FILE] %(filepath)s",
            "-P", item.outputDir,
            "-o", "%(title).180B [%(id)s].%(ext)s"
        ]

        if let ffmpegPath = resolveExecutable("ffmpeg") {
            let ffmpegDir = (ffmpegPath as NSString).deletingLastPathComponent
            args += ["--ffmpeg-location", ffmpegDir]
        }

        if item.allowPlaylist {
            args.append("--yes-playlist")
        } else {
            args.append("--no-playlist")
        }

        if item.cookieBrowser != .none {
            args += ["--cookies-from-browser", item.cookieBrowser.rawValue]
        }

        if item.useAria2, resolveExecutable("aria2c") != nil {
            args += ["--downloader", "aria2c", "--downloader-args", "aria2c:-x 16 -s 16 -k 1M"]
        }

        if item.embedSubs && !item.mode.isAudioOnly {
            args += ["--embed-subs", "--write-auto-subs", "--sub-langs", "zh-HK,zh-TW,zh-Hant,zh.*,en.*,-live_chat"]
        }

        // Format selection
        switch item.mode {
        case .videoMP4:
            if let h = item.quality.maxHeight {
                if h <= 1080 {
                    args += ["-f", "bv*[height<=\(h)][vcodec^=avc]+ba[acodec^=mp4a]/bv*[height<=\(h)]+ba/b[height<=\(h)]"]
                } else {
                    args += ["-f", "bv*[height<=\(h)]+ba/b[height<=\(h)]"]
                }
            } else {
                args += ["-f", "bv*+ba/b"]
            }
            args += ["--merge-output-format", "mp4"]

        case .videoMKV:
            if let h = item.quality.maxHeight {
                args += ["-f", "bv*[height<=\(h)]+ba/b[height<=\(h)]"]
            } else {
                args += ["-f", "bv*+ba/b"]
            }
            args += ["--merge-output-format", "mkv"]

        case .audioM4A:
            args += ["-f", "ba[acodec^=mp4a]/ba/b", "-x", "--audio-format", "m4a", "--audio-quality", "0"]

        case .audioMP3:
            args += ["-f", "ba/b", "-x", "--audio-format", "mp3", "--audio-quality", "0"]
        }

        args.append(item.url)

        runProcess(executable: ytdlpPath, arguments: args, attachTo: item, onLine: { line in
            self.parseDownloadLine(line, for: item)
        }, onExit: { code, lastError in
            DispatchQueue.main.async {
                if case .cancelled = item.status { return }
                if code == 0 {
                    item.progress = 1.0
                    item.speedText = ""
                    item.etaText = ""
                    item.status = .completed
                } else {
                    let cleanErr = lastError.replacingOccurrences(of: "ERROR: ", with: "")
                    item.status = .failed(cleanErr.isEmpty ? "下載中斷（代碼 \(code)）" : cleanErr)
                }
            }
        })
    }

    private func parseDownloadLine(_ rawLine: String, for item: DownloadItem) {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return }

        if line.hasPrefix("[4KLITE_META] ") {
            let payload = String(line.dropFirst("[4KLITE_META] ".count))
            let parts = payload.components(separatedBy: "\t")
            DispatchQueue.main.async {
                if parts.count >= 1 && !parts[0].isEmpty && parts[0] != "NA" {
                    item.title = parts[0]
                }
                if parts.count >= 2 && parts[1] != "NA" {
                    item.uploader = parts[1]
                }
                if parts.count >= 3 && parts[2] != "NA" {
                    item.durationText = parts[2]
                }
                if parts.count >= 4 && !item.mode.isAudioOnly && parts[3] != "NA" && !parts[3].isEmpty {
                    item.resolutionBadge = parts[3]
                }
                if parts.count >= 5, let thumb = URL(string: parts[4]), parts[4].hasPrefix("http") {
                    item.thumbnailURL = thumb
                }
                if item.status == .fetching {
                    item.status = .downloading
                }
            }
            return
        }

        if line.hasPrefix("[4KLITE] ") {
            let payload = String(line.dropFirst("[4KLITE] ".count))
            let parts = payload.components(separatedBy: "|")
            DispatchQueue.main.async {
                item.status = .downloading
                if parts.count >= 1 {
                    let pctStr = parts[0].replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)
                    if let pct = Double(pctStr) {
                        item.progress = min(max(pct / 100.0, 0.0), 1.0)
                    }
                }
                if parts.count >= 2 {
                    let size = parts[1].trimmingCharacters(in: .whitespaces)
                    if size != "NA" && !size.contains("N/A") { item.totalSizeText = size }
                }
                if parts.count >= 3 {
                    let spd = parts[2].trimmingCharacters(in: .whitespaces)
                    if spd != "NA" && !spd.contains("N/A") && spd != "Unknown B/s" { item.speedText = spd }
                }
                if parts.count >= 4 {
                    let eta = parts[3].trimmingCharacters(in: .whitespaces)
                    if eta != "NA" && !eta.contains("N/A") && eta != "Unknown" { item.etaText = eta }
                }
            }
            return
        }

        if line.hasPrefix("[4KLITE_FILE] ") {
            let path = String(line.dropFirst("[4KLITE_FILE] ".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !path.isEmpty {
                DispatchQueue.main.async {
                    item.savedFilePath = path
                }
            }
            return
        }

        if line.hasPrefix("[Merger]") || line.hasPrefix("[ExtractAudio]") || line.hasPrefix("[EmbedSubtitle]") || line.hasPrefix("[Metadata]") {
            DispatchQueue.main.async {
                item.progress = 0.99
                item.status = .processing
            }
        }
    }

    private func runProcess(
        executable: String,
        arguments: [String],
        attachTo item: DownloadItem,
        onLine: @escaping (String) -> Void,
        onExit: @escaping (Int32, String) -> Void
    ) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments

        var env = ProcessInfo.processInfo.environment
        env["PATH"] = toolSearchPaths.joined(separator: ":") + ":" + (env["PATH"] ?? "")
        env["PYTHONIOENCODING"] = "utf-8"
        env["LANG"] = "en_US.UTF-8"
        proc.environment = env

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        let lock = NSLock()
        var outBuffer = ""
        var errBuffer = ""
        var lastErrorLine = ""

        outPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            var completeLines: [String] = []
            lock.lock()
            outBuffer += chunk.replacingOccurrences(of: "\r", with: "\n")
            while let range = outBuffer.range(of: "\n") {
                let line = String(outBuffer[..<range.lowerBound])
                outBuffer.removeSubrange(..<range.upperBound)
                completeLines.append(line)
            }
            lock.unlock()
            for line in completeLines {
                onLine(line)
            }
        }

        errPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            lock.lock()
            errBuffer += chunk.replacingOccurrences(of: "\r", with: "\n")
            while let range = errBuffer.range(of: "\n") {
                let line = String(errBuffer[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                errBuffer.removeSubrange(..<range.upperBound)
                if !line.isEmpty {
                    lastErrorLine = line
                }
            }
            lock.unlock()
        }

        proc.terminationHandler = { finishedProc in
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil

            let remOut = outPipe.fileHandleForReading.readDataToEndOfFile()
            let remErr = errPipe.fileHandleForReading.readDataToEndOfFile()

            lock.lock()
            if let s = String(data: remOut, encoding: .utf8) { outBuffer += s }
            let trailingOut = outBuffer.components(separatedBy: .newlines)
            outBuffer = ""

            if let s = String(data: remErr, encoding: .utf8) { errBuffer += s }
            for line in errBuffer.components(separatedBy: .newlines) {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { lastErrorLine = trimmed }
            }
            let finalErr = lastErrorLine
            lock.unlock()

            for line in trailingOut where !line.isEmpty {
                onLine(line)
            }

            DispatchQueue.main.async {
                item.process = nil
            }
            onExit(finishedProc.terminationStatus, finalErr)
        }

        item.process = proc
        do {
            try proc.run()
        } catch {
            item.process = nil
            onExit(-1, error.localizedDescription)
        }
    }

    func cancel(_ item: DownloadItem) {
        item.status = .cancelled
        if let proc = item.process, proc.isRunning {
            proc.terminate()
        }
        item.process = nil
    }

    func remove(_ item: DownloadItem) {
        cancel(item)
        items.removeAll { $0.id == item.id }
    }

    func clearFinished() {
        items.removeAll { !$0.status.isActive }
    }

    func revealInFinder(_ item: DownloadItem) {
        if let path = item.savedFilePath, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            openOutputFolder()
        }
    }

    func openFile(_ item: DownloadItem) {
        if let path = item.savedFilePath, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.open(URL(fileURLWithPath: path))
        } else {
            revealInFinder(item)
        }
    }

    func terminateAllProcesses() {
        for item in items {
            if let proc = item.process, proc.isRunning {
                proc.terminate()
            }
        }
    }
}

// MARK: - SwiftUI Views

struct MainView: View {
    @ObservedObject var manager: DownloadManager

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            settingsStrip
            Divider()

            if let banner = manager.bannerMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(banner)
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.14))
                Divider()
            }

            queueContent
            Divider()
            footerBar
        }
        .frame(minWidth: 720, minHeight: 500)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // Top Paste Bar
    private var headerBar: some View {
        HStack(spacing: 10) {
            Button(action: { manager.pasteAndHandle() }) {
                HStack(spacing: 7) {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text(manager.smartMode ? "貼上連結即下載" : "貼上並解析")
                        .font(.system(size: 13.5, weight: .bold))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    LinearGradient(
                        colors: [Color(red: 0.14, green: 0.72, blue: 0.42), Color(red: 0.08, green: 0.56, blue: 0.34)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("自動讀取剪貼簿網址並開始（或貼入下方網址欄）")

            HStack(spacing: 6) {
                Image(systemName: "link")
                    .foregroundColor(.secondary)
                    .font(.system(size: 12))
                TextField("或者喺度貼上 YouTube / Bilibili / X / Vimeo 影片網址，按 Enter…", text: $manager.urlInput)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .onSubmit {
                        manager.submitTypedURL()
                    }
                if !manager.urlInput.isEmpty {
                    Button(action: { manager.urlInput = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(NSColor.controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.primary.opacity(0.10), lineWidth: 1)
            )

            Toggle(isOn: $manager.smartMode) {
                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill")
                        .foregroundColor(manager.smartMode ? .yellow : .secondary)
                        .font(.system(size: 11))
                    Text("智能直下")
                        .font(.system(size: 12, weight: .semibold))
                }
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .help("開啟後一撳「貼上連結」即刻用設定好嘅畫質下載；關閉則先預覽標題同畫質")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // Preset Controls Strip
    private var settingsStrip: some View {
        HStack(spacing: 12) {
            Picker("格式", selection: $manager.mode) {
                ForEach(DownloadMode.allCases) { m in
                    Text(m.label).tag(m)
                }
            }
            .labelsHidden()
            .frame(width: 215)
            .controlSize(.small)

            if !manager.mode.isAudioOnly {
                Picker("畫質", selection: $manager.quality) {
                    ForEach(VideoQuality.allCases) { q in
                        Text(q.label).tag(q)
                    }
                }
                .labelsHidden()
                .frame(width: 165)
                .controlSize(.small)
            }

            Picker("登入", selection: $manager.cookieBrowser) {
                ForEach(CookieBrowser.allCases) { c in
                    Text(c.label).tag(c)
                }
            }
            .labelsHidden()
            .frame(width: 145)
            .controlSize(.small)
            .help("如需下載年齡限制或會員影片，可直接借用瀏覽器 Cookie，無需內置肥大瀏覽器")

            Toggle("字幕", isOn: $manager.embedSubs)
                .controlSize(.small)
                .font(.system(size: 12))
                .disabled(manager.mode.isAudioOnly)

            Toggle("播放清單", isOn: $manager.allowPlaylist)
                .controlSize(.small)
                .font(.system(size: 12))

            Toggle("16x 加速", isOn: $manager.useAria2)
                .controlSize(.small)
                .font(.system(size: 12))
                .help("使用 aria2c 16 線程下載直連影片（YouTube 預設已用 8 線程分段加速）")

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(Color(NSColor.underPageBackgroundColor).opacity(0.45))
    }

    // Queue Area
    private var queueContent: some View {
        Group {
            if manager.items.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 42, weight: .light))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.green, Color.mint],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Text("複製任何影片網址，再撳左上角「貼上連結即下載」")
                        .font(.system(size: 15, weight: .semibold))
                    Text("支援 YouTube 4K/8K、Bilibili、X (Twitter)、Vimeo、IG 等 1,000+ 網站 · 無廣告 · 無每日上限")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(manager.items) { item in
                            DownloadRowView(item: item, manager: manager)
                        }
                    }
                    .padding(14)
                }
            }
        }
    }

    // Footer Status & Save Path
    private var footerBar: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(manager.engineReady ? Color.green : Color.red)
                .frame(width: 7, height: 7)
            Text(manager.engineStatusText)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .lineLimit(1)

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "folder.fill")
                    .foregroundColor(.accentColor)
                    .font(.system(size: 11))
                Text((manager.outputDir as NSString).abbreviatingWithTildeInPath)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 210, alignment: .trailing)

                Button("更改…") {
                    manager.chooseOutputFolder()
                }
                .controlSize(.mini)

                Button("打開") {
                    manager.openOutputFolder()
                }
                .controlSize(.mini)
            }

            if !manager.items.isEmpty {
                Divider()
                    .frame(height: 14)
                Button("清除已完成") {
                    manager.clearFinished()
                }
                .controlSize(.mini)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

struct DownloadRowView: View {
    @ObservedObject var item: DownloadItem
    @ObservedObject var manager: DownloadManager

    var body: some View {
        HStack(spacing: 12) {
            thumbnailBox

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)

                    Spacer()

                    badgeView(text: item.mode.shortBadge, color: .blue)
                    if !item.resolutionBadge.isEmpty {
                        badgeView(text: item.resolutionBadge, color: .green)
                    }
                }

                HStack(spacing: 8) {
                    if !item.uploader.isEmpty {
                        Text(item.uploader)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    if !item.durationText.isEmpty {
                        Text("· \(item.durationText)")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    if !item.totalSizeText.isEmpty {
                        Text("· \(item.totalSizeText)")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                }

                if item.status == .downloading || item.status == .processing || item.status == .fetching {
                    ProgressView(value: item.status == .fetching ? nil : item.progress)
                        .progressViewStyle(.linear)
                        .tint(item.status == .processing ? .orange : .green)
                }

                HStack(spacing: 8) {
                    Text(statusColorText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(statusColor)
                        .lineLimit(1)

                    Spacer()

                    if item.status == .downloading {
                        Text("\(Int(item.progress * 100))%")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                        if !item.speedText.isEmpty {
                            Text(item.speedText)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                        if !item.etaText.isEmpty {
                            Text("剩餘 \(item.etaText)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }

            actionButtons
        }
        .padding(11)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var thumbnailBox: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.black.opacity(0.22))

            if let url = item.thumbnailURL {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    default:
                        Image(systemName: item.mode.isAudioOnly ? "music.note" : "film")
                            .foregroundColor(.secondary)
                    }
                }
            } else {
                Image(systemName: item.mode.isAudioOnly ? "music.note" : "play.rectangle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: 96, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func badgeView(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.16))
            .foregroundColor(color)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    private var statusColorText: String {
        item.status.statusText
    }

    private var statusColor: Color {
        switch item.status {
        case .completed:   return .green
        case .failed:      return .red
        case .cancelled:   return .secondary
        case .processing:  return .orange
        case .readyToDownload: return .blue
        default:           return .primary.opacity(0.75)
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: 6) {
            switch item.status {
            case .readyToDownload:
                Button("開始下載") {
                    manager.startDownload(item)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .controlSize(.small)

                Button(action: { manager.remove(item) }) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)

            case .fetching, .downloading, .processing:
                Button(action: { manager.cancel(item) }) {
                    Image(systemName: "stop.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("取消下載")

            case .completed:
                Button("播放") {
                    manager.openFile(item)
                }
                .controlSize(.small)

                Button(action: { manager.revealInFinder(item) }) {
                    Image(systemName: "magnifyingglass.circle.fill")
                        .font(.system(size: 17))
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                .help("喺 Finder 顯示檔案")

                Button(action: { manager.remove(item) }) {
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 15))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("從清單移除")

            case .cancelled, .failed:
                Button("重試") {
                    manager.startDownload(item)
                }
                .controlSize(.small)

                Button(action: { manager.remove(item) }) {
                    Image(systemName: "trash")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - AppDelegate & Native Menu Setup

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let manager = DownloadManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()

        let contentView = MainView(manager: manager)
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 820, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "4K Lite — 極輕量影片下載器"
        window.subtitle = "原生 SwiftUI · 無上限"
        window.contentView = NSHostingView(rootView: contentView)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        manager.terminateAllProcesses()
    }

    @objc private func handlePasteLinkShortcut() {
        manager.pasteAndHandle()
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App Menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "關於 4K Lite", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隱藏 4K Lite", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "結束 4K Lite", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        // File / Quick Download Menu
        let fileMenuItem = NSMenuItem()
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "檔案")
        let pasteDownloadItem = NSMenuItem(title: "貼上連結即下載", action: #selector(handlePasteLinkShortcut), keyEquivalent: "d")
        pasteDownloadItem.target = self
        fileMenu.addItem(pasteDownloadItem)
        fileMenu.addItem(withTitle: "關閉視窗", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileMenuItem.submenu = fileMenu

        // Edit Menu (enables Cmd+C / Cmd+V / Cmd+A in TextField)
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "編輯")
        editMenu.addItem(withTitle: "還原", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪下", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷貝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "貼上", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全選", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
