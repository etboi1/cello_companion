# 01: Test target + Music calculations, wired into the Tuner UI

**What to build:** Add the Swift Testing unit test target and the pure Music calculations module, then use it from the existing Tuner screens. Converting between frequency and Pitch (and cents offset) at any Reference pitch, naming Pitch classes, and the range rules all come from one tested place. The Detect reference-pitch picker and the Play Drone octave stepper stop hard-coding these values and use the module instead. Detect still shows a sample reading until ticket 02.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] A unit test target (Swift Testing) exists and runs from Xcode
- [x] Frequency + Reference pitch → nearest Pitch + cents offset, correct at 440, 415, and 445 Hz
- [x] Pitch + Reference pitch → frequency, round-tripping with the above
- [x] Pitch classes are always named with sharps (C#, never Db), and Pitches include the octave (e.g. "C2")
- [x] Range rules: Detect C2–C7, organ Drone timbre C2–C7, cello Drone timbre C2–B5
- [x] "In tune" is within ±5 cents (boundary tested); the needle range is clamped to ±50 cents
- [x] Reference pitch range is 415–445 Hz, defaulting to 440
- [x] The Detect reference picker and the Drone octave stepper use these rules (the stepper is limited by the selected Drone timbre's range)
