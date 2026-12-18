# ĐẶC TẢ SCENE JSON — `blockstory.scenes/1` và `blockstory.scenes_synced/1`

Trạng thái: **Bản nháp V1 để duyệt** · 2026-12-03
File máy đọc: `scenes.schema.json`, `scenes_synced.schema.json` (JSON Schema Draft 2020-12)
Ví dụ: `examples/scenes.example.json`, `examples/scenes_synced.example.json`
Bộ tham chiếu + kiểm thử: `reference_validator/blockstory_ref.py` (`selftest`: 26/26 PASS)

## 1. Hai file, hai chủ

| File | Ai viết | Chứa gì | Được sửa tay? |
|---|---|---|---|
| `scenes.json` | Chatbot (biên kịch + đạo diễn) | Ai, ở đâu, nói gì, làm gì, quay thế nào. **Không có thời lượng thoại.** | Có |
| `scenes_synced.json` | BlockStory (Timeline Engine) | Thời gian thật của từng câu, shot, sự kiện; kế hoạch âm thanh; trạng thái liên tục | Không. Sinh lại mỗi khi audio hoặc `scenes.json` đổi |

`scenes_synced.json` ghi lại `sha256` của `scenes.json` và hash ảnh chụp thư viện. Nếu một trong hai thay đổi,
tool biết phải đồng bộ lại.

## 2. Quy ước chung

- **Đơn vị:** mét, giây, độ. **Trục:** Godot, Y hướng lên. Nhân vật nhìn **−Z** khi `facing` = 0°; góc tăng theo chiều kim đồng hồ khi nhìn từ trên xuống.
- **Đồng hồ chung:** t = 0 tại khung hình đầu tiên của phim. `frame = round(t × fps)`. Âm thanh và hình dùng cùng một đồng hồ.
- **Scene và shot:** *scene* = một bối cảnh liên tục (nhân vật, đồ vật, ánh sáng giữ trạng thái). *shot* = một lần đặt máy quay.
  Đổi shot **không** reset nhân vật. Sự kiện bắt đầu trong shot này có thể kéo dài sang shot sau, và kết thúc muộn nhất ở cuối scene.
- **Không thực thi mã:** mọi trường là dữ liệu. Schema dùng `additionalProperties: false` ở mọi cấp, nên trường lạ (vd `"script"`) bị từ chối.

## 3. Mã định danh (ID)

| Loại | Mẫu | Ví dụ | Nguồn |
|---|---|---|---|
| Tài nguyên thư viện | `tiền tố_tên` | `chr_ari`, `env_classroom_01`, `act_wave` | Asset Registry — **phải tồn tại** |
| cast_id | `[a-z][a-z0-9_]{1,31}`, khác `narrator` | `ari` | Do chatbot đặt |
| scene_id / shot_id | `sc001` / `sc001_sh01` | | Shot phải bắt đầu bằng scene_id của nó |
| line_id | `L0001` | | Duy nhất trong cả file |
| spot / camera_point / path / prop_slot | `[a-z][a-z0-9_]*` | `desk_02` | Khai báo trong bối cảnh (registry) |

Tiền tố tài nguyên: `chr` nhân vật · `env` bối cảnh · `prp` đồ vật · `act` hành động · `exp` biểu cảm · `cam` góc máy ·
`trn` chuyển cảnh · `sfx` hiệu ứng âm · `amb` âm nền · `bgm` nhạc nền · `voc` giọng · `lgt` ánh sáng · `wth` thời tiết · `ovl` chữ đồ họa · `vfx` hiệu ứng kể chuyện (V0.12).

## 4. Cấu trúc `scenes.json`

```
{ schema, project, narrator?, cast[], scenes[] }
scenes[] = { scene_id, environment, time_of_day?, lighting?, weather?, ambient?, bgm?, transition_in?, continuity?,
             placements[], props[]?, shots[] }
shots[]  = { shot_id, camera, transition_in?, lines[]?, min_duration?, hold_after?, events[]? }
```

### 4.1 `project`
`title`, `language` (vd `en`, `vi`), `aspect` (16:9 | 9:16), `resolution` (720p | 1080p | 1440p), `fps` (24 | 30 | 60), `subtitles` (none | word | group | line).
Tuỳ chọn tốc độ (RC22–RC28): `voice_speed` 0.7–1.6 (tốc độ đọc), `target_wpm` 0–400 (tốc độ mục tiêu từ/phút, 0 = tắt; tool tự tính `voice_speed`), `scene_speed` 0.7–1.6 (nhịp cảnh: khoảng nghỉ giữa câu, `hold_after`, `pause_*`, `min_duration`, mốc `shot_time` và `director.cut_every` chia cho hệ số). Giọng thật (MP3/WAV tải lên hoặc TTS) được co giãn bằng FFmpeg, giữ nguyên cao độ.

