# Eventa: database Android và Firebase

Nhánh `main` chứa cấu hình cho cả hai database. Đưa mã lên GitHub **không tự triển khai** Firebase. Project thật là `eventa-coursework-fpt`; project mô phỏng là `demo-eventa`.

## Android: Room / SQLite

- Admin tự tạo `events.db` (schema **8**) khi chạy. Database giữ sự kiện, phiên và trạng thái đồng bộ. Có đủ migration 1 → 8; không cần xóa dữ liệu hoặc cài lại app để nâng cấp.
- Trên máy mới, sau khi đăng nhập Admin, nếu SQLite đang trống và có mạng, app tải danh mục hiện tại từ Firebase. Có thể dùng **Sync → Download** để tải lại nếu cần. Không nạp dữ liệu mẫu đè lên database đang dùng.
- Khi chỉnh sửa cục bộ, Room lưu ngay; WorkManager xếp gửi lại khi có mạng. Nếu có xung đột hoặc chỉnh sửa chưa gửi, app giữ dữ liệu máy và báo lỗi thay vì ghi đè. Explore đọc Firestore và dùng cache khi offline; mục yêu thích và lịch cá nhân vẫn lưu cục bộ.

## Firebase thật: thiết lập theo thứ tự

1. Mở project **eventa-coursework-fpt**. Dùng Firestore database `(default)` đang có. Không tạo lại database, đổi vùng hay ghi đè `catalogues/main` bằng dữ liệu mẫu.
2. Trong **Authentication → Sign-in method**, bật hoặc xác minh **Email/Password**. Sau đó kiểm tra người dùng Admin đã có và document `users/<AUTH_UID>` của đúng tài khoản có `name` (string) và `role: "admin"` (string). Chỉ đặt role sau khi xác nhận đúng UID của chủ tài khoản. Xem [cấu hình tài khoản và chat](../../COMMUNICATION.md).
3. **Giữ nguyên** khóa hiện có của `sync_config/publisher.writeKey`. Máy build Admin phải dùng chính khóa đó qua file riêng `cw-admin/sync.properties` (dòng `writeKey=...`) hoặc biến môi trường `EVENTA_SYNC_WRITE_KEY`. Không đưa khóa hoặc thông tin đăng nhập lên GitHub, chat hay APK công khai. APK do CI build không có khóa Firebase thật. Không thay khóa nếu chưa tính tới các bản Admin đang dùng.
4. Kiểm tra bản Admin mới đã đăng nhập được và có khóa đồng bộ trước khi cập nhật rules. Bản Admin cũ không đăng nhập sẽ mất quyền công bố khi rules mới có hiệu lực. Xem lại rules đang chạy để tránh bỏ cấu hình còn cần, rồi triển khai đúng project nếu có quyền:

   ```sh
   cd cloud/firebase
   firebase deploy --config firebase.json --only firestore:rules,firestore:indexes --project eventa-coursework-fpt
   ```

5. Kiểm tra không phá dữ liệu: đăng nhập Admin, xác minh SQLite hiện danh mục và app Explore thấy cùng sự kiện. Chỉ thử ghi dữ liệu thật khi đã xác định bản Admin được phép công bố. Không bật billing, không triển khai Cloud Functions để thử database.

Rules yêu cầu **tài khoản có role Admin và khóa riêng** để ghi danh mục cùng biên nhận trong một giao dịch. Explore vẫn xem danh mục công khai; cấu hình và biên nhận không công khai. Chỉ chia sẻ nội bộ bản Admin có khóa. Một danh mục hỗ trợ tối đa 100 sự kiện, 500 phiên và JSON 512 KiB.

## Demo không chạm dữ liệu thật

Trong `cloud/firebase`:

```sh
npm ci
npx --yes firebase-tools@14.17.0 emulators:exec --project demo-eventa --only firestore,auth --config firebase.test.json "npm test && npm run test:flows && npm run test:notifications"
```

Xem [cách nạp mẫu và chạy demo web](../../COMMUNICATION.md#demo-và-kiểm-thử-mới-nhất). Kiểm thử Android tạo/xóa dữ liệu chỉ chạy trên emulator riêng. FCM được kiểm thử bằng mô phỏng; việc chạy push trên thiết bị thật là một bước riêng.

Tham khảo: [Firestore transactions](https://firebase.google.com/docs/firestore/manage-data/transactions), [Firebase Password Authentication](https://firebase.google.com/docs/auth/android/password-auth).
