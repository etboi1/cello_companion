# Spec: Cello Practice App

Status: ready-for-agent

## Problem Statement

Cellists practicing on their own juggle several separate tools: a tuner app, a drone or tone-generator app, a metronome app, a voice-memo app to record themselves, and a notebook or notes app to track what they worked on. Switching between them breaks focus, the tools aren't built for the cello's range, and their practice notes and recordings end up scattered across apps with no link between "what I wrote about Tuesday's session" and "what Tuesday's session sounded like."

## Solution

A single iOS app for cellists with three tabs:

- **Tuner**: Detect the pitch being played and show how far it is from in tune against an adjustable reference pitch, or Play Drone to sustain a chosen pitch in an organ or cello timbre.
- **Metronome**: time signature, subdivision, per-beat sounds, tempo, and tap tempo, and it keeps playing while the user moves around the app.
- **Notes**: a journal of Practice Notes, each holding its own Recordings, saved to the user's account in the cloud so they're backed up and available after reinstalling.

The Tuner and Metronome work without an account and offline. The journal requires an email/password login.

## User Stories

### Launch

1. As a cellist, I want the app to open straight to the Tuner listening in Detect mode, so that I can tune the moment I pick up my instrument.
2. As a cellist, I want nothing else (drone, metronome, recording) running when the app opens, so that Detect works immediately without interference.
3. As a cellist, I want the loading screen to show only while the app is actually starting up, so that I'm not made to wait for no reason.
4. As a cellist, I want a bottom navigation bar with Tuner, Metronome, and Notes, so that I can move between tools in one tap.

### Tuner: Detect

