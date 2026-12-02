# Storyboard

### App Idea
This app aims to be an all-in-one practice tool for cellists, providing a tuner, drone, metronome, and location to store notes and audio recordings all in one place.

### General App Flow

1. The app shows a loading screen only while it starts up (no artificial delay). I will design the UI for this later
2. The app will then open to the Tuner screen, on the "Detect" tab of the tuner screen, with Detect listening. Every launch starts with nothing else on: no drone, metronome, or recording.
   * There will be a navbar at the bottom with three items: Tuner, Metronome, and Notes
     * At the top of the tuner screen, there is another navbar local to the Tuner screen, showing "Detect" and "Play Drone"
     * If the user selects the "Play Drone" button, it will go to that tab (see Screens section for a description of that tabs functionality)
     * Clicking "Detect" will return to the "Detect" tab
3. Clicking Metronome on the navbar will bring the user to the Metronome screen (see Metronome in Screens for more detail)
4. Clicking Notes on the navbar will prompt the user to login if not logged in already
5. The user will then login (or sign up). Users stay logged in between launches.
6. Then the user will be brought to the Practice Notes screen (see Practice Notes in Screens for more detail)

### Screens

* Tuner: this screen provides a tuner for the user with two modes. The two modes are shown in a navbar at the top of the screen local to this screen only. 
  * The user will be able to set their reference frequency on this screen (allowed range is 415 Hz to 445 Hz for the reference A; 440 Hz is default). It is remembered between launches.
  * The tuner covers C2 to C7.
  * "Detect" mode is the default mode. It allows the app to detect what note the user is playing, and then show them how far off they are from being perfectly in tune to the desired note, based on the reference frequency for A.
    * Shows the pitch with its octave (e.g. "C2") large, the detected frequency in Hz, and the reference pitch (tap to change)
    * The needle shows ±50 cents; within ±5 cents counts as in tune and turns green
    * Sharps only (C#, never Db)
    * Detect only listens while the Detect tab is on screen, and never while a drone, the metronome, or a recording is running
    * If the user opens Detect while the drone and/or metronome is playing, a popup says "Stop the metronome to tune" / "Stop the drone to tune" with buttons:
      * **Stop & Tune**: stops whatever is playing and starts Detect
      * **Go to Drone**: switches to the Play Drone tab
      * **Cancel**: stays on Detect with listening off; the gauge greys out and shows a "Start tuning" button that brings the popup back
  * "Play Drone" mode can also be selected. In this mode, the user will be able to select a note and octave, and the app will play that note in a drone. The user will also be able to select whether the note is played as an organ drone or a cello drone (remembered between launches)
    * Organ drone covers C2 to C7; cello drone covers C2 to B5 (the octave stepper is limited to the selected timbre's range)
    * The drone keeps playing when the user switches tabs; a small "now playing" indicator lets them stop it
* Metronome: this screen allows the user to set a metronome tick. It resets to 4/4 at 100 BPM with no subdivision every launch.
  * Users can select the time signature (4/4, 3/4, 2/4, 6/8, 3/8, etc). In 6/8 and 3/8 every eighth note clicks, with beats 1 and 4 accented in 6/8 and beat 1 accented in 3/8
  * Users can select the subdivision of the beat (none, 2, 3, or 4)
  * Users can select what sound occurs on each beat by tapping its beat block to cycle accent → normal → silent
  * Users can set the tempo (30–300 BPM)
  * The user will also be able to tap a tempo out and the tempo marking will change to reflect the tapped tempo (average of the last 4 taps; when the user stops tapping, the tempo stays at the last value)
  * The metronome keeps playing when the user switches tabs (so it can run during a recording); a small "now playing" indicator lets them stop it
* Practice Notes: this screen will list out all practice notes, newest first, grouped under a header for each day. Each row shows the note's title, or the time of day if it has no title. A user can have several practice notes on the same day. An account menu in the top left has Log Out. The user can tap the "+" button in the bottom right to add a new note. When a user taps on a note: 
  * It will open that note
  * They will be able to edit it (optional title + body). Changes save automatically when they go back; a brand new note left completely empty is discarded
  * They will be able to add an audio recording to the note by clicking a record button in the bottom right, which will open a classic audio recording player
  * The note lists its recordings; each can be played, renamed, trimmed, or deleted
  * They will be able to delete the note via a trash can icon in the top right. A confirmation warns that the note's recordings will be deleted too
  * They will be able to return to the notes page via a back arrow
  * Practice notes can be read and edited offline; they sync when the phone is back online
* Audio Recording: this screen will allow the user to record audio. It should be a typical recording interface, showing volume the microphone is receiving, allong with a pause/play icon and a stop icon.
  * The recorder covers the whole screen, so the user can't switch tabs while recording. The metronome may keep playing during a recording (use headphones, or the mic will pick up the clicks)
  * The user should be able to start recording, pause recording, resume recording, and stop recording
  * After stopping, the user can play the recording back on this screen before deciding what to do with it
  * The user will be able to choose whether to save, trim, or discard (with confirmation) the recording
  * Trimming removes audio from the start and/or end. Cutting sections out of the middle is a stretch "nice-to-have" feature
  * Saving will cause the recording to appear on the associated note, from which it can be listened to, deleted, or trimmed. A saved recording gets an automatic title like "Recording 2", which can be renamed
  * Saving requires a network connection (the file uploads to Firebase Storage); if offline, the Save button says so
  * __Note__: _this screen is not shown in the hand drawn wireframes accompanying this storyboard_
- Login: this screen will allow the user to login so they can save notes and recordings on the cloud.
  - Supports sign up (email, password, display name), log in, and forgot password (Firebase reset email)
  - This login screen will not support 3rd party login
  - Deleting an account is a stretch goal
  - __Note__: _this screen is also not shown in the hand drawn wireframes accompanying this storyboard_

### Audio Rules

* Only one thing uses the microphone at a time: Detect or a recording
* The drone and metronome can play alongside a recording, and keep playing across tabs
* Detect never runs while the drone, metronome, or a recording is active (see the Detect popup above)

### Wireframe Differences

The hand-drawn wireframe (`wireframe.jpeg`) was drawn before these decisions. Where they disagree, this storyboard wins:

* **Tuner top navbar**: the wireframe says "Play Note"; it is now **"Play Drone"**
* **Detect screen**: the wireframe shows "A / 440". It should show the pitch with its octave (e.g. "A4"), the detected frequency, and a tappable reference pitch control, which the wireframe doesn't have
* **Play Drone screen**: the wireframe has no organ/cello selector; one is needed. The octave stepper is limited to C2–C7 (organ) or C2–B5 (cello)
* **Metronome screen**: the button next to "4/4" is the **subdivision** selector. The beat blocks at the top are tappable to cycle accent/normal/silent. There's no "now playing" indicator drawn for the drone/metronome
* **Practice Notes list**: the wireframe shows one row per date. The list is grouped under a header per day, and each row shows the note's title (or time). The rows' edit icons aren't needed, since tapping a row opens the note for editing. The account menu with Log Out (top left) isn't drawn
* **New Note screen**: the wireframe has no title field, no trash can icon (top right), and no list of the note's recordings
* **Not drawn at all**: the Audio Recording screen, the Login screen, and the Detect popup
