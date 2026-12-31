
// Development tests.
// Run only on a fresh module, before Store::Open().

void InitializeTestDatabase() {
    @Store::db = SQLite::Database(":memory:");

    Store::Initialize();

    mapUid = "test-a";
    Store::Load();
}


void TestCheckpointDetection() {
    // Loading during an attempt must not guess the checkpoint.
    Race::UpdateSegment(8, false, 0);

    if (Race::currentSegment != -1) {
        throw("Mid-run landmark was guessed");
    }

    // Start a new attempt and reach CP1.
    Race::UpdateSegment(20, true, 0);
    Race::UpdateSegment(4, false, 0);

    // Repeated landmarks must not increase the checkpoint count.
    Race::UpdateSegment(4, false, 0);

    if (Race::currentSegment != 1) {
        throw("CP1 or repeated landmark miscounted");
    }

    // Reach CP2 without timed waypoint information.
    Race::UpdateSegment(31, false, 0);

    if (Race::currentSegment != 2) {
        throw("CP2 missing with empty waypoint times");
    }

    Race::Detach();
}


void TestRespawnDetection() {
    // Loading during an attempt must not import previous respawns.
    Race::Observe(0, 4, 83);

    // Detect a respawn before CP1.
    Race::Observe(0, 5, 83);

    // Grinding Stats confirms the event one frame later.
    Race::Observe(0, 5, 84);
    Race::Observe(0, 5, 84);

    // Reach CP1 and perform two respawns.
    Race::Observe(1, 5, 84);
    Race::Observe(1, 6, 85);

    // Grinding Stats filters this rapid respawn request.
    Race::Observe(1, 7, 85);

    // Counter fluctuations must not create duplicate events.
    Race::Observe(1, 6, 85);
    Race::Observe(1, 7, 85);
}


void TestObservationInterruptions() {
    Race::Detach();

    // Resume observation during the same attempt.
    Race::Observe(1, 6, 85);
    Race::Observe(1, 7, 85);

    // Simultaneous checkpoint and respawn changes are ambiguous.
    Race::Observe(2, 8, 86);
}


void TestNewAttempt() {
    Race::Detach();

    Race::highestRespawnCount = 0;

    // Establish the new attempt baseline.
    Race::Observe(0, 0, 86);

    // Record a new respawn before CP1.
    Race::Observe(0, 1, 87);
}


void TestRespawnStatistics() {
    if (history[0] != 2) {
        throw("Unexpected Start respawn count");
    }

    if (history[1] != 2) {
        throw("Unexpected CP1 respawn count");
    }

    if (Sum(visit) != 4) {
        throw("Unexpected visit respawn total");
    }

    if (matched != 3) {
        throw("Unexpected Grinding Stats coverage");
    }
}


void TestMapIsolation() {
    // A different map must have independent statistics.
    mapUid = "test-b";
    Store::Load();

    if (Sum(history) != 0 || matched != 0) {
        throw("Map isolation failed");
    }
}


void TestStatisticsReload() {
    // Return to the original map.
    mapUid = "test-a";
    Store::Load();

    if (Sum(history) != 4) {
        throw("Historical statistics were not restored");
    }

    if (matched != 3) {
        throw("Grinding Stats matches were not restored");
    }

    if (Sum(visit) != 0) {
        throw("Visit statistics were not reset");
    }
}


void TestRestartDetection() {
    // Start an attempt.
    Race::ObserveAttempt(1000, 0, true);

    // A respawn before CP1 is treated as a full restart.
    Race::ObserveAttempt(2000, 0, true);

    // Reach CP2 and abandon the attempt.
    Race::ObserveAttempt(2000, 2, true);
    Race::CreditRestart();

    // Repeated Char frames must not duplicate the restart.
    Race::CreditRestart();

    if (visit[2] != 1) {
        throw("Give up was not credited immediately");
    }

    // Ignore stale telemetry from the abandoned attempt.
    Race::ObserveAttempt(2000, 2, true);

    // Start another attempt.
    Race::ObserveAttempt(3000, 0, true);
    Race::ObserveAttempt(3000, 0, true);

    // Finishing a race must not count as a restart.
    Race::runningSegment = -1;

    Race::ObserveAttempt(4000, 0, true);
}


void TestRestartStatistics() {
    if (visit[0] != 1) {
        throw("Unexpected Start restart count");
    }

    if (visit[2] != 1) {
        throw("Unexpected CP2 restart count");
    }

    if (visitRestarts != 2) {
        throw("Unexpected visit restart total");
    }

    if (matched != 3) {
        throw("Restarts incorrectly affected Grinding Stats coverage");
    }
}


void CleanupReplay() {
    Race::runningSegment = -1;

    mapUid = "";
    Store::Load();

    Race::Detach();
}


void VerifyReplay() {
    InitializeTestDatabase();

    TestCheckpointDetection();
    TestRespawnDetection();
    TestObservationInterruptions();
    TestNewAttempt();
    TestRespawnStatistics();

    TestMapIsolation();
    TestStatisticsReload();

    TestRestartDetection();
    TestRestartStatistics();

    CleanupReplay();

    print("Replay OK: all tests passed");
}
