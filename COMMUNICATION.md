# Eventa accounts and communication

## Implemented scope

- Explore remains public. Creating an account is optional for browsing, favourites and the local schedule.
- Email/password signup creates only `participant`. Admin assigns `speaker` or `manager`; clients cannot promote themselves or create an Admin. A manager can post announcements only in a group whose managers list contains that UID, after joining it. Speakers and participants can send group messages.
- Admin sign-in is in the native Admin app. Explore rejects Admin accounts, including a restored account or a participant profile later promoted to Admin. Admin verifies its role with the server on process startup.
- Signed-in users can privately message Admin. The private inbox is isolated by user UID; other users cannot read it.
- Event detail → Event groups: save enabled/disabled settings and manager UIDs. Each event is optional and disabled until explicitly enabled. This is separate from event/session SQLite data.
- Create/replace invitation produces an opaque random token, `eventa://event/<publicId>?invite=<token>`, QR and Android share action. Replacing a link invalidates old links for new joins; existing members remain. Disabling the group blocks member messages and reads. A guest can use the landing page to view the published event without logging in, but joins/chat require login. Links require Eventa to be installed; a paste-link entry is also available. This does not turn public catalogue events into private events.
- Android push: users explicitly enable notifications in Account; Admin uses Private messages → Enable message notifications. FCM foreground notifications use a local channel; notification payloads let Android show messages in the background. The lock screen receives a generic message, not private chat text. Device tokens are removed before normal sign-out.

## Required Firebase setup before live use

1. Enable Firebase Authentication → Email/Password in the existing project. No password or privileged service account belongs in source control.
2. Create the first Admin user in Firebase Authentication. In a trusted terminal using Application Default Credentials and the correct Firebase project, run `cd cloud/firebase/functions`, `npm ci`, then `node bootstrap-admin.cjs <AUTH_UID>`. This sets the `users/<uid>` role to `admin`; the mobile registration form never offers this role. The owner can alternatively create that profile in Firestore Console.
3. Deploy the tested `cloud/firebase/firestore.rules`. New rules require Admin authentication **and** the existing private sync write key for catalogue publication. Existing Admin builds without login will no longer publish; install the new build at the same time. Public catalogue reads remain available. No database clearing or Room migration is needed.
4. Run both new apps. A normal user creates a participant account. Admin opens Accounts and roles to assign speaker/manager. The user can copy their UID in Account and send it privately to Admin; assign that UID to the appropriate event group. Save the group before sharing its invitation.
5. For push while apps are closed, deploy `functions/index.js` with `firebase deploy --config firebase.messaging.json --only functions` from `cloud/firebase`. Firebase Cloud Functions deployment requires the Blaze plan and can incur costs. **The code change does not enable billing, deploy production rules/functions or create a production Admin account.** Until a backend sender is deployed, chat can update in real time while open, but remote push will not be delivered.

## Validation

- Native Admin: `gradlew.bat assembleDebug testDebugUnitTest lintDebug` with Android Studio JBR configured.
- Explore: `flutter analyze`, `flutter test`, `flutter build apk --debug`. 
- Rules: `firebase emulators:exec --project demo-eventa --only firestore --config firebase.test.json "npm test"` from `cloud/firebase`. Uses the demo emulator only, never production data. Tests cover self-escalation, private-message isolation, spoofed sender, invitations, manager announcements and disabled groups, alongside existing catalogue checks.
- Do not run destructive instrumentation against an emulator with personal data. Live email login, push delivery and cross-device chat require the setup above; build/unit/rules results do not establish those live checks.

Native CloudSyncTest now uses the Auth emulator on port 9099 as well as Firestore on 8086. Start both emulators with `--only firestore,auth` before running that selected instrumentation test on a dedicated disposable emulator. It does not use a production account.

Publish/sync the event before sharing a link so Explore can find it in the public catalogue. Admin can copy a user UID from Account messages; message views show up to the most recent 100 messages, and Admin lists show up to 100 records. Disable an event group separately when ending its chat; deleting an event does not delete chat history.

Notification routing tests: `npm run test:notifications` from `cloud/firebase` (mock Admin SDK transport; this is not a live FCM delivery test).


## Demo và kiểm thử mới nhất

Dùng **hai emulator cục bộ** cho Auth và Firestore. Không chạy seed trên Firebase thật. Có hai sự kiện mẫu, ba phiên, một cuộc trò chuyện riêng, một nhóm đang bật có thông báo mẫu và một nhóm đã tắt. Demo có tài khoản Admin, participant, speaker, manager và guest.

Trong `cloud/firebase`, chạy:

```sh
npm ci
npx --yes firebase-tools@14.17.0 emulators:exec --project demo-eventa --only firestore,auth --config firebase.test.json "npm test && npm run test:flows && npm run test:notifications"
```

`test:flows` đăng nhập thật vào Auth emulator bằng email/mật khẩu mẫu, đọc/ghi Firestore qua quyền của từng tài khoản để kiểm tra phân quyền, link mời và trò chuyện. Bài test đổi trạng thái nhóm và link mời; chạy trên emulator mới cho mỗi lượt. `test:notifications` chỉ kiểm thử định tuyến với FCM giả lập, không kiểm chứng thông báo push thực.

Để thử Explore trên trình duyệt:

1. Trong `cloud/firebase`, chạy `npx --yes firebase-tools@14.17.0 emulators:start --project demo-eventa --only firestore,auth --config firebase.test.json`.
2. Trong terminal thứ hai, cùng thư mục chạy `FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 FIRESTORE_EMULATOR_HOST=127.0.0.1:8086 GCLOUD_PROJECT=demo-eventa npm run demo:seed`. Trên PowerShell, đặt ba biến môi trường bằng `$env:` trước khi chạy `npm run demo:seed`.
3. Trong `cw-user/app`, chạy `flutter run -d chrome --dart-define=EVENTA_WEB_DEMO=true`. Chỉ bản web có cờ này mới dùng dữ liệu mẫu.
4. Mở **Demo Tech Day** khi chưa đăng nhập. Dán link mời dưới **Join group**, đăng nhập bằng `participant@eventa.test` rồi thử gửi một tin nhắn. Seed in mật khẩu và link mời mẫu trong terminal. Không dùng thông tin demo trên Firebase thật.