### 4.2 `cast` và `narrator`
Mỗi thành viên: `cast_id`, `character` (chr_*), `voice` (voc_*), `display_name`, `role` (dòng phụ trên thẻ tên), `appearance` (ghi đè).
`appearance` chỉ được dùng các slot mà nhân vật khai báo trong registry. Giá trị kiểu `option` phải nằm trong danh sách `options`.
`narrator.voice` là bắt buộc nếu có câu `speaker: "narrator"`.

### 4.3 `placements` — vị trí đầu scene
`{ cast_id, spot, facing?, pose?, expression? }`. `facing` là một trong: `{angle_deg}`, `{cast_id}`, `{spot}`, `{camera: true}`.
`pose` có `requires.spot_kind` (vd `act_sit` cần spot kiểu `sit`). Mỗi spot có `capacity`.

### 4.4 `props`
`{ prop_id, prop, slot | (held_by + hand), color? }`. Đặt vào `prop_slot` của bối cảnh, hoặc cho nhân vật cầm.

### 4.5 `camera`
`preset` (cam_*) bắt buộc. Thêm một trong: `target` (cast_id, spot, hoặc prop_id từ V0.12), `camera_point` (điểm đặt sẵn trong bối cảnh), `keyframes`.
`with` bắt buộc với preset có `requires_with` (hai người, qua vai, chuyển tiêu điểm). `group` (V0.12) bắt buộc với `cam_three_shot`.
`move` (V0.12, 21 kiểu): static | locked | push_in | pull_out | dolly_in | dolly_out | orbit_left | orbit_right | pan_left | pan_right |
tilt_up | tilt_down | crane_up | crane_down | track_left | track_right | pan_follow | handheld | punch_zoom | rack_focus | reveal.
`keyframes[].at` dùng mốc thời gian (mục 5). Chi tiết preset và bố cục tự động: mục 4.11.

### 4.6 `lines` — lời thoại
`{ line_id, speaker, text, emotion?, delivery?, subtitle? }`. `speaker` = `narrator` hoặc cast_id.
`delivery`: `speed`, `pause_before`, `pause_after`, `style` (gợi ý cho TTS nếu adapter hỗ trợ).
Shot **không có** lời thoại bắt buộc có `min_duration`.

### 4.7 `events` — sự kiện trong shot
Mọi sự kiện có `type` và `at` (mốc thời gian). Trường bắt buộc theo loại:

| type | bắt buộc | ý nghĩa |
|---|---|---|
| action | target, action | Chạy hành động (`loop`, `speed`, `until`) |
| expression | target, expression | Đổi biểu cảm (`intensity`) |
| look_at | target, look | Quay đầu/người nhìn về cast/spot/camera/góc |
| move | target, to | Đi tới spot (`path`, `gait` = act_walk/act_run) |
| sit / stand | target, spot **hoặc** prop_id / target | Ngồi vào spot kiểu sit, hoặc lên xe (V0.10) / đứng dậy, xuống xe |
| prop_attach / prop_detach | target, prop_id, hand / target, prop_id (`to`?) | Cầm / đặt đồ (V0.10: có với tay, xem 4.9) |
| sfx | sound | Hiệu ứng âm (`volume`, `spatial`) |
| overlay | overlay | Thẻ tên, thẻ địa điểm, bảng nhiệm vụ (`text`, `subtext`, `duration`) |
| camera_cut | camera | Đổi góc máy giữa shot |
| camera_shake | intensity, duration | Rung máy |
| light_change | lighting | Đổi ánh sáng (`fade`) |
| bgm_change / ambient_change | bgm / ambient | Đổi nhạc nền / âm nền (`null` = tắt) |

## 5. Mốc thời gian (`at`, `until`, `keyframes[].at`)

| Dạng | Nghĩa |
|---|---|
| `{"line": "L0003", "edge": "start", "offset": 0.2}` | Đầu (hoặc `end` = cuối) câu L0003, cộng/trừ offset giây |
| `{"line": "L0002", "word": 2}` | Lúc bắt đầu từ thứ 2 của câu |
| `{"shot_time": 0.4}` | 0.4 giây tính từ đầu shot |

