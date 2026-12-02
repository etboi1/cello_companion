# 13: Set up the live Firebase project and deploy

**What to build:** Connect the app to a real Firebase project so it works outside the local emulators. Everything before this ticket runs against the Local Emulator Suite; this ticket creates the live backend, deploys the security rules, and checks the app end to end against it. It needs a human because it involves signing in to the Firebase console, attaching billing, and handling the real config file, which must never be committed.

**Blocked by:** 09, 11, 12 (all the rules and backend features exist, so they're deployed once)

**Status:** ready-for-human

**Steps (Firebase console unless noted):**

1. Create a Firebase project. Turn off Google Analytics; the app doesn't use it.
2. Switch to the **Blaze** plan (needed for Cloud Storage). Under Google Cloud Billing → Budgets & alerts, set a small budget alert, e.g. $1, as a safety net.
3. **Authentication** → Get started → Sign-in method → enable **Email/Password** only. Optionally, under Templates, set the password-reset email's sender name to "Cello Practice".
4. **Firestore Database** → Create database → **production mode**, choosing a location near you; it can't be changed later.
5. **Storage** → Get started → production mode, in the same location.
6. Project settings → **Add app → iOS**, with the app's bundle ID (Xcode → Project2 target → Signing & Capabilities). Download `GoogleService-Info.plist` into the app's source folder, next to `Project2App.swift`. It's git-ignored; check `git status` doesn't list it.
7. In Terminal, from the repo root:
   ```sh
   npx firebase login
   npx firebase use --add      # pick the new project, alias: live
   npm run deploy:rules
   ```
   If earlier tickets added Firestore indexes (`firestore.indexes.json`), deploy them too (`npx firebase deploy --project live --only firestore`).
8. Send the course grader `GoogleService-Info.plist` separately, not through the repo.

**Acceptance criteria:**

- [ ] The live project exists on the Blaze plan with a budget alert
- [ ] Only Email/Password sign-in is enabled
- [ ] Firestore and Storage exist, and the deployed rules match `firestore.rules` and `storage.rules` in the repo
- [ ] `GoogleService-Info.plist` is in the app folder, not committed, and a Release build launches without the "missing config" error
- [ ] Smoke test on a Simulator or device against the live project:
  - sign up, log out, log back in
  - receive a password-reset email (check spam)
  - create, edit, and delete a Practice Note
  - save, play, Trim, and delete a Recording
- [ ] In the console, the User, Practice Note, and Recording documents and the audio file appear under the test user, and are gone after deleting
- [ ] A second test account can't see the first account's Practice Notes
- [ ] The grader has the config file
