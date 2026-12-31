namespace Store {
    SQLite::Database@ db;

    int Version() {
        auto q = db.Prepare("PRAGMA user_version");
        if (!q.NextRow()) throw("Cannot read storage version");
        return q.GetColumnInt("user_version");
    }

    void Open() {
        @db = SQLite::Database(IO::FromStorageFolder("segments.sqlite"));
        Initialize();
    }

    void Initialize() {
        int version = Version();
        if (version == 2) return;
        if (version != 0 && version != 1) throw("Unsupported storage version: " + version);
        db.Execute("BEGIN IMMEDIATE");
        try {
            if (version == 0)
                db.Execute("CREATE TABLE segments(uid TEXT NOT NULL, cp INTEGER NOT NULL CHECK(cp BETWEEN 0 AND 65535), n INTEGER NOT NULL CHECK(n > 0), matched INTEGER NOT NULL CHECK(matched BETWEEN 0 AND n), PRIMARY KEY(uid, cp))");
            db.Execute("CREATE TABLE restarts(uid TEXT NOT NULL, cp INTEGER NOT NULL CHECK(cp BETWEEN 0 AND 65535), n INTEGER NOT NULL CHECK(n > 0), PRIMARY KEY(uid, cp))");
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
        auto q = db.Prepare("SELECT cp,n,matched FROM segments WHERE uid=:uid");
        q.Bind(":uid", mapUid);
        while (q.NextRow()) {
            int cp = q.GetColumnInt("cp");
            if (cp < 0 || cp > 65535) throw("Invalid segment index");
            EnsureSegment(uint(cp));
            history[cp] = uint64(q.GetColumnInt64("n"));
            matched += uint64(q.GetColumnInt64("matched"));
        }
        auto r = db.Prepare("SELECT cp,n FROM restarts WHERE uid=:uid");
        r.Bind(":uid", mapUid);
        while (r.NextRow()) {
            uint cp = uint(r.GetColumnInt("cp"));
            if (cp > 65535) throw("Invalid restart segment");
            EnsureSegment(cp);
            uint64 n = uint64(r.GetColumnInt64("n"));
            history[cp] += n;
            totalRestarts += n;
        }
    }

    void Add(uint cp, uint n, bool paired) {
        auto q = db.Prepare("INSERT INTO segments(uid,cp,n,matched) VALUES(:uid,:cp,:n,:m) ON CONFLICT(uid,cp) DO UPDATE SET n=n+excluded.n, matched=matched+excluded.matched");
        q.Bind(":uid", mapUid);
        q.Bind(":cp", int64(cp));
        q.Bind(":n", int64(n));
        q.Bind(":m", int64(paired ? 1 : 0));
        q.Execute();
    }

    void ConfirmOne(uint cp) {
        auto q = db.Prepare("UPDATE segments SET matched=matched+1 WHERE uid=:uid AND cp=:cp");
        q.Bind(":uid", mapUid);
        q.Bind(":cp", int64(cp));
        q.Execute();
    }

    void AddRestart(uint cp) {
        auto q = db.Prepare("INSERT INTO restarts(uid,cp,n) VALUES(:uid,:cp,1) ON CONFLICT(uid,cp) DO UPDATE SET n=n+1");
        q.Bind(":uid", mapUid);
        q.Bind(":cp", int64(cp));
        q.Execute();
    }
}
