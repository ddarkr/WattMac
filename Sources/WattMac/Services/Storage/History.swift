import Foundation
import SQLite3

actor History {
    private let database: HistoryDatabase
    private var expectedNext: Date?
    private var lastDate: Date?
    private var lastPrune: (date: Date, days: Int)?
    private var calendarWindow: HistoryWindow?
    private var recentWindow: HistoryWindow?

    init(url: URL? = nil) throws {
        let files = FileManager.default
        let path =
            try url
                ?? files.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appending(path: "PowerMonitor/history.sqlite")
        try files.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        database = try HistoryDatabase(url: path)
    }

    func record(_ reading: Reading, interval: Double, retentionDays: Int) throws {
        let date = reading.date
        let system = reading.system.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        let continuous = date > (lastDate ?? date) && date <= (expectedNext ?? .distantPast) && system != nil
        try database.run(
            """
            INSERT INTO readings (stamp, system, input, battery, gap, estimated_system, estimated_input)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            [
                date.timeIntervalSinceReferenceDate, system, reading.input.flatMap { $0 >= 0 ? $0 : nil },
                reading.battery,
                continuous ? 0 : 1, reading.estimatedSystem ? 1 : 0, reading.estimatedInput ? 1 : 0
            ]
        )
        lastDate = date
        // Allow timer jitter, but never integrate across a missed sampling run.
        expectedNext = system != nil ? date.addingTimeInterval(interval * 2) : nil
        if let calendarWindow, date <= calendarWindow.until { self.calendarWindow = nil }
        if let recentWindow, date <= recentWindow.until { self.recentWindow = nil }
        if let lastPrune, lastPrune.days == retentionDays,
           (0 ..< 3600).contains(date.timeIntervalSince(lastPrune.date)) {
            return
        }
        try prune(retentionDays: retentionDays, at: date)
    }

    func prune(retentionDays: Int) throws {
        try prune(retentionDays: retentionDays, at: Date())
    }

    private func prune(retentionDays: Int, at date: Date) throws {
        if retentionDays > 0 {
            let cutoff = date.timeIntervalSinceReferenceDate - Double(retentionDays) * 86400
            try database.run("DELETE FROM readings WHERE stamp < ?", [cutoff])
            if sqlite3_changes(database.handle) > 0 {
                calendarWindow = nil
                recentWindow = nil
            }
        }
        lastPrune = (date, retentionDays)
    }

    func clear() throws {
        try database.run("DELETE FROM readings")
        calendarWindow = nil
        recentWindow = nil
        expectedNext = nil
        lastDate = nil
        lastPrune = nil
    }

    func points(since: Date, until: Date) throws -> [PowerPoint] {
        try window(since: since, until: until).points
    }

    func stats(since: Date, until: Date) throws -> PowerStats {
        try window(since: since, until: until).stats
    }

    private func window(since: Date, until: Date) throws -> HistoryWindow {
        let span = until.timeIntervalSince(since)
        let width: Double = span <= 3600 ? 0 : span <= 90000 ? 60 : span <= 608400 ? 600 : 3600
        let cached = width == 0 ? recentWindow : calendarWindow
        let result: HistoryWindow
        let predicate: String
        let bindings: [Double?]
        if let cached, cached.since == since, cached.width == width, cached.until <= until {
            // A later sample can newly bracket the right edge of an old query.
            if cached.until == until, (lastDate ?? .distantPast) <= until || cached.boundary != nil {
                return cached
            }
            result = cached
            predicate = "stamp > ?"
            bindings = [cached.until.timeIntervalSinceReferenceDate]
        } else {
            result = HistoryWindow(since: since, width: width)
            predicate = "stamp >= COALESCE((SELECT MAX(stamp) FROM readings WHERE stamp < ?1), ?1)"
            bindings = [since.timeIntervalSinceReferenceDate]
        }
        // Do not retain a partially extended window on a read error.
        if width == 0 { recentWindow = nil } else { calendarWindow = nil }
        result.until = until
        result.boundary = nil
        try database.run(
            "SELECT rowid, stamp, system, gap FROM readings WHERE \(predicate) ORDER BY stamp, rowid", bindings
        ) { row in
            result.consume(row)
        }
        if width == 0 { recentWindow = result } else { calendarWindow = result }
        return result
    }

    func export(to url: URL) throws {
        guard url.standardizedFileURL != database.url.standardizedFileURL else {
            throw HistoryError(message: String(localized: "이력 파일과 다른 위치에 CSV를 저장해 주세요.", bundle: .wattMac))
        }
        let temporary = url.deletingLastPathComponent().appending(path: UUID().uuidString)
        guard FileManager.default.createFile(atPath: temporary.path, contents: nil) else {
            throw HistoryError(message: String(
                localized: "CSV 파일을 만들 수 없습니다. 저장 위치를 확인해 주세요.", bundle: .wattMac
            ))
        }
        defer { try? FileManager.default.removeItem(at: temporary) }
        let file = try FileHandle(forWritingTo: temporary)
        var buffer = Data("timestamp_utc,system_w,input_w,battery_w,gap,estimated_system,estimated_input\r\n".utf8)
        try database.run(
            """
            SELECT strftime('%Y-%m-%dT%H:%M:%fZ', stamp + 978307200, 'unixepoch'),
                   system, input, battery, gap, estimated_system, estimated_input
            FROM readings ORDER BY stamp, rowid
            """
        ) { row in
            for column: Int32 in 0 ..< 7 {
                if column != 0 { buffer.append(44) }
                if let text = sqlite3_column_text(row, column) {
                    buffer.append(text, count: Int(sqlite3_column_bytes(row, column)))
                }
            }
            buffer.append(contentsOf: [13, 10])
            if buffer.count >= 65536 {
                try file.write(contentsOf: buffer)
                buffer.removeAll(keepingCapacity: true)
            }
            return true
        }
        try file.write(contentsOf: buffer)
        try file.close()
        guard rename(temporary.path, url.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}

// Keep raw integration and the chart envelope together. A growing calendar window
// only reads rows newer than its previous end; the popover has a separate cache.
private final class HistoryWindow {
    let since: Date
    let width: Double
    var until: Date
    var boundary: PowerPoint?
    private var totals = PowerStats.Totals()
    private var previousID: Int64 = 0
    private var segment = 0
    private var completed: [PowerPoint] = []
    private var bucketEnd = Date.distantPast
    private var low: PowerPoint?
    private var high: PowerPoint?

    init(since: Date, width: Double) {
        self.since = since
        self.width = width
        until = since
    }

    var stats: PowerStats {
        var clipped = totals
        if let boundary { clipped.add(boundary, since: since, until: until) }
        return PowerStats(clipped)
    }

    var points: [PowerPoint] {
        var result = completed
        appendBucket(to: &result)
        return result
    }

    func consume(_ row: OpaquePointer) -> Bool {
        let date = Date(timeIntervalSinceReferenceDate: sqlite3_column_double(row, 1))
        guard sqlite3_column_type(row, 2) != SQLITE_NULL else { return date <= until }
        let rowID = sqlite3_column_int64(row, 0)
        let continuous = rowID == previousID + 1 && sqlite3_column_int(row, 3) == 0
        let point = PowerPoint(
            date: date, watts: sqlite3_column_double(row, 2), segment: continuous ? segment : Int(rowID)
        )
        if date > until {
            boundary = point
            return false
        }
        previousID = rowID
        segment = point.segment
        totals.add(point, since: since, until: until)
        if date >= since { plot(point) }
        return true
    }

    private func plot(_ point: PowerPoint) {
        guard width > 0 else {
            completed.append(point)
            return
        }
        if point.date >= bucketEnd {
            appendBucket(to: &completed)
            bucketEnd = point.date.addingTimeInterval(width)
            low = point
            high = point
        } else {
            if point.watts < (low?.watts ?? .infinity) { low = point }
            if point.watts >= (high?.watts ?? 0) { high = point }
        }
    }

    private func appendBucket(to points: inout [PowerPoint]) {
        guard let low, let high else { return }
        if low.date <= high.date {
            points.append(low)
            if high.date != low.date { points.append(high) }
        } else {
            points.append(high)
            points.append(low)
        }
    }
}

private struct HistoryError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private final class HistoryDatabase {
    let url: URL
    let handle: OpaquePointer

    init(url: URL) throws {
        self.url = url
        var connection: OpaquePointer?
        guard sqlite3_open(url.path, &connection) == SQLITE_OK, let connection else {
            let reason = String(cString: sqlite3_errmsg(connection))
            sqlite3_close(connection)
            throw HistoryError(message: String(localized: "전력 이력을 열 수 없습니다: \(reason)", bundle: .wattMac))
        }
        handle = connection
        sqlite3_busy_timeout(handle, 3000)
        let sql = """
        PRAGMA journal_mode=WAL;
        CREATE TABLE IF NOT EXISTS readings (
            stamp REAL NOT NULL, system REAL, input REAL, battery REAL,
            gap INTEGER NOT NULL, estimated_system INTEGER NOT NULL, estimated_input INTEGER NOT NULL
        );
        CREATE INDEX IF NOT EXISTS readings_stamp ON readings(stamp);
        """
        try check(sqlite3_exec(handle, sql, nil, nil, nil))
    }

    deinit { sqlite3_close(handle) }

    private func check(_ status: Int32) throws {
        guard status == SQLITE_OK else {
            let reason = String(cString: sqlite3_errmsg(handle))
            throw HistoryError(message: String(localized: "전력 이력 처리 오류: \(reason)", bundle: .wattMac))
        }
    }

    func run(_ sql: String, _ values: [Double?] = [], row: (OpaquePointer) throws -> Bool = { _ in true }) throws {
        var statement: OpaquePointer?
        try check(sqlite3_prepare_v2(handle, sql, -1, &statement, nil))
        guard let statement else {
            throw HistoryError(message: String(localized: "전력 이력 쿼리가 비어 있습니다.", bundle: .wattMac))
        }
        defer { sqlite3_finalize(statement) }
        for (offset, value) in values.enumerated() {
            if let value, value.isFinite {
                try check(sqlite3_bind_double(statement, Int32(offset + 1), value))
            }
        }
        var status = sqlite3_step(statement)
        while status == SQLITE_ROW {
            if try !row(statement) { return }
            status = sqlite3_step(statement)
        }
        if status != SQLITE_DONE { try check(status) }
    }
}
