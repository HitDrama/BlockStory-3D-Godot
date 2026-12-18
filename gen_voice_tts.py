#!/usr/bin/env python3
"""Generate per-line WAV voice files (<line_id>.wav) and a render job JSON for any BlockStory3D Scene JSON.

Uses `edge-tts` (Microsoft Neural Voices: Vietnamese + English) if available,
and falls back to macOS `say` (Linh / Samantha) when offline.
"""

from __future__ import annotations

import argparse
import asyncio
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

VI_DIACRITIC_RE = re.compile(
    r"[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ]",
    re.IGNORECASE,
)

DEFAULT_EDGE_VOICES = {
    "vi_male": "vi-VN-NamMinhNeural",
    "vi_female": "vi-VN-HoaiMyNeural",
    "en_male": "en-US-AndrewNeural",
    "en_female": "en-US-JennyNeural",
}

FEMALE_HINTS = ("mina", "zoe", "elena", "ava", "coco", "rose", "woman", "girl", "female", "nu")


def is_vietnamese(text: str) -> bool:
    return bool(VI_DIACRITIC_RE.search(text))


def is_female_speaker(speaker: str, cast_map: dict[str, dict[str, Any]]) -> bool:
    info = cast_map.get(speaker, {})
    joined = " ".join(
        str(info.get(k, "")).lower() for k in ("cast_id", "character", "display_name", "voice", "role")
    ) + " " + speaker.lower()
    return any(h in joined for h in FEMALE_HINTS)


def pick_edge_voice(text: str, speaker: str, cast_map: dict[str, dict[str, Any]], rate: str) -> tuple[str, str]:
    vi = is_vietnamese(text)
    fem = is_female_speaker(speaker, cast_map)
    if vi:
        return (DEFAULT_EDGE_VOICES["vi_female"] if fem else DEFAULT_EDGE_VOICES["vi_male"]), rate
    return (DEFAULT_EDGE_VOICES["en_female"] if fem else DEFAULT_EDGE_VOICES["en_male"]), rate


def extract_lines(scenes_data: dict[str, Any]) -> tuple[list[dict[str, str]], dict[str, dict[str, Any]]]:
    cast_map = {str(c.get("cast_id", "")): c for c in scenes_data.get("cast", []) if isinstance(c, dict)}
    lines: list[dict[str, str]] = []
    for sc in scenes_data.get("scenes", []):
        for sh in sc.get("shots", []):
            for ln in sh.get("lines", []):
                lid = str(ln.get("line_id", "")).strip()
                txt = str(ln.get("text", "")).strip()
                spk = str(ln.get("speaker", "narrator")).strip()
                if lid and txt:
                    lines.append({"line_id": lid, "speaker": spk, "text": txt})
    return lines, cast_map


def convert_to_wav(src: Path, dst: Path, ffmpeg_bin: str) -> None:
    subprocess.run(
        [
            ffmpeg_bin, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(src),
            "-ar", "48000", "-ac", "1", "-c:a", "pcm_s16le",
            str(dst),
        ],
        check=True,
    )


async def synth_edge_tts(
    lines: list[dict[str, str]],
    cast_map: dict[str, dict[str, Any]],
    out_dir: Path,
    ffmpeg_bin: str,
    rate: str,
) -> dict[str, str]:
    import edge_tts

    voice_files: dict[str, str] = {}
    with tempfile.TemporaryDirectory() as td:
        tdp = Path(td)
        for item in lines:
            lid = item["line_id"]
            voice_name, voice_rate = pick_edge_voice(item["text"], item["speaker"], cast_map, rate)
            mp3_path = tdp / f"{lid}.mp3"
            wav_path = out_dir / f"{lid}.wav"
            comm = edge_tts.Communicate(item["text"], voice=voice_name, rate=voice_rate)
            await comm.save(str(mp3_path))
            convert_to_wav(mp3_path, wav_path, ffmpeg_bin)
            voice_files[lid] = str(wav_path.resolve())
            print(f"[OK] {lid} ({item['speaker']} -> {voice_name}): {item['text']}")
    return voice_files


