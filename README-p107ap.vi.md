# Project Cascadia: iPad mini 1 bản cellular (iPad2,7 / P107AP)

[English](README-p107ap.md) | **Tiếng Việt**

Bản chuyển của cây A5 (`devices/a5`) sang **iPad mini đời 1, bản cellular**
(`iPad2,7`, bo mạch `P107AP`, S5L8942X). Cây gốc hỗ trợ bản Wi-Fi
(`iPad2,5` / `p105ap`); nhánh này thêm bản cellular bên cạnh và giữ nguyên
đường của iPad2,5: `./cascadia a5 ...` vẫn là iPad2,5, còn
`./cascadia p107 ...` là iPad2,7.

Mọi thứ ở đây có được nhờ đọc firmware của chính iPad2,7 (iOS 8.4.1, 12H321) và
so với firmware của iPad2,5. Repository không chứa file nào của Apple: giống dự
án gốc, các file đó được tạo trên máy bạn từ IPSW của bạn.

## Trạng thái

Đã kiểm tra trên một iPad2,7 32 GB (iOS 8.4.1 / 12H321, jailbreak EverPwnage),
ngày 2026-12-21.

| Phần | Tình trạng |
|---|---|
| Chuỗi boot cho iPad2,7 (`./cascadia p107 firmware`) | chạy: iBSS, iBEC (hook tự chạy), firmware Wi-Fi/Bluetooth/GPU/camera đều tạo được và qua cùng các phép kiểm như iPad2,5 |
| Linux 6.12 boot từ RAM, kDFU, từ máy chủ Linux | **chạy** |
| Cảm ứng, framebuffer, node DRM, Bluetooth, Wi-Fi (5 GHz), mạng qua USB, pin | **chạy** |
| Linux trên bộ nhớ flash của iPad, 16 GiB nằm cạnh iOS (máy 32 GB, chip SanDisk) | **chạy**: iOS vẫn boot, dữ liệu còn; xem [ghi chép NAND 32 GB](devices/a5/docs/research/p107-nand-32gb.md) |
| Boot không cần máy tính (app Cascadia trên iOS) | **chạy** |
| Desktop (labwc) trên GPU | **chạy** sau khi cài gói GPU (`./cascadia p107 dev gpu`); thiếu thì labwc bị crash, tạm dùng `WLR_RENDERER=pixman` |
| Trình duyệt (BadWolf, WebKit, có sandbox), YouTube 240p bằng `mpv` + `yt-dlp` | chạy, hơi chậm: xem [tools/p107-extras](devices/a5/tools/p107-extras/README.md) |
| Dùng iPad làm màn hình phụ cho PC Windows (xem dưới) | chạy qua Wi-Fi (đã thử khi boot từ RAM) |
| Camera, âm thanh, chế độ ngủ | chưa thử trên máy này |

Modem di động không được dùng: nó bị giữ ở trạng thái reset.

## Đã thay đổi gì so với dự án gốc

Đường dẫn tính từ `devices/a5/`, trừ khi bắt đầu bằng `.github/` hoặc
`./cascadia`.

- `./cascadia p107 <lệnh>`: chọn bo mạch (`CASCADIA_BOARD=p107`).
- `devices/a5/dts/p107ap.dts`: là `p105ap.dts` mang danh tính của iPad2,7.
  `apple,p105ap` vẫn đứng **đầu** trong `compatible`, để kernel dựng sẵn và các
  script boot của bản phát hành (so khớp chuỗi này) coi nó là iPad mini.
- `devices/a5/dts/p107ap-nand-rw.dts`: như trên, kèm cấu hình NAND.
- `scripts/build-firmware.sh`: `PLAT=p107` với khoá 12H321 của iPad2,7 (khoá
  firmware công khai, từ api.ipsw.me), `P107.mtprops`, phân vùng hệ thống
  `058-23932-023.dmg`. Hash tham chiếu chỉ có của iPad2,5.
- `scripts/extract-h4isp-firmware.py`, `scripts/extract-sgx-firmware.py`: nhận
  thêm bo p107.
