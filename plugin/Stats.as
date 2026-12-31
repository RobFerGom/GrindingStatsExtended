string mapUid;
uint64[] history;
uint64[] visit;
uint64 matched;
uint64 totalRestarts;
uint64 visitRestarts;

void EnsureSegment(uint checkpoint) {
    if (history.Length <= checkpoint) {
        history.Resize(checkpoint + 1);
        visit.Resize(checkpoint + 1);
    }
}

void Record(uint checkpoint, uint count, bool confirmed) {
    Store::Add(checkpoint, count, confirmed);
    EnsureSegment(checkpoint);
    history[checkpoint] += count;
    visit[checkpoint] += count;
    if (confirmed) {
        matched++;
    }
}

void Confirm(uint checkpoint) {
    Store::ConfirmOne(checkpoint);
    matched++;
}

void RecordRestart(uint checkpoint) {
    Store::AddRestart(checkpoint);
    EnsureSegment(checkpoint);
    history[checkpoint]++;
    visit[checkpoint]++;
    totalRestarts++;
    visitRestarts++;
}
