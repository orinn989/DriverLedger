# Dùng DriveLedger trên web

Địa chỉ chính: **https://easyhouse.site/DriverLedger/** trên VPS Hardcore. Bản dự phòng và kênh xuất bản: **https://orinn989.github.io/DriverLedger/**. Workflow [Web PWA](../.github/workflows/web.yml) tự kiểm thử, build và xuất bản khi thay đổi web được push lên `main`; VPS kiểm tra bản đã xác minh khoảng hai phút một lần. Không cần tài khoản Apple Developer, iCloud hay ký IPA.

Xem [VPS.md](VPS.md) để vận hành. **Chuyển tên miền cần xuất/khôi phục JSON** vì dữ liệu trình duyệt không tự chuyển giữa các origin.

## Trên điện thoại

1. Mở địa chỉ trên bằng Safari, đợi ứng dụng tải xong.
2. Chọn **Chia sẻ → Thêm vào Màn hình chính**, rồi mở biểu tượng DriveLedger.
3. Ghi chuyến, thu chi, thanh toán và phương tiện. **Cá nhân → Xuất bản sao JSON** để giữ bản sao ngoài trình duyệt.

Ứng dụng mở với sổ thật trống. **Xem dữ liệu mẫu** bật demo chỉ xem, không ghi dữ liệu mẫu vào sổ. Sau lần tải đầu thành công, ứng dụng và sổ dùng được khi mất mạng. Bản cập nhật có nút **Cập nhật**; đóng biểu mẫu trước khi cập nhật.

## Dữ liệu và giới hạn

- Dữ liệu nằm trong IndexedDB của trình duyệt/ứng dụng web đang mở. GitHub chỉ phục vụ mã ứng dụng công khai, không nhận các bản ghi sổ. Không tự đồng bộ giữa máy tính, Safari và các điện thoại.
- Trước khi ghi dữ liệu lâu dài, hãy dùng biểu tượng trên Màn hình chính. Nếu sổ Safari và biểu tượng có kho dữ liệu riêng, chuyển bằng xuất/khôi phục JSON; không giả định chúng tự chia sẻ dữ liệu.
- Xóa dữ liệu trang web, đổi trình duyệt hoặc thiết bị có thể làm mất sổ. Trình duyệt có thể thu hồi bộ nhớ; yêu cầu lưu trữ bền vững không thay thế bản sao JSON. Tránh dùng cửa sổ riêng tư cho sổ lâu dài.
- JSON giữ toàn bộ sổ, kiểm tra phiên bản và liên kết trước khi ghi. Có xem trước, gộp hoặc thay thế. Thao tác khôi phục giữ một bản trước thay đổi trong cùng giao dịch. Có thể xuất bản đó tại **Cá nhân**. CSV dùng để đọc báo cáo, không phải file khôi phục. File xuất không mã hóa; giữ riêng trên thiết bị.
- Chuyến hoàn thành mới được tính lợi nhuận. Tiền thực nhận, hoa hồng thanh toán và công nợ được tách khỏi lợi nhuận. Số tiền là VND nguyên đồng có kiểm tra tràn Int64; ngày báo cáo theo giờ Việt Nam, khoảng đầu bao gồm/cuối không bao gồm.
- Nhắc hạn xuất hiện khi mở ứng dụng. Không có thông báo hẹn giờ khi ứng dụng đóng. Nhập giọng nói dùng nút đọc chính tả trên bàn phím; bản đồ mở theo thao tác người dùng, vị trí chỉ xin khi bấm nút liên quan. Bản web không có khóa sinh trắc học hoặc đồng bộ CloudKit.
- Bản sao native iOS trước đây dùng định dạng riêng; trình nhập web hiện chỉ nhận `driverledger-web` phiên bản 1, không tự nhận file native.

## Phát triển và triển khai

Yêu cầu Node.js 24, npm và trình duyệt có IndexedDB/BigInt/service worker (mục tiêu Safari iOS 17+ và Chrome hiện đại).

```powershell
cd web
npm ci
npm test
$env:BASE_PATH='/DriverLedger/'
npm run build
npx playwright install chromium webkit
npm run test:e2e
```

`npm run dev` chạy môi trường phát triển; service worker chỉ bật trong bản build. `npm run preview` xem bản build tại `http://127.0.0.1:4173/DriverLedger/` khi đặt cùng `BASE_PATH`. Xóa biến `BASE_PATH` nếu muốn phát triển từ đường dẫn gốc `/`.

Trên GitHub: **Settings → Pages → Source: GitHub Actions**. Workflow dùng artifact của build đã qua unit test, kiểm thử WebKit điện thoại và Chromium desktop, sau đó triển khai vào môi trường `github-pages`. PR chỉ kiểm tra, không triển khai. Có thể chạy lại thủ công qua **Actions → Web PWA → Run workflow**. Không cần secret triển khai riêng. Artifact `web-browser-qa` chứa báo cáo HTML, PNG sáng/tối/chữ lớn và trace khi lỗi. Workflow iOS vẫn giữ để chạy khi sửa native hoặc được gọi thủ công.

Muốn rollback, revert commit web trên main và để Actions kiểm thử/triển khai lại. Không đổi origin hoặc tên database nếu chưa có kế hoạch chuyển dữ liệu; deploy mã mới không xóa IndexedDB.
