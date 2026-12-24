# DriveLedger trên VPS Hardcore

Đích chính: **https://easyhouse.site/DriverLedger/**. Địa chỉ HTTPS dự phòng theo IP: **https://driverledger.160-191-55-253.sslip.io/DriverLedger/**. GitHub Pages vẫn hoạt động tại https://orinn989.github.io/DriverLedger/.

Đã xác minh ngày 25-12-2026: DNS Tenten trỏ đúng IP, chứng chỉ HTTPS hợp lệ, HTTP tự chuyển sang HTTPS. WebKit điện thoại và Chromium đều qua lưu sổ/tải lại/ngoại tuyến trên tên miền chính. [Actions run #3](https://github.com/orinn989/DriverLedger/actions/runs/51632397961) qua đủ 54 kiểm thử, build và xuất bản.

## Cập nhật tự động

1. Push mã web lên `main`.
2. GitHub Actions chạy kiểm thử dữ liệu, bộ cập nhật VPS và WebKit/Chromium; build và xuất bản lên Pages sau khi tất cả thành công.
3. `driverledger-update.timer` trên Hardcore kiểm tra mỗi khoảng hai phút. Nó chỉ tải HTTPS từ địa chỉ Pages của dự án, giới hạn kích thước, kiểm tra đường dẫn và SHA-256 của từng tệp, rồi chuyển symlink `current` sau khi tải đủ bản phát hành ổn định.
4. Caddy phục vụ tệp tĩnh và tự cấp/gia hạn HTTPS. Không cần khóa SSH hay token GitHub trên VPS hoặc trong GitHub Actions.

Tài khoản hệ thống `driverledger` chỉ ghi được `/srv/driverledger`, không có shell đăng nhập. Dịch vụ có giới hạn CPU/RAM. Cấu hình và script nằm trong [deploy/vps](../deploy/vps); chúng không tự sửa dịch vụ Minecraft hoặc wallet. Chỉ mở thêm TCP 80/443 phục vụ web và xác minh chứng chỉ.

Các lần triển khai giữ nguyên bản phát hành trước. Khi mất mạng hoặc gặp tệp sai checksum, VPS giữ phiên bản hiện hành. Việc xuất bản chỉ thay mã web; không có dữ liệu sổ trên VPS.

## Tên miền và chuyển sổ

Tại Tenten, dùng nameserver đúng với trang quản lý DNS chứa bản ghi `A @ → 160.191.55.253`. Sau khi đổi nameserver, DNS công khai có thể còn cache cấu hình cũ. Nếu báo `REFUSED` từ nameserver Cloudflare, kiểm tra mục **Nameserver** tại nơi quản lý tên miền; chỉ thêm bản ghi tại Tenten chưa đủ nếu ủy quyền vẫn còn ở Cloudflare. HTTPS chỉ hoàn tất khi DNS công khai phân giải đúng và TCP 80/443 tới được VPS. Không tắt xác minh chứng chỉ để bỏ qua lỗi này.

**Mỗi tên miền là một kho dữ liệu trình duyệt riêng.** Trước khi chuyển từ GitHub Pages hoặc địa chỉ tạm sang easyhouse.site, xuất JSON ở trang cũ, rồi khôi phục trên trang mới. Tự động triển khai không tự chuyển hay đồng bộ sổ. VPS hiện chỉ lưu mã ứng dụng; hãy tiếp tục sao lưu JSON định kỳ.

## Kiểm tra và quay lại bản trước

```sh
systemctl status caddy driverledger-update.timer
journalctl -u driverledger-update.service -n 20 --no-pager
readlink /srv/driverledger/current
readlink /srv/driverledger/previous
curl -I https://easyhouse.site/DriverLedger/
```

Để giữ một bản cũ, dừng timer trước khi đổi `current` về đích đã kiểm tra trong `/srv/driverledger/releases/`. Đổi symlink qua tên tạm rồi `mv -T` để chuyển nguyên tử; không sửa hoặc xóa thư mục bản phát hành đang phục vụ. Sau khi sửa nguồn và kiểm thử, bật lại timer. Không cần reload Caddy chỉ để đổi phiên bản tệp.

Kiểm thử bộ cập nhật phải chạy trên Linux (tạo symlink thật):

```sh
python3 -m unittest discover -s deploy/vps -p 'test_*.py'
```

Khi sửa `Caddyfile`, chạy `caddy validate` trước khi reload. File mặc định ban đầu được giữ tại `/etc/caddy/Caddyfile.before-driverledger`. Caddy giữ khóa TLS trong kho riêng của dịch vụ; không đưa vào Git hoặc log.
