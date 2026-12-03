# Đọc code Eventa Admin

Trong Android Studio, mở project cw-admin và chọn **Project** ở bảng thư mục để thấy cấu trúc vật lý.

## Luồng giao diện hiện tại

Giao diện Admin và User dùng tiếng Anh. **Agenda item** là một hoạt động trong **Agenda** của sự kiện, tương ứng với entity `Session` trong đề bài và trường `sessions` trên Firebase.

- Tab **Events**: danh sách, tìm/lọc event, tạo event.
- Mở event: thông tin event và **Agenda** nằm ngay dưới phần mô tả. Timeline chỉ hiển thị session thuộc event đó.
- Chạm một phiên trong lịch: mở màn chi tiết session chỉ đọc. Nút Chỉnh sửa riêng mới mở form.
- **Add agenda item**: form tự nhận event đang mở, không phải chọn lại.
- Tab **Agenda**: chọn event bằng danh sách tên + ngày, xem các session của event, nhấn + để tạo session. Chưa chọn event thì nút + bị khóa.
- Hai cách thêm session dùng chung form, validation và lệnh ghi SQLite.
- Nếu có session từ bản B chưa gắn event: chọn event đích rồi Link an existing item → kiểm tra → Lưu.

## Tính năng event

Thư mục gốc: app/src/main/java/com/comp1786/room/features/events/

- ui/list/MainActivity.java: danh sách, tìm/lọc và chuyển tab.
- ui/list/EventAdapter.java: thẻ event.
- ui/list/EventFilterDialog.java: bộ lọc.
- ui/details/EventDetails.java: thông tin và liên hệ của event.
- ui/details/EventSchedule.java: quan sát session theo eventId, vẽ timeline, mở chi tiết và thêm nhanh session. Bỏ observer khi đóng dialog.
- ui/editor/EventEditor.java: thêm/sửa, chọn ngày/chủ đề/ảnh, review và xác nhận xóa event.
- ui/EventPhoto.java: đọc ảnh trên luồng nền, giảm kích thước tối đa 1024px, chỉnh hướng EXIF và ẩn khung khi không có/không mở được ảnh.
- logic/EventCategories.java: mã chủ đề ổn định, độc lập với hình thức tổ chức type.
- res/values/event_media.xml: nhãn chủ đề và chọn ảnh.
- logic/EventViewModel.java: ghi dữ liệu ngoài UI thread, trả kết quả lưu/xóa/lỗi/trùng.
- logic/EventValidation.java: quy tắc trường bắt buộc, ngày, email, điện thoại.
- data/model/Event.java: model và ràng buộc tên chuẩn hóa + ngày không trùng.
- data/local/EventDao.java: SQL event.
- data/local/EventDatabase.java: Room dùng chung events.db, migration và các DAO.

XML đi cùng:
- event_list_screen.xml ↔ MainActivity.
- event_list_item.xml ↔ EventAdapter.
- event_details_screen.xml ↔ EventDetails, chứa Lịch trình.
- event_schedule_item.xml ↔ EventSchedule, dòng timeline.
- event_editor_screen.xml ↔ EventEditor.

## Tính năng session

Thư mục gốc: app/src/main/java/com/comp1786/room/features/sessions/

- ui/list/SessionActivity.java: tab Session, chọn event, danh sách và điều hướng; cũng dùng cho luồng gắn session cũ.
- ui/list/SessionEventPicker.java: danh sách chọn event theo tên + ngày. Không truy cập database trực tiếp.
- ui/list/SessionAdapter.java: thẻ session trong màn quản lý.
- ui/details/SessionDetailsActivity.java: màn đọc đầy đủ ngày, giờ, loại, diễn giả, phòng, mô tả; theo dõi dữ liệu thay đổi.
- ui/editor/SessionEditorActivity.java: form dùng chung cho mọi điểm thêm/sửa. Các hàm setupForm, observeParent, loadExisting, fillForm, readForm, save, confirmDelete, restoreDraft chia theo công việc.
- logic/SessionViewModel.java: đọc dữ liệu qua DAO, kiểm tra và ghi ngoài UI thread.
- logic/SessionValidation.java: tên/giờ bắt buộc, giờ HH:mm, sáu loại session và giới hạn trường.
- data/model/Session.java: ID tự sinh, eventId, tên, giờ, diễn giả, phòng, loại, mô tả.
- data/local/SessionDao.java: SQL session, danh sách theo event, session chưa gắn và số lượng.

XML đi cùng:
- session_list_screen.xml ↔ SessionActivity và SessionEventPicker.
- session_list_item.xml ↔ SessionAdapter.
- session_details_screen.xml ↔ SessionDetailsActivity.
- session_editor_screen.xml ↔ SessionEditorActivity.
- session_strings.xml: nội dung chữ của tính năng.

