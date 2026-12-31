namespace Race {
    CSmArenaClient@ arena;
    CSmScriptPlayer@ driver;
    int attempt;
    uint highWater;
    int lastCp = -1;
    uint64 lastGs;
    uint pendingCp;
    bool awaitingGs;
    uint landmarkIndex = uint(-1);
    int segment = -1;
    int runningStart = -1;
    int runningSegment = -1;
    int creditedStart = -1;
    string status = "Waiting for a map";

    void Detach() {
        awaitingGs = false;
        lastCp = -1;
        segment = -1;
        landmarkIndex = uint(-1);
    }

    // The local race HUD can advance even when RaceWaypointTimes stays empty.
    // Landmark indices identify blocks, not their ordinal in the driven route.
    void UpdateSegment(uint index, bool start, uint timedCount) {
        if (start) segment = 0;
        else if (index != landmarkIndex && segment >= 0)
            segment++;
        if (timedCount > 0 && int(timedCount) > segment) segment = int(timedCount);
        landmarkIndex = index;
    }

    // Keep the abandoned segment across the brief period without a car.
    // A finish, map transition or spectator switch explicitly disarms it.
    void CreditRestart() {
        if (runningSegment < 0 || runningStart == creditedStart) return;
        RecordRestart(uint(runningSegment));
        creditedStart = runningStart;
        runningSegment = -1;
    }

    void ObserveAttempt(int startTime, int cp, bool localRace) {
        if (startTime == creditedStart) return;
        if (localRace && runningSegment >= 0 && startTime > runningStart && cp == 0)
            CreditRestart();
        runningStart = startTime;
        runningSegment = cp;
    }

    void Observe(uint cp, uint raw, uint64 gs) {
        // After a gap, retain this attempt's watermark but never replay the gap.
        if (lastCp < 0 && raw > highWater) highWater = raw;
        bool advanced = raw > highWater;
        bool gsStep = gs == lastGs + 1;
        // GS may update one frame later. A second edge makes a delayed match ambiguous.
        bool ambiguous = awaitingGs && advanced;
        if (awaitingGs && !advanced && gsStep) Confirm(pendingCp);
        awaitingGs = false;
        if (advanced && lastCp == int(cp)) {
            uint delta = raw - highWater;
            bool paired = delta == 1 && gsStep && !ambiguous;
            Record(cp, delta, paired);
            if (delta == 1 && !gsStep && !ambiguous) {
                pendingCp = cp;
                awaitingGs = true;
            }
        }
        if (advanced) highWater = raw;
        lastCp = int(cp);
        lastGs = gs;
        EnsureSegment(cp);
        status = "Last checkpoint: " + SegmentName(cp);
    }

    void Tick() {
        auto app = GetApp();
        auto pg = cast<CSmArenaClient>(app.CurrentPlayground);
        string uid;
        if (app.Editor is null && pg !is null && pg.Map !is null && pg.Map.MapInfo !is null)
            uid = pg.Map.MapInfo.MapUid;
        if (uid != mapUid || pg !is arena) {
            Detach();
            runningSegment = -1;
            creditedStart = -1;
            @driver = null;
            @arena = pg;
            mapUid = uid;
            Store::Load();
        }
        status = "Waiting for a local race";
        if (uid.Length == 0 || pg.GameTerminals.Length == 0 || app.Network is null
            || app.Network.PlaygroundClientScriptAPI is null || app.Network.PlaygroundClientScriptAPI.IsSpectator) {
            runningSegment = -1;
            Detach();
            return;
        }
        auto server = cast<CTrackManiaNetworkServerInfo>(app.Network.ServerInfo);
        string mode = server is null ? "" : string(server.CurGameModeStr);
        if (mode != "TM_PlayMap_Local" && mode != "TM_TimeAttack_Online"
            && mode != "TM_Campaign_Local" && mode != "TM_Training_Local") {
            runningSegment = -1;
            Detach();
            status = "Unsupported mode: " + mode;
            return;
        }
        auto terminal = pg.GameTerminals[0];
        auto sequence = terminal.UISequence_Current;
        if (sequence == SGamePlaygroundUIConfig::EUISequence::Finish
            || sequence == SGamePlaygroundUIConfig::EUISequence::EndRound
            || sequence == SGamePlaygroundUIConfig::EUISequence::Podium
            || sequence == SGamePlaygroundUIConfig::EUISequence::Outro)
            runningSegment = -1;
        auto car = cast<CSmPlayer>(terminal.GUIPlayer);
        if (terminal.UISequence_Current != SGamePlaygroundUIConfig::EUISequence::Playing
            || car is null || car.User is null || app.LocalPlayerInfo is null
            || car.User.Login != app.LocalPlayerInfo.Login) {
            Detach();
            return;
        }
        auto player = cast<CSmScriptPlayer>(car.ScriptAPI);
        // Local give-up enters Char before countdown, often without a usable start time.
        if (player !is null && player.Post == CSmScriptPlayer::EPost::Char) {
            CreditRestart();
            return;
        }
        if (player is null || player.Score is null || player.StartTime < 0 || pg.Arena is null) {
            Detach();
            return;
        }
        if (mode != "TM_TimeAttack_Online" && player.StartTime > runningStart && player.CurrentRaceTime <= 0)
            CreditRestart();
        uint raw = player.Score.NbRespawnsRequested;
        if (player !is driver || attempt != player.StartTime) {
            Detach();
            @driver = player;
            attempt = player.StartTime;
            highWater = raw;
        }
        uint index = car.CurrentLaunchedRespawnLandmarkIndex;
        if (index >= pg.Arena.MapLandmarks.Length) {
            if (player.CurrentRaceTime <= 0 && player.RaceWaypointTimes.Length == 0) segment = 0;
            if (segment == 0 && player.RaceWaypointTimes.Length == 0) {
                ObserveAttempt(player.StartTime, 0, mode != "TM_TimeAttack_Online");
                Observe(0, raw, General::Respawns(true));
                return;
            }
            status = "Waiting for a respawn landmark";
            return;
        }
        auto mark = pg.Arena.MapLandmarks[index];
        if (mark is null) return;
        bool start = mark.Waypoint is null || (mark.Waypoint.IsMultiLap && player.CurrentRaceTime <= 0);
        UpdateSegment(index, start, player.RaceWaypointTimes.Length);
        if (segment < 0 || segment > 65535) {
            status = "Waiting for the next start to identify this CP";
            return;
        }
        ObserveAttempt(player.StartTime, segment, mode != "TM_TimeAttack_Online");
        Observe(uint(segment), raw, General::Respawns(true));
    }
}
