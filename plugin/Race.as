
namespace Race {
    // Race context
    CSmArenaClient@ arena;
    CSmScriptPlayer@ driver;

    // Current attempt
    int attemptStartTime;
    uint highestRespawnCount;
    int lastCheckpoint = -1;

    // Grinding Stats synchronization
    uint64 lastGrindingStatsCount;
    uint pendingCheckpoint;
    bool awaitingGrindingStats;

    // Checkpoint tracking
    uint lastLandmarkIndex = uint(-1);
    int currentSegment = -1;

    // Restart tracking
    int runningStartTime = -1;
    int runningSegment = -1;
    int creditedStartTime = -1;

    string status = "Waiting for a map";


    // Reset checkpoint observation.
    void Detach() {
        awaitingGrindingStats = false;
        lastCheckpoint = -1;
        currentSegment = -1;
        lastLandmarkIndex = uint(-1);
    }


    // Update the checkpoint ordinal using landmarks and timed waypoints.
    void UpdateSegment(uint index, bool isStart, uint timedCount) {
        if (isStart) {
            currentSegment = 0;
        } else if (index != lastLandmarkIndex && currentSegment >= 0) {
            currentSegment++;
        }

        if (timedCount > 0 && int(timedCount) > currentSegment) {
            currentSegment = int(timedCount);
        }

        lastLandmarkIndex = index;
    }


    // Record a restart only once per attempt.
    void CreditRestart() {
        if (runningSegment < 0 || runningStartTime == creditedStartTime) {
            return;
        }

        RecordRestart(uint(runningSegment));

        creditedStartTime = runningStartTime;
        runningSegment = -1;
    }


    // Track the active attempt and its current segment.
    void ObserveAttempt(int startTime, int checkpoint, bool isLocalRace) {
        if (startTime == creditedStartTime) {
            return;
        }

        bool isNewAttempt = startTime > runningStartTime;
        bool hasPreviousSegment = runningSegment >= 0;

        if (isLocalRace && hasPreviousSegment && isNewAttempt && checkpoint == 0) {
            CreditRestart();
        }

        runningStartTime = startTime;
        runningSegment = checkpoint;
    }


    // Detect respawns and match them with Grinding Stats.
    void Observe(uint checkpoint, uint respawnCount, uint64 grindingStatsCount) {
        // Establish a baseline after an observation gap.
        if (lastCheckpoint < 0 && respawnCount > highestRespawnCount) {
            highestRespawnCount = respawnCount;
        }

        bool respawnDetected = respawnCount > highestRespawnCount;
        bool grindingStatsIncremented = grindingStatsCount == lastGrindingStatsCount + 1;
        bool ambiguousMatch = awaitingGrindingStats && respawnDetected;

        // Grinding Stats may update one frame later.
        if (awaitingGrindingStats && !respawnDetected && grindingStatsIncremented) {
            Confirm(pendingCheckpoint);
        }

        awaitingGrindingStats = false;

        // Only record events when the checkpoint has not changed.
        if (respawnDetected && lastCheckpoint == int(checkpoint)) {
            uint respawnDelta = respawnCount - highestRespawnCount;

            bool singleRespawn = respawnDelta == 1;
            bool confirmedMatch = singleRespawn
                && grindingStatsIncremented
                && !ambiguousMatch;

            Record(checkpoint, respawnDelta, confirmedMatch);

            // Wait one frame for a possible delayed match.
            if (singleRespawn && !grindingStatsIncremented && !ambiguousMatch) {
                pendingCheckpoint = checkpoint;
                awaitingGrindingStats = true;
            }
        }

        if (respawnDetected) {
            highestRespawnCount = respawnCount;
        }

        lastCheckpoint = int(checkpoint);
        lastGrindingStatsCount = grindingStatsCount;

        EnsureSegment(checkpoint);

        status = "Last checkpoint: " + SegmentName(checkpoint);
    }


    // Check whether the current game mode is supported.
    bool IsSupportedMode(const string &in mode) {
        return mode == "TM_PlayMap_Local"
            || mode == "TM_TimeAttack_Online"
            || mode == "TM_Campaign_Local"
            || mode == "TM_Training_Local";
    }


    // Check whether the current race has ended.
    bool HasRaceEnded(SGamePlaygroundUIConfig::EUISequence sequence) {
        return sequence == SGamePlaygroundUIConfig::EUISequence::Finish
            || sequence == SGamePlaygroundUIConfig::EUISequence::EndRound
            || sequence == SGamePlaygroundUIConfig::EUISequence::Podium
            || sequence == SGamePlaygroundUIConfig::EUISequence::Outro;
    }


