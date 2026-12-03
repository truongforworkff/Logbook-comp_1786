# Eventa accounts and communication

## Implemented scope

- Explore remains public. Creating an account is optional for browsing, favourites and the local schedule.
- Email/password signup creates only `participant`. Admin assigns `speaker` or `manager`; clients cannot promote themselves or create an Admin. A manager can post announcements only in a group whose managers list contains that UID, after joining it. Speakers and participants can send group messages.
- Admin sign-in is in the native Admin app. Explore rejects Admin accounts, including a restored account or a participant profile later promoted to Admin. Admin verifies its role with the server on process startup.
- Signed-in users can privately message Admin. The private inbox is isolated by user UID; other users cannot read it.
- Admin event detail → Event groups: save settings, choose how attendees join, and assign a speaker. In Explore, Event chat opens the group for that event. An assigned speaker can create an open group when the event has no group yet and copy a link. Admin can later disable it or require an invitation. Existing invitation-only groups retain their settings. Each event is optional and disabled until explicitly enabled. This is separate from event/session SQLite data.
- Create/replace invitation produces an opaque random token, `eventa://event/<publicId>?invite=<token>`, QR and Android share action. Replacing a link invalidates old links for new joins; existing members remain. Disabling the group blocks member messages and reads. A guest can use the landing page to view the published event without logging in, but joins/chat require login. Links require Eventa to be installed; a paste-link entry is also available. This does not turn public catalogue events into private events.
- Explore has a dedicated Chat tab and a separate Notifications entry. Continue with Google signs in or creates a participant profile the first time, using the same role checks as email sign-in. The Chat tab lists the latest message from Admin and from joined groups. Guests see the Admin entry and can enable public event alerts. The private group directory is scoped to the signed-in account. Chat opens the sign-in form, then returns to the private conversation or the selected group after authentication.
- Explore Android has independent switches for public event and message alerts. The public topic carries catalogue update notices only. Private replies, group messages and announcements route to registered devices for signed-in recipients. Tapping an alert opens Explore, Messages or the corresponding event group. Private message content stays in chat. Signing out removes the private device registration and keeps the public subscription on that device.
- Admin enables its alerts under Admin tools → Settings.

## Required Firebase setup before live use

Explore Google sign-in uses the OAuth client in the Android app configuration. Register the signing SHA for any new Android signing key in Firebase before distributing that build.

1. Enable Firebase Authentication → Email/Password in the existing project. No password or privileged service account belongs in source control.
2. Create the first Admin user in Firebase Authentication. In a trusted terminal using Application Default Credentials and the correct Firebase project, run `cd cloud/firebase/functions`, `npm ci`, then `node bootstrap-admin.cjs <AUTH_UID>`. This sets the `users/<uid>` role to `admin`; the mobile registration form never offers this role. The owner can alternatively create that profile in Firestore Console.
3. Deploy the tested `cloud/firebase/firestore.rules`. The rules preserve live catalogue publication with the existing private sync receipt and retain older profile, favourites and schedule paths. Chat administration checks the role in `users/<uid>`. Public catalogue reads stay available. No database clearing or Room migration is needed.
4. Run both new apps. A normal user creates a participant account. Admin opens Accounts and roles to assign speaker/manager. The user can copy their UID in Account and send it privately to Admin; assign that UID to the appropriate event group. Save the group before sharing its invitation.
5. For automatic Android alerts, deploy `functions/index.js` with `firebase deploy --config firebase.messaging.json --only functions` from `cloud/firebase`. Firebase Cloud Functions deployment requires the Blaze plan and can incur costs. **The Firebase project owner controls billing and Functions deployment.** Realtime chat inside Explore works with the Firestore rules. A backend sender is required for automatic FCM delivery.

## Validation

- Native Admin: `gradlew.bat assembleDebug testDebugUnitTest lintDebug` with Android Studio JBR configured.
- Explore: `flutter analyze`, `flutter test`, `flutter build apk --debug`. One existing `_filters` unused warning is in the user's uncommitted browse page and is intentionally left untouched.
- Rules: `firebase emulators:exec --project demo-eventa --only firestore --config firebase.test.json "npm test"` from `cloud/firebase`. Uses the demo emulator only, never production data. Tests cover guest access, legacy catalogue and profile compatibility, role escalation, private-message isolation, sender identity, invitations, manager announcements and disabled groups.
- Do not run destructive instrumentation against an emulator with personal data. Live email login, push delivery and cross-device chat require the setup above; build/unit/rules results do not establish those live checks.

Native CloudSyncTest now uses the Auth emulator on port 9099 as well as Firestore on 8086. Start both emulators with `--only firestore,auth` before running that selected instrumentation test on a dedicated disposable emulator. It does not use a production account.

Publish/sync the event before sharing a link so Explore can find it in the public catalogue. Admin can copy a user UID from Account messages; message views show up to the most recent 100 messages, and Admin lists show up to 100 records. Disable an event group separately when ending its chat; deleting an event does not delete chat history.

Notification routing tests: `npm run test:notifications` from `cloud/firebase`. Mock FCM covers public topic updates, suppression of repeated snapshots and private recipient isolation. Live Android delivery must be verified separately.
