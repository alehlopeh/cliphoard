import SwiftUI
import AppKit
import Quartz

struct PreviewPanel: View {
    let item: ClipboardItem?
    var isShowMoreSelected: Bool = false
    var selectedCount: Int = 1

    var body: some View {
        Group {
            if selectedCount > 1 {
                multiSelectState
            } else if let item = item {
                previewContent(for: item)
            } else if isShowMoreSelected {
                showMoreState
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var multiSelectState: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.on.doc")
                .font(.system(size: 48))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))

            VStack(spacing: 4) {
                Text("\(selectedCount) items selected")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)

                Text("Press ⏎ to paste text items")
                    .font(.system(size: 12))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
            }
        }
    }

    @ViewBuilder
    private func previewContent(for item: ClipboardItem) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                switch item.type {
                case .text, .rtf:
                    if let text = item.textContent, CodeHighlighter.looksLikeCode(text) {
                        codePreview(text)
                    } else {
                        textPreview(item.textContent ?? "")
                    }
                case .image:
                    imagePreview(item.filePath)
                case .file:
                    filePreview(item)
                }
            }

            HStack(spacing: 6) {
                if item.wasCleaned {
                    cleanedBadge
                }
                neutralBadge(typeLabel(for: item))
                timeBadge(item.formattedDate)
            }
            .padding(10)
        }
    }

    private func timeBadge(_ text: String) -> some View {
        neutralBadge(text)
    }

    private func neutralBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(Color(nsColor: .windowBackgroundColor).opacity(0.85))
            )
    }

    private func typeLabel(for item: ClipboardItem) -> String {
        switch item.type {
        case .text:
            if let text = item.textContent, CodeHighlighter.looksLikeCode(text) {
                return "Code"
            }
            return "Text"
        case .rtf:
            return "RTF"
        case .image:
            return "Image"
        case .file:
            let ext: String
            if let name = item.originalFileName {
                ext = (name as NSString).pathExtension
            } else if let path = item.filePath {
                ext = (path as NSString).pathExtension
            } else {
                ext = ""
            }
            return ext.isEmpty ? "File" : ext.uppercased()
        }
    }

    private var cleanedBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles")
                .font(.system(size: 10, weight: .semibold))
            Text("Cleaned")
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundColor(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(Color.accentColor.opacity(0.85))
        )
        .help("Claude Code markers were stripped from this paste")
    }

    private func textPreview(_ text: String) -> some View {
        WrappingTextView(text: text)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func codePreview(_ text: String) -> some View {
        let highlighted = CodeHighlighter.highlight(text)
        let theme = CodeHighlighter.Theme.current
        return AttributedText(highlighted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: theme.background))
    }

    @ViewBuilder
    private func imagePreview(_ filePath: String?) -> some View {
        if let path = filePath, let nsImage = NSImage(contentsOfFile: path) {
            ZStack {
                Checkerboard()
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .shadow(color: Color.black.opacity(0.45), radius: 16, x: 0, y: 4)
                    .padding(16)
            }
        } else {
            Text("Unable to load image")
                .foregroundColor(.secondary)
        }
    }

    @ViewBuilder
    private func filePreview(_ item: ClipboardItem) -> some View {
        if let path = item.filePath, FileManager.default.fileExists(atPath: path) {
            ZStack(alignment: .topLeading) {
                QuickLookPreview(url: URL(fileURLWithPath: path))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                fileNamePill(item)
                    .padding(10)
            }
            .padding(16)
        } else {
            VStack(spacing: 16) {
                Image(systemName: "doc.fill")
                    .font(.system(size: 56))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))

                VStack(spacing: 4) {
                    Text(item.originalFileName ?? "Unknown file")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.primary)

                    Text(formatFileSize(item.fileSize))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func fileNamePill(_ item: ClipboardItem) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "doc")
                .font(.system(size: 10))
            Text(item.originalFileName ?? "Unknown file")
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .truncationMode(.middle)
            Text(formatFileSize(item.fileSize))
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .foregroundColor(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(Color(nsColor: .windowBackgroundColor).opacity(0.85))
        )
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 48))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))

            VStack(spacing: 4) {
                Text("No item selected")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)

                Text("Select an item from the list to preview")
                    .font(.system(size: 12))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
            }
        }
    }

    private var showMoreState: some View {
        VStack(spacing: 16) {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 48))
                .foregroundColor(Color(nsColor: .tertiaryLabelColor))

            VStack(spacing: 4) {
                Text("Show more results")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)

                Text("Press ⏎ to show more")
                    .font(.system(size: 12))
                    .foregroundColor(Color(nsColor: .tertiaryLabelColor))
            }
        }
    }

    private func formatFileSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

struct QuickLookPreview: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        if let preview = QLPreviewView(frame: .zero, style: .normal) {
            preview.autoresizingMask = [.width, .height]
            preview.shouldCloseWithWindow = false
            preview.previewItem = url as NSURL
            preview.frame = container.bounds
            container.addSubview(preview)
        }
        return container
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let preview = nsView.subviews.first(where: { $0 is QLPreviewView }) as? QLPreviewView else { return }
        if (preview.previewItem as? NSURL) != (url as NSURL) {
            preview.previewItem = url as NSURL
        }
    }
}

struct Checkerboard: View {
    @Environment(\.colorScheme) private var colorScheme
    var tile: CGFloat = 10

    var body: some View {
        Canvas { ctx, size in
            let cols = Int(ceil(size.width / tile))
            let rows = Int(ceil(size.height / tile))
            let (light, dark) = colors
            for r in 0..<rows {
                for c in 0..<cols {
                    let rect = CGRect(x: CGFloat(c) * tile, y: CGFloat(r) * tile, width: tile, height: tile)
                    let isDark = (r + c) % 2 == 0
                    ctx.fill(Path(rect), with: .color(isDark ? dark : light))
                }
            }
        }
    }

    private var colors: (Color, Color) {
        if colorScheme == .dark {
            return (Color(white: 0.28), Color(white: 0.22))
        } else {
            return (Color(white: 0.95), Color(white: 0.82))
        }
    }
}

struct WrappingTextView: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = true

        if let textView = scrollView.documentView as? NSTextView {
            textView.isEditable = false
            textView.drawsBackground = false
            textView.font = NSFont.systemFont(ofSize: 13)
            textView.textColor = NSColor.labelColor
            textView.textContainerInset = NSSize(width: 16, height: 16)
            textView.isHorizontallyResizable = false
            textView.isVerticallyResizable = true
            textView.autoresizingMask = [.width]
            textView.textContainer?.widthTracksTextView = true
            textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        }
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? NSTextView else { return }
        if textView.string != text {
            textView.string = text
        }
    }
}

struct AttributedText: NSViewRepresentable {
    let attributedString: NSAttributedString

    init(_ attributedString: NSAttributedString) {
        self.attributedString = attributedString
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasHorizontalScroller = true
        scrollView.hasVerticalScroller = true

        if let textView = scrollView.documentView as? NSTextView {
            textView.isEditable = false
            textView.drawsBackground = false
            textView.textContainerInset = NSSize(width: 16, height: 16)
            textView.isHorizontallyResizable = true
            textView.isVerticallyResizable = true
            textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            textView.autoresizingMask = []
            textView.textContainer?.widthTracksTextView = false
            textView.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        }
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? NSTextView else { return }
        textView.textStorage?.setAttributedString(attributedString)
    }
}
