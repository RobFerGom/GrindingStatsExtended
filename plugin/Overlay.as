void RenderMenu() {
    if (UI::MenuItem("Grinding Stats Extended", "", ShowOverlay)) {
        ShowOverlay = !ShowOverlay;
    }
}

void DrawSegments(const uint64[] &in counts) {
    uint64 total = Sum(counts);
    uint64 restarts = SessionOnly ? visitRestarts : totalRestarts;

    UI::Text("Recorded: " + total + "  (" + (total - restarts) + " respawns, " + restarts + " restarts)");

    uint64 grindingStatsTotal = General::Respawns(false);

    if (grindingStatsTotal >= matched) {
        UI::Text("GS without confirmed CP (all time): " + (grindingStatsTotal - matched));
    }
    else {
        UI::Text("GS history changed: coverage unavailable");
    }

    uint64 highestCount = 0;

    for (uint checkpoint = 0; checkpoint < counts.Length; checkpoint++) {
        if (counts[checkpoint] > highestCount) {
            highestCount = counts[checkpoint];
        }
    }

    for (uint checkpoint = 0; checkpoint < counts.Length; checkpoint++) {
        if (!ShowEmptySegments && counts[checkpoint] == 0) {
            continue;
        }

        float eventFraction = total == 0 ? 0.0f : float(counts[checkpoint]) / float(total);

        string label = SegmentName(checkpoint) + "  |  " + counts[checkpoint] + "  ("
            + Text::Format("%.1f", 100.0f * eventFraction) + "%)";

        if (highestCount > 0 && counts[checkpoint] == highestCount) {
            label += "  * most";
        }

        if (ShowBars) {
            UI::ProgressBar(eventFraction, vec2(-1, 0), label);
        }
        else {
            UI::Text(label);
        }
    }
}

void Render() {
    if (!ShowOverlay || (OnlyWithOpenplanet && !UI::IsOverlayShown())) {
        return;
    }
    if (mapUid.Length == 0 && failure.Length == 0) {
        return;
    }

    UI::SetNextWindowSizeConstraints(320, 0, 1000, 640);

    if (UI::Begin("Grinding Stats Extended", ShowOverlay,
        UI::GetDefaultWindowFlags() | UI::WindowFlags::AlwaysAutoResize)) {

        if (failure.Length > 0) {
            UI::TextWrapped("Tracking paused: " + failure);
        }
        else {
            UI::Text(Race::status);

            if (ShowGeneral) {
                General::Draw();
            }

            if (ShowSegments && UI::CollapsingHeader("Checkpoint respawns")) {
                SessionOnly = UI::Checkbox("This visit only", SessionOnly);

                if (SessionOnly) {
                    DrawSegments(visit);
                }
                else {
                    DrawSegments(history);
                }
            }
        }
    }
    UI::End();
}