    // Reset tracking when entering another map.
    void ChangeMap(CSmArenaClient@ playground, const string &in uid) {
        Detach();

        runningSegment = -1;
        creditedStartTime = -1;

        @driver = null;
        @arena = playground;

        mapUid = uid;

        Store::Load();
    }


    // Main race observation loop.
    void Tick() {
        auto app = GetApp();
        auto playground = cast<CSmArenaClient>(app.CurrentPlayground);

        string uid;

        // Identify the current map.
        if (app.Editor is null
            && playground !is null
            && playground.Map !is null
            && playground.Map.MapInfo !is null) {

            uid = playground.Map.MapInfo.MapUid;
        }

        // Detect map or playground changes.
        if (uid != mapUid || playground !is arena) {
            ChangeMap(playground, uid);
        }

        status = "Waiting for a local race";

        // Stop tracking outside a valid race or while spectating.
        if (uid.Length == 0
            || playground.GameTerminals.Length == 0
            || app.Network is null
            || app.Network.PlaygroundClientScriptAPI is null
            || app.Network.PlaygroundClientScriptAPI.IsSpectator) {

            runningSegment = -1;
            Detach();
            return;
        }

        // Identify and validate the game mode.
        auto server = cast<CTrackManiaNetworkServerInfo>(app.Network.ServerInfo);

        string mode = server is null
            ? ""
            : string(server.CurGameModeStr);

        if (!IsSupportedMode(mode)) {
            runningSegment = -1;
            Detach();

            status = "Unsupported mode: " + mode;
            return;
        }

        bool isLocalRace = mode != "TM_TimeAttack_Online";

        auto terminal = playground.GameTerminals[0];
        auto sequence = terminal.UISequence_Current;

        // Finishing a race must not count as a restart.
        if (HasRaceEnded(sequence)) {
            runningSegment = -1;
        }

        auto car = cast<CSmPlayer>(terminal.GUIPlayer);

        // Only track the local player's vehicle.
        if (sequence != SGamePlaygroundUIConfig::EUISequence::Playing
            || car is null
            || car.User is null
            || app.LocalPlayerInfo is null
            || car.User.Login != app.LocalPlayerInfo.Login) {

            Detach();
            return;
        }

        auto player = cast<CSmScriptPlayer>(car.ScriptAPI);

        // Detect a possible Give Up in local and online modes.
        if (player !is null && player.Post == CSmScriptPlayer::EPost::Char) {
            CreditRestart();
            return;
        }

        // Check that the required race data is available.
        if (player is null
            || player.Score is null
            || player.StartTime < 0
            || playground.Arena is null) {

            Detach();
            return;
        }

        // Additional restart detection for local races.
        if (isLocalRace
            && player.StartTime > runningStartTime
            && player.CurrentRaceTime <= 0) {

            CreditRestart();
        }

        uint respawnCount = player.Score.NbRespawnsRequested;

        // Establish a new baseline when the attempt changes.
        if (player !is driver || attemptStartTime != player.StartTime) {
            Detach();

            @driver = player;
            attemptStartTime = player.StartTime;
            highestRespawnCount = respawnCount;
        }

        uint landmarkIndex = car.CurrentLaunchedRespawnLandmarkIndex;

        // Handle the starting segment without a valid landmark.
        if (landmarkIndex >= playground.Arena.MapLandmarks.Length) {
            bool hasNoWaypointTimes = player.RaceWaypointTimes.Length == 0;

            if (player.CurrentRaceTime <= 0 && hasNoWaypointTimes) {
                currentSegment = 0;
            }

            if (currentSegment == 0 && hasNoWaypointTimes) {
                ObserveAttempt(player.StartTime, 0, isLocalRace);
                Observe(0, respawnCount, General::Respawns(true));
                return;
            }

            status = "Waiting for a respawn landmark";
            return;
        }

        // Identify the current checkpoint.
        auto landmark = playground.Arena.MapLandmarks[landmarkIndex];

        if (landmark is null) {
            return;
        }

        bool isStart = landmark.Waypoint is null
            || (landmark.Waypoint.IsMultiLap && player.CurrentRaceTime <= 0);

        UpdateSegment(
            landmarkIndex,
            isStart,
            player.RaceWaypointTimes.Length
        );

        // Reject unknown or invalid checkpoint ordinals.
        if (currentSegment < 0 || currentSegment > 65535) {
            status = "Waiting for the next start to identify this CP";
            return;
        }

        // Update the active attempt and record detected events.
        ObserveAttempt(player.StartTime, currentSegment, isLocalRace);

        Observe(
            uint(currentSegment),
            respawnCount,
            General::Respawns(true)
        );
    }
}
