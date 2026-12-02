# 03: Drone (organ timbre) through the Audio coordinator

**What to build:** Play Drone actually sounds. The user picks a Pitch class and octave and starts a sustained Drone in a synthesized organ timbre, derived from the current Reference pitch. The Drone keeps playing across tab changes and shows a "now playing" indicator that can stop it from anywhere. The chosen Drone timbre is remembered between launches.

**Blocked by:** 02

**Status:** ready-for-agent

- [x] Starting the Drone plays the selected Pitch in the organ timbre across C2–C7
- [x] Drone frequency follows the Reference pitch
- [x] Changing Pitch class or octave while droning changes the sounding Pitch without clicks
- [x] The Drone keeps playing when switching tabs; a "now playing" indicator is visible and can stop it from any tab
- [x] The Drone timbre setting persists across launches (device-local)
- [x] Coordinator tests (fake audio) cover: changing tabs leaves the Drone playing; Detect does not run while the Drone plays

## Comments

- Implemented. The Drone Pitch, timbre, and Reference pitch now live in the audio coordinator (the Reference pitch and timbre are still remembered between launches under the same keys), so the Drone keeps playing and the screen stays in sync across tab changes. The default timbre is now organ.
- Verified in the Simulator by listening to the output mix: the Drone rendered at 220.0 Hz, glided to 330.0 Hz, and faded to silence on stop.
- Until ticket 04, choosing the cello timbre still plays the organ sound.
- Not yet checked by hand: how the organ sounds, and the now-playing bar on each tab.
