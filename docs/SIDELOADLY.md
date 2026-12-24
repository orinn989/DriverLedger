# Cài DriveLedger trên iPhone riêng bằng Sideloadly

Ứng dụng lưu dữ liệu local và không yêu cầu iCloud/CloudKit. Không cần tài khoản Apple Developer trả phí để tạo IPA này hoặc cài qua Sideloadly. Bạn vẫn cần Apple ID miễn phí để Sideloadly ký trên máy mình. Không đưa Apple ID, mật khẩu, mã xác minh hoặc chứng chỉ ký vào GitHub Actions/chat.

## Lấy file IPA từ GitHub Actions

1. Mở Actions của repository, chọn workflow **iPhone IPA for Sideloadly**.
2. Chọn lượt chạy thành công mới nhất, tải artifact **DriveLedger-unsigned-iPhone**.
3. Giải nén ZIP để lấy `DriveLedger-unsigned.ipa`. File JSON bên cạnh ghi phiên bản, Bundle ID, iOS tối thiểu và checksum SHA-256.

Workflow archive **Release cho iPhoneOS/arm64**, không phải Simulator. IPA chưa ký và chưa thể mở trực tiếp trên iPhone; Sideloadly sẽ ký lại khi cài. CI không dùng Team ID, certificate, provisioning profile hoặc secret Apple. Kết quả kiểm thử và ảnh Simulator nằm trong workflow **iOS CI** riêng; việc đóng gói thành công không tự xác nhận mọi kiểm thử đều qua.

Trên Mac có Xcode, lệnh tương đương là:

```bash
scripts/build_ios.sh unsigned-ipa
```

Đầu ra mặc định: `build/ipa/DriveLedger-unsigned.ipa`. Có thể đặt `IPA_PATH` và `ARCHIVE_PATH` để đổi nơi lưu. Script từ chối app Simulator, deployment target khác iOS 17, app đã có profile/signature hoặc cấu hình CloudKit đang bật.

## Cài trên máy bạn

Tải Sideloadly từ [trang chính thức](https://sideloadly.io/), kết nối iPhone và xác nhận tin cậy máy tính. Chọn IPA, thiết bị và đăng nhập Apple ID trực tiếp trong Sideloadly, rồi cài. Làm theo hướng dẫn trên thiết bị nếu cần bật Developer Mode hoặc tin cậy tài khoản trong Cài đặt.

Theo Sideloadly, Apple ID miễn phí ký ứng dụng trong 7 ngày; công cụ có tính năng tự gia hạn. Bật gia hạn theo hướng dẫn của công cụ. Trên Windows, trang chính thức yêu cầu các thành phần iTunes/iCloud bản web của Apple; đây là thành phần phía máy tính, không có nghĩa DriveLedger cần lưu dữ liệu lên iCloud. [Hướng dẫn và FAQ Sideloadly](https://sideloadly.io/)

Giữ Apple ID và Bundle ID ổn định khi gia hạn/cài đè. Xuất JSON sao lưu trước khi cập nhật, tránh xóa ứng dụng vì sổ local nằm trong vùng dữ liệu của ứng dụng. Kiểm tra trên iPhone thật sau khi cài: tạo/sửa chuyến, đóng mở lại, khôi phục bản sao và các quyền tùy chọn. Không cần bật đồng bộ iCloud để dùng các luồng local.