Luật: mốc `line` phải trỏ tới câu **trong cùng shot**. Giây tuyệt đối của cả phim **không** được dùng trong `scenes.json`.

## 6. Thuật toán đồng bộ (bắt buộc — Timeline Engine)

1. Voice Adapter tạo audio cho từng câu (cache theo `voice + text + delivery`). **Độ dài file WAV là nguồn thời gian duy nhất.**
   Thời lượng ước lượng chỉ dùng cho xem nhanh và phải ghi `timing_source: "estimated"`. Render cuối **từ chối** dữ liệu ước lượng.
2. Con trỏ `t` bắt đầu từ 0. Với mỗi shot: `t += pause_before` → câu chiếm `[t, t + duration]` → `t += pause_after` (mặc định 0.15 s).
3. Cuối shot = `max(cuối câu cuối + hold_after (mặc định 0.3), đầu shot + min_duration)`. Shot sau bắt đầu đúng ở cuối shot trước.
4. Mốc theo từ: dùng thời gian từng từ nếu adapter trả về; nếu không, chia độ dài câu theo số ký tự mỗi từ.
5. Sự kiện được giới hạn trong `[đầu shot, cuối shot]` cho thời điểm **bắt đầu**; thời điểm **kết thúc** giới hạn ở cuối **scene**.
6. `move`: thời lượng = độ dài đường đi ÷ `speed_m_s` của gait. Foley bước chân sinh từ `contact_events` của hành động.
7. Ghi `frame_start`, `frame_end`, `frame` cho mọi shot và sự kiện. Ghi `render_hash` cho mỗi shot để chỉ render lại shot đã đổi.

## 7. Hành vi mặc định (khi chatbot không ghi)

- Nhân vật đang nói: tự nhép miệng theo audio (Lip Sync Engine). Nếu không có hành động nào khác thì chạy `act_talk_gesture`.
- Người nghe trong cùng scene: tự nhìn về người đang nói, trừ khi có `look_at`.
- `emotion` của câu: áp lên người nói từ đầu tới cuối câu, rồi trở lại biểu cảm trước đó.
- Nhạc nền: cùng `id` giữa hai scene thì phát nối tiếp (`continue` mặc định true). Nhạc nền và âm nền tự hạ khi có giọng
  (ducking −9 dB / −6 dB). Tổng phim chuẩn hóa về −14 LUFS.
- Chuyển cảnh: mặc định `trn_cut`. Chuyển cảnh có `sfx` trong registry thì tự phát âm đó.
- `continuity: "continue"`: nhân vật giữ vị trí, đồ cầm, biểu cảm từ scene trước (cùng bối cảnh); `placements` chỉ cần ghi người mới.

## 8. Kiểm tra (Scene Validator)

Kiểm tra theo hai lớp:
1. **Cấu trúc** theo schema. Sai thì dừng, báo lỗi `S001` kèm đường dẫn.
2. **Ngữ nghĩa** đối chiếu với registry:

| Mã | Lỗi |
|---|---|
| E001 | ID trùng; shot_id không khớp scene |
| E010 | Tài nguyên không có trong thư viện / sai loại |
| E011 (W012) | Tài nguyên `planned` — chặn khi render, cảnh báo khi soạn |
| E020 | Ngoại hình dùng slot/option không có |
| E021 | Người nói không có trong cast / thiếu narrator |
| E030–E032 | Spot không có, quá sức chứa, tư thế không hợp spot, nhân vật không hỗ trợ hành động/biểu cảm |
| E040 | prop_slot không có, người cầm không có mặt |
| E050 | Camera thiếu target / with sai / camera_point không có / three_shot thiếu group / insert, object_close không nhắm prop_id |
| E070–E075 | Mốc thời gian sai shot, từ vượt số từ, đối tượng sự kiện không có mặt, spot/path/gait sai, prop_id sai |
| E076 | `sit` + `prop_id` nhưng đồ vật không có chỗ ngồi lái (V0.10) |
| E077 | `prop_detach` với `to` không phải prop_slot của bối cảnh hay prop_id thùng chứa (V0.10) |
| E078 | `trn_match_cut` ở shot đầu phim, thiếu `match_from`/`match_to`, hoặc vật khớp không có trong cảnh tương ứng (V0.12) |
| E079 | Sự kiện `vfx` thiếu trường bắt buộc theo loại hoặc target/to không có trong cảnh (V0.12) |
| E080 | `item` của vfx không phải đồ vật hoặc chưa có hình 3D (V0.12) |
| W031 | Chuyển cảnh cần hình shot trước (hòa tan, trượt, gạt, ngày→đêm…) đặt ở shot đầu phim → hiện dần từ màn đen (V0.12) |
| W041 | `sfx` có `spatial: true` nhưng không có `target` → phát ở giữa (V0.13) |
| E081 | Sự kiện `animal` trên đồ vật không phải con vật, hoặc hành vi con vật đó không làm được (V0.15) |
| W060 | Người nói không có mặt trong scene (giọng ngoài khung hình) |