def synth_macos_say(
    lines: list[dict[str, str]],
    cast_map: dict[str, dict[str, Any]],
    out_dir: Path,
    ffmpeg_bin: str,
) -> dict[str, str]:
    say_bin = shutil.which("say")
    if not say_bin:
        raise RuntimeError("Không có `edge-tts` lẫn macOS `say`.")

    voice_files: dict[str, str] = {}
    with tempfile.TemporaryDirectory() as td:
        tdp = Path(td)
        for item in lines:
            lid = item["line_id"]
            vi = is_vietnamese(item["text"])
            fem = is_female_speaker(item["speaker"], cast_map)
            voice_name = "Linh" if vi else ("Samantha" if fem else "Alex")
            aiff_path = tdp / f"{lid}.aiff"
            wav_path = out_dir / f"{lid}.wav"
            subprocess.run([say_bin, "-v", voice_name, "-o", str(aiff_path), item["text"]], check=True)
            convert_to_wav(aiff_path, wav_path, ffmpeg_bin)
            voice_files[lid] = str(wav_path.resolve())
            print(f"[OK-say] {lid} ({item['speaker']} -> {voice_name}): {item['text']}")
    return voice_files


def main() -> int:
    parser = argparse.ArgumentParser(description="Tạo giọng đọc WAV (<line_id>.wav) cho BlockStory3D Scene JSON.")
    parser.add_argument("--scenes", required=True, type=Path, help="Đường dẫn file Scene JSON")
    parser.add_argument("--out-dir", required=True, type=Path, help="Thư mục lưu các file L0001.wav, L0002.wav...")
    parser.add_argument("--rate", default="+10%", help="Tốc độ đọc edge-tts (vd: +0%, +10%, +15%)")
    parser.add_argument("--job-out", type=Path, help="Tùy chọn: xuất thêm file render_job.json sẵn voice_files")
    parser.add_argument("--render-out", type=Path, help="Thư mục output video ghi vào render_job.json")
    parser.add_argument("--quality", default="fast", choices=("fast", "cinematic", "ultra"))
    parser.add_argument("--fps", type=int, default=30)
    parser.add_argument("--vertical", action="store_true")
    parser.add_argument("--ffmpeg", default=shutil.which("ffmpeg") or "/opt/homebrew/bin/ffmpeg")
    args = parser.parse_args()

    scenes_path = args.scenes.resolve()
    data = json.loads(scenes_path.read_text(encoding="utf-8-sig"))
    lines, cast_map = extract_lines(data)
    if not lines:
        raise ValueError("Không tìm thấy câu thoại (lines) nào trong Scene JSON.")

    args.out_dir.mkdir(parents=True, exist_ok=True)
    try:
        voice_files = asyncio.run(synth_edge_tts(lines, cast_map, args.out_dir, args.ffmpeg, args.rate))
    except Exception as exc:
        print(f"[WARN] edge-tts lỗi ({exc}), chuyển sang macOS say...", file=sys.stderr)
        voice_files = synth_macos_say(lines, cast_map, args.out_dir, args.ffmpeg)

    if args.job_out:
        vertical = args.vertical or str(data.get("project", {}).get("aspect", "")) == "9:16"
        render_out = args.render_out or (scenes_path.parent.parent / f"render_{scenes_path.stem}")
        job = {
            "scenes_file": str(scenes_path),
            "out_dir": str(render_out.resolve()),
            "quality": args.quality,
            "fps": args.fps,
            "vertical": vertical,
            "subtitles": True,
            "watermark": False,
            "overlays": True,
            "ffmpeg": args.ffmpeg,
            "voice_files": voice_files,
        }
        args.job_out.parent.mkdir(parents=True, exist_ok=True)
        args.job_out.write_text(json.dumps(job, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"JOB_JSON: {args.job_out}")

    print(f"VOICE_GEN_OK count={len(voice_files)} dir={args.out_dir.resolve()}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(1)
