# 08: Firebase setup + Accounts

**What to build:** Bring Firebase into the project (see ADR-0001) and replace the Notes tab's stand-in login with real email/password accounts. A user can sign up with email, password, and display name, log in, stay logged in between launches, request a password-reset email, and log out from the account menu at the top left of Practice Notes, landing back on the login screen inside the Notes tab. Tuner and Metronome stay usable without an account. The repo ships only a placeholder Firebase config, and a README explains setup.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] Firebase SDK (Auth, Firestore, Storage) added; the app configures Firebase at launch
- [ ] Only a placeholder example config is committed; the real config file is ignored
- [ ] Sign up (email, password, display name) creates the Auth user and a User document (id = uid, email, displayName, createdAt)
- [ ] Log in, persisted session across launches, forgot-password email, and Log Out all work
- [ ] The Notes tab shows login when logged out; logging out returns there without affecting Tuner or Metronome
- [ ] Auth errors (wrong password, email in use, weak password, offline) are shown to the user
- [ ] Firebase Local Emulator Suite (Auth, Firestore, Storage) is configured and usable from tests
- [ ] README covers: hosting platform (Firebase, Blaze plan), how to run locally (open in Xcode, add the Firebase config, pick a signing team, run the emulators for tests), and required config with placeholders
