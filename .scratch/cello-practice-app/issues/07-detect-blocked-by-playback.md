# 07: Detect blocked by playback

**What to build:** Opening Detect while the Drone and/or Metronome is playing shows a popup naming what's playing ("Stop the metronome to tune", "Stop the drone to tune", or both). It offers Stop & Tune (stop playback, start Detect), Go to Drone (switch to Play Drone), and Cancel (stay on Detect with listening off). After Cancel, the gauge is greyed out with a "Start tuning" button that brings the popup back. The popup appears every time Detect opens while something is playing.

**Blocked by:** 03, 05

**Status:** ready-for-agent

- [x] Opening Detect with the Metronome, the Drone, or both playing raises the popup naming exactly what's playing
- [x] Stop & Tune stops all playback and Detect starts listening
- [x] Go to Drone selects Play Drone (playback keeps going)
- [x] Cancel leaves Detect off with a greyed gauge and a "Start tuning" button that re-raises the popup
- [x] The popup reappears every time Detect is opened while something plays
- [x] Coordinator tests (fake audio) cover each of these scenarios

## Comments

- Implemented. The popup is driven by the coordinator: it names exactly what's playing, Stop & Tune stops the Drone and Metronome and starts Detect (tested), Cancel leaves Detect off (tested), and reopening Detect while something plays is blocked again (tested). Still to check by hand in the Simulator: the popup buttons, Go to Drone, and the greyed gauge's "Start tuning" button.
