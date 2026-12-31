string mapUid;
uint64[] history;
uint64[] visit;
uint64 matched;
uint64 totalRestarts;
uint64 visitRestarts;

void EnsureSegment(uint cp) {
    if (history.Length <= cp) {
        history.Resize(cp + 1);
        visit.Resize(cp + 1);
    }
}

void Record(uint cp, uint count, bool confirmed) {
    Store::Add(cp, count, confirmed);
    EnsureSegment(cp);
    history[cp] += count;
    visit[cp] += count;
    if (confirmed) {
        matched++;
    }
}

void Confirm(uint cp) {
    Store::ConfirmOne(cp);
    matched++;
}

void RecordRestart(uint cp) {
    Store::AddRestart(cp);
    EnsureSegment(cp);
    history[cp]++;
    visit[cp]++;
    totalRestarts++;
    visitRestarts++;
}
