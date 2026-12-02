# 03: Drone (organ timbre) through the Audio coordinator

**What to build:** Play Drone actually sounds. The user picks a Pitch class and octave and starts a sustained Drone in a synthesized organ timbre, derived from the current Reference pitch. The Drone keeps playing across tab changes and shows a "now playing" indicator that can stop it from anywhere. The chosen Drone timbre is remembered between launches.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Starting the Drone plays the selected Pitch in the organ timbre across C2–C7
- [ ] Drone frequency follows the Reference pitch
- [ ] Changing Pitch class or octave while droning changes the sounding Pitch without clicks
- [ ] The Drone keeps playing when switching tabs; a "now playing" indicator is visible and can stop it from any tab
- [ ] The Drone timbre setting persists across launches (device-local)
- [ ] Coordinator tests (fake audio) cover: changing tabs leaves the Drone playing; Detect does not run while the Drone plays