Thông báo lỗi viết bằng tiếng Việt, ghi rõ vị trí (`scenes[0](sc001).shots[2](sc001_sh03).events[1]`) và gợi ý giá trị hợp lệ.
Tool có thể xuất danh sách lỗi thành văn bản để dán lại cho chatbot sửa.

## 4.8 Đồ vật tự di chuyển (V0.7, trường tùy chọn — vẫn `/1`)
- `props[]` thêm cách đặt thứ ba: `{prop_id, prop, spot, facing_deg?}` — xe, con vật… đứng tại một spot của bối cảnh.
- Sự kiện `prop_move` {`prop_id`, `to`, `path`?, `speed`?}: đồ vật đi tới spot `to` (theo path nếu có). Vận tốc = `motion.speed_m_s` của đồ vật × `speed`.
  Thời gian kết thúc giới hạn ở cuối scene như `move`. Mã lỗi: E040 (spot đặt đồ không có), E075 (prop_id không có), E074 (spot/path đích không có).

## 4.9 Tương tác đồ vật và lên xe (V0.10, vẫn `/1`)
- **`prop_attach`** `{target, prop_id, hand: left|right|both}`: nhân vật với tay tới đồ vật (0.45 s), cầm, thu tay về (tổng 0.9 s).
  Đồ ở thấp thì ngồi xổm, ở xa thì nghiêng người; tay tới đúng chỗ bằng IK. Đồ có thể đang ở prop_slot, ở spot, trong thùng chứa,
  hoặc **trên tay người khác** → hai người cùng đưa tay ra giữa = đưa / nhận.
  `hand: "both"` với đồ có tag `pushable` (xe đẩy) = **đẩy xe**: xe đi trước người 0.95 m, hai tay trên tay đẩy, đi theo mọi `move`.
  `hand: "both"` với đồ khác = bê bằng hai tay trước ngực.
- **`prop_detach`** `{target, prop_id, to?}`: `to` = id prop_slot (kệ `shelf_NN_item`, quầy `checkout_NN_belt`, mặt bàn…) hoặc prop_id của
  thùng chứa (tag `container`: xe đẩy, giỏ, túi) → đặt vào; không có `to` → đặt xuống đất trước mặt; đang đẩy xe → buông xe tại chỗ.
- **Lên xe**: `{"type": "sit", "target": "leo", "prop_id": "car"}` — đồ vật phải có `interactions` act_drive (ô tô con, taxi, xe cảnh sát)
  hoặc act_ride (xe đạp, xe máy, xe tay ga). Nhân vật bước từ cửa xe vào ghế trong 0.8 s, tay đặt lên vô lăng/ghi đông, đi cùng xe khi
  `prop_move`. Xuống xe: `stand` (hoặc `move`).
- Engine tự kiểm tra va chạm cả phim (người chồng người, đứng trong đồ vật, xe xuyên vật cản/người) và báo trong khung KIỂM TRA FILE.

## 4.10 Ánh sáng, thời tiết, hoạt động nền (V0.11, vẫn `/1`)
- `time_of_day`: `dawn | morning | noon | afternoon | sunset | evening | night`. Không ghi `lighting` → tự chọn: dawn→`lgt_dawn`,
  morning/afternoon→`lgt_day_soft`, noon→`lgt_noon_bright`, sunset→`lgt_sunset`, evening→`lgt_evening_warm`, night→`lgt_night_street`
  (trong nhà buổi tối/đêm → `lgt_indoor_warm`).
- `lighting`: 10 preset `lgt_*` (mặt trời, bầu trời, ánh sáng môi trường, sương, độ sáng đèn đường/đèn trong nhà). Sự kiện `light_change`
  `{lighting, fade}` chuyển dần trong `fade` giây (vd chiều → đêm, đèn đường sáng dần).
