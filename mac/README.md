# Âm lịch cho macOS

App SwiftUI ghi việc theo ngày âm lịch Việt Nam (thuật toán Hồ Ngọc Đức, UTC+7) và tự ghi vào app Lịch.

- Build: `./build.sh` (cần Command Line Tools). App nằm ở `build/Âm lịch.app`, kéo vào thư mục Applications.
- Dữ liệu: `~/Library/Application Support/AmLich/tasks.json`.
- Đồng bộ: bật “Tự động cập nhật” ở cột phải. App tạo lịch “Âm lịch” (ưu tiên iCloud) và mỗi lần đồng bộ thì tạo lại các sự kiện từ 30 ngày trước trở đi, nên đừng tự thêm sự kiện khác vào lịch này.
