namespace General {
    uint64 Respawns(bool sessionOnly) {
        return sessionOnly ? GrindingStats::GetSessionRespawns() : GrindingStats::GetTotalRespawns();
    }

    void Draw() {
        UI::Text("Grinding Stats        Total  /  Session");
        UI::Text("Time       " + Time::Format(GrindingStats::GetTotalTime(), false)
            + "  /  " + Time::Format(GrindingStats::GetSessionTime(), false));
        UI::Text("Respawns   " + Respawns(false) + "  /  " + Respawns(true));
        UI::Text("Resets     " + GrindingStats::GetTotalResets() + "  /  " + GrindingStats::GetSessionResets());
        UI::Text("Finishes   " + GrindingStats::GetTotalFinishes() + "  /  " + GrindingStats::GetSessionFinishes());
    }
}
