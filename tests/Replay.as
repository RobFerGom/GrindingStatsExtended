// Development fixture. Run only on a fresh module, before Store::Open().
void VerifyReplay() {
    @Store::db = SQLite::Database(":memory:");
    Store::Initialize();
    mapUid = "test-a";
    Store::Load();
    Race::UpdateSegment(8, false, 0);
    if (Race::segment != -1) throw("Mid-run landmark was guessed");
    Race::UpdateSegment(20, true, 0);
    Race::UpdateSegment(4, false, 0);
    Race::UpdateSegment(4, false, 0);
    if (Race::segment != 1) throw("CP1 or repeated landmark miscounted");
    Race::UpdateSegment(31, false, 0);
    if (Race::segment != 2) throw("CP2 missing with empty waypoint times");
    Race::Detach();
    Race::Observe(0, 4, 83); // Load mid-run: no backfill.
    Race::Observe(0, 5, 83);
    Race::Observe(0, 5, 84); // GS saw the previous edge a frame later.
    Race::Observe(0, 5, 84);
    Race::Observe(1, 5, 84);
    Race::Observe(1, 6, 85);
    Race::Observe(1, 7, 85); // Rapid request filtered by GS.
    Race::Observe(1, 6, 85);
    Race::Observe(1, 7, 85); // Wobble: no duplicate.
    Race::Detach();
    Race::Observe(1, 6, 85);
    Race::Observe(1, 7, 85); // Same attempt after interruption.
    Race::Observe(2, 8, 86); // CP and request changed together: ambiguous.
    Race::Detach();
    Race::highWater = 0; // New attempt.
    Race::Observe(0, 0, 86);
    Race::Observe(0, 1, 87);
    if (history[0] != 2 || history[1] != 2 || Sum(visit) != 4 || matched != 3)
        throw("Unexpected attribution or GS coverage");
    mapUid = "test-b";
    Store::Load();
    if (Sum(history) != 0 || matched != 0) throw("Map isolation failed");
    mapUid = "test-a";
    Store::Load();
    if (Sum(history) != 4 || matched != 3 || Sum(visit) != 0) throw("Reload failed");
    Race::ObserveAttempt(1000, 0, true);
    Race::ObserveAttempt(2000, 0, true); // Start respawn treated as a full restart.
    Race::ObserveAttempt(2000, 2, true);
    Race::CreditRestart();
    Race::CreditRestart(); // Several Char frames before countdown.
    if (visit[2] != 1) throw("Give up was not credited immediately");
    Race::ObserveAttempt(2000, 2, true); // Stale telemetry from abandoned attempt.
    Race::ObserveAttempt(3000, 0, true); // Give up after CP2.
    Race::ObserveAttempt(3000, 0, true);
    Race::runningSegment = -1; // Finish disarms attribution.
    Race::ObserveAttempt(4000, 0, true);
    if (visit[0] != 1 || visit[2] != 1 || visitRestarts != 2 || matched != 3)
        throw("Restart attribution failed");
    Race::runningSegment = -1;
    mapUid = "";
    Store::Load();
    Race::Detach();
    print("Replay OK: baselines, CPs, consecutive requests, wobble, gaps, resets, GS matching, SQLite reload");
}