Khi đổi event trong tab Session, bỏ observer của danh sách cũ trước khi theo dõi event mới. Lựa chọn event được lưu khi xoay màn hình.

## Dùng chung và kiểu giao diện

- shared/ui/AppUi.java: khung popup, banner, lỗi inline và thanh hệ thống.
- shared_popup.xml, shared_notice.xml: UI popup và thông báo.
- res/values/colors.xml: bảng màu chung; themes.xml: style; strings.xml: chữ chung.
- res/values/timeline_colors.xml: màu chấm và đường nối riêng của lịch trong event.
- res/drawable/timeline_dot.xml: chấm timeline.
- res/drawable: nền bo góc và icon; res/anim: hiệu ứng popup.
- Android yêu cầu layout nằm trực tiếp trong res/layout, nên dùng tiền tố tên file thay cho thư mục con.

## Database và luồng ghi

App admin lưu bằng Room/SQLite và đồng bộ danh mục qua Firebase Firestore.

Thêm session: chọn event → SessionEditorActivity.readForm → SessionValidation → SessionViewModel.save → SessionDao.insert → SQLite → LiveData cập nhật danh sách và lịch trong event.

- events.db hiện ở version 6.
- Migration 1 → 2 tạo bảng sessions; 2 → 3 bổ sung eventId và khóa ngoại; 3 → 4 thêm categoryCode (mặc định Other) và imageUri (mặc định rỗng). Giữ ID, dữ liệu và session cũ.
- Session mới phải có eventId hợp lệ. Giá trị null chỉ dành cho session cũ đang chờ người dùng gắn event.
- Một event có nhiều session. Khóa ngoại ON DELETE CASCADE tự xóa session của event bị xóa, không ảnh hưởng event khác.
- Không dùng fallbackToDestructiveMigration.

## Kiểm thử và dữ liệu mẫu

- EventValidationTest, SessionValidationTest: kiểm tra đầu vào.
- EventDatabaseTest: lưu thông tin event và chặn trùng.
- SessionDatabaseTest: nâng cấp v1–v5, bảo toàn dữ liệu, CRUD, khóa ngoại và cascade.
- DesignScreenshotTest: các màn event, timeline trực tiếp, mở chi tiết session và thêm nhanh.
- SessionScreenTest: tab Session, chọn event, form đúng event, danh sách không lẫn event khác, màn đọc và CRUD.
- Bộ instrumentation có tạo/xóa dữ liệu mẫu: chỉ chạy toàn bộ trên emulator thử nghiệm riêng, không chạy trên máy có dữ liệu người dùng.
- demo-data/technology-events.json: sự kiện công nghệ có nguồn; phiên mang nhãn Demo là lịch minh họa. File không tự nạp vào app khi clone Git.

Quy tắc clean code áp dụng cho mọi task nằm ở AGENTS.md tại gốc repo.

## Mục D — tìm kiếm (10%)

- Event: ô tìm theo tên hoặc mô tả, khớp một phần từ khóa, không phân biệt hoa/thường và dấu tiếng Việt.
- Lọc nâng cao: ngày chính xác và người tổ chức; kết hợp với từ khóa theo AND. Popup có xóa bộ lọc/từ khóa.
- Session: tìm theo tên/mô tả trong lịch của event và trong tab Session sau khi chọn event. Không tìm lẫn event khác.
- Hiển thị số kết quả, trạng thái không có kết quả và nút xóa từ khóa session. Chạm kết quả mở đầy đủ chi tiết.
- EventSearch.java, SessionSearch.java: các hàm lọc riêng trong logic của từng tính năng.
- shared/logic/SearchText.java: chuẩn hóa tiếng Việt, chữ hoa/thường và khoảng trắng đầu/cuối.
- shared/ui/SessionSearchField.java + shared_session_search.xml: ô tìm dùng chung cho lịch và màn quản lý session.
- Dữ liệu lấy từ Room/SQLite qua LiveData rồi lọc trong bộ nhớ; cập nhật kết quả khi dữ liệu thay đổi. Không có thay đổi schema.
- Unit test kiểm tra tên/mô tả, từ khóa một phần, dấu tiếng Việt, tổ hợp ngày/người tổ chức, rỗng và ký tự đặc biệt.
- Kiểm thử UI kiểm tra tìm theo mô tả, lọc ngày/người tổ chức, xóa lọc, mở kết quả; tìm session không lẫn event khác.

