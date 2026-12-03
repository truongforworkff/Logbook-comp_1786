# COMP1786 — Eventa

> Update 01/12/2026: authentication, role assignment and chat are described in [COMMUNICATION.md](COMMUNICATION.md). Previous no-auth verification notes below describe the earlier version.
Nhánh **main** là bản Eventa đã kiểm thử và giữ nguyên các bài logbook. Hai ứng dụng coursework:

- [cw-admin](cw-admin/README.md): Admin Android Java/XML, giao diện sáng/hồng; A–D và Cloud E, chủ đề/ảnh tùy chọn.
- [cw-user](cw-user/README.md): Explore Dart/Flutter, giao diện xanh/trắng; G/H đọc Firestore trực tiếp, lọc/tìm và yêu thích cục bộ.
- [cloud/firebase](cloud/firebase/README.md): Firebase Spark, cấu hình đồng bộ, giới hạn và kiểm thử.
- [logbook](logbook/README.md): bài thực hành Java/XML Views.

Mở cw-admin bằng Android Studio cho Admin; mở cw-user/app cho Flutter. Xem README từng thư mục để build và kiểm tra. Admin bắt buộc đăng nhập bằng tài khoản có role admin; cấu hình kết nối của bản Admin giữ riêng, không commit vào Git.

Thiết lập dữ liệu Android và Firebase: xem [hướng dẫn database](cloud/firebase/README.md).
