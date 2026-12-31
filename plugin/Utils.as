string SegmentName(uint checkpoint) {
    return checkpoint == 0 ? "Start" : "CP" + checkpoint;
}

uint64 Sum(const uint64[] &in counts) {
    uint64 result = 0;
    for (uint index = 0; index < counts.Length; index++) {
        result += counts[index];
    }
    return result;
}