- `weather`: 8 preset `wth_*` — mưa/tuyết/lá bay (hạt quanh camera), sấm chớp (theo seed), sương, mây trôi, sức gió. Trong nhà bỏ qua mưa/tuyết/mây.
- `background` `{pedestrians 0–12, traffic 0–8, birds 0–20, wind 0–1, seed}`: người đi đường đi vòng giữa các spot KHÔNG dùng cho cast
  (tránh đồ vật và chỗ đứng của cast), RC11 cải thiện kiểm tra đường đi cho khách nền, kể cả trong nhà. Xe nền giữ khoảng cách tối thiểu theo làn trống; chim bay theo nhóm, cây lắc theo gió. Mặc định: chim 6, gió theo thời tiết,
  không người/xe nền. Mọi chuyển động là hàm của thời gian + seed → xem trước và render lại giống hệt.
- RC11: thêm `background.waterbirds` (0–6, mặc định 0) và `background.water_ripples` (boolean, mặc định false). Chỉ trên vùng nước có khai báo material=water của bối cảnh ngoài trời. Vịt bơi quỹ đạo, gợn nước kiểu hoạt hình; không mô phỏng thủy động lực.
- Kiểm tra va chạm có tính cả người/xe nền. Xe không tự vượt, chưa có điều khiển theo đèn giao thông; người nền chưa có tránh nhau động.

## 4.11 Camera điện ảnh (V0.12, vẫn `/1`)
- 33 preset `cam_*`: establishing, extreme_wide, wide, full, medium, medium_close, close_up, extreme_close, two_shot, three_shot (`group`),
  over_shoulder, reverse_shot, pov (`with` = người/đồ vật/spot được nhìn), reaction, low_angle, high_angle, dutch, birds_eye, worms_eye,
  tracking, follow, dolly_in, dolly_out, pan, tilt, orbit, crane, handheld, punch_zoom (`punch_at` 0..1), rack_focus (`with` gần → `target` xa),
  reveal, insert và object_close (`target` = prop_id). Mỗi preset có chuyển động mặc định; `move` ghi đè, `move_amount` 0.2–4 chỉnh độ mạnh,
  `roll` (−45..45°) nghiêng khung, `fov` ghi đè góc ống kính, `depth_of_field` bật/tắt mờ hậu cảnh.
- Bố cục tự động: engine lùi máy cho tới khi đầu (và chân với khung toàn thân) của mọi nhân vật trong khung nằm trong hình, chừa chỗ cho
  hiệu ứng trên đầu (bong bóng, dấu ?/!…); chọn góc không bị người/đồ vật che; khoảng nhìn (nhân vật nhìn sang bên nào thì chừa trống bên đó);
  camera không nằm trong tường/đồ vật (tự trượt về phía nhân vật).
- Quy tắc 180°: với mỗi cặp nhân vật trong một cảnh, shot đầu tiên có cả hai (two_shot, qua vai, hoặc shot có `with`) chọn phía trục;
  các shot sau của cặp đó (qua vai, góc ngược, cận có `with`) giữ cùng phía. Máy chạy theo người (`cam_tracking`) giữ cùng một phía so với
  hướng chuyển động trong cả cảnh.
- Kiểm tra khung hình cả phim (KIỂM TRA FILE): đầu/chân bị cắt, nhân vật ngoài khung, camera trong vật thể, người nói ngoài khung
  (nếu cố ý quay người nghe, dùng `cam_reaction`).

## 4.12 Chuyển cảnh (V0.12, vẫn `/1`)
- `transition_in {id, duration?}` ở shot (hoặc ở scene = cho shot đầu). 20 id: trn_cut, fade_in, fade_out, fade_black, fade_white, dissolve,
  slide_left/right, wipe_left/right, zoom, whip, blur, match_cut, flashback, dream, day_to_night, timelapse, iris, motion.
- Thời lượng chia hai phía vết cắt (cuối shot trước / đầu shot này), mỗi phía tối đa nửa độ dài shot. **Không thay đổi thời gian của shot,
  thoại hay sự kiện**; phụ đề luôn nằm trên lớp chuyển cảnh.
- `trn_match_cut` cần `match_from` (cast/prop/spot ở cảnh của shot trước) và `match_to` (ở cảnh của shot này): hai vật nằm cùng một chỗ trên
  khung hình ở hai bên vết cắt. `trn_day_to_night` / `trn_timelapse`: ánh sáng chuyển từ cảnh trước sang cảnh này (timelapse: mây, người, xe
  chạy nhanh). `trn_motion`: hướng gạt theo hướng nhân vật đang chạy trên màn hình.
- Hòa tan / trượt / gạt dùng khung hình cuối của shot trước (engine tự chụp).