5. As a cellist, I want the app to detect the pitch I'm playing, so that I can see which pitch I'm closest to.
6. As a cellist, I want the detected pitch shown with its octave in large type (e.g. "C2"), so that I can tell my open C string from the C an octave up.
7. As a cellist, I want to see the detected frequency in Hz, so that I have a precise readout.
8. As a cellist, I want a needle showing how many cents sharp or flat I am, within ±50 cents, so that I know which way to adjust and by how much.
9. As a cellist, I want the display to turn green when I'm within ±5 cents, so that I know at a glance when I'm in tune.
10. As a cellist, I want pitch classes always named with sharps (C#, never Db), so that the display is consistent.
11. As a cellist, I want Detect to cover C2 through C7, so that it handles everything from my lowest open string to high thumb-position passages.
12. As a cellist, I want to see the current reference pitch on the Detect screen and tap it to change it, so that I can tune to whatever my ensemble uses.
13. As a cellist, I want to set the reference pitch anywhere from 415 Hz to 445 Hz, so that I can tune for baroque pitch or modern orchestras.
14. As a cellist, I want the reference pitch to default to 440 Hz, so that the common case needs no setup.
15. As a cellist, I want the app to remember my reference pitch between launches, so that I don't have to reset it every time I open the app.
16. As a cellist, I want Detect to listen only while the Detect view is on screen, so that the microphone isn't on when I'm not tuning.

### Tuner: Detect blocked by playback

17. As a cellist, if I open Detect while the drone or metronome is playing, I want a popup telling me "Stop the metronome to tune" / "Stop the drone to tune" (or both), so that I understand why Detect isn't listening.
18. As a cellist, I want a "Stop & Tune" button on that popup, so that I can stop whatever is playing and start tuning in one tap.
19. As a cellist, I want a "Go to Drone" button on that popup, so that I can tune by ear against the drone instead.
20. As a cellist, I want a "Cancel" button on that popup that leaves me on Detect with listening off, so that I can keep the metronome or drone going.
21. As a cellist, after cancelling, I want the gauge greyed out with a "Start tuning" button that brings the popup back, so that I can tune later without leaving the screen.
22. As a cellist, I want the popup to appear every time I open Detect while something is playing, so that Detect never silently fails.

### Tuner: Play Drone

23. As a cellist, I want to switch between Detect and Play Drone with a toggle at the top of the Tuner, so that both modes are one tap apart.
24. As a cellist, I want to pick a pitch class from a 12-button grid, so that I can choose the drone pitch quickly.
25. As a cellist, I want an octave stepper, so that I can drone the pitch in the register I'm playing.
26. As a cellist, I want to choose an organ or cello drone timbre, so that I can practice against whichever sound I prefer.
27. As a cellist, I want the organ drone to cover C2–C7 and the cello drone to cover C2–B5, so that each timbre stays within a range where it sounds right.
28. As a cellist, I want the octave stepper limited to the selected timbre's range, so that I can't pick a pitch the timbre doesn't support.
29. As a cellist, I want the app to remember my drone timbre between launches, so that my preference sticks.
30. As a cellist, I want the drone to keep playing when I switch tabs, so that I can, for example, open my Practice Notes while droning.
31. As a cellist, I want a "now playing" indicator while the drone is on, so that I can see it's running and stop it from anywhere.

### Metronome

32. As a cellist, I want the metronome to start at 4/4, 100 BPM, no subdivision every time I open the app, so that it starts from a predictable state.
33. As a cellist, I want to choose a time signature (4/4, 3/4, 2/4, 6/8, 3/8, and similar), so that the metronome matches my piece.
34. As a cellist, in 6/8 I want every eighth note to click with beats 1 and 4 accented, so that I feel the compound meter.
35. As a cellist, in 3/8 I want every eighth note to click with beat 1 accented, so that the bar is clear.
36. As a cellist, I want to choose a subdivision (none, 2, 3, or 4 per beat), so that I can practice rhythms precisely.
37. As a cellist, I want a row of beat blocks showing each beat in the bar, so that I can see where I am in the bar.
38. As a cellist, I want to tap a beat block to cycle it through accent, normal, and silent, so that I can shape the click pattern.
39. As a cellist, I want the first beat accented by default, so that I hear the downbeat.
40. As a cellist, I want to set the tempo from 30 to 300 BPM with − / + buttons, so that I can practice slowly or at performance tempo.
41. As a cellist, I want to tap a tempo, with the BPM set from the average of my last 4 taps, so that I can match a tempo I have in my head.
42. As a cellist, when I stop tapping I want the tempo to stay at the last tapped value, so that my tapped tempo isn't lost.
43. As a cellist, when I start tapping again after a pause, I want a fresh average, so that the old gap doesn't skew the new tempo.
44. As a cellist, I want the metronome to keep playing when I switch tabs, so that I can record myself with it.
45. As a cellist, I want a "now playing" indicator while the metronome runs, so that I can stop it from anywhere.

### Accounts

46. As a cellist, I want to sign up with an email, password, and display name, so that my journal is saved to my own account.
47. As a cellist, I want to log in with email and password, so that I can reach my journal.
48. As a cellist, I want tapping the Notes tab to prompt me to log in if I'm not logged in, so that the Tuner and Metronome stay usable without an account.
49. As a cellist, I want to stay logged in between launches, so that I don't have to log in every time.
50. As a cellist, I want a "forgot password" option that emails me a reset link, so that I can recover my account.
51. As a cellist, I want a Log Out option in an account menu at the top left of Practice Notes, so that I can sign out on a shared device.
52. As a cellist, after logging out I want to land on the login screen inside the Notes tab, so that the Tuner and Metronome are unaffected.
53. As a cellist, I want only myself to be able to read or change my Practice Notes and Recordings, so that my journal is private.
53a. As a cellist, I want an account icon at the top left of every screen, offering Log In when I'm logged out (returning me to the screen I was on afterwards) and Log Out or Delete Account when I'm logged in, so that my account is always one tap away.
53b. As a cellist, I want to delete my account, after a warning and confirming my password, so that my account, Practice Notes, and Recordings are removed for good.
53c. As a cellist, I want a Settings button at the top right of every screen where I can choose Light, Dark, or Same as System Settings appearance and set the reference pitch, so that the app looks and tunes the way I like.

### Practice Notes

54. As a cellist, I want to see all my Practice Notes newest first, so that recent practice is at the top.
55. As a cellist, I want the list grouped under a header for each day, so that I can find a session by date.
56. As a cellist, I want each row to show the Practice Note's title, or its time of day if it has no title, so that I can tell same-day notes apart.
57. As a cellist, I want to create several Practice Notes on the same day, so that I can log separate sessions separately.
58. As a cellist, I want a "+" button at the bottom right to create a new Practice Note, so that starting a note is quick.
59. As a cellist, I want to give a Practice Note an optional title and a body, so that I can name important sessions but not have to.
60. As a cellist, I want to tap a Practice Note to open and edit it, so that I can add to it later.
61. As a cellist, I want my changes saved automatically when I tap back, so that I never lose writing by forgetting to save.
62. As a cellist, I want a new Practice Note I left completely empty to be discarded, so that my list isn't cluttered by accidental blanks.
63. As a cellist, I want a trash can icon at the top right of a Practice Note to delete it, so that I can remove notes I don't need.
64. As a cellist, I want a confirmation before deleting that warns me the note's Recordings will be deleted too, so that I don't lose recordings by accident.
65. As a cellist, I want to read and edit my Practice Notes while offline, with changes syncing later, so that I can journal in a practice room with no signal.

### Recordings

66. As a cellist, I want a Record button at the bottom right of a Practice Note, so that I can record myself as part of that session's entry.
67. As a cellist, I want the recorder to take over the full screen, so that I can't accidentally leave mid-recording.
68. As a cellist, I want to see the microphone's input level while recording, so that I know it's picking me up.
69. As a cellist, I want to start, pause, resume, and stop a recording, so that I can skip over breaks.
70. As a cellist, I want the metronome to be able to keep playing while I record, so that I can record myself playing in time.
71. As a cellist, after stopping I want to play the recording back on the recorder screen before deciding what to do with it, so that I only keep takes worth keeping.
72. As a cellist, I want to Save, Trim, or Discard the recording after stopping, so that I control what ends up in my journal.
73. As a cellist, I want Discard to ask for confirmation, so that I don't throw away a good take by mistake.
74. As a cellist, I want to Trim audio off the start and end of a recording, so that I can cut out the silence while I got set up.
75. As a cellist, I want a saved Recording to appear on its Practice Note with an automatic title like "Recording 2", so that I don't have to name every take.
76. As a cellist, I want to rename a Recording, so that I can label important takes.
77. As a cellist, I want to play a Recording from its Practice Note, so that I can hear past sessions.
78. As a cellist, I want to Trim a saved Recording from its Practice Note, so that I can tidy it up later.
79. As a cellist, I want to delete a single Recording from its Practice Note, so that I can remove bad takes without deleting the whole note.
80. As a cellist, if I'm offline I want the Save button to tell me a connection is needed, so that I'm never misled into thinking a Recording was saved.
81. As a cellist, I want my Recordings stored in the cloud, so that they survive reinstalling the app or switching phones.

### Microphone and playback rules

82. As a cellist, I want only one thing using the microphone at a time (Detect or a Recording), so that neither gets confused input.
83. As a cellist, I want Detect never to run while the drone, metronome, or a Recording is active, so that the tuner never reacts to the app's own sounds.

### Grader / developer

84. As the course grader, I want to open the project in Xcode, drop in the provided Firebase config file, and run it against the live backend, so that I can review the app end to end.
85. As the course grader, I want a README with the hosting platform, how to run locally, and which config/secrets are needed (with placeholders), so that I can set it up without guessing.

## Implementation Decisions

### Platform

- Native iOS app in SwiftUI, building on the existing Xcode project. Audio uses AVFoundation (AVAudioEngine for detection, drone, and metronome; recording and trimming via AVFoundation export).

### Hosting choice

- **Firebase** (see ADR-0001): Firebase Auth (email/password only, no third-party providers), Cloud Firestore for Practice Notes and Recording metadata, Cloud Storage for Firebase for audio files.
- The project needs the Blaze (pay-as-you-go) plan for Storage; usage stays within the no-cost allowance.
- Firestore offline persistence is enabled so Practice Notes can be read and edited offline.
- The demo runs from Xcode (Simulator or a device). The grader receives the project files plus the real Firebase config file separately; the repo contains only a placeholder example config.

### Entities

- **User**: id (the Firebase Auth uid), email (unique, login identifier), displayName, createdAt. Passwords live only in Firebase Auth; there is no password hash in our data.
- **Practice Note**: id, userId (owner), title (optional; the list falls back to the time of day), body, createdAt (groups the list by day), updatedAt.
- **Recording**: id, userId (owner), practiceNoteId (required; every Recording belongs to exactly one Practice Note), title (optional; auto-assigned "Recording N"), fileName (the audio object in Storage), durationSeconds, createdAt.
- Audio files are stored as `.m4a` under a per-user path in Storage, keyed by Recording id.
- **Settings** (device-local only, never in Firebase; stored with `@AppStorage`/UserDefaults): referenceA4Hz (default 440, range 415–445), droneTimbre (organ or cello), and appearance (Same as System Settings by default, or Light/Dark once chosen). Metronome state is deliberately not saved.
- **Deleting an account**: confirm the password (Firebase requires a recent login), then delete every Recording (audio, then document), every Practice Note, and the User document, then the Auth user. A wrong password stops before anything is deleted; it needs a connection.
- Firestore is not relational; foreign keys are document fields. Ownership is enforced by Firestore and Storage security rules: a user can read and write only documents and files whose userId is their own uid.

### CRUD flows

- **Create Practice Note**: "+" opens an empty note editor; it is persisted when the user leaves with any content. A new note that is still entirely empty on back is discarded and never written.
- **Read Practice Notes**: list of the user's notes, newest first, grouped by day (from createdAt); opening a note shows title, body, and its Recordings.
- **Update Practice Note**: edits to title/body autosave on back and bump updatedAt.
- **Delete Practice Note**: trash icon, then confirmation warning that its Recordings will be deleted, then delete the note document, every Recording document belonging to it, and each Recording's audio file in Storage.
- **Create Recording**: from a Practice Note → full-screen recorder → record/pause/resume/stop → preview playback → optional Trim → Save uploads the audio file, then writes the Recording document with an auto title. Save requires a connection; if offline, Save is unavailable with a message.
- **Read Recording**: listed on its Practice Note, with play.
- **Update Recording**: rename (title) or Trim (re-export the trimmed audio, replace the stored file, update durationSeconds).
- **Delete Recording**: delete its document and its audio file.

### Modules

- **Audio coordinator** (the audio rules model): the single observable model all screens use for Detect, Drone, Metronome, and Recording. It enforces the audio rules:
  - At launch, only Detect is on.
  - Only one microphone consumer at a time (Detect or a Recording).
  - Detect never runs while the Drone, Metronome, or a Recording is active.
  - Opening Detect while the Drone and/or Metronome is playing produces a "blocked" state naming what's playing, resolved by Stop & Tune, Go to Drone, or Cancel (Detect stays off, with a "Start tuning" affordance that re-raises the prompt).
  - The Drone and Metronome continue across tab changes and expose a "now playing" state for the indicator.
  - Detect runs only while the Detect view is visible.
  - The recorder is full-screen; the Metronome may run during a Recording.
  - Real audio input and output sit behind an interface so the coordinator can run against a fake.
- **Music calculations** (pure functions):
  - Frequency + reference pitch → nearest Pitch + cents offset; Pitch + reference pitch → frequency.
  - Sharps-only pitch class naming.
  - Range rules: Detect C2–C7, organ drone C2–C7, cello drone C2–B5.
  - "In tune" threshold: ±5 cents; needle range: ±50 cents.
  - Metronome click pattern from time signature + subdivision + beat sounds. In x/8 meters every eighth clicks, with default accents on beats 1 and 4 (6/8) or 1 (3/8). The first beat is accented by default.
  - In x/8 meters the tempo counts dotted quarters (the felt pulse), so 6/8 at 60 BPM is 2 seconds a bar; each beat block is one eighth, and a Subdivision splits each eighth. A silent beat also silences its Subdivision clicks.
  - Tempo range 30–300 BPM; default 4/4, 100 BPM, no subdivision.
  - Tap tempo: BPM is the average interval of the last 4 taps. After a 2-second pause the tempo holds its last value and the next tap starts a fresh average.
- **Pitch detector**: turns microphone audio into a frequency estimate, tuned for roughly 65 Hz (C2) to about 2093 Hz (C7). It sits behind the audio coordinator's input interface.
- **Drone player**: organ timbre synthesized; cello timbre from recorded cello samples (C, D#, F#, and A in octaves 2–5, pitch-shifted to the Pitches in between).
- **Metronome player**: plays the click pattern sample-accurately on the audio engine.
- **Recorder and trimmer**: capture `.m4a` with an input level meter, pause/resume, preview playback, and trim (start/end) via export.
- **Practice Journal**: the single interface for Practice Notes and Recordings CRUD, including the cascading delete, the empty-note discard rule, day grouping, and Recording upload. Backed by Firestore and Storage.
- **Account service**: sign up (email, password, display name), log in, log out, password reset email, and persisted sessions, on Firebase Auth.
- **UI**: a three-tab root (Tuner, Metronome, Notes). The Tuner has a Detect / Play Drone toggle. The Notes tab is gated by login, with an account menu (Log Out) at the top left of the list. Plus the Practice Note editor, the full-screen recorder, and the login/sign-up/forgot-password screens.

## Testing Decisions

- Good tests check external behavior through a module's public interface: what a user or calling screen would see. They don't check internal state, private helpers, or how the work is done. They should survive refactoring.
- A unit test target is added (Swift Testing). There is no prior art; this is a fresh project.
- **Audio coordinator**: tested against a fake audio input/output. Example scenarios: launch, then only Detect is on; start metronome, open Detect, then blocked naming the metronome; Stop & Tune, then the metronome stops and Detect starts; Cancel, then Detect stays off; Go to Drone, then the Play Drone view is selected; start a Recording, then Detect can't start; metronome plus Recording is allowed; changing tabs leaves the drone playing.
- **Practice Journal**: tested against the Firebase Local Emulator Suite (Auth, Firestore, Storage) so security rules are exercised too. Scenarios: create/read/update/delete notes and recordings; deleting a note removes its recordings and audio files; empty new notes are discarded; list ordering and day grouping; recordings can't be saved without a practice note; user A can't read or write user B's data.
- **Music calculations**: plain unit tests. Scenarios: frequency to pitch/cents at reference 440 and at 415/445; pitch to frequency round trip; sharps-only naming; range limits per mode and timbre; ±5 cent in-tune boundary; click patterns for 4/4, 3/4, 6/8, and 3/8 with subdivisions and beat sounds; tap tempo averaging, holding after a pause, and a fresh average after a pause; tempo clamped to 30–300.
- Not automatically tested (verified by hand in the Simulator or on a device): pitch detection accuracy on real audio, drone and metronome sound quality and timing feel, the recorder's audio quality, and screen layout.

## Out of Scope

- Cutting sections out of the middle of a Recording (stretch goal; core editing is Trim only).
- Third-party login (Apple, Google, etc.).
- Recordings that don't belong to a Practice Note.
- Syncing settings across devices; remembering metronome settings between launches.
- Queuing Recording uploads made offline.
- Flats or user-selectable note naming; a C1 or other below-cello range.
- Raw waveform drone timbres (sine, triangle, etc.).
- App Store / TestFlight distribution.
- Android, visionOS, or other platforms.
- Final loading-screen design (to be designed later).

## Further Notes

- Domain language follows `GLOSSARY.md`: **Pitch** / **Pitch class** for musical tones and **Practice Note** for journal entries. Never "note" on its own in code or docs. On-screen labels ("Notes" tab) may stay informal.
- The hand-drawn wireframe predates several decisions; `docs/user-created/storyboard.md` lists the differences under "Wireframe Differences", and the storyboard wins.
- Recording without headphones while the metronome plays will capture the clicks; this is accepted, not engineered around.
- The README must cover: the hosting platform (Firebase), how to run locally (open in Xcode, add the Firebase config, choose a signing team), and the required config with placeholders. Real keys are never committed.
- Professor-requested spec items map here: problem → Problem Statement; users → User Stories; entities, CRUD flows, hosting choice → the matching Implementation Decisions sections.
