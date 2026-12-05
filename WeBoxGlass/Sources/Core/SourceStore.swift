import Foundation
import SwiftUI

@MainActor
final class SourceStore: ObservableObject {
    static let shared = SourceStore()

    @Published var customScripts: [InstalledScriptSource] = []
    @Published var streamHistory: [StreamHistoryEntry] = []

    private let customScriptsKey = "webox_custom_scripts_v1"
    private let historyKey = "webox_stream_history_v1"

    private init() {
        load()
    }

    var builtInAudioSources: [InstalledScriptSource] {
        [
            InstalledScriptSource(
                id: "dev.webox.builtin.podcasts",
                name: "播客",
                category: "podcast",
                version: "1.1.3",
                fileName: "podcasts.webox.js",
                isBuiltIn: true,
                isEnabled: true
            ),
            InstalledScriptSource(
                id: "dev.webox.builtin.radio",
                name: "电台",
                category: "radio",
                version: "1.1.3",
                fileName: "radio.webox.js",
                isBuiltIn: true,
                isEnabled: true
            )
        ]
    }

    func importScript(from fileURL: URL) throws {
        let accessed = fileURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { fileURL.stopAccessingSecurityScopedResource() }
        }

        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let scriptsDir = docs.appendingPathComponent("Scripts", isDirectory: true)
        try FileManager.default.createDirectory(at: scriptsDir, withIntermediateDirectories: true)

        let fileName = fileURL.lastPathComponent
        let dest = scriptsDir.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: fileURL, to: dest)

        let displayName = fileName
            .replacingOccurrences(of: ".webox.js", with: "")
            .replacingOccurrences(of: ".js", with: "")

        let entry = InstalledScriptSource(
            id: "custom.\(fileName)",
            name: displayName,
            category: "video",
            version: "1.0",
            fileName: fileName,
            isBuiltIn: false,
            isEnabled: true
        )

        customScripts.removeAll { $0.fileName == fileName }
        customScripts.insert(entry, at: 0)
        save()
        HapticManager.shared.trigger(.success)
    }

    func removeScript(_ script: InstalledScriptSource) {
        HapticManager.shared.trigger(.warning)
        customScripts.removeAll { $0.id == script.id }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        if let dest = docs?.appendingPathComponent("Scripts").appendingPathComponent(script.fileName) {
            try? FileManager.default.removeItem(at: dest)
        }
        save()
    }

    func recordStream(title: String, urlString: String, isVideo: Bool) {
        let entry = StreamHistoryEntry(
            id: UUID(),
            title: title.isEmpty ? urlString : title,
            urlString: urlString,
            isVideo: isVideo,
            date: Date()
        )
        streamHistory.removeAll { $0.urlString == urlString }
        streamHistory.insert(entry, at: 0)
        if streamHistory.count > 30 {
            streamHistory = Array(streamHistory.prefix(30))
        }
        save()
    }

    func clearHistory() {
        HapticManager.shared.trigger(.light)
        streamHistory.removeAll()
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(customScripts) {
            UserDefaults.standard.set(data, forKey: customScriptsKey)
        }
        if let hData = try? JSONEncoder().encode(streamHistory) {
            UserDefaults.standard.set(hData, forKey: historyKey)
        }
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: customScriptsKey),
           let decoded = try? JSONDecoder().decode([InstalledScriptSource].self, from: data) {
            customScripts = decoded
        }
        if let hData = UserDefaults.standard.data(forKey: historyKey),
           let decoded = try? JSONDecoder().decode([StreamHistoryEntry].self, from: hData) {
            streamHistory = decoded
        }
    }
}