## 4.13 Hiệu ứng kể chuyện — sự kiện `vfx` (V0.12, vẫn `/1`)
`{type: "vfx", at, vfx, duration?, target?, to?, item?, text?, lines?, values?, labels?, value_from?, value_to?, offset?, scale?, anim?, position?}`
- Lớp **world** (3D, gắn theo `target` = cast_id / prop_id / spot, đi theo nhân vật): thought_bubble (`item` = prp_* hiện bên trong, hoặc `text`;
  có chuỗi chấm dẫn xuống đầu đúng nhân vật), speech_bubble (`text`), question, exclaim, idea, heart, sweat, tears, surprise, speed_lines,
  direction_line (`to`), arrow, highlight, sparkle, zzz, anger, text_3d (`text`).
- Lớp **screen** (lọc cả khung hình trong `duration`): flashback (màu nâu cũ + viền tối), imagination (pastel + viền mây).
- Lớp **hud** (2D trên màn hình, `position`): text_overlay (`text`), countdown (`value_from` → `value_to` giây), progress_bar (%, `text` = nhãn),
  chart (`values`, `labels`, `text` = tiêu đề), money (`value_from` → `value_to`, `text` = đơn vị), phone_screen (`text` = tên, `lines`; dòng bắt đầu
  bằng `>` là tin của mình), computer_screen (`text` = tiêu đề cửa sổ, `lines` gõ lần lượt).
- `anim`: pop (mặc định) | fade | bounce | float | pulse | none. `scale` 0.2–4, `offset` [x,y,z] (m).
- Mã lỗi: E079 (thiếu target/to/text/values/lines theo loại, target không có trong cảnh, bong bóng thiếu item lẫn text), E080 (item không phải đồ vật
  hoặc chưa có hình 3D).

## 4.14 Âm thanh (V0.13, vẫn `/1`)
- Gốc file có thể thêm `audio: {auto_ambient?, auto_foley?, auto_sfx?, music_duck_db?, master_volume?}` (mặc định: tự động bật hết,
  `music_duck_db` = −10 trong khoảng −30..0, `master_volume` 0–2 = 1). Không ghi gì thì Audio Director tự lo toàn bộ.
- Cảnh: `bgm` (`{id, volume?, fade_in?, fade_out?}` hoặc chỉ id) — nhạc **nối tiếp** sang cảnh sau nếu cảnh sau ghi cùng id hoặc không ghi;
  `ambient` (id hoặc `{id, volume}`; không ghi → tự chọn theo `ambience` của bối cảnh + thời tiết + giờ; `null` = tắt).
- Sự kiện `sfx`: `{type:"sfx", at, sound, volume?, pitch?, duration?, spatial?, target?}` — `target` là cast_id / prop_id / spot có trong cảnh
  (sai → E071); `spatial: true` đặt tiếng trái/phải và xa/gần theo vị trí `target` trên khung hình (thiếu `target` → W041, phát giữa).
  `duration` cắt ngắn (hoặc lặp nếu âm là vòng lặp).
- `bgm_change` / `ambient_change`: đổi bài có fade chéo tại `at`; `null` = tắt dần.
- Âm tự động (tắt bằng `auto_foley` / `auto_sfx`): bước chân theo mặt nền (`surface` của bối cảnh) và tốc độ đi/chạy, ngồi xuống, hành động
  có tiếng, xe đang chạy, con vật đang di chuyển, sấm đúng lúc tia chớp, âm cho chuyển cảnh và VFX. Nhạc tự hạ khi có thoại.

## 4.15 Động vật (V0.15, vẫn `/1`)
- Đặt con vật như đồ vật: `props: [{"prop_id": "deer", "prop": "prp_deer_01", "spot": "clearing", "offset": [3.5, -1.6], "facing_deg": 250}]`.
  `offset` [x, z] mét lệch khỏi spot (−15..15) — dùng để đặt nhiều con quanh một chỗ.
- Tự nhiên (không cần sự kiện): thú ăn cỏ/nhìn quanh, chim mổ, cá bơi vòng, bướm/ong/chuồn chuồn bay lượn quanh chỗ.
- Sự kiện `{"type": "animal", "at": ..., "prop_id": "deer", "behavior": "eat", "duration": 5}`; `behavior` phải có trong `motion.behaviors` của con vật
  (thú: eat, sleep, sit, look, startle · chim: eat, sleep, flap, look, startle, fly (+ swim cho vịt/ngỗng/hải âu) · cá: swim, eat, startle ·
  côn trùng: fly, rest, startle). Sai → **E081**.
