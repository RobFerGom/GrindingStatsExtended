
# Grinding Stats Extended

An independent Openplanet plugin for Trackmania 2020 that extends Grinding Stats with detailed checkpoint-based hunting statistics.

Identify the most challenging sections of a map by tracking respawns and voluntary race restarts (Give Ups) after each checkpoint, while displaying the original statistics provided by Grinding Stats.

## Features

- Respawns per checkpoint.
- Give Ups and voluntary race restarts per checkpoint.
- Start / CP0 tracking.
- Historical and current visit statistics.
- Visual bars and percentages for each map segment.
- Automatic identification of the most challenging segments.
- Integration with Grinding Stats through its public API.
- Persistent statistics using SQLite.
- Automatic map identification through Map UID.
- Customizable overlay.
- Multilap support using race-wide checkpoint order.

The plugin does not modify gameplay, physics, player inputs or race results.

## Dependencies

- Openplanet.
- Grinding Stats (tested with version 2.1.12).

Grinding Stats Extended is a companion plugin, not a fork of Grinding Stats.

It uses the public API exported by Grinding Stats and does not modify or directly access its internal storage.

MLHook and MLFeed Race Data are not required.

## Installation

### Development installation

Clone or download this repository.

The development installation uses a directory junction between the project's `plugin` directory and:

`%USERPROFILE%\OpenplanetNext\Plugins\GrindingStatsExtended`

Run the following command from the project root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Local.ps1
```

After modifying the source code, reload the plugin through:

**Developer → Reload plugin → Grinding Stats Extended**

There is no need to copy or package the source files after every modification.

Do not move the project without removing and recreating the directory junction.

### Unsigned development builds

Unsigned builds require Openplanet Developer signature mode.

In Openplanet 1.29.20:

1. Press F3.
2. Open Openplanet → Signature Mode → Developer.
3. If necessary, select Developer → Load plugin → Grinding Stats Extended.

Developer mode requires compatible access and may activate School Mode, restricting online gameplay and leaderboard submissions.

A signed release is required for normal online use without these development restrictions.

### Uninstallation

To remove the development directory junction:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Local.ps1 -Action Uninstall
```

Uninstallation preserves the source code and recorded statistics. The script refuses to remove unrelated destinations.

## How it works

The plugin combines general statistics provided by Grinding Stats with its own checkpoint-based statistics.

Both normal respawns and voluntary race restarts are included in the checkpoint breakdown, since either action may indicate a mistake during a run.

For example:

| Segment | Recorded events |
|---|---:|
| Start → CP1 | 150 |
| CP1 → CP2 | 200 |
| CP2 → CP3 | 80 |
| CP3 → CP4 | 620 |
| CP4 → Finish | 450 |
| Total | 1500 |

If a player passes CP1 and performs a respawn or voluntarily abandons the run before reaching CP2, the event is assigned to CP1.

The section before the first checkpoint is represented as Start (CP0).

## Understanding the statistics

### Grinding Stats — Total / Session

Displays the eight live statistics provided by the Grinding Stats API:

- Total hunting time.
- Session hunting time.
- Total respawns.
- Session respawns.
- Total resets.
- Session resets.
- Total finishes.
- Session finishes.

Grinding Stats defines its own session boundaries and determines which time is considered playing time.

### Last checkpoint

Displays the ordinal of the latest checkpoint reached during the current attempt.

The plugin tracks changes to `CurrentLaunchedRespawnLandmarkIndex` on the local player's vehicle, even when `RaceWaypointTimes` is empty.

Timed waypoints are used when available.

If the plugin is loaded during an attempt without reliable checkpoint information, it waits for the next attempt.

On maps containing waypoints without physical respawn locations or exposed timing data, only identifiable respawn points are distinguished.

### Checkpoint respawns

Displays the historical breakdown of recorded events by checkpoint.

- Start represents the section before CP1.
- CP1 represents the section after CP1 and before the next checkpoint or finish.
- Subsequent checkpoints follow the same logic.

The **This visit only** option displays events recorded since entering the map or reloading the plugin.

Restarting an attempt does not reset the current visit.

Bars and percentages are calculated using the total number of recorded events in the selected view.

The `* most` indicator identifies the segment with the highest number of events, including ties.

### Recorded

Displays the combined number of recorded respawns and race restarts, while keeping their individual subtotals separate.

Voluntary Give Ups are assigned to the segment being abandoned.

If a game mode converts a respawn before CP1 into a new attempt, the event may be recorded as a restart in Start (CP0).

Version 0.1.5 enables restart detection in online Time Attack as well as local modes.

Online restart detection remains experimental until verified through actual multiplayer gameplay. Server-triggered restarts may be difficult to distinguish from voluntary Give Ups.

### GS without confirmed CP (all time)

Displays the current historical respawn total provided by Grinding Stats minus the events that Grinding Stats Extended has successfully matched.

