import Foundation
import GRDB

class ClipboardStore {
    private let dbPool: DatabasePool
    let contentStorage: ContentStorage

    static let applicationSupportURL: URL = {
        let fileManager = FileManager.default
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let cliphoardDir = appSupport.appendingPathComponent("Cliphoard", isDirectory: true)

        if !fileManager.fileExists(atPath: cliphoardDir.path) {
            try? fileManager.createDirectory(at: cliphoardDir, withIntermediateDirectories: true)
        }

        return cliphoardDir
    }()

    init() throws {
        let dbURL = Self.applicationSupportURL.appendingPathComponent("cliphoard.db")
        dbPool = try DatabasePool(path: dbURL.path)
        contentStorage = ContentStorage()

        try migrator.migrate(dbPool)
        cleanupOrphanedFiles()
    }

    private func cleanupOrphanedFiles() {
        do {
            let referencedPaths = try dbPool.read { db -> Set<String> in
                let paths = try String.fetchAll(db, sql: "SELECT filePath FROM clipboard_items WHERE filePath IS NOT NULL")
                return Set(paths)
            }

            let itemsDir = Self.applicationSupportURL.appendingPathComponent("items", isDirectory: true)
            guard FileManager.default.fileExists(atPath: itemsDir.path) else { return }

            let dirsToScan = [
                itemsDir,
                itemsDir.appendingPathComponent("images", isDirectory: true),
                itemsDir.appendingPathComponent("files", isDirectory: true)
            ]

            var orphanCount = 0
            for dir in dirsToScan {
                guard FileManager.default.fileExists(atPath: dir.path) else { continue }
                let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
                for file in files {
                    // Skip subdirectories
                    var isDir: ObjCBool = false
                    FileManager.default.fileExists(atPath: file.path, isDirectory: &isDir)
                    if isDir.boolValue { continue }

                    if !referencedPaths.contains(file.path) {
                        try? FileManager.default.removeItem(at: file)
                        orphanCount += 1
                    }
                }
            }
            if orphanCount > 0 {
                print("Cleaned up \(orphanCount) orphaned files")
            }
        } catch {
            print("Failed to cleanup orphaned files: \(error)")
        }
    }

    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1") { db in
            try db.create(table: "clipboard_items") { t in
                t.column("id", .text).primaryKey()
                t.column("type", .text).notNull()
                t.column("textContent", .text)
                t.column("filePath", .text)
                t.column("originalFileName", .text)
                t.column("fileSize", .integer).notNull().defaults(to: 0)
                t.column("imageWidth", .integer)
                t.column("imageHeight", .integer)
                t.column("createdAt", .datetime).notNull()
                t.column("sourceApp", .text)
                t.column("contentHash", .text)
            }

