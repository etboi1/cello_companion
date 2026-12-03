# Cello Companion

An iOS app for cellists: a tuner (Detect and Play Drone), a metronome, and a journal of Practice Notes with Recordings saved to the cloud. The Tuner and Metronome work offline without an account; the journal needs an email/password login.

## Hosting platform

**Firebase** (see [ADR-0001](docs/adr/0001-firebase-backend.md)):

- **Firebase Auth**: email/password accounts only.
- **Cloud Firestore**: User profiles, Practice Notes, and Recording details.
- **Cloud Storage for Firebase**: Recording audio files.

Cloud Storage needs the **Blaze (pay-as-you-go)** plan on new Firebase projects, so a billing method must be attached. Usage stays within the no-cost allowance.

### Deploy URL

This is a native app, so there's no web page to visit. The live backend it connects to is the Firebase project `cellocompanion`:

<https://firestore.googleapis.com/v1/projects/cellocompanion/databases/(default)/documents/practiceNotes>

Opening that link shows "Missing or insufficient permissions". That's expected: the security rules only let logged-in users read their own data. To use the live backend, run the app with the `GoogleService-Info.plist` provided to graders separately (see [Configuration](#configuration)).

## Run locally

Requirements: a Mac with Xcode 27 or later.

1. Open `Project2.xcodeproj` in Xcode. Swift Package Manager downloads the Firebase SDK on first open.
2. Add the Firebase config (see [Configuration](#configuration)).
3. Select the **Project2** target → **Signing & Capabilities**, and choose your own **Team**.
4. Pick an iPhone Simulator (or a connected device) and press **Run** (⌘R).

   On a Mac (**My Mac**), Xcode needs your Apple account signed in (Xcode → Settings → Accounts): the Mac app uses a keychain access group to keep you logged in, so Xcode creates a development signing profile for it the first time.

Without the config file, the app still runs but connects to the local Firebase emulators instead of the live backend. Start them first (`npm run emulators`, see [Tests](#tests)); otherwise logging in fails with a message saying the emulators aren't running. The Tuner and Metronome work either way.

## Configuration

| File | Where it goes | Committed? |
| --- | --- | --- |
| `GoogleService-Info.plist` | `Project2/GoogleService-Info.plist` (next to `Project2App.swift`) | **No**, git-ignored |

To get it, open the Firebase console → **Project settings** → **Your apps** → the iOS app → download `GoogleService-Info.plist`. Its bundle ID must match the app's (**Signing & Capabilities** → Bundle Identifier).

[`GoogleService-Info.example.plist`](GoogleService-Info.example.plist) shows its shape with placeholders (`YOUR_API_KEY`, `YOUR_PROJECT_ID`, …). Real keys are never committed.

In the Firebase console, enable **Authentication → Sign-in method → Email/Password**, and create the Firestore database and Storage bucket. Then deploy the security rules (needs Node.js):

```sh
npm install
npx firebase login
npx firebase use YOUR_PROJECT_ID --alias live
npm run deploy:rules
```

(`.firebaserc` already has a `demo` alias for the emulators; `live` is your real project.)

## Tests

Unit tests use Swift Testing. The account tests run against the **Firebase Local Emulator Suite**, which needs Node.js and Java 21 (`brew install node openjdk@21`).

Homebrew doesn't put Java 21 on your PATH, so the first line adds it (put it in `~/.zshrc` to keep it). Leave the emulators running; their UI is at http://127.0.0.1:4000.

```sh
export PATH="$(brew --prefix openjdk@21)/bin:$PATH"

npm install
npm run emulators
```

Then run the tests in Xcode (⌘U). The test scheme sets `USE_FIREBASE_EMULATOR=1`, so tests never touch the live project. If the emulators aren't running, the account tests are skipped with a message saying so.

To start the emulators, run every test, and stop the emulators in one go:

```sh
npm test
```

## Project docs

- Spec and tickets: [`.scratch/cello-practice-app/`](.scratch/cello-practice-app/)
- Domain language: [`GLOSSARY.md`](GLOSSARY.md)
- Decisions: [`docs/adr/`](docs/adr/)
