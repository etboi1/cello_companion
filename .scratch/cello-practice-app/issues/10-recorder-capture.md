# 10: Recorder (capture only)

**What to build:** The Record button on a Practice Note opens the full-screen recorder, which actually records. The user sees the microphone input level, can start, pause, resume, and stop, then plays the take back on the recorder screen. Discard (with confirmation) throws it away. Through the Audio coordinator, only one thing uses the microphone at a time: Detect can't run during a Recording, and the Metronome may keep playing. Saving to the journal comes in ticket 11.

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] Recorder is full screen and can't be left accidentally mid-recording
- [ ] Records `.m4a` with a live input level meter; start, pause, resume, stop work
- [ ] After stop, the take plays back on the recorder screen
- [ ] Discard asks for confirmation, then deletes the local file and closes the recorder
- [ ] Coordinator tests (fake audio): while a Recording is active Detect can't start; Metronome + Recording is allowed
- [ ] Metronome audible during recording verified by hand once ticket 05 lands