Chọn ngày: shared/ui/DateField.java dùng chung cho ô ngày form event và bộ lọc. Chạm ô nhập mở lịch bo góc, không tự bật bàn phím; form vẫn có nút Chọn ngày. Bộ lọc cho phép xóa ngày riêng. Giá trị hiển thị dd/MM/yyyy và ghi database ISO như cũ; kiểm thử UI mở lịch từ cả hai ô, xác nhận ngày và xóa ngày lọc.

## Chủ đề và ảnh bìa

- Chủ đề: Khác, AI & Dữ liệu, Công nghệ, Thiết kế, Kinh doanh, Giáo dục, Cộng đồng. Mã lưu trong EventCategories; nhãn theo đúng thứ tự ở event_media.xml.
- Category là chủ đề; type vẫn là hình thức Conference/Workshop/... Bộ lọc chủ đề kết hợp AND với ngày, người tổ chức và từ khóa.
- Form tạo/sửa cho chọn một chủ đề. Ảnh bìa nằm trong phần tùy chọn: chọn, xem trước, thay hoặc bỏ ảnh. Bản nháp được giữ khi xoay màn hình.
- MainActivity mở bộ chọn tài liệu Android (OpenDocument, image/*). EventEditor giữ quyền đọc lâu dài của URI, kiểm tra MIME và khả năng giải mã trước khi chấp nhận ảnh.
- Không có ảnh thì thẻ/chi tiết bỏ hẳn khung ảnh. URI không còn đọc được cũng không làm app bị dừng.
- imageUri giữ ảnh gốc cục bộ; CloudCover giải mã/nén JPEG thumbnail để Flutter đọc được. Di chuyển/xóa ảnh gốc có thể làm mất quyền đọc.
- EventCategoriesTest, EventSearchTest kiểm tra chủ đề; EventDatabaseTest kiểm tra lưu/sửa/bỏ ảnh; SessionDatabaseTest kiểm tra migration v1/v2/v3 và giữ quan hệ; EventPhotoTest kiểm tra ảnh lớn, hướng ảnh và ảnh lỗi; DesignScreenshotTest kiểm tra chọn/lọc chủ đề trên UI.

## Firebase — thiết lập

- app/google-services.json + build.gradle.kts: định danh Firebase và SDK Firestore; FirebaseInitProvider khởi tạo tự động.
- AndroidManifest.xml: quyền Internet/trạng thái mạng.
- androidTest/.../features/cloud/data/FirebaseSetupTest.java: kiểm tra project và server từ chối setup_checks, không sửa dữ liệu app.
- ../cloud/firebase: database, rules, emulator và hướng dẫn đồng bộ E.

## Mục E — đồng bộ Cloud

- UI: features/cloud/ui/CloudActivity.java + res/layout/cloud_screen.xml + values/cloud_strings.xml. Tab từ danh sách event/session mở trạng thái đồng bộ, nút tải danh mục và nút gửi thay đổi; không có form tài khoản.
- Logic: CloudViewModel giữ trạng thái và yêu cầu tải/gửi; CloudSync đăng ký thay đổi Room và lịch WorkManager; CloudSyncWorker chụp/gửi/ghi nhận revision, xử lý lỗi và thử lại.
- Data: SyncState/SyncStateDao lưu trạng thái bền vững; SyncSchema migration/trigger; CloudSnapshot lấy event/session trong transaction; CloudCover dùng shared/data/PhotoDecoder; CloudPublisher gửi danh mục và biên nhận private trong cùng Firestore transaction, so sánh revision đã đồng bộ để phát hiện xung đột. CloudDownload đọc Firestore và khôi phục event, session, ảnh thu nhỏ trong một giao dịch SQLite.
- EventDatabase v6 giữ toàn bộ dữ liệu; EventDao giữ publicId khi sửa. Trigger theo dõi cả xóa cascade. ID 5 event cũ khớp Flutter để giữ yêu thích.
- Không dùng Firebase Authentication hoặc phân quyền tài khoản. BuildConfig nhận cấu hình ghi Cloud riêng từ sync.properties/biến môi trường, không commit khóa. CloudPublisher ghi biên nhận private và danh mục cùng transaction; rules kiểm tra getAfter().
- CloudSyncTest/CloudCoverTest/CloudSyncWorkerTest chạy với Android runtime. Test Firestore tạo/xóa dữ liệu chỉ dùng demo-eventa và máy thử riêng.

## Giờ kết thúc session và cảnh báo trùng lịch ở User

- Session.endTime lưu HH:mm; time vẫn là giờ bắt đầu, giữ tương thích catalog cũ. timeRange() dùng chung ở thẻ, timeline và chi tiết.
- session_editor_screen.xml ↔ SessionEditorActivity: hai ô giờ dùng shared/ui/TimeField.java, mở bộ chọn 24 giờ trong shared_popup.xml bo góc; giữ bản nháp khi xoay màn hình.
- SessionValidation.validRange: bắt buộc kết thúc sau bắt đầu, trong cùng ngày; áp dụng trước khi lưu.
- Migration 5 → 6 thêm endTime TEXT NOT NULL DEFAULT ''. Giữ ID session/event, publicId và trạng thái đồng bộ; không tự đoán thời lượng của session cũ. Khi sửa session cũ phải bổ sung giờ kết thúc.
- CloudSnapshot gửi endTime; thay đổi session vẫn được trigger ghi nhận và tự đồng bộ. Trường rỗng cho dữ liệu cũ vẫn hợp lệ.
- SessionDatabaseTest kiểm tra nâng cấp từ v1–v5, giữ thông tin đồng bộ và lưu/sửa giờ kết thúc; SessionScreenTest kiểm tra khoảng giờ và CRUD; CloudIntervalTest kiểm tra payload và revision.
- Cảnh báo trùng lịch thuộc app User, chỉ so sánh các session người tham dự đã chọn, không cấm Admin tổ chức nhiều phiên song song.

Kiểm chứng 20/11/2026: build APK, 15 unit test và lint đạt (0 lỗi, còn cảnh báo có sẵn); migration v1–v5, CRUD/chọn giờ và payload đạt trên Android API 36. CloudSyncTest xác nhận endTime đọc lại qua Firestore emulator demo-eventa; không ghi dữ liệu kiểm thử lên project thật.

## Thời điểm tạo sự kiện

- Room v7 thêm `Event.createdAt` là Unix milliseconds. `EventDao.insert` đặt thời điểm lúc lưu và `update` giữ giá trị gốc. Bản ghi cũ có giá trị 0 để biểu thị chưa biết.
- Danh sách dùng `createdAt DESC`. `CloudSnapshot` gửi trường khi có giá trị và `CloudDownload` giữ lại khi khôi phục. Firestore giữ schema danh mục v1 vì đây là trường tùy chọn.
- Chi tiết event hiển thị giờ tạo. Explore cũng xếp sự kiện theo giờ tạo, rồi dùng ngày diễn ra giảm dần với dữ liệu cũ.

## Ngày kết thúc sự kiện

- Màn tạo/sửa sự kiện dùng `DateField` cho ngày kết thúc tùy chọn. Room v8 thêm `endDate`; giá trị trống có nghĩa sự kiện kết thúc ngay trong ngày bắt đầu. Firestore gửi `endDate` dạng YYYY-MM-DD khi được chọn.
- Explore mở danh sách **Tất cả**, xếp theo giờ tạo. **Nổi bật** chỉ hiện event chưa kết thúc theo ngày địa phương, tính cả ngày kết thúc. Event đánh dấu hoàn thành vẫn tra cứu được ở **Tất cả** và **Yêu thích**.

## Accounts, roles and communication (01/12/2026)

- `features/account/ui/LoginActivity.java` ↔ `res/layout/account_login_screen.xml`: email/password sign-in, field-level validation, loading feedback, and server role verification. `features/account/logic/AdminAccess.java` guards all Admin activities through `EventaApplication`.
- `features/chat/ui/CommunicationHubActivity.java` ↔ `communication_hub_screen.xml`: private inbox and account roles.
- `features/chat/ui/ChatActivity.java` ↔ `chat_screen.xml`: messages and announcements; `features/chat/data/ChatRepository.java` handles Firestore queries and writes.
- `features/chat/ui/GroupSettingsActivity.java` ↔ `group_settings_screen.xml`: optional group, assigned managers, invitation rotation, QR and sharing. `features/chat/data/CommunicationRepository.java` handles group/invitation/account writes.
- `features/notifications/data`: FCM device registration, permission-aware foreground notifications and device removal before sign-out.
- `features/events/ui/details/EventDetails.java` ↔ `event_details_screen.xml`: opens the group settings for the event public ID.

No Room schema change; existing event/session data stays in place. See root `COMMUNICATION.md` for required Firebase setup and tests.

## Waitlist

- `waitlist_screen.xml` ↔ `features/waitlist/ui/WaitlistActivity.java`: trạng thái mở/đóng, người đang chờ và xác nhận duyệt người tiếp theo.
- `features/waitlist/data/WaitlistRepository.java`: truy vấn các mục đang chờ theo thời gian đăng ký và duyệt theo transaction. Lối vào nằm trong `event_details_screen.xml` ↔ `EventDetails.java`.
- Firestore lưu `waitlists/{eventPublicId}/entries/{uid}`. Không sửa Room. Rules và index nằm trong `cloud/firebase`.
