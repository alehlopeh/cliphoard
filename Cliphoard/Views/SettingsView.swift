import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers

struct SettingsView: View {
    let store: ClipboardStore?

    @AppStorage("maxFileSize") private var maxFileSize: Int = 100
    @State private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled

    @State private var totalSize: Int64 = 0
    @State private var itemCount: Int = 0
    @State private var countsByType: [ClipboardType: Int] = [:]
    @State private var sizesByType: [ClipboardType: Int64] = [:]

    @State private var pruneAge: PruneAge = .thirtyDays
    @State private var pruneText: Bool = false
    @State private var pruneImages: Bool = false
    @State private var pruneFiles: Bool = false

    @State private var isExporting: Bool = false
    @State private var exportMessage: String?

    enum PruneAge: String, CaseIterable {
        case sevenDays = "7 days"
        case thirtyDays = "30 days"
        case ninetyDays = "90 days"
        case oneYear = "1 year"

        private var days: Int {
            switch self {
            case .sevenDays: return 7
            case .thirtyDays: return 30
            case .ninetyDays: return 90
            case .oneYear: return 365
            }
        }

        var date: Date {
            Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Storage")
                .font(.headline)

            HStack {
                Text("Max file size:")
                Spacer()
                Stepper("\(maxFileSize) MB", value: $maxFileSize, in: 1...500)
                    .fixedSize()
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Total size:")
                        Spacer()
                        Text(formatBytes(totalSize))
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Items:")
                        Spacer()
                        Text("\(itemCount)")
                            .foregroundColor(.secondary)
                    }
                    if !countsByType.isEmpty {
                        Divider()
                        ForEach([ClipboardType.text, .image, .file, .rtf], id: \.self) { type in
                            if let count = countsByType[type], count > 0 {
                                HStack {
                                    Text(type.rawValue.capitalized)
                                    Spacer()
                                    Text("\(count) items")
                                        .foregroundColor(.secondary)
                                    Text(formatBytes(sizesByType[type] ?? 0))
                                        .foregroundColor(.secondary)
                                        .frame(width: 70, alignment: .trailing)
                                }
                            }
                        }
                    }
                    Divider()
                    HStack {
                        Text("Location:")
                        Spacer()
                        Button(action: {
                            NSWorkspace.shared.open(ClipboardStore.applicationSupportURL)
                        }) {
                            Text("Open in Finder")
                                .font(.system(size: 12))
                        }
                    }
                }
                .padding(8)
            }

            Divider()

            Text("Prune History")
                .font(.headline)

            HStack {
                Text("Older than:")
                Spacer()
                Picker("", selection: $pruneAge) {
                    ForEach(PruneAge.allCases, id: \.self) { age in
                        Text(age.rawValue).tag(age)
                    }
                }
                .fixedSize()
            }

            HStack(spacing: 16) {
                Toggle("Text", isOn: $pruneText)
                Toggle("Images", isOn: $pruneImages)
                Toggle("Files", isOn: $pruneFiles)
            }

            Button("Prune Now") {
                pruneItems()
            }
            .disabled(!pruneText && !pruneImages && !pruneFiles)

            HStack {
                Button("Export & Prune Files/Images…") {
                    exportAndPruneFilesAndImages()
                }
                .disabled(isExporting)
                if let msg = exportMessage {
                    Text(msg)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Divider()

            Text("General")
                .font(.headline)

            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { oldValue, newValue in
                    do {
                        if newValue {
                            try SMAppService.mainApp.register()
                        } else {
                            try SMAppService.mainApp.unregister()
                        }
                    } catch {
                        print("Failed to update login item: \(error)")
                        launchAtLogin = oldValue
                    }
                }
        }
        .padding(20)
        .frame(width: 340)
        .onAppear {
            refreshStats()
        }
    }

    private func refreshStats() {
        guard let store = store else { return }
        do {
            totalSize = try store.totalStorageBytes()
            itemCount = try store.itemCount()
            countsByType = try store.countByType()
            sizesByType = try store.sizeByType()
        } catch {
            print("Failed to load stats: \(error)")
        }
    }

    private func pruneItems() {
        guard let store = store else { return }
        var types: Set<ClipboardType> = []
        if pruneText { types.insert(.text); types.insert(.rtf) }
        if pruneImages { types.insert(.image) }
        if pruneFiles { types.insert(.file) }

        do {
            let deleted = try store.deleteItems(olderThan: pruneAge.date, ofTypes: types)
            print("Pruned \(deleted) items")
            refreshStats()
        } catch {
            print("Failed to prune: \(error)")
        }
    }

    private func exportAndPruneFilesAndImages() {
        guard let store = store else { return }
        let cutoff = pruneAge.date

        let candidates: [ClipboardItem]
        do {
            candidates = try store.fetchItems(olderThan: cutoff, ofTypes: [.file, .image])
        } catch {
            exportMessage = "Failed to query: \(error.localizedDescription)"
            return
        }

        let exportable = candidates.filter { $0.filePath != nil }
        guard !exportable.isEmpty else {
            exportMessage = "No files/images older than \(pruneAge.rawValue)"
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = defaultZipName()
        panel.canCreateDirectories = true
        panel.title = "Export to Zip"
        guard panel.runModal() == .OK, let dest = panel.url else { return }

        isExporting = true
        exportMessage = "Exporting \(exportable.count)…"

        let items = exportable.compactMap { item -> ArchiveExporter.ExportItem? in
            guard let path = item.filePath else { return nil }
            return ArchiveExporter.ExportItem(
                id: item.id,
                type: item.type,
                filePath: path,
                originalFileName: item.originalFileName,
                createdAt: item.createdAt,
                sourceApp: item.sourceApp
            )
        }

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try ArchiveExporter.export(items, to: dest)
                let deleted = try store.deleteItems(ids: items.map { $0.id })
                DispatchQueue.main.async {
                    isExporting = false
                    exportMessage = "Exported \(items.count), pruned \(deleted)"
                    refreshStats()
                }
            } catch {
                DispatchQueue.main.async {
                    isExporting = false
                    exportMessage = "Failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func defaultZipName() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return "cliphoard-export-\(f.string(from: Date())).zip"
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