- `scripts/patch-ibec-upgrade.py`, `scripts/make-pcless.py`: chấp nhận p107.
- `scripts/p107-dtb.sh`, `scripts/nand-dtb.sh`: thay device tree vào kernel dựng
  sẵn, cho boot từ RAM và từ NAND.
- `tools/ios-ssh.sh`: thêm `IOS_PW=` để chạy không cần terminal.
- `tools/second-monitor/`: script màn hình phụ và file cấu hình mẫu.
- `tools/ci/p107-check.sh` và `.github/workflows/p107ap.yml`: phần kiểm tra ở
  cuối file.
- Phần NAND cho máy 32 GB (8 bank, 4 CAU): driver FTL trong
  `patches/files/drivers/mtd/nand/apple/`, `tools/nand-volume/`,
  `tools/nand-rung*/`, `tools/nand-offline/`, `tools/nand/nandctl.c`.

### Hai bo mạch giống nhau ở đâu (cơ sở của việc chuyển)

- **iBEC / iBSS**: iBEC của iPad2,7 và iPad2,5 (iBoot-2261.30.37) cùng kích
  thước, khác nhau 80 byte, không byte nào là mã lệnh. Vì vậy các địa chỉ hook,
  trampoline và lời gọi của các bản vá là như nhau.
- **DeviceTree**: ADT của iPad2,7 có thêm bốn node của modem, và ngoài ra khác
  13 thuộc tính (model, compatible, phiên bản sản phẩm USB, hai cờ Wi-Fi và các
  cờ sản phẩm). Wi-Fi, Bluetooth, cảm ứng, PMU, GPIO và camera giống nhau.
- **File firmware**: firmware cảm ứng (`P107.mtprops`) trùng từng byte với
  `P105.mtprops`; file Wi-Fi, Bluetooth, GPU và camera qua được phép kiểm hash
  của iPad2,5.

Những điều trên không chứng minh phần cứng giống hệt nhau, vì ADT không mô tả
mọi thứ. Chỉ những gì đã boot thử mới được ghi là chạy ở bảng trên.

## Dùng thử (boot từ RAM, không ghi gì vào iPad)

Cần một máy Linux có Docker, Python 3 và `pyusb`; iPad đang ở iOS đã jailbreak,
cắm cáp; và IPSW của iPad2,7 (`iPad2,7_8.4.1_12H321_Restore.ipsw`, Apple vẫn
cho tải).

```sh
./cascadia p107 get          # kernel và desktop root dựng sẵn
./cascadia p107 firmware     # file của Apple, lấy từ IPSW của bạn
./cascadia p107 build        # kernel + device tree + lớp riêng của iPad này
IOS_HOST=<ip của ipad> ./cascadia p107 flash --kdfu
```

`flash --kdfu` chạy kloader trên iPad qua ssh; khi màn hình tối thì bấm Power
hoặc Home một lần. Muốn về iOS: giữ Power + Home khoảng 10 giây.

Root của Linux không có mật khẩu; ssh đăng nhập bằng các khoá mà bước build đã
nhúng vào image (`~/.ssh/cascadia*.pub` trên máy build). Mỗi lần boot, danh sách
này được chép đè lên root, nên khoá thêm tay trên iPad sẽ mất.

## Đã cài vào flash: dùng hằng ngày

- **Vào Linux**: trên iOS mở app Cascadia, giữ nút. Không cần máy tính.
- **Về iOS**: gõ `reboot` trong Linux (khởi động lại luôn về iOS). Đừng cắt
  nguồn khi Linux đang ghi.
- **Wi-Fi**: `wifi scan`, `wifi connect TÊN MẬT-KHẨU`, `wifi auto on`.
- **ssh**: qua Wi-Fi, hoặc qua USB ở địa chỉ `10.55.0.2`. Mạng USB dùng chuẩn
  CDC-ECM, Windows không có driver.
- **Đừng bấm nút cập nhật trong app.** Bản phát hành của dự án gốc chưa có các
  thay đổi cho máy 32 GB và không đọc được flash này.