This includes:

- Respawns recorded before installing the extension.
- Periods during which tracking was unavailable.
- Events that could not be reliably matched.

This value is not a fixed installation-date baseline, nor is it simply the difference between both plugins' total respawn counters.

If the Grinding Stats total falls below the number of confirmed matches, coverage is displayed as unavailable.

The Grinding Stats API does not expose unique event identifiers or notifications for imported or restored statistics.

## Overlay settings

By default, the overlay is only visible while the Openplanet overlay (F3) is open.

To display it while driving:

1. Press F3.
2. Open Openplanet → Settings → Grinding Stats Extended.
3. Disable **Only show when the Openplanet overlay (F3) is open**.

The overlay can be hidden completely using **Show overlay** or the Plugins menu without stopping statistics collection.

Additional settings allow users to hide:

- Segments with zero recorded events.
- Comparison bars.
- Individual statistics sections.

The window height adjusts to its content. Long checkpoint lists are scrollable.

## Supported game modes

| Game mode | Status |
|---|---|
| Local maps | Supported by implementation |
| Local campaign | Supported by implementation |
| Local training | Supported by implementation |
| Online Time Attack | Experimental |
| Rounds | Not supported |
| Cup | Not supported |
| Royal | Not supported |
| Platform | Not supported |
| Spectator mode | Tracking disabled |
| Map editor | Tracking disabled |

The explicitly recognized game modes are:

- `TM_PlayMap_Local`
- `TM_Campaign_Local`
- `TM_Training_Local`
- `TM_TimeAttack_Online`

Tracking requires access to the local player and the necessary race data.

Custom game modes and unrecognized scripts are not enabled.

The supported modes listed above describe the current implementation, not a certification of successful gameplay testing in every mode.

## Event detection

The plugin reads `CSmScriptPlayer.Score.NbRespawnsRequested` for the local player during each race frame.

The highest observed counter value is retained for the current attempt.

For example, a counter sequence of `5 → 4 → 5` does not generate a duplicate event.

When the player or `StartTime` changes, the first observation is used as a baseline.

Restarting a race, reconnecting or loading the plugin during an existing attempt does not import previous events.

If the checkpoint and respawn counter change within the same observation, their order cannot be reliably determined. The ambiguous increment is discarded rather than assigned to an incorrect checkpoint.

Events are not extrapolated during interruptions in race observation.

### Grinding Stats synchronization

Grinding Stats 2.1.12 applies a temporal filter to certain rapid respawn requests.

The extension compares individual increments against a single increment in the Grinding Stats session counter during the same or following observation.

Ambiguous matches remain unconfirmed.

The extension stores its own events immediately, without waiting for confirmation from Grinding Stats.

### Multiplayer tracking

The plugin tracks the local player rather than other players on the server.

Tracking is disabled while spectating.

Online Time Attack restart detection was enabled in version 0.1.5 and requires further testing.

In particular, voluntary Give Ups must be distinguished from automatic server restarts, map transitions and other externally triggered race transitions.

## Multilap and special maps

Multilap maps use race-wide checkpoint order rather than lap-relative checkpoint numbering.

Grouped checkpoints, alternative routes and waypoints without physical respawn locations represent progression steps recognized by the game, rather than individual blocks identified by position.

Different routes reaching the same checkpoint ordinal are aggregated.

The plugin cannot determine the exact physical block to which a vehicle was teleported or detect requests that are not exposed by the game.

## Data storage

Grinding Stats Extended stores its own statistics in a local SQLite database.

The database is accessed through:

`IO::FromStorageFolder("segments.sqlite")`

Default Windows location:

`%USERPROFILE%\OpenplanetNext\PluginStorage\GrindingStatsExtended\segments.sqlite`

Statistics are associated with the unique Map UID, allowing historical data to be recovered when returning to the same map.

### Database structure

Current schema version:

`PRAGMA user_version=2`

The migration from version 1 preserves the `segments` table and adds the `restarts` table.

Both tables use `(uid, cp)` as their key.

- `segments.n`: recorded respawns.
- `restarts.n`: recorded race restarts.
- `segments.matched`: confirmed matches with Grinding Stats respawns.

Current visit statistics are maintained in memory.

Each database increment is atomic.

Unknown database versions or storage errors pause tracking to prevent incorrect or corrupted statistics.

The plugin does not modify the original Grinding Stats database or historical files.

## Project structure

```text
GrindingStatsExtended/
├── plugin/
│   ├── info.toml
│   ├── Main.as
│   ├── General.as
│   ├── Race.as
│   ├── Stats.as
│   ├── Storage.as
│   ├── Overlay.as
│   ├── Settings.as
│   └── Utils.as
├── scripts/
│   └── Local.ps1
├── tests/
│   ├── check.py
│   └── Replay.as
├── AGENTS.md
└── README.md
```

