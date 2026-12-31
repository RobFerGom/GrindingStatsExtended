string SegmentName(uint cp) {
    return cp == 0 ? "Start" : "CP" + cp;
}

uint64 Sum(const uint64[] &in counts) {
    uint64 result = 0;
    for (uint i = 0; i < counts.Length; i++) result += counts[i];
    return result;
}
