# Đặc tả Đề xuất: Chế độ Chỉnh sửa & Xây dựng Linh hoạt (`build-edit-spec.md`)

Tài liệu này đề xuất các tính năng giúp việc xây dựng và sắp xếp thành trì linh động hơn thông qua nút **🛠️ Chỉnh sửa** trên giao diện. *(Chờ chủ dự án duyệt trước khi cài đặt.)*

## 1. Kích hoạt Chế độ Chỉnh sửa

- Trên HUD có nút **`🛠️ Chỉnh sửa`** (cạnh nút Cửa hàng).
- Chỉ bật được khi đang ở trong vùng thành và **không** trong đợt tập kích `ACTIVE`.
- Khi bật:
  - Hiện lưới ô 2×2 m trên nền thành trì.
  - Hiện hướng dẫn ngắn: *"Click chọn công trình để Xoay / Di chuyển / Xóa · Chuột phải hoặc Esc để thoát"*.
  - Bấm lại nút `🛠️ Chỉnh sửa`, chuột phải (khi chưa cầm công trình) hoặc `Esc` để thoát chế độ chỉnh sửa.

## 2. Thao tác trên Công trình đã đặt

Khi click chuột trái lên một công trình đã xây trong thành, công trình sáng viền và hiện **Thanh thao tác nhanh** gồm:

| Tính năng | Cách hoạt động | Điều kiện & Ngoại lệ |
| --- | --- | --- |
| **🔄 Xoay (`R`)** | Xoay công trình thêm `90°` theo chiều kim đồng hồ. Cập nhật ngay mô hình và lưới chiếm chỗ. | Công trình vuông (1×1, 2×2, 3×3) luôn xoay được. Cổng 2×1 ↔ 1×2 kiểm tra không chồng lên công trình khác trước khi xoay. Miễn phí. |
| **✋ Di chuyển (`M`)** | Nhấc công trình khỏi ô cũ, biến thành bóng mờ bám theo chuột (xanh = đặt được, đỏ = vướng). Click trái để đặt vào ô mới. | Miễn phí (không trừ thêm tài nguyên). Chuột phải hoặc `Esc` để hủy và trả công trình về đúng chỗ cũ. Nếu dời `Xưởng cưa`, `Xưởng đá`, `Tháp canh` hoặc `Cổng`, tọa độ làm việc của thợ/tháp tự cập nhật theo vị trí mới. |
| **🗑️ Xóa (`X` / `Del`)** | Phá dỡ công trình khỏi thành, xóa khỏi lưới và tự động nối lại các đoạn tường kề bên. | **Nhà chính không được xóa/di chuyển.** Hoàn trả **50%** chi phí đã trả (hoặc **100%** nếu bạn muốn cho phép sắp xếp lại thoải mái). |
| **⬆️ Nâng cấp *(đề xuất thêm)*** | Nâng cấp công trình lên cấp kế tiếp (ví dụ Tháp canh lv1 → lv2 → lv3, Nhà chính lv1 → lv2 → lv3). | Chỉ sáng nút khi đủ tài nguyên và đạt cấp Nhà chính yêu cầu. |

## 3. Tính năng bổ trợ đề xuất cho việc xây dựng

1. **Kéo chuột xây / xóa tường hàng loạt:** giữ chuột trái kéo theo hàng ngang/dọc để đặt nhiều ô tường liên tiếp (hoặc giữ `Shift` + click/kéo để xóa nhanh nhiều ô tường).
2. **Hiển thị ô xanh / đỏ rõ ràng khi đặt hoặc di chuyển:** báo lý do ngay trên bóng mờ (ví dụ: *"Vướng công trình khác"*, *"Ngoài vùng thành"*, *"Không thể bịt kín lối ra"*).
3. **Tự động lưu theo tài khoản:** mọi thao tác Xoay, Di chuyển, Xóa đều gọi `_auto_save()` ngay sau khi hoàn tất.

## 4. Điểm cần bạn duyệt trước khi code

1. Khi **Xóa công trình** ở chế độ Chỉnh sửa, bạn muốn hoàn lại **50% tài nguyên** (như đặc tả gốc) hay **100% tài nguyên**?
2. Bạn có muốn giữ thêm nút **Nâng cấp** và **Kéo tường hàng loạt** vào cùng bản cập nhật này không?
