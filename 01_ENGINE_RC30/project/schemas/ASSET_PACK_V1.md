# Gói tài nguyên BlockStory — `blockstory.asset_pack/1` (V0.18)

Một gói là **một thư mục** có `asset_pack.json` và các file 3D. Tool chỉ **đọc** dữ liệu: không chạy mã trong gói, không chạy script trong `.blend`.
Kiểm tra tham chiếu: `docs/spec/reference_validator/asset_pack_ref.py` (Godot `scripts/assets/asset_pack.gd` cho cùng mã lỗi).

## 1. `asset_pack.json`
```json
{
 "schema": "blockstory.asset_pack/1",
 "pack": {"pack_id": "demo_robot", "name": {"vi": "…", "en": "…"}, "version": "1.0.0", "author": "…", "description": "…"},
 "assets": [
  {"id": "chr_usr_robot", "type": "character", "file": "robot.glb", "name": {"vi": "Robot Bíp", "en": "Beep"},
   "license": {"spdx": "CC0-1.0", "author": "…", "source": "…"}, "ai_hint": "…", "tags": ["robot"],
   "forward": "+Z", "height_m": 1.9, "rig_map": "blockstory_parts", "keep_face": true,
   "appearance": {"skin": "#b8c4cf", "hair_style": "bald"}},
  {"id": "prp_usr_windmill", "type": "prop", "file": "windmill.glb", "height_m": 4.0, "anim": "spin", "license": {"spdx": "CC0-1.0"}, "ai_hint": "…"},
  {"id": "prp_usr_mailbox", "type": "prop", "height_m": 1.3, "license": {"spdx": "LicenseRef-Own"}, "ai_hint": "…",
   "generator": {"kind": "blockstory_parts", "parts": [
     {"shape": "box", "size": [0.42, 0.34, 0.56], "center": [0, 1.02, 0], "color": "#d0322b"},
     {"shape": "cylinder", "radius": 0.21, "height": 0.56, "center": [0, 1.19, 0], "axis": "z", "color": "#d0322b"}]}}
 ]
}
```
- `id`: `chr_usr_<tên>` (type `character`) hoặc `prp_usr_<tên>` (type `prop`), chữ thường + số + `_`.
- `file`: `.glb` / `.gltf` trong gói (không `..`, không đường dẫn tuyệt đối). `.fbx` / `.obj` / `.dae` / `.blend` chỉ dùng được khi máy có Blender (tool tự đổi sang GLB).
- `height_m` (0.05–30): chiều cao sau khi nhập; tool tự scale, đặt đáy ở y = 0, căn giữa.
- `forward`: hướng mặt trước của mô hình trong file (`+Z` = chuẩn glTF / Blender xuất; tool xoay về −Z của BlockStory).
- `anim` (đồ vật): tên hoạt ảnh trong GLB, phát lặp theo thời gian phim (xem trước = video).
- `license.spdx`: `CC0-1.0`, `CC-BY-4.0`, `CC-BY-3.0`, `MIT`, `Apache-2.0`, `LicenseRef-Own` (tự làm). CC-BY / MIT / Apache cần `author`.

## 2. Nhân vật GLB (`rig_map: blockstory_parts`)
Mỗi phần cơ thể là một node đặt **đúng tên rig blocky_v1**, gốc node tại khớp, tư thế đứng thẳng tay buông:
`Hips, Spine, Chest, Neck, Head, UpperArmL/R, ForearmL/R, HandL/R, ThighL/R, ShinL/R, FootL/R` (bắt buộc: Hips, Spine, UpperArm, Forearm, Thigh, Shin hai bên).
Bên trái nhân vật là bên trái của chính nhân vật (khi nhìn +Z trong file: trái = +X).
Mesh con không có tên rig đi theo node rig gần nhất phía trên. `keep_face: true` (mặc định) giữ đầu khối BlockStory có 40 biểu cảm;
khi đó file không cần node `Head`. Nhân vật GLB dùng được mọi hành động, cầm đồ (GripL/GripR), ngồi, đi như nhân vật có sẵn.
Chưa hỗ trợ: GLB da liền có skin/bone weights (Mixamo…) — tách mesh theo phần trước khi đưa vào.

## 3. Generator khai báo (`blockstory_parts`)
Tạo đồ vật không cần file 3D: tối đa 400 phần, `shape` ∈ `box` (size [x,y,z]), `cylinder` / `cone` (radius, height, axis x|y|z), `sphere` (radius);
`center` [x,y,z] (±50 m), `color` `#rrggbb`. Tool dựng hình rồi xuất GLB vào thư mục cài.

