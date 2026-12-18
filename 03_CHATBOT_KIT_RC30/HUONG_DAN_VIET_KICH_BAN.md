# HƯỚNG DẪN VIẾT KỊCH BẢN CHO BLOCKSTORY 3D (gửi kèm DANH_MUC_TAI_NGUYEN.md)

1. Xuất đúng định dạng Scene JSON theo scenes.schema.json ("schema": "blockstory.scenes/1"). Chỉ dùng ID có trong danh mục.
2. Video ngang: project.aspect = "16:9". Video dọc (Shorts/TikTok): project.aspect = "9:16", ưu tiên cận cảnh 1 nhân vật.
   Ở khung dọc tool tự đổi cảnh 2 người (cam_two_shot / cam_over_shoulder) thành cận từng người, mở rộng ống kính cho cảnh rộng
   và mặc định cắt nhanh. Short dưới 30 giây (bản Free) ≈ 60–70 từ lời thoại; Pro tối đa 3 phút.
   Có thể cắt Short từ phim dài: trong tool tick "Chỉ xuất một đoạn" và chọn từ cảnh … đến cảnh ….
2b. Thành phố dựng sẵn env_city_01 (BLOCKVILLE): dùng cùng một bối cảnh cho nhiều cảnh, mỗi cảnh chọn điểm đứng khác
   (police_door, bank_door, pizza_door, park_fountain, hospital_door, gas_station...). Thêm "background": {"traffic": 4, "pedestrians": 6}
   để có xe chạy và người qua đường. Ban đêm (time_of_day "night") cửa sổ các tòa nhà tự sáng.
3. Nhịp nhanh, chuyển cảnh liên tục: "director": {"pace": "fast", "cut_every": 1.8, "hero": "<cast_id nhân vật chính>", "auto_acting": true}.
   Tool tự cắt góc máy khoảng 2 giây/lần và cho nhân vật tự diễn theo lời kể. Không cần viết camera_cut.
4. Lời kể ngôi thứ nhất: speaker "narrator". Câu ngắn 5–12 từ, khoảng 30 từ cho mỗi 10 giây. Câu đầu là câu móc gây tò mò, câu cuối để mở tập sau.
5. Mỗi bối cảnh 1–4 shot, mỗi shot 1–2 câu. Đổi bối cảnh bằng transition_in (trn_whip, trn_zoom, trn_cut, trn_fade_black, trn_day_to_night).
6. Mở bối cảnh bằng ovl_location_tag (địa điểm + giờ). Giới thiệu nhân vật bằng ovl_name_tag. Thẻ chữ chỉ hiện khi người dùng tick "In thẻ tên, bảng chữ vào video".
7b. Thể loại kinh dị "In this town": dùng bộ nhân vật chr_hz_* và thị trấn cổ env_old_town_01 (đêm: time_of_day night + lgt_night_moon + wth_fog), âm thanh amb_horror_drone_01, bgm_creepy_lullaby_01, bgm_dread_01, sfx_bell_toll_01, sfx_horror_stinger_01; quái vật bằng appearance.face_style (mask/hollow/grin/glow/blank/stone).
7. Tốc độ giọng: project.voice_speed 1.15–1.3 cho kiểu kể nhanh. Người dùng có thể đặt trong tool "Tốc độ mục tiêu" (project.target_wpm, từ/phút) và "Tăng tốc cả nhịp cảnh" (project.scene_speed 0.7–1.6: khoảng nghỉ, giữ hình, min_duration, shot_time, nhịp cắt máy chia cho hệ số) — chatbot KHÔNG cần tự ghi hai trường này, cứ viết min_duration/hold_after ở nhịp bình thường. Phụ đề kiểu chữ lớn: project.caption_style "punch", caption_words 2.
8. Giới hạn BẢN FREE: video ngang dưới 5 phút (2 video/ngày), video dọc tối đa 30 giây (3 video/ngày), 720p, có logo.
   BẢN PRO: 1080p 60 FPS, video ngang không giới hạn, video dọc tối đa 3 phút, không logo.
9. Nếu cần tài nguyên chưa có, liệt kê riêng ở cuối dưới tiêu đề "TÀI NGUYÊN CẦN TẠO THÊM" (ID đề xuất, loại, mô tả), không dùng trong JSON.
