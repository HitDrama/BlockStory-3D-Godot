# BlockStory 3D Studio V1.0 RC30 — Dựng cảnh 3D khi cần

## Vấn đề (từ người dùng)
Chỉnh nhịp đọc (tốc độ giọng, từ/phút) rất lag vì mỗi lần chỉnh, studio dựng lại toàn bộ cảnh 3D (môi trường, nhân vật) và giải mã lại file giọng trên luồng giao diện.

## Thay đổi
- Nạp Scene JSON: chỉ tính timeline + danh sách shot, KHÔNG dựng cảnh 3D. Khung xem trước hiện "Cảnh 3D chưa dựng" + nút "▶ DỰNG XEM TRƯỚC".
- Chỉnh tốc độ giọng / từ-phút mục tiêu / khung 16:9–9:16 / tự diễn xuất: chỉ tính lại thời lượng. Nếu cảnh đã dựng thì gỡ cảnh (nhẹ), không dựng lại.
- Cảnh 3D được dựng khi: bấm ▶ Phát, bấm DỰNG XEM TRƯỚC, hoặc tiến trình render khi CHẠY SẢN XUẤT (tiến trình render dựng cảnh riêng, như trước).
- Giải mã WAV sau khi đổi tốc độ chuyển sang luồng nền; quay về 1.00× dùng lại bản giải mã gốc.
- Quét va chạm / camera chuyển sang lúc dựng xem trước (render vẫn tự kiểm tra như cũ).

## Kiểm tra trên Linux
| Mục | Kết quả |
|---|---|
| Nạp JSON (26 shot) | PASS 26 ms, 0 nhân vật dựng |
| Đổi tốc độ 1.30× với 37 câu giọng | PASS, khung giao diện dài nhất 278 ms (CPU ảo, không GPU) |
| Vẫn chưa dựng cảnh sau khi đổi | PASS |
| Dựng xem trước theo yêu cầu | PASS |
| Đổi thông số sau khi đã dựng → gỡ cảnh, không dựng lại | PASS |
| 12 unit test | PASS (17/29/10/10/8/4/10/17/20/16/17/25) |
| Selftest (headless) | 2057 PASS, 13 FAIL — đúng 13 lỗi cũ có từ RC27, không lỗi mới |

Ghi chú: selftest có đồ họa (xvfb) bị máy test dừng do giới hạn RAM; bản RC29 gốc cũng bị y hệt trên máy này, nên đây là giới hạn máy test.

## CHƯA KIỂM TRA
- Cảm giác mượt khi kéo thanh tốc độ trên Windows/RTX 4060.
- Bản khách 1.0.30 (exe) trên Windows.
