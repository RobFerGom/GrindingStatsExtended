string failure;

void Main() {
    try {
        Store::Open();
        while (true) {
            Race::Tick();
            yield();
        }
    } catch {
        failure = getExceptionInfo();
        error("Tracking paused: " + failure);
    }
}

