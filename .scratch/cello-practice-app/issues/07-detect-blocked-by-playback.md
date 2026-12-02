# 07: Detect blocked by playback

**What to build:** Opening Detect while the Drone and/or Metronome is playing shows a popup naming what's playing ("Stop the metronome to tune", "Stop the drone to tune", or both). It offers Stop & Tune (stop playback, start Detect), Go to Drone (switch to Play Drone), and Cancel (stay on Detect with listening off). After Cancel, the gauge is greyed out with a "Start tuning" button that brings the popup back. The popup appears every time Detect opens while something is playing.

**Blocked by:** 03, 05

**Status:** ready-for-agent

- [ ] Opening Detect with the Metronome, the Drone, or both playing raises the popup naming exactly what's playing
- [ ] Stop & Tune stops all playback and Detect starts listening
- [ ] Go to Drone selects Play Drone (playback keeps going)
- [ ] Cancel leaves Detect off with a greyed gauge and a "Start tuning" button that re-raises the popup
- [ ] The popup reappears every time Detect is opened while something plays
- [ ] Coordinator tests (fake audio) cover each of these scenarios
