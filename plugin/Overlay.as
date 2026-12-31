void RenderMenu() {
    if (UI::MenuItem("Grinding Stats Extended", "", ShowOverlay)) ShowOverlay = !ShowOverlay;
}

void DrawSegments(const uint64[] &in counts) {
    uint64 total = Sum(counts);
    uint64 restarts = SessionOnly ? visitRestarts : totalRestarts;
    UI::Text("Recorded: " + total + "  (" + (total - restarts) + " respawns, " + restarts + " restarts)");
    uint64 gs = General::Respawns(false);
    if (gs >= matched) UI::Text("GS without confirmed CP (all time): " + (gs - matched));
    else UI::Text("GS history changed: coverage unavailable");
    uint64 peak = 0;
    for (uint i = 0; i < counts.Length; i++)
        if (counts[i] > peak) peak = counts[i];
    for (uint i = 0; i < counts.Length; i++) {
        if (!ShowEmptySegments && counts[i] == 0) continue;
        float fraction = total == 0 ? 0.0f : float(counts[i]) / float(total);
        string label = SegmentName(i) + "  |  " + counts[i] + "  ("
            + Text::Format("%.1f", 100.0f * fraction) + "%)";
        if (peak > 0 && counts[i] == peak) label += "  * most";
        if (ShowBars) UI::ProgressBar(fraction, vec2(-1, 0), label);
        else UI::Text(label);
    }
}

void Render() {
    if (!ShowOverlay || (OnlyWithOpenplanet && !UI::IsOverlayShown())) return;
    if (mapUid.Length == 0 && failure.Length == 0) return;
    UI::SetNextWindowSizeConstraints(320, 0, 1000, 640);
    if (UI::Begin("Grinding Stats Extended", ShowOverlay,
        UI::GetDefaultWindowFlags() | UI::WindowFlags::AlwaysAutoResize)) {
        if (failure.Length > 0) UI::TextWrapped("Tracking paused: " + failure);
        else {
            UI::Text(Race::status);
            if (ShowGeneral) General::Draw();
            if (ShowSegments && UI::CollapsingHeader("Checkpoint respawns")) {
                SessionOnly = UI::Checkbox("This visit only", SessionOnly);
                if (SessionOnly) DrawSegments(visit);
                else DrawSegments(history);
            }
        }
    }
    UI::End();
}