            try db.create(
                virtualTable: "clipboard_items_fts",
                using: FTS5()
            ) { t in
                t.content = "clipboard_items"
                t.column("textContent")
            }
        }

        migrator.registerMigration("v2_fts_triggers") { db in
            try db.execute(sql: """
                CREATE TRIGGER IF NOT EXISTS clipboard_items_ai AFTER INSERT ON clipboard_items BEGIN
                    INSERT INTO clipboard_items_fts(rowid, textContent)
                    VALUES (NEW.rowid, NEW.textContent);
                END
            """)
            try db.execute(sql: """
                CREATE TRIGGER IF NOT EXISTS clipboard_items_ad AFTER DELETE ON clipboard_items BEGIN
                    INSERT INTO clipboard_items_fts(clipboard_items_fts, rowid, textContent)
                    VALUES ('delete', OLD.rowid, OLD.textContent);
                END
            """)
            try db.execute(sql: """
                CREATE TRIGGER IF NOT EXISTS clipboard_items_au AFTER UPDATE ON clipboard_items BEGIN
                    INSERT INTO clipboard_items_fts(clipboard_items_fts, rowid, textContent)
                    VALUES ('delete', OLD.rowid, OLD.textContent);
                    INSERT INTO clipboard_items_fts(rowid, textContent)
                    VALUES (NEW.rowid, NEW.textContent);
                END
            """)
        }

        migrator.registerMigration("v3_indexes") { db in
            try db.execute(sql: "CREATE INDEX IF NOT EXISTS idx_clipboard_items_createdAt ON clipboard_items(createdAt)")
            try db.execute(sql: "CREATE INDEX IF NOT EXISTS idx_clipboard_items_contentHash ON clipboard_items(contentHash)")
        }

        migrator.registerMigration("v4_wasCleaned") { db in
            try db.alter(table: "clipboard_items") { t in
                t.add(column: "wasCleaned", .boolean).notNull().defaults(to: false)
            }
        }

        return migrator
    }

    func insert(_ item: ClipboardItem) throws {
        try dbPool.write { db in
            try item.insert(db)
        }
    }

    func fetchAll(limit: Int = 100, offset: Int = 0) throws -> [ClipboardItem] {
        try dbPool.read { db in
            try ClipboardItem
                .order(ClipboardItem.Columns.createdAt.desc)
                .limit(limit, offset: offset)
                .fetchAll(db)
        }
    }

    func search(query: String, limit maxRows: Int = 100, offset skipRows: Int = 0) throws -> [ClipboardItem] {
        guard !query.isEmpty else {
            return try fetchAll(limit: maxRows, offset: skipRows)
        }

        let queryLower = query.lowercased()

        let searchTerms = query
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .filter { term in
                term.contains(where: { $0.isLetter || $0.isNumber })
            }
            .map { term -> String in
                let escaped = term.replacingOccurrences(of: "\"", with: "\"\"")
                return "\"" + escaped + "\"*"
            }
            .joined(separator: " ")

        var likePattern = "%"
        likePattern.append(queryLower)
        likePattern.append("%")

        return try dbPool.read { db in
            if searchTerms.isEmpty {
                let sqlQuery = """
                    SELECT * FROM clipboard_items
                    WHERE textContent LIKE ? OR type LIKE ? OR originalFileName LIKE ?
                    ORDER BY createdAt DESC
                    LIMIT ? OFFSET ?
                """
                return try ClipboardItem.fetchAll(db, sql: sqlQuery, arguments: [likePattern, likePattern, likePattern, maxRows, skipRows])
            }

            let sqlQuery = """
                SELECT clipboard_items.*
                FROM clipboard_items
                WHERE clipboard_items.rowid IN (
                    SELECT rowid FROM clipboard_items_fts WHERE clipboard_items_fts MATCH ?
                )
                OR type LIKE ?
                OR originalFileName LIKE ?
                ORDER BY clipboard_items.createdAt DESC
                LIMIT ? OFFSET ?
            """
            return try ClipboardItem.fetchAll(db, sql: sqlQuery, arguments: [searchTerms, likePattern, likePattern, maxRows, skipRows])
        }
    }

    private func deleteItemAndFile(_ item: ClipboardItem, db: Database) throws {
        try item.delete(db)
        if let filePath = item.filePath {
            contentStorage.deleteFile(at: filePath)
        }
    }

    func delete(_ item: ClipboardItem) throws {
        try dbPool.write { db in
            try self.deleteItemAndFile(item, db: db)
        }
    }

    func deleteOldItems(keepCount: Int) throws {
        try dbPool.write { db in
            let itemsToDelete = try ClipboardItem
                .order(ClipboardItem.Columns.createdAt.desc)
                .limit(Int.max, offset: keepCount)
                .fetchAll(db)

            for item in itemsToDelete {
                try self.deleteItemAndFile(item, db: db)
            }
        }
    }

    func itemExists(withHash hash: String) throws -> Bool {
        try dbPool.read { db in
            try ClipboardItem
                .filter(ClipboardItem.Columns.contentHash == hash)
                .fetchCount(db) > 0
        }
    }

    func findItem(withHash hash: String) throws -> ClipboardItem? {
        try dbPool.read { db in
            try ClipboardItem
                .filter(ClipboardItem.Columns.contentHash == hash)
                .fetchOne(db)
        }
    }

    func moveToTop(_ item: ClipboardItem) throws {
        var updatedItem = item
        updatedItem.createdAt = Date()
        try dbPool.write { db in
            try updatedItem.update(db)
        }
    }

    func totalStorageBytes() throws -> Int64 {
        try dbPool.read { db in
            try Int64.fetchOne(db, sql: "SELECT COALESCE(SUM(fileSize), 0) FROM clipboard_items") ?? 0
        }
    }

    func itemCount() throws -> Int {
        try dbPool.read { db in
            try ClipboardItem.fetchCount(db)
        }
    }

    func countByType() throws -> [ClipboardType: Int] {
        try dbPool.read { db in
            var counts: [ClipboardType: Int] = [:]
            let rows = try Row.fetchAll(db, sql: "SELECT type, COUNT(*) as count FROM clipboard_items GROUP BY type")
            for row in rows {
                if let typeStr: String = row["type"], let type = ClipboardType(rawValue: typeStr) {
                    counts[type] = row["count"]
                }
            }
            return counts
        }
    }

    func sizeByType() throws -> [ClipboardType: Int64] {
        try dbPool.read { db in
            var sizes: [ClipboardType: Int64] = [:]
            let rows = try Row.fetchAll(db, sql: "SELECT type, COALESCE(SUM(fileSize), 0) as totalSize FROM clipboard_items GROUP BY type")
            for row in rows {
                if let typeStr: String = row["type"], let type = ClipboardType(rawValue: typeStr) {
                    sizes[type] = row["totalSize"]
                }
            }
            return sizes
        }
    }

    func deleteItems(olderThan date: Date, ofTypes types: Set<ClipboardType>? = nil) throws -> Int {
        try dbPool.write { db in
            var query = ClipboardItem.filter(ClipboardItem.Columns.createdAt < date)
            if let types = types, !types.isEmpty {
                let typeStrings = types.map { $0.rawValue }
                query = query.filter(typeStrings.contains(ClipboardItem.Columns.type))
            }

            let itemsToDelete = try query.fetchAll(db)

            for item in itemsToDelete {
                try self.deleteItemAndFile(item, db: db)
            }

            return itemsToDelete.count
        }
    }

    func fetchItems(olderThan date: Date, ofTypes types: Set<ClipboardType>) throws -> [ClipboardItem] {
        try dbPool.read { db in
            let typeStrings = types.map { $0.rawValue }
            return try ClipboardItem
                .filter(ClipboardItem.Columns.createdAt < date)
                .filter(typeStrings.contains(ClipboardItem.Columns.type))
                .order(ClipboardItem.Columns.createdAt.desc)
                .fetchAll(db)
        }
    }

    func deleteItems(ids: [UUID]) throws -> Int {
        try dbPool.write { db in
            let idStrings = ids.map { $0.uuidString }
            let itemsToDelete = try ClipboardItem
                .filter(idStrings.contains(ClipboardItem.Columns.id))
                .fetchAll(db)

            for item in itemsToDelete {
                try self.deleteItemAndFile(item, db: db)
            }
            return itemsToDelete.count
        }
    }

    func deleteItems(ofTypes types: Set<ClipboardType>) throws -> Int {
        try dbPool.write { db in
            let typeStrings = types.map { $0.rawValue }
            let itemsToDelete = try ClipboardItem
                .filter(typeStrings.contains(ClipboardItem.Columns.type))
                .fetchAll(db)

            for item in itemsToDelete {
                try self.deleteItemAndFile(item, db: db)
            }

            return itemsToDelete.count
        }
    }
}