- `prop_move` của chim: bay vòng cung khi xa hơn 4 m hoặc `"fly": true` (`false` = đi bộ); côn trùng luôn bay; thời gian theo `fly_speed_m_s`.
- Phản ứng tự động: con vật có `react_m` (gà, thỏ, chuột, sóc, hươu, chim sẻ, bồ câu, quạ, hải âu, vịt, cá, bướm, chuồn chuồn) bỏ chạy / bay đi
  khi nhân vật đầu tiên tới gần hơn `react_m` trong cảnh. Muốn con vật đứng yên khi người tới: dùng loài không phản ứng (chó, mèo, bò, ngỗng, đại bàng…).

## 8b. Xem trước trong V0.5 (đã cài)
Chế độ PHIM của ứng dụng dùng đúng Scene Validator + Timeline ở trên, thời lượng **ước lượng** (`(số từ / 2.6 + 0.25) / speed` giây).
Đã hỗ trợ: placements (facing angle/cast/spot), props (đặt vào slot, cầm tay), action, expression, look_at, move (path/gait), sit, stand,
overlay, camera preset + camera_point + target/with + move + camera_cut + camera_shake, transition fade_black / whip, phụ đề theo từ.
Chưa (ở V0.5; âm thanh có từ V0.13 — xem §4.14): `keyframes` của camera (V0.7), `continuity: "continue"` (đang xử lý như reset), light_change.

## 9. Phiên bản

`schema` mang số phiên bản lớn (`/1`). Thêm trường tùy chọn → giữ `/1`. Đổi nghĩa hoặc xóa trường → `/2` kèm bộ chuyển đổi.

## RC10 — tương tác đồ vật (thử nghiệm)
- Cầm/đặt đồ: sử dụng grip_points theo tay nếu có; điểm cầm không phải đáy đồ vật.
- Đưa/nhận: hai nhân vật cần đứng gần, đối diện nhau, cùng với tới một điểm ở giữa. Giữ mỗi tương tác ít nhất 0.9 giây; tránh nhiều sự kiện trên cùng một tay cùng lúc.
- `prop_throw`: chỉ `prp_basketball_01` đang được cầm tay phải. Ví dụ `{"type":"prop_throw","at":{"shot_time":0.4},"target":"ari","prop_id":"ball","to":"ball_landing","duration":0.8}`. Sau 0.45 giây bóng rời tay, bay theo cung và dừng tại spot. Không hỗ trợ bắt giữa không trung, nảy hoặc va chạm vật lý. Không kết hợp với prop_move trong cùng khoảng thời gian. Đặt diễn viên hướng về đích và bố trí vùng bay trống.
- Dùng `prp_cinema_tickets_01` cho câu chuyện vé; chưa có metadata chữ/ngày thay đổi theo JSON.
- Đá bóng, mở cửa, ăn/uống chính xác theo điểm tiếp xúc vẫn cần nâng cấp riêng.

### RC12 — Cinematic Lighting
Chọn `lighting` bằng ID `lgt_rc12_day`, `lgt_rc12_market`, `lgt_rc12_golden`, `lgt_rc12_rain`, `lgt_rc12_home`, `lgt_rc12_night`. Đây là preset thử nghiệm, không phải chất lượng đã nghiệm thu. Các preset cũ vẫn hợp lệ. `light_change` nội suy các thông số grading và fill/rim. Camera `depth_of_field` giữ nguyên cơ chế hiện tại; không tự bật blur cho mọi cảnh. Đèn phụ và đèn viền không đổ bóng riêng, không hiện thành mặt trời phụ trên bầu trời. Không bật thêm SDFGI hoặc volumetric fog.


## RC13 Sound Design (experimental until runtime verified)
`audio.auto_contacts`, `auto_traffic`, `normalize_voice` default true; `auto_music` default false. Contact Foley follows accepted prop state changes, not every action label. Explicit SFX near the same target/time suppress auto contact. Traffic cues use actual background cars and camera distance (sampled, not continuous 3D acoustics). Explicit BGM including null is respected; music is otherwise carried across scenes. Voice matching uses active-sample RMS with peak cap, not LUFS. Preview gain follows the same line gain. `stems/audio_plan.json` contains counts, missing IDs, limiter sample count and per-line gain. Mono stems and stereo final mix retain existing format. New Foley is original synthesis, not recorded audio.


