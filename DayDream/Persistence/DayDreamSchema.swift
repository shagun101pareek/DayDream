import Foundation

enum DayDreamSchema {
    static let currentVersion = 3

    static let createStatements: [String] = [
        """
        CREATE TABLE IF NOT EXISTS meta (
            key TEXT PRIMARY KEY NOT NULL,
            value TEXT NOT NULL
        );
        """,
        """
        CREATE TABLE IF NOT EXISTS folders (
            id TEXT PRIMARY KEY NOT NULL,
            name TEXT NOT NULL,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL
        );
        """,
        """
        CREATE TABLE IF NOT EXISTS notebooks (
            id TEXT PRIMARY KEY NOT NULL,
            title TEXT NOT NULL,
            cover_style TEXT NOT NULL,
            folder_id TEXT,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            FOREIGN KEY(folder_id) REFERENCES folders(id) ON DELETE SET NULL
        );
        """,
        """
        CREATE TABLE IF NOT EXISTS documents (
            notebook_id TEXT PRIMARY KEY NOT NULL,
            schema_major INTEGER NOT NULL,
            schema_minor INTEGER NOT NULL,
            title TEXT NOT NULL,
            page_width REAL NOT NULL,
            page_height REAL NOT NULL,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            FOREIGN KEY(notebook_id) REFERENCES notebooks(id) ON DELETE CASCADE
        );
        """,
        """
        CREATE TABLE IF NOT EXISTS pages (
            id TEXT PRIMARY KEY NOT NULL,
            notebook_id TEXT NOT NULL,
            page_index INTEGER NOT NULL,
            width REAL NOT NULL,
            height REAL NOT NULL,
            background_style TEXT NOT NULL,
            background_color TEXT NOT NULL,
            drawing_format TEXT NOT NULL,
            drawing_format_version INTEGER NOT NULL,
            drawing_blob BLOB NOT NULL,
            text_objects_json TEXT NOT NULL DEFAULT '[]',
            image_objects_json TEXT NOT NULL DEFAULT '[]',
            pdf_asset_id TEXT,
            pdf_page_index INTEGER,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            UNIQUE(notebook_id, page_index),
            FOREIGN KEY(notebook_id) REFERENCES documents(notebook_id) ON DELETE CASCADE
        );
        """,
        """
        CREATE TABLE IF NOT EXISTS pdf_assets (
            id TEXT PRIMARY KEY NOT NULL,
            notebook_id TEXT NOT NULL,
            original_filename TEXT NOT NULL,
            relative_path TEXT NOT NULL,
            page_count INTEGER NOT NULL,
            created_at REAL NOT NULL,
            FOREIGN KEY(notebook_id) REFERENCES notebooks(id) ON DELETE CASCADE
        );
        """,
        """
        CREATE INDEX IF NOT EXISTS idx_pages_notebook
        ON pages(notebook_id, page_index);
        """,
        """
        CREATE INDEX IF NOT EXISTS idx_notebooks_folder
        ON notebooks(folder_id);
        """,
        """
        CREATE INDEX IF NOT EXISTS idx_pdf_assets_notebook
        ON pdf_assets(notebook_id);
        """,
        """
        CREATE TABLE IF NOT EXISTS pending_ops (
            id TEXT PRIMARY KEY NOT NULL,
            document_id TEXT NOT NULL,
            op_type TEXT NOT NULL,
            payload TEXT NOT NULL DEFAULT '{}',
            created_at REAL NOT NULL,
            retry_count INTEGER NOT NULL DEFAULT 0,
            last_error TEXT,
            next_attempt_at REAL NOT NULL
        );
        """,
        """
        CREATE INDEX IF NOT EXISTS idx_pending_ops_next
        ON pending_ops(next_attempt_at, created_at);
        """
    ]

    static func migrate(_ database: SQLiteDatabase) throws {
        let version = try database.scalarInt("PRAGMA user_version;")
        if version < 1 {
            try database.transaction {
                for statement in createStatements {
                    try database.execute(statement)
                }
                try database.execute("PRAGMA user_version = 3;")
            }
            return
        }

        if version < 2 {
            try database.transaction {
                try database.execute("ALTER TABLE pages ADD COLUMN pdf_asset_id TEXT;")
                try database.execute("ALTER TABLE pages ADD COLUMN pdf_page_index INTEGER;")
                try database.execute(
                    """
                    CREATE TABLE IF NOT EXISTS pdf_assets (
                        id TEXT PRIMARY KEY NOT NULL,
                        notebook_id TEXT NOT NULL,
                        original_filename TEXT NOT NULL,
                        relative_path TEXT NOT NULL,
                        page_count INTEGER NOT NULL,
                        created_at REAL NOT NULL,
                        FOREIGN KEY(notebook_id) REFERENCES notebooks(id) ON DELETE CASCADE
                    );
                    """
                )
                try database.execute(
                    """
                    CREATE INDEX IF NOT EXISTS idx_pdf_assets_notebook
                    ON pdf_assets(notebook_id);
                    """
                )
                try database.execute("PRAGMA user_version = 2;")
            }
        }

        let afterV2 = try database.scalarInt("PRAGMA user_version;")
        if afterV2 < 3 {
            try database.transaction {
                try database.execute(
                    """
                    CREATE TABLE IF NOT EXISTS pending_ops (
                        id TEXT PRIMARY KEY NOT NULL,
                        document_id TEXT NOT NULL,
                        op_type TEXT NOT NULL,
                        payload TEXT NOT NULL DEFAULT '{}',
                        created_at REAL NOT NULL,
                        retry_count INTEGER NOT NULL DEFAULT 0,
                        last_error TEXT,
                        next_attempt_at REAL NOT NULL
                    );
                    """
                )
                try database.execute(
                    """
                    CREATE INDEX IF NOT EXISTS idx_pending_ops_next
                    ON pending_ops(next_attempt_at, created_at);
                    """
                )
                try database.execute("PRAGMA user_version = 3;")
            }
        }
    }
}