Máy này được cài từng bước (thang kiểm thử, `nand-volume create`, rồi ghi bảng
phân vùng và đổ dữ liệu bằng tay qua cổng serial, vì image chạy từ RAM không có
ssh server). Lệnh `./cascadia p107 install` chưa được chạy trọn vẹn trên máy
này. **Trước khi làm bất cứ bước nào:** việc cài ghi lại bảng phân vùng và FTL;
nếu hỏng có thể phải restore, tức lên iOS 9.3.5 và mất jailbreak.

## iPad làm màn hình phụ (PC Windows)

`tools/second-monitor/display.sh` chạy `fbvnc` (gói Alpine `fbvnc`) trên iPad,
kết nối tới UltraVNC server trên PC. Script tắt console của kernel và bàn phím
ảo trước, khi thoát thì bật lại.

Phía PC, mọi bước đều gỡ được:

1. Cài màn hình ảo
   [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)
   (đã ký số): một màn hình, chế độ 1024x768, đặt **dọc** (768x1024).
2. Trong cài đặt màn hình của Windows, đặt màn hình đó **bên trái màn hình
   chính, cạnh trên thẳng hàng**. UltraVNC chia sẻ toàn bộ desktop, còn `fbvnc`
   hiện phần 768x1024 góc trên bên trái, đúng bằng màn hình ảo. Đưa chuột qua
   mép trái màn hình chính là sang iPad.
3. UltraVNC server với `ultravnc.ini` theo mẫu
   `tools/second-monitor/ultravnc.ini.example`. Để `OnlyPollOnEvent=0`, nếu
   không hình chỉ cập nhật khi chuột di chuyển.

Lý do của các cài đặt này: `fbvnc` dùng RFB 3.3 và không hỗ trợ mật khẩu, nên
server phải nhận kết nối không mật khẩu. Đây là điểm yếu. File mẫu giới hạn chỉ
cho địa chỉ của iPad (`AuthHosts`) và chỉ xem (`InputsEnabled=0`); ai trong mạng
LAN chiếm được địa chỉ đó vẫn xem được màn hình ảo. Chỉ bật server khi đang
dùng.

## Vấn đề đã biết

- Nếu `apple,p105ap` không đứng đầu trong `compatible`, lệnh `cascadia-board`
  của initramfs dựng sẵn sẽ in `unknown`.
- Log kernel trên máy này có `ohci-platform ... probe ... failed with error -22`
  và thiếu `regulatory.db` / `clm_blob`. Chưa thấy ảnh hưởng gì.
- App của bản phát hành chỉ nhận iPad2,5. `app/helper.c` và `app/www/index.html`
  ở đây nhận cả hai; build app cần máy Mac có Xcode. Trên iPad đã thử,
  `cascadia.deb` của bản phát hành được vá tay.
- Gói GPU được tạo bằng cách giả lập code driver GPU trong kernelcache ở các địa
  chỉ cố định; với iPad2,7 chúng nằm sau iPad2,5 đúng `0x6000` (lệnh
  `./cascadia p107 dev gpu` tự đặt). Sai độ lệch thì trình giả lập chạy lạc và
  ăn hết bộ nhớ: lần đầu hãy theo dõi nó.
- Cài vào NAND là ghi lại bảng phân vùng và FTL của iPad. Cảnh báo của dự án gốc
  áp dụng đầy đủ: hãy backup trước. Apple không còn ký iOS 8.4.1, nên restore
  qua iTunes sẽ lên iOS 9.3.5.
- Phần ghi mới chỉ thử trên một máy 32 GB chip SanDisk. Các thay đổi trong mã
  FTL dùng chung chưa được chạy lại với chip 16 GB.

## Kiểm tra

`tools/ci/p107-check.sh` (chạy bởi `.github/workflows/p107ap.yml`) kiểm tra cú
pháp các script đã đổi, build hai device tree, xác nhận `p107ap.dts` chỉ khác
`p105ap.dts` ở những chỗ cố ý, và thay device tree iPad2,7 vào kernel của bản
phát hành. Workflow cũng có thể tạo firmware từ IPSW của Apple để kiểm; nó
không tải gì lên, vì kết quả là file của Apple.

## Giấy phép

Như dự án gốc: GPL-2.0 (xem `LICENSE`).