## 4. Giới hạn và mã lỗi
File ≤ 64 MB, ≤ 200 000 tam giác, ≤ 2 000 node, ≤ 16 ảnh; phần mở rộng glTF bắt buộc chỉ: KHR_materials_emissive_strength, KHR_texture_transform,
KHR_materials_unlit, KHR_mesh_quantization, KHR_materials_specular, KHR_materials_ior. File trong gói chỉ: json glb gltf bin png jpg jpeg txt md fbx obj mtl dae blend.

| Mã | Ý nghĩa |
|---|---|
| A001 / A002 / A003 | thiếu/hỏng `asset_pack.json` · sai schema · `pack_id` sai mẫu |
| A004 | gói chứa file không cho phép (mã chạy được: .py .exe .bat .js …) — cả gói bị từ chối |
| A005 | id / type / height_m sai |
| A006 | giấy phép không cho phép hoặc thiếu tác giả |
| A007 | thiếu file / đường dẫn file không hợp lệ |
| A008 / A009 | GLB hỏng / glTF JSON hỏng hoặc không phải 2.0 |
| A010 | buffer / ảnh trỏ ra ngoài gói (`..`, đường dẫn tuyệt đối, URL) |
| A011 | phần mở rộng glTF bắt buộc không hỗ trợ |
| A012 | quá nặng |
| A013 | nhân vật thiếu phần rig / rig_map không hỗ trợ |
| A014 | id đã có |
| A015 | cần Blender để đổi FBX/OBJ/DAE/BLEND (chưa có) hoặc đổi thất bại |
| A016 | generator sai |
| A017 | không có hoạt ảnh `anim` trong file |
| W001 | (cảnh báo) thiếu ai_hint |

## 5. Cài đặt
App: nút “📦 Nhập gói tài nguyên (GLB/glTF)…”. Dòng lệnh: `-- --asset-check=<thư mục>` / `-- --asset-install=<thư mục> [--asset-dest=<thư mục packs>]`.
Đích mặc định `<gốc>/user_assets/packs/<pack_id>/` (có `pack.json` cho registry + `install_report.txt`). Cài lại cùng `pack_id` thay bản cũ.
Registry nạp `res://packs` rồi `user_assets/packs` (và `--asset-dir=` khi chạy dòng lệnh).

## 6. Blender chế độ nền
Tìm: `<gốc>/config/blender_path.txt` → biến `BLENDER_PATH` → PATH → `C:/Program Files/Blender Foundation/*`.
Lệnh: `blender -b --factory-startup -Y [file.blend] --python-exit-code 1 -P blender/bs_convert.py -- <vào> <ra.glb> <json>`.
Chỉ script `bs_convert.py` của tool được chạy; `-Y` tắt tự chạy script trong `.blend`. Chỉ chạy lúc cài gói, không chạy cùng lúc render.

## 7. RC04 Studio — gói mở rộng từ Downloads
- Tab TÀI NGUYÊN → TẢI GÓI MẪU SẢN XUẤT. ZIP mẫu có manifest, GLB và generator hợp lệ.
- Đổi pack_id và ID tài nguyên khi tạo gói mới; chỉ nhận character/prop theo schema hiện tại. Các ID core khác vẫn có trong inventory nhưng chưa nhập qua addon này.
- Đặt asset_pack.json tại gốc ZIP hoặc trong một thư mục gói duy nhất. Tên file ASCII, không có đường dẫn tuyệt đối, ký tự đặc biệt, symlink, BAT/EXE/Python. Giới hạn: ZIP 128 MiB, tổng giải nén 256 MiB, mỗi file 64 MiB, 1000 mục.
- Bấm THÊM GÓI TÀI NGUYÊN ZIP, chọn file trong Downloads hoặc ổ khác. Studio kiểm tra schema, GLB, tạo bản staging, sau đó đưa vào thư viện và nạp registry. Không ghi đè gói cũ.
- Bấm XUẤT INVENTORY + CHATBOT KIT sau khi cài. missing_assets.json chỉ liệt kê ID thiếu phát hiện từ lần kiểm tra Scene JSON gần nhất, không phải toàn bộ tài nguyên có thể cần trong tương lai.
- Chức năng RC04 đã lập trình nhưng chưa nghiệm thu runtime Windows. Quy tắc cài CLI cũ ở mục 5 không thay đổi.
