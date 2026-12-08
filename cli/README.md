# cliphoard CLI

Query and operate on the Cliphoard clipboard history from the terminal.

Reads from the same SQLite database the GUI uses
(`~/Library/Application Support/Cliphoard/cliphoard.db`), so anything you've
copied is already available.

## Install

```bash
cd cli
swift build -c release
ln -sf "$(pwd)/.build/release/cliphoard" /usr/local/bin/cliphoard
```

## Commands

```
cliphoard                          # alias for `list`
cliphoard list [--limit N] [--tsv]
cliphoard search <query> [--limit N] [--tsv]
cliphoard get <index|uuid|prefix>
cliphoard copy <index|uuid|prefix>
```

`<index>` is `0` for the most recent item; references can also be a full
UUID or any unique UUID prefix.

### list

```
$ cliphoard list --limit 3
  0   text   Updated both files. The date inputs default to … [iTerm2]
  1   file   [file: coinbase-april.csv] [Finder]
  2   image  [image 859x513] [iTerm2]
```

`--tsv` outputs `id<TAB>type<TAB>sourceApp<TAB>createdAt<TAB>preview` —
designed for piping into `fzf`, `awk`, etc.

### search

FTS5-backed search over text/RTF content; same output format as `list`.

### get

Prints the content of a single item to stdout:

- `text` / `rtf` → raw text content
- `image` / `file` → on-disk path (so you can `open "$(cliphoard get 0)"`)

### copy

Re-copies an item to the system pasteboard (`NSPasteboard`). Works for
text, images, and files. The running Cliphoard GUI will see the new
pasteboard and bubble the item back to the top via its dedupe path —
that's expected.

## fzf one-liner

Interactive picker with live preview:

```bash
cliphoard list --tsv | \
  fzf -d $'\t' --with-nth=2.. --preview 'cliphoard get {1}' | \
  cut -f1 | xargs cliphoard copy
```

## Notes

- Model code (`ClipboardItem.swift`, `ClipboardStore.swift`,
  `ContentStorage.swift`) is **symlinked** from the main app target into
  `Sources/cliphoard/Shared/`. Edit one, both rebuild.
- SQLite WAL allows the CLI to read/write while the GUI is running.
  Tight write loops can briefly contend with the GUI's pasteboard
  poll, but ad-hoc use is fine.
