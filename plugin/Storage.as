namespace Store {
    SQLite::Database@ db;

    int Version() {
        auto query = db.Prepare("PRAGMA user_version");
        if (!query.NextRow()) {
            throw("Cannot read storage version");
        }
        return query.GetColumnInt("user_version");
    }

    void Open() {
        @db = SQLite::Database(IO::FromStorageFolder("segments.sqlite"));
        Initialize();
    }

    void Initialize() {
        int version = Version();
        if (version == 2) {
            return;
        }
        if (version != 0 && version != 1) {
            throw("Unsupported storage version: " + version);
        }
        db.Execute("BEGIN IMMEDIATE");
        try {
            if (version == 0) {
                db.Execute("CREATE TABLE segments(uid TEXT NOT NULL, cp INTEGER NOT NULL CHECK(cp BETWEEN 0 AND "
                + "65535), n INTEGER NOT NULL CHECK(n > 0), matched INTEGER NOT NULL CHECK(matched "
                + "BETWEEN 0 AND n), PRIMARY KEY(uid, cp))");
            }
            db.Execute("CREATE TABLE restarts(uid TEXT NOT NULL, cp INTEGER NOT NULL CHECK(cp BETWEEN 0 AND "
                + "65535), n INTEGER NOT NULL CHECK(n > 0), PRIMARY KEY(uid, cp))");
            db.Execute("PRAGMA user_version=2");
            db.Execute("COMMIT");
        } catch {
            db.Execute("ROLLBACK");
            throw("Cannot initialize checkpoint database");
        }
    }

    void Load() {
        history.Resize(0);
        visit.Resize(0);
        matched = 0;
        totalRestarts = 0;
        visitRestarts = 0;
        auto query = db.Prepare("SELECT cp,n,matched FROM segments WHERE uid=:uid");
        query.Bind(":uid", mapUid);
        while (query.NextRow()) {
            int checkpoint = query.GetColumnInt("cp");
            if (checkpoint < 0 || checkpoint > 65535) {
                throw("Invalid segment index");
            }
            EnsureSegment(uint(checkpoint));
            history[checkpoint] = uint64(query.GetColumnInt64("n"));
            matched += uint64(query.GetColumnInt64("matched"));
        }
        auto restartQuery = db.Prepare("SELECT cp,n FROM restarts WHERE uid=:uid");
        restartQuery.Bind(":uid", mapUid);
        while (restartQuery.NextRow()) {
            uint checkpoint = uint(restartQuery.GetColumnInt("cp"));
            if (checkpoint > 65535) {
                throw("Invalid restart segment");
            }
            EnsureSegment(checkpoint);
            uint64 count = uint64(restartQuery.GetColumnInt64("n"));
            history[checkpoint] += count;
            totalRestarts += count;
        }
    }

    void Add(uint checkpoint, uint count, bool confirmed) {
        auto query = db.Prepare("INSERT INTO segments(uid,cp,n,matched) VALUES(:uid,:cp,:n,:m) ON CONFLICT(uid,cp) DO "
                + "UPDATE SET n=n+excluded.n, matched=matched+excluded.matched");
        query.Bind(":uid", mapUid);
        query.Bind(":cp", int64(checkpoint));
        query.Bind(":n", int64(count));
        query.Bind(":m", int64(confirmed ? 1 : 0));
        query.Execute();
    }

    void ConfirmOne(uint checkpoint) {
        auto query = db.Prepare("UPDATE segments SET matched=matched+1 WHERE uid=:uid AND cp=:cp");
        query.Bind(":uid", mapUid);
        query.Bind(":cp", int64(checkpoint));
        query.Execute();
    }

    void AddRestart(uint checkpoint) {
        auto query = db.Prepare("INSERT INTO restarts(uid,cp,n) VALUES(:uid,:cp,1) ON CONFLICT(uid,cp) DO UPDATE SET "
                + "n=n+1");
        query.Bind(":uid", mapUid);
        query.Bind(":cp", int64(checkpoint));
        query.Execute();
    }
}
