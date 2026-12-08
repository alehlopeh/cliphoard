# Cliphoard

A macOS menu bar clipboard history manager.

## Features

- **Clipboard History**: Automatically captures text, images, and files
- **Global Hotkey**: `Cmd+Shift+V` to show/hide the clipboard panel
- **Full-Text Search**: FTS5-powered search across all text content
- **Source App Tracking**: See which app each item was copied from
- **Deduplication**: Identical content is detected via SHA256 hash and not stored twice
- **Multi-Select**: Select multiple text items and paste them combined
- **Preview Panel**: View full content before pasting

## Keyboard Shortcuts

| Shortcut | Action |
|----------|--------|
| `Cmd+Shift+V` | Show/hide clipboard panel |
| `↑` / `↓` | Navigate items |
| `Shift+↑` / `Shift+↓` | Extend selection |
| `Return` | Paste selected item(s) |
| `Cmd+1` through `Cmd+9` | Quick paste item by position |
| `Cmd+Delete` | Delete selected item |
| `Escape` | Dismiss panel |

## Settings

Access via the menu bar icon > Preferences:

- **Max file size**: Limit for stored files (default 100 MB)
- **Launch at login**: Start Cliphoard when you log in
- **Prune history**: Manually delete items older than 7/30/90/365 days by type

## Permissions

Cliphoard requires **Accessibility** permission to:
- Register the global hotkey
- Simulate paste (Cmd+V) after selecting an item

Grant access in System Settings > Privacy & Security > Accessibility.

## Data Storage

- Database: `~/Library/Application Support/Cliphoard/cliphoard.db`
- Files/Images: `~/Library/Application Support/Cliphoard/items/`

## Building

### Debug Build

```bash
xcodebuild -project Cliphoard.xcodeproj -scheme Cliphoard -configuration Debug build
```

Or open `Cliphoard.xcodeproj` in Xcode and press `Cmd+R`.

### Release Build

```bash
xcodebuild -project Cliphoard.xcodeproj -scheme Cliphoard -configuration Release clean build
```

The app will be at `~/Library/Developer/Xcode/DerivedData/Cliphoard-*/Build/Products/Release/Cliphoard.app`.

### Create DMG

After a release build:

```bash
hdiutil create -volname "Cliphoard" \
  -srcfolder ~/Library/Developer/Xcode/DerivedData/Cliphoard-*/Build/Products/Release/Cliphoard.app \
  -ov -format UDZO Cliphoard.dmg
```
