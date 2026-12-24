# DriveLedger

Sổ tài xế tiếng Việt dùng trên điện thoại và máy tính, lưu dữ liệu cục bộ.

**Dùng ứng dụng:** https://easyhouse.site/DriverLedger/

Bản dự phòng: https://orinn989.github.io/DriverLedger/

VPS Hardcore phục vụ ứng dụng qua HTTPS và tự lấy bản đã qua kiểm thử từ GitHub khoảng hai phút một lần. Xem [vận hành VPS và chuyển dữ liệu](docs/VPS.md). Không cần đưa khóa SSH vào GitHub.

Mở bằng Safari rồi chọn **Chia sẻ → Thêm vào Màn hình chính**. Không cần tài khoản Apple Developer hoặc iCloud. GitHub Actions kiểm thử, build và xuất bản sau mỗi thay đổi web trên `main`; VPS tự cập nhật bản đã xác minh.

- Ghi và sửa chuyến xe; tìm kiếm, lọc trạng thái, nền tảng và phương tiện.
- Thu chi, danh mục, thanh toán từng phần, hoa hồng và công nợ.
- Báo cáo ngày/tuần/tháng/năm, khoảng tùy chọn, so sánh kỳ trước, biểu đồ và CSV.
- Phương tiện, đồng hồ km, bảo dưỡng và nhắc hạn trong ứng dụng.
- Sổ thật bắt đầu trống, demo tách riêng chỉ xem. IndexedDB và bộ nhớ đệm ứng dụng hỗ trợ ngoại tuyến sau lần tải đầu.
- Sao lưu JSON, xem trước/gộp/thay thế và giữ bản trước khôi phục. **Giữ bản sao JSON định kỳ:** dữ liệu không tự đồng bộ và có thể mất khi xóa dữ liệu trình duyệt.

Xem [hướng dẫn dùng và triển khai web](docs/WEB.md), [quy tắc tài chính](docs/FINANCIAL_RULES.md), [roadmap](docs/ROADMAP.md) và [trạng thái kiểm thử](docs/WORK_LOG.md).

## Phát triển web

Node.js 24:

```powershell
cd web
npm ci
npm test
npm run build
npx playwright install chromium webkit
npm run test:e2e
```

Để kiểm tra đúng GitHub Pages, đặt `$env:BASE_PATH='/DriverLedger/'` trước khi build và chạy trình duyệt. `npm run dev` chạy bản phát triển; `npm run preview` xem bản build. [Workflow web](.github/workflows/web.yml) kiểm tra WebKit điện thoại/Chromium desktop và xuất artifact PNG/báo cáo.

## Nguồn iOS được giữ lại

Mục tiêu hiện tại là web theo yêu cầu người dùng. Mã native lịch sử vẫn giữ iOS 17, Swift 6 và SwiftUI; không tiếp tục yêu cầu ký IPA hay CloudKit để dùng bản web. Xem [kiến trúc native](docs/ARCHITECTURE.md), [build iOS](docs/BUILD_IOS.md) và [Sideloadly](docs/SIDELOADLY.md) nếu cần quay lại.

Khi sửa Swift, chạy `scripts/validate_swift.sh`; Apple build/test qua [iOS CI](.github/workflows/ios-ci.yml). Thay đổi chỉ trong web không khởi chạy build native.