| File | Responsibility |
|---|---|
| `info.toml` | Plugin metadata and dependencies |
| `Main.as` | Initialization, main loop and error handling |
| `General.as` | Grinding Stats API integration |
| `Race.as` | Race context, local player identification and event detection |
| `Stats.as` | Historical and current visit counters |
| `Storage.as` | SQLite persistence |
| `Overlay.as` | Graphical interface |
| `Settings.as` | User preferences |
| `Utils.as` | Labels, totals and utility functions |
| `Local.ps1` | Development installation and uninstallation |
| `check.py` | Static and SQLite verification |
| `Replay.as` | Synthetic AngelScript event tests |

## Packaging

To create an Openplanet plugin package, run the following commands from the project root:

```powershell
Compress-Archive -Path .\plugin\* -DestinationPath .\GrindingStatsExtended.zip
Rename-Item .\GrindingStatsExtended.zip GrindingStatsExtended.op
```

The package must contain `info.toml` and the AngelScript source files directly at its root.

Development scripts, tests and repository documentation are not required inside the package.

Packaging does not sign the plugin.

## Testing

Previous development builds were compiled and loaded successfully in Trackmania using Openplanet 1.29.20.

`tests/Replay.as` was executed separately using the same AngelScript engine and an in-memory SQLite database.

Synthetic tests covered:

- Loading during an existing attempt.
- CP0 and CP1 tracking.
- Consecutive respawn requests.
- Counter oscillations.
- Observation interruptions.
- Ambiguous checkpoint transitions.
- Race restarts.
- Immediate and delayed Grinding Stats matching.
- Statistics retrieval by Map UID.

Static and database checks can be executed with:

```bash
python tests/check.py
```

These checks verify the installed APIs, database reopening, map isolation and transaction rollback using a temporary database.

The tests do not add events to the player's real historical statistics.

The online restart changes introduced in version 0.1.5 have not yet been validated through actual multiplayer gameplay.

### Manual testing checklist

- [ ] Enter a local map with at least two checkpoints.
- [ ] Verify that Last checkpoint initially displays Start.
- [ ] Perform a normal respawn before CP1.
- [ ] Verify that the Start counter increases once.
- [ ] Pass CP1 without increasing the event counter.
- [ ] Perform two respawns before CP2.
- [ ] Verify that the CP1 counter increases twice.
- [ ] Perform a Give Up after CP2.
- [ ] Verify that CP2 and the restart subtotal increase once.
- [ ] Finish a run without recording an additional restart.
- [ ] Change maps and verify historical statistics are preserved.
- [ ] Restart Trackmania and verify data persistence.
- [ ] Reload the plugin during an attempt without duplicating events.
- [ ] Repeat respawn and Give Up tests in an online Time Attack server.
- [ ] Verify that server-triggered restarts do not create false events.
- [ ] Verify that automatic map transitions do not create false events.

## Known limitations

- Historical checkpoint statistics cannot be reconstructed for events recorded before installing the extension.
- Ambiguous events may be discarded to avoid incorrect checkpoint attribution.
- Online Give Up detection requires further validation.
- Server-triggered race restarts may produce false positives.
- Custom game modes are not currently supported.
- Alternative routes sharing the same checkpoint ordinal are aggregated.
- Multilap statistics are not separated by individual lap.
- Changes to the Grinding Stats public API may require compatibility updates.
- Unsigned development builds may be restricted from normal online gameplay.

## Roadmap

Potential future improvements:

- Improved online restart detection.
- Support for additional game modes.
- Lap-specific statistics.
- Physical checkpoint identification for branching maps.
- Extended hunting analysis.

## References

- [Grinding Stats](https://github.com/drekdrek/grinding-stats)
- [Grinding Stats — Referenced revision](https://github.com/drekdrek/grinding-stats/tree/d879f645732c6522a58317e2a5de8eaaf6119eea)
- [MLFeed Race Data](https://github.com/XertroV/tm-mlfeed-race-data)
- [MLFeed — Referenced revision](https://github.com/XertroV/tm-mlfeed-race-data/tree/d40735e9f6733a6b57f4536ac014dec4be0b3045)
- [Openplanet — Writing plugins](https://openplanet.dev/docs/tutorials/writing-plugins)
- [Openplanet — Plugin manifest](https://openplanet.dev/docs/reference/info-toml)
- [Openplanet — Signature modes](https://openplanet.dev/docs/tutorials/signature-modes)

Additional API verification was performed using `Openplanet.h`, `OpenplanetCore.json` and the exports of the installed Grinding Stats package.

## Credits

Thanks to the developers of Grinding Stats, MLFeed and Openplanet for their work and publicly available documentation.

Grinding Stats Extended is an independent companion plugin and is not officially affiliated with Grinding Stats, Openplanet, Nadeo or Ubisoft.

## License

This project is licensed under the MIT License.
See the [LICENSE](LICENSE) file for details.
