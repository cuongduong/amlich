# Âm lịch

Ghi việc và lên lịch theo **ngày âm lịch Việt Nam** (thuật toán Hồ Ngọc Đức, múi giờ UTC+7), ví dụ giỗ, rằm, mùng 1, Tết.

## Bản web (`index.html`)

- Một file HTML duy nhất, không cần cài đặt hay máy chủ: mở trực tiếp trong trình duyệt là dùng được.
- Dữ liệu lưu trong trình duyệt (localStorage) của từng người, không gửi đi đâu.
- Xuất file `.ics` để nhập vào Apple Calendar, Google Calendar, Outlook.
- Sao lưu / khôi phục bằng file `.json` (cùng định dạng với bản macOS).

### Đăng lên GitHub Pages

Vào **Settings → Pages**, mục *Build and deployment* chọn **Deploy from a branch**, nhánh `main`, thư mục `/ (root)`, bấm **Save**. Sau khoảng một phút, app có ở địa chỉ `https://<tên-tài-khoản>.github.io/amlich/`.

## Bản macOS (`mac/`)

App SwiftUI, tự đồng bộ việc vào lịch “Âm lịch” trong app Lịch (iCloud).

```bash
cd mac
./build.sh   # chỉ cần Command Line Tools: xcode-select --install
```

App được tạo ở `mac/build/Âm lịch.app`, kéo vào thư mục Applications. Xem thêm [mac/README.md](mac/README.md).
