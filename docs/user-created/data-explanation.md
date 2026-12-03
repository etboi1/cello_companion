# Data Scheme

The tone generator, metronome and tuner are stateless apart from a few saved settings. The backend is Firebase (see `docs/adr/0001-firebase-backend.md`).

### USER:
* Login is handled by Firebase Auth (email + password, no 3rd party login), so passwords are never stored by the app
* `id` is the Firebase Auth uid; the table just holds id, email, displayName, and createdAt

### PRACTICE_NOTE:
* practice notes users have made
* `title` is optional; the list falls back to the time of day
* `createdAt` is used to group the list by day; a user can have several practice notes on the same day
* Deleting a practice note also deletes all of its recordings (the database rows and the audio files)

### RECORDING:
* audio recordings users have made
* Every recording belongs to exactly one practice note (`practiceNoteId` is required)
* The database just holds a file name
* The audio file itself is held in Firebase Storage at `users/{uid}/recordings/{recordingId}.m4a`
* Saving a recording requires a network connection (the file must upload)

### SETTINGS:
* Stored with @AppStorage on the device, not in the database. It's kept in the ERD so it's visible.
* Only `referenceA4Hz` (default 440, range 415–445), `droneTimbre` (organ or cello), and `appearance` (Same as System Settings, Light, or Dark) are remembered between launches
* The metronome is not remembered; it resets to 4/4 at 100 BPM with no subdivision every launch

### Security
* Firestore and Storage security rules only allow a user to read and write their own data
