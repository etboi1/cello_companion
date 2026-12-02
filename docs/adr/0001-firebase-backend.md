# Firebase for auth, data, and audio storage

The app needs email/password login, a store for Practice Notes, and file storage for Recordings, hosted on one of AWS, Firebase, Supabase, or Cloud Run. We chose Firebase (Auth + Firestore + Storage) because one SDK with first-class iOS support covers all three with the least setup, and managed auth means we never store password hashes ourselves.

## Considered Options

- **AWS (Cognito + DynamoDB + S3)**: matches the professor's example monorepo, but needs the most infrastructure setup for a single-developer iOS app.
- **Supabase (Auth + Postgres + Storage)**: closer to the relational ERD, but its Swift SDK is less mature than Firebase's.

## Consequences

- Firestore is not relational; the ERD's foreign keys become document fields, and deleting a Practice Note must delete its Recordings (documents and Storage files) in app code.
- Cloud Storage for Firebase requires the Blaze (pay-as-you-go) plan on new projects, so a billing method must be attached even though usage stays within the free allowance.
