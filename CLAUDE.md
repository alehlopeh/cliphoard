# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build Commands

```bash
# Build from command line
xcodebuild -project Cliphoard.xcodeproj -scheme Cliphoard -configuration Debug build

# Build release
xcodebuild -project Cliphoard.xcodeproj -scheme Cliphoard -configuration Release build

# Clean build
xcodebuild -project Cliphoard.xcodeproj -scheme Cliphoard clean build
```

Or open `Cliphoard.xcodeproj` in Xcode and use Cmd+B to build, Cmd+R to run.

## Architecture

Cliphoard is a macOS menu bar clipboard history manager. It runs as an `LSUIElement` (no dock icon) and uses a global hotkey (Cmd+Shift+V) to show a floating panel.

### Project Structure

```
Cliphoard/
├── CliphoardApp.swift      # App entry point, AppDelegate, menu bar setup
├── Models/
│   ├── ClipboardItem.swift # Data model (text, image, file types; rtf stored as text)
│   └── ClipboardStore.swift # SQLite/GRDB persistence, FTS5 search
├── ViewModels/
│   └── ClipboardViewModel.swift # UI state for clipboard window
├── Views/
│   ├── ClipboardWindow.swift     # NSPanel window controller
│   ├── ClipboardWindowView.swift # Main SwiftUI view
│   ├── ClipboardList.swift       # List of clipboard items
│   ├── ClipboardRow.swift        # Individual item row
│   ├── PreviewPanel.swift        # Content preview pane
│   ├── SearchBar.swift           # Search input
│   └── SettingsView.swift        # Preferences window
└── Services/
    ├── ClipboardMonitor.swift # Polls NSPasteboard for changes
    ├── ContentStorage.swift   # File storage for images/files
    └── HotkeyManager.swift    # Carbon API global hotkey
```

### Core Flow

1. **AppDelegate** initializes all services on launch and manages the status bar menu
2. **ClipboardMonitor** polls `NSPasteboard.general` every 0.5s, detects changes via `changeCount`
3. Content is deduplicated via SHA256 hash before storage
4. **ClipboardStore** persists items to SQLite via GRDB with FTS5 for text search (trigger-based sync)
5. Binary content (images, files) stored on disk in `~/Library/Application Support/Cliphoard/items/`
6. Orphaned files are cleaned up on launch

### Key Implementation Details

**Database**: GRDB with `DatabasePool`. FTS5 index synchronized via SQLite triggers (v2 migration). Indexes on `createdAt` and `contentHash` (v3 migration). Schema in `ClipboardStore.migrator`.

**Hotkey**: Carbon API (`RegisterEventHotKey`). Requires Accessibility permission; prompts via `AXIsProcessTrustedWithOptions`, retries up to 15 times. Hardcoded to Cmd+Shift+V (keycode 9).

**Window**: `NSPanel` with `nonactivatingPanel` style preserves focus context. ViewModel recreated on each show. Search debounced at 150ms via Combine.

**Paste mechanism**:
1. Hide window, restore previous app focus
2. Write content to `NSPasteboard.general`
3. Simulate Cmd+V via `CGEvent` after 200ms delay

**File hashing**: Large files use streaming SHA256 (64KB chunks) to avoid memory pressure.

### Dependencies

- **GRDB.swift** (6.x): SQLite wrapper with FTS5 support

### Permissions Required

- Accessibility (for global hotkey and simulated paste)
- App sandbox disabled (`com.apple.security.app-sandbox: false`)

### Data Storage

- Database: `~/Library/Application Support/Cliphoard/cliphoard.db`
- Files: `~/Library/Application Support/Cliphoard/items/`