## RC14 director (opt-in)
`"director": {"camera_safety": true, "quality_review": true, "master_audio": true, "protect_action_time": true}`
Camera scoring includes approximate moving background people/vehicles for automatic two-shots and single-angle selection. Authored camera points/keyframes remain unchanged. Sampled review after real voice timing produces advisory warnings, not a guarantee of visual quality. Mastering targets -14 LUFS and -1.5 dBTP before AAC; the original mix and stems remain unchanged for CapCut. `film_qc.json` and `BAO_CAO_SAN_XUAT_RC14.zip` accompany successful render.
Optional protect_action_time extends a shot to accommodate the existing attach/detach recovery plus 0.15s; it does not move audio cues within that shot. Subsequent shots follow the updated timeline.


## RC15: Character & Wardrobe Factory
Core procedural characters only: appearance.body_type = standard (default), slim, stocky, muscular, child, elder. Body profiles change widths/depths, not bone lengths; specify height_scale separately (core 0.6–1.3). New shirt_style: polo, school_uniform, apron, athletic, hero, robe (short tunic, not full flowing robe). New accessories: cape (rigid), scarf, helmet. Existing style/options remain valid. facial_hair and sleeves now exposed in schema.
At shot start, optional `"wardrobe": [{"cast_id":"ari","appearance":{"shirt_style":"hero","shirt":"#285ba6","accessories":["cape"]}}]`. Only shirt, shirt_style, pants, shoes, accessories, sleeves accepted. Patch persists by authored shot order across locations; arrays replace, [] clears. Explicitly author old clothing to restore it. Cannot change skin, hair, body_type, height or voice through wardrobe. Prefer hard cut, not blend; no cloth physics, no full body transformation. No carry-over of physical props across locations added by RC15. GLB addons not supported for wardrobe changes.

## RC16: scene-local World Factory
Optional `scenes[].world` adds a bounded set of procedural layout pieces without editing the environment registry. Coordinates in meters, +X right, -Z forward, y=0 at ground. `rotation_deg` matches existing facing convention. Floor color and interior wall color optional. Items and stand spots use unique `world_` IDs; no duplicate anchors with base environment. A `world_table` is 1.8 x 0.9 m, top at 0.8 m, `surfaces` declare local x,z offsets within +/-0.3 m, referenced by scene props[].slot. `world_sign` has text up to 48 characters, front faces local -Z; rotation 180 faces +Z. Existing pieces do not create new interaction slots. Use separate props for interactable items, not static decorations. No automatic overlap avoidance; keep clearance, inspect preview, avoid table surface overlap. World settings are explicit per scene, not implicitly carried across scenes.
See samples/scenes.rc16_world_factory_review.json. All new functionality requires runtime verification.

## RC17 — Contact motion
`prop_use`: {"type":"prop_use","target":"dad","prop_id":"cup_one","use_kind":"drink","duration":2.8,"at":{"shot_time":1.2}}.
Only prp_cup_01/drink and prp_banana_01/eat are supported. Use prop_attach at least 0.9s earlier (or held_by at scene start); stationary one-hand actor; do not overlap move/sit/stand/contact or speech. Finish before prop_detach. This is a staged use gesture, not fluid or food consumption. Use ends deterministically on seek. Cup tilt and actual mouth target are calculated from rig; unreachable IK remains possible. Explicit sound cues are optional; no automatic use Foley claimed.

## RC17B — Surface grip hotfix
No new fields. Eight procedural core props (cup, banana, water bottle, cinema tickets, phone, apple, letter, book) now use left/right side anchors and a supporting point of the procedural palm/finger mesh bounds. Use `prop_attach`, `prop_detach`, and `prop_use` as before. Do not enlarge a prop to hide clipping. For pickup/place and drink/eat, the existing IK solver compensates for the offset with bounded iterations. This is a conservative surface approximation, not full collision or finger simulation; handoff choreography, addons, camera occlusion and other props require further testing.

## RC17C — Collision core (automatic, no new fields)
All procedural actor poses pass an arm vs torso/head OBB guard after animation + IK. The solver first tries bounded shoulder-axis twists preserving the existing grip pivot, then local pose alternatives. It can keep residual overlap if no candidate clears; contact displacement is reported. Does not certify fingers, body/leg, clothes, held objects, GLB, or dynamic world collisions. Walking and ground-prop routes use static 2D inflated AABBs with exact segment tests and profile/size-based clearance, including authored paths. Invalid routes are rejected and reported, never replaced by a blocked direct line. This can require larger aisles or revised placement/action blocking; author a clear standing approach before moving from seating or using close-contact objects. `director.quality_review` includes sampled collision warnings; `film_qc.json.collision_core_frames` records diagnostics on newly rendered frames, cached frames excluded. No new JSON syntax or IDs.
