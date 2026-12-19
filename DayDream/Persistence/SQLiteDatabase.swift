import Foundation
import SQLite3

enum SQLiteError: Error, LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case bindFailed(String)
    case executionFailed(String)

    var errorDescription: String? {
        switch self {
        case .openFailed(let message),
             .prepareFailed(let message),
             .stepFailed(let message),
             .bindFailed(let message),
             .executionFailed(let message):
            message
        }
    }
}

/// Minimal SQLite3 wrapper — no third-party ORM dependency.
final class SQLiteDatabase: @unchecked Sendable {
    private var handle: OpaquePointer?

    init(path: String) throws {
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        let status = sqlite3_open_v2(path, &handle, flags, nil)
        guard status == SQLITE_OK else {
            let message = String(cString: sqlite3_errmsg(handle))
            sqlite3_close(handle)
            handle = nil
            throw SQLiteError.openFailed(message)
        }

        try execute("PRAGMA foreign_keys = ON;")
        try execute("PRAGMA journal_mode = WAL;")
        try execute("PRAGMA synchronous = NORMAL;")
    }

    deinit {
        if let handle {
            sqlite3_close(handle)
        }
    }

    func execute(_ sql: String) throws {
        var errorMessage: UnsafeMutablePointer<CChar>?
        let status = sqlite3_exec(handle, sql, nil, nil, &errorMessage)
        if status != SQLITE_OK {
            let message = errorMessage.map { String(cString: $0) } ?? "Unknown SQLite error"
            sqlite3_free(errorMessage)
            throw SQLiteError.executionFailed(message)
        }
    }

    func transaction(_ work: () throws -> Void) throws {
        try execute("BEGIN IMMEDIATE;")
        do {
            try work()
            try execute("COMMIT;")
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    @discardableResult
    func run(_ sql: String, bind: ((OpaquePointer) throws -> Void)? = nil) throws -> Int {
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        if let bind {
            try bind(statement)
        }
        let status = sqlite3_step(statement)
        guard status == SQLITE_DONE || status == SQLITE_ROW else {
            throw SQLiteError.stepFailed(errmsg())
        }
        return Int(sqlite3_changes(handle))
    }

    func query(_ sql: String, bind: ((OpaquePointer) throws -> Void)? = nil) throws -> [SQLiteRow] {
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        if let bind {
            try bind(statement)
        }

        var rows: [SQLiteRow] = []
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_ROW {
                rows.append(SQLiteRow(statement: statement))
            } else if status == SQLITE_DONE {
                break
            } else {
                throw SQLiteError.stepFailed(errmsg())
            }
        }
        return rows
    }

    func scalarInt(_ sql: String) throws -> Int {
        let rows = try query(sql)
        return rows.first?.int(at: 0) ?? 0
    }

    func scalarString(_ sql: String) throws -> String? {
        let rows = try query(sql)
        return rows.first?.string(at: 0)
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        var statement: OpaquePointer?
        let status = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        guard status == SQLITE_OK, let statement else {
            throw SQLiteError.prepareFailed(errmsg())
        }
        return statement
    }

    private func errmsg() -> String {
        String(cString: sqlite3_errmsg(handle))
    }
}

struct SQLiteRow {
    private let values: [SQLiteValue]

    init(statement: OpaquePointer?) {
        let count = Int(sqlite3_column_count(statement))
        var parsed: [SQLiteValue] = []
        parsed.reserveCapacity(count)

        for index in 0..<count {
            let type = sqlite3_column_type(statement, Int32(index))
            switch type {
            case SQLITE_INTEGER:
                parsed.append(.int(Int(sqlite3_column_int64(statement, Int32(index)))))
            case SQLITE_FLOAT:
                parsed.append(.double(sqlite3_column_double(statement, Int32(index))))
            case SQLITE_TEXT:
                if let text = sqlite3_column_text(statement, Int32(index)) {
                    parsed.append(.text(String(cString: text)))
                } else {
                    parsed.append(.null)
                }
            case SQLITE_BLOB:
                if let bytes = sqlite3_column_blob(statement, Int32(index)) {
                    let length = Int(sqlite3_column_bytes(statement, Int32(index)))
                    parsed.append(.blob(Data(bytes: bytes, count: length)))
                } else {
                    parsed.append(.blob(Data()))
                }
            default:
                parsed.append(.null)
            }
        }
        values = parsed
    }

    func int(at index: Int) -> Int {
        if case .int(let value) = values[index] { return value }
        if case .double(let value) = values[index] { return Int(value) }
        return 0
    }

    func double(at index: Int) -> Double {
        if case .double(let value) = values[index] { return value }
        if case .int(let value) = values[index] { return Double(value) }
        return 0
    }

    func string(at index: Int) -> String? {
        if case .text(let value) = values[index] { return value }
        return nil
    }

    func data(at index: Int) -> Data {
        if case .blob(let value) = values[index] { return value }
        return Data()
    }
}

enum SQLiteValue {
    case null
    case int(Int)
    case double(Double)
    case text(String)
    case blob(Data)
}

enum SQLiteBinding {
    static func text(_ statement: OpaquePointer?, _ index: Int32, _ value: String) throws {
        let status = sqlite3_bind_text(statement, index, value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        guard status == SQLITE_OK else { throw SQLiteError.bindFailed("text") }
    }

    static func double(_ statement: OpaquePointer?, _ index: Int32, _ value: Double) throws {
        let status = sqlite3_bind_double(statement, index, value)
        guard status == SQLITE_OK else { throw SQLiteError.bindFailed("double") }
    }

    static func int(_ statement: OpaquePointer?, _ index: Int32, _ value: Int) throws {
        let status = sqlite3_bind_int64(statement, index, Int64(value))
        guard status == SQLITE_OK else { throw SQLiteError.bindFailed("int") }
    }

    static func blob(_ statement: OpaquePointer?, _ index: Int32, _ value: Data) throws {
        let status = value.withUnsafeBytes { buffer in
            sqlite3_bind_blob(
                statement,
                index,
                buffer.baseAddress,
                Int32(value.count),
                unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            )
        }
        guard status == SQLITE_OK else { throw SQLiteError.bindFailed("blob") }
    }

    static func null(_ statement: OpaquePointer?, _ index: Int32) throws {
        let status = sqlite3_bind_null(statement, index)
        guard status == SQLITE_OK else { throw SQLiteError.bindFailed("null") }
    }
}
