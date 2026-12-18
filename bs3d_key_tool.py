#!/usr/bin/env python3
"""Standalone CLI to verify and generate BlockStory3D (BS3D) license keys.

Mirrors the exact verification rules of:
  01_ENGINE_RC30/project/scripts/core/edition.gd (Edition.verify_key)

Zero third-party dependencies required: uses `cryptography` if installed,
otherwise falls back to the system `openssl` binary.
"""

from __future__ import annotations

import argparse
import base64
import datetime
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
ENGINE_EDITION_REL = Path("01_ENGINE_RC30") / "project" / "scripts" / "core" / "edition.gd"


def _candidate_base_dirs() -> list[Path]:
    dirs: list[Path] = []
    if getattr(sys, "frozen", False):
        exe_dir = Path(sys.executable).resolve().parent
        dirs.extend([exe_dir, exe_dir.parent])
        meipass = getattr(sys, "_MEIPASS", None)
        if meipass:
            dirs.append(Path(meipass))
    dirs.extend([SCRIPT_DIR, SCRIPT_DIR.parent, Path.cwd()])
    seen: set[Path] = set()
    unique: list[Path] = []
    for d in dirs:
        if d not in seen:
            seen.add(d)
            unique.append(d)
    return unique


def resolve_default_edition_gd() -> Path:
    for base in _candidate_base_dirs():
        candidate = base / ENGINE_EDITION_REL
        if candidate.is_file():
            return candidate
    if getattr(sys, "frozen", False):
        return Path(sys.executable).resolve().parent / ENGINE_EDITION_REL
    return SCRIPT_DIR / ENGINE_EDITION_REL


DEFAULT_EDITION_GD = resolve_default_edition_gd()

MID_RE = re.compile(r"^[0-9A-F]{4}(?:-[0-9A-F]{4}){3}$")
EXP_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
PUB_PEM_RE = re.compile(r"-----BEGIN PUBLIC KEY-----[\s\S]+?-----END PUBLIC KEY-----")
VALID_EDITIONS = ("free", "pro")


def b64u_encode(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def b64u_decode(text: str) -> bytes:
    normalized = text.replace("-", "+").replace("_", "/")
    pad = "=" * ((4 - len(normalized) % 4) % 4)
    return base64.b64decode(normalized + pad, validate=True)


def compute_mid(raw_id: str) -> str:
    h = hashlib.sha256(f"BS3D|{raw_id}".encode("utf-8")).hexdigest().upper()
    return f"{h[0:4]}-{h[4:8]}-{h[8:12]}-{h[12:16]}"


def pem_body(pem_text: str) -> str:
    return "".join(
        line.strip()
        for line in pem_text.splitlines()
        if line.strip() and not line.strip().startswith("-----")
    )


def pub_fingerprint(pem_text: str) -> str:
    return hashlib.sha256(pem_body(pem_text).encode("ascii")).hexdigest()[:16].upper()


def extract_pub_from_file(path: Path) -> str:
    if not path.is_file():
        raise FileNotFoundError(f"Không tìm thấy file public key / edition.gd: {path}")
    text = path.read_text(encoding="utf-8-sig")
    m = PUB_PEM_RE.search(text)
    if not m:
        raise ValueError(f"Không tìm thấy block PEM PUBLIC KEY trong file: {path}")
    return m.group(0).strip() + "\n"


def _require_openssl() -> str:
    openssl_bin = shutil.which("openssl")
    if openssl_bin is None:
        raise RuntimeError("Không tìm thấy `openssl` trong PATH và chưa cài thư viện Python `cryptography`.")
    return openssl_bin


def _run_openssl(args: list[str]) -> subprocess.CompletedProcess[str]:
    openssl_bin = _require_openssl()
    cmd = [openssl_bin, *args[1:]] if args and args[0] == "openssl" else args
    try:
        return subprocess.run(cmd, check=True, capture_output=True, text=True)
    except subprocess.CalledProcessError as exc:
        err = (exc.stderr or exc.stdout or "").strip()
        raise RuntimeError(f"OpenSSL lỗi ({' '.join(args)}): {err}") from exc


def _first_line(text: str, fallback: str) -> str:
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    return lines[0] if lines else fallback


def _validate_iso_date(value: str, field_name: str) -> str:
    if not EXP_RE.match(value):
        raise ValueError(f"{field_name} '{value}' phải đúng định dạng YYYY-MM-DD.")
    try:
        datetime.date.fromisoformat(value)
    except ValueError as exc:
        raise ValueError(f"{field_name} '{value}' không phải ngày hợp lệ trên lịch.") from exc
    return value


def generate_rsa2048_keypair(priv_file: Path, pub_file: Path) -> tuple[str, str]:
    """Generate an RSA-2048 PEM keypair using `cryptography` if available, else `openssl`."""
    priv_file.parent.mkdir(parents=True, exist_ok=True)
    pub_file.parent.mkdir(parents=True, exist_ok=True)

    try:
        from cryptography.hazmat.primitives import serialization
        from cryptography.hazmat.primitives.asymmetric import rsa

        private_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        priv_pem = private_key.private_bytes(
            encoding=serialization.Encoding.PEM,
            format=serialization.PrivateFormat.PKCS8,
            encryption_algorithm=serialization.NoEncryption(),
        ).decode("ascii")
        pub_pem = private_key.public_key().public_bytes(
            encoding=serialization.Encoding.PEM,
            format=serialization.PublicFormat.SubjectPublicKeyInfo,
        ).decode("ascii")
        priv_file.write_text(priv_pem, encoding="ascii")
        pub_file.write_text(pub_pem, encoding="ascii")
        return priv_pem, pub_pem
    except ModuleNotFoundError:
        pass

    _run_openssl([
        "openssl", "genpkey", "-algorithm", "RSA",
        "-pkeyopt", "rsa_keygen_bits:2048", "-out", str(priv_file),
    ])
    _run_openssl([
        "openssl", "pkey", "-in", str(priv_file),
        "-pubout", "-out", str(pub_file),
    ])
    return priv_file.read_text(encoding="ascii"), pub_file.read_text(encoding="ascii")


def verify_signature(payload_bytes: bytes, sig_bytes: bytes, pub_pem: str) -> tuple[bool, str]:
    try:
        from cryptography.exceptions import InvalidSignature
        from cryptography.hazmat.primitives import hashes, serialization
        from cryptography.hazmat.primitives.asymmetric import padding, rsa

        try:
            pub_key = serialization.load_pem_public_key(pub_pem.encode("ascii"))
        except Exception as exc:
            return False, f"Public key PEM không hợp lệ (cryptography): {exc}"
        if not isinstance(pub_key, rsa.RSAPublicKey):
            return False, "Public key phải là khóa RSA (cryptography)"
        try:
            pub_key.verify(sig_bytes, payload_bytes, padding.PKCS1v15(), hashes.SHA256())
            return True, "Verified OK (cryptography)"
        except InvalidSignature:
            return False, "Invalid RSA-SHA256 PKCS#1 v1.5 signature (cryptography)"
    except ModuleNotFoundError:
        pass

    openssl_bin = _require_openssl()
    with tempfile.TemporaryDirectory() as td:
        td_path = Path(td)
        pub_file = td_path / "pub.pem"
        payload_file = td_path / "payload.bin"
        sig_file = td_path / "sig.bin"
        pub_file.write_text(pub_pem, encoding="ascii")
        payload_file.write_bytes(payload_bytes)
        sig_file.write_bytes(sig_bytes)

        proc = subprocess.run(
            [
                openssl_bin, "dgst", "-sha256",
                "-verify", str(pub_file),
                "-signature", str(sig_file),
                str(payload_file),
            ],
            capture_output=True,
            text=True,
        )
        if proc.returncode == 0 and "Verified OK" in proc.stdout:
            return True, "Verified OK (openssl)"
        detail = _first_line(proc.stderr or proc.stdout, "Verification failure")
        return False, detail


def sign_and_verify(
    payload_bytes: bytes,
    private_key_path: Path,
    expected_pub_pem: str = "",
    expect_pub_substring: str = "",
) -> tuple[bytes, str]:
    if not private_key_path.is_file():
        raise FileNotFoundError(f"Không tìm thấy private key: {private_key_path}")

    try:
        from cryptography.hazmat.primitives import hashes, serialization
        from cryptography.hazmat.primitives.asymmetric import padding, rsa

        try:
            private_key = serialization.load_pem_private_key(
                private_key_path.read_bytes(), password=None
            )
        except TypeError as exc:
            raise ValueError("Private key đang có mật khẩu bảo vệ (encrypted PEM), cần dùng private key không mã hóa.") from exc
        except ValueError as exc:
            raise ValueError(f"Private key PEM không hợp lệ: {exc}") from exc

        if not isinstance(private_key, rsa.RSAPrivateKey) or private_key.key_size != 2048:
            raise ValueError("Private key phải là RSA 2048-bit.")

        derived_pub_pem = private_key.public_key().public_bytes(
            encoding=serialization.Encoding.PEM,
            format=serialization.PublicFormat.SubjectPublicKeyInfo,
        ).decode("ascii")

        _check_pub_match(derived_pub_pem, expected_pub_pem, expect_pub_substring)
        sig = private_key.sign(payload_bytes, padding.PKCS1v15(), hashes.SHA256())
        ok, detail = verify_signature(payload_bytes, sig, expected_pub_pem or derived_pub_pem)
        if not ok:
            raise RuntimeError(f"Tự xác thực chữ ký thất bại: {detail}")
        return sig, derived_pub_pem
    except ModuleNotFoundError:
        pass

    with tempfile.TemporaryDirectory() as td:
        td_path = Path(td)
        payload_file = td_path / "payload.bin"
        sig_file = td_path / "sig.bin"
        derived_pub_file = td_path / "derived_pub.pem"

        key_info = _run_openssl(["openssl", "pkey", "-in", str(private_key_path), "-text", "-noout"]).stdout
        if "2048 bit" not in key_info or "modulus:" not in key_info.lower():
            raise ValueError("Private key phải là RSA 2048-bit.")

        payload_file.write_bytes(payload_bytes)
        _run_openssl([
            "openssl", "pkey", "-in", str(private_key_path),
            "-pubout", "-out", str(derived_pub_file),
        ])
        derived_pub_pem = derived_pub_file.read_text(encoding="ascii")

        _check_pub_match(derived_pub_pem, expected_pub_pem, expect_pub_substring)
        _run_openssl([
            "openssl", "dgst", "-sha256",
            "-sign", str(private_key_path),
            "-out", str(sig_file),
            str(payload_file),
        ])
        sig = sig_file.read_bytes()
        if len(sig) != 256:
            raise ValueError(f"Chữ ký RSA-2048 phải đúng 256 bytes, thực tế nhận {len(sig)} bytes.")

        ok, detail = verify_signature(payload_bytes, sig, expected_pub_pem or derived_pub_pem)
        if not ok:
            raise RuntimeError(f"Tự xác thực chữ ký thất bại: {detail}")
        return sig, derived_pub_pem


def _check_pub_match(derived_pub_pem: str, expected_pub_pem: str, expect_pub_substring: str) -> None:
    derived_body = pem_body(derived_pub_pem)
    if expected_pub_pem:
        expected_body = pem_body(expected_pub_pem)
        if derived_body != expected_body:
            raise ValueError(
                "Private key KHÔNG khớp với PUBLIC_KEY_PEM của engine!\n"
                f"  Private key -> pub prefix: {derived_body[:48]} (sha256:{pub_fingerprint(derived_pub_pem)})\n"
                f"  Engine      -> pub prefix: {expected_body[:48]} (sha256:{pub_fingerprint(expected_pub_pem)})"
            )
    if expect_pub_substring and expect_pub_substring not in derived_body:
        raise ValueError(
            f"Private key KHÔNG chứa chuỗi khóa công khai mong đợi '{expect_pub_substring}'."
        )


def verify_bs3d_key(
    key: str,
    pub_pem: str,
    expected_mid: str = "",
    today_iso: str = "",
) -> dict[str, Any]:
    """Replicates Edition.verify_key() from edition.gd and records each check."""
    checks: list[tuple[str, bool, str]] = []
    today = _validate_iso_date(today_iso, "--today") if today_iso else datetime.date.today().isoformat()

    k = key.lstrip("\ufeff").strip().replace(" ", "").replace("\n", "").replace("\r", "")
    if not k.startswith("BS3D-") or "." not in k:
        checks.append(("Định dạng tiền tố BS3D- và dấu chấm", False, "Thiếu BS3D- hoặc dấu '.'"))
        return {
            "ok": False,
            "edition": "free",
            "error": "Key không đúng định dạng (phải bắt đầu bằng BS3D-).",
            "checks": checks,
            "payload": None,
        }
    checks.append(("Định dạng tiền tố BS3D-", True, "Bắt đầu bằng BS3D- và có dấu '.'"))

    parts = k[len("BS3D-"):].split(".")
    if len(parts) != 2:
        checks.append(("Cấu trúc 2 phần payload.signature", False, f"Tìm thấy {len(parts)} phần (cần đúng 2)"))
        return {
            "ok": False,
            "edition": "free",
            "error": "Key không đúng định dạng.",
            "checks": checks,
            "payload": None,
        }
    checks.append(("Cấu trúc 2 phần payload.signature", True, "Đúng 2 phần ngăn cách bởi 1 dấu '.'"))

    try:
        payload_bytes = b64u_decode(parts[0])
        sig_bytes = b64u_decode(parts[1])
    except Exception as exc:
        checks.append(("Giải mã Base64URL", False, str(exc)))
        return {
            "ok": False,
            "edition": "free",
            "error": "Key không đúng định dạng.",
            "checks": checks,
            "payload": None,
        }

    if not payload_bytes or not sig_bytes:
        checks.append(("Giải mã Base64URL", False, "Payload hoặc chữ ký rỗng"))
        return {
            "ok": False,
            "edition": "free",
            "error": "Key không đúng định dạng.",
            "checks": checks,
            "payload": None,
        }
    checks.append(("Giải mã Base64URL", True, f"payload={len(payload_bytes)}B, sig={len(sig_bytes)}B"))

    # Parse payload early for diagnostic visibility even if signature fails
    parsed_data: dict[str, Any] | None = None
    parse_err = ""
    try:
        decoded = json.loads(payload_bytes.decode("utf-8"))
        if isinstance(decoded, dict):
            parsed_data = decoded
        else:
            parse_err = "JSON không phải Object/Dictionary"
    except Exception as exc:
        parse_err = str(exc)

    sig_ok, sig_detail = verify_signature(payload_bytes, sig_bytes, pub_pem)
    checks.append(("Chữ ký RSA-2048 SHA-256 (PKCS#1 v1.5)", sig_ok, sig_detail))
    if not sig_ok:
        return {
            "ok": False,
            "edition": "free",
            "error": "Key không hợp lệ (sai chữ ký).",
            "checks": checks,
            "payload": parsed_data,
        }

    if parsed_data is None:
        checks.append(("Giải mã JSON payload", False, parse_err))
        return {
            "ok": False,
            "edition": "free",
            "error": "Key hỏng.",
            "checks": checks,
            "payload": None,
        }
    checks.append(("Giải mã JSON payload", True, json.dumps(parsed_data, ensure_ascii=False)))

    key_mid = str(parsed_data.get("mid", ""))
    mid_format_ok = bool(MID_RE.match(key_mid))
    if expected_mid:
        if key_mid != expected_mid:
            checks.append(("Đối chiếu mã máy (mid)", False, f"Key='{key_mid}' != Máy='{expected_mid}'"))
            return {
                "ok": False,
                "edition": "free",
                "error": f"Key này dành cho máy khác (mã máy {key_mid}).",
                "checks": checks,
                "payload": parsed_data,
            }
        checks.append(("Đối chiếu mã máy (mid)", True, f"Khớp chính xác '{key_mid}'"))
    else:
        checks.append((
            "Định dạng mã máy (mid)",
            mid_format_ok,
            f"mid='{key_mid}' (chưa truyền --mid để đối chiếu máy cụ thể)",
        ))

    exp = str(parsed_data.get("exp", ""))
    if exp != "":
        strict_fmt = bool(EXP_RE.match(exp))
        valid_calendar = False
        if strict_fmt:
            try:
                datetime.date.fromisoformat(exp)
                valid_calendar = True
            except ValueError:
                valid_calendar = False
        if not strict_fmt or not valid_calendar:
            checks.append(("Định dạng ngày hết hạn (exp)", False, f"'{exp}' không đúng chuẩn YYYY-MM-DD hợp lệ"))
            return {
                "ok": False,
                "edition": "free",
                "error": f"Ngày hết hạn trong key không hợp lệ ('{exp}').",
                "checks": checks,
                "payload": parsed_data,
            }
        if today > exp:
            checks.append(("Kiểm tra hạn sử dụng (exp)", False, f"Hôm nay ({today}) > exp ({exp})"))
            return {
                "ok": False,
                "edition": "free",
                "error": f"Key đã hết hạn ngày {exp}.",
                "checks": checks,
                "payload": parsed_data,
            }
        checks.append(("Kiểm tra hạn sử dụng (exp)", True, f"Còn hạn đến {exp} (hôm nay {today})"))
    else:
        checks.append(("Kiểm tra hạn sử dụng (exp)", True, "Không giới hạn thời hạn (lifetime)"))

    ed = str(parsed_data.get("ed", "pro"))
    if ed not in VALID_EDITIONS:
        checks.append(("Phiên bản (ed)", False, f"Giá trị '{ed}' không hợp lệ, engine sẽ hạ về 'free'"))
        ed = "free"
    else:
        checks.append(("Phiên bản (ed)", True, f"ed='{ed}'"))

    return {
        "ok": True,
        "edition": ed,
        "name": str(parsed_data.get("name", "")),
        "exp": exp,
        "error": "",
        "checks": checks,
        "payload": parsed_data,
    }


def build_key(
    mid: str,
    private_key_path: Path,
    edition: str = "pro",
    name: str = "",
    exp: str = "",
    expected_pub_pem: str = "",
    expect_pub_substring: str = "",
) -> tuple[str, dict[str, str], str]:
    mid_norm = mid.strip().upper()
    if not MID_RE.match(mid_norm):
        raise ValueError(f"Mã máy mid '{mid}' không hợp lệ (cần XXXX-XXXX-XXXX-XXXX viết hoa).")
    if edition not in VALID_EDITIONS:
        raise ValueError("Edition phải là 'pro' hoặc 'free'.")
    if exp != "":
        _validate_iso_date(exp, "Ngày hết hạn exp")

    payload: dict[str, str] = {"mid": mid_norm, "ed": edition}
    if name:
        payload["name"] = name
    payload["exp"] = exp

    payload_bytes = json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    sig_bytes, derived_pub_pem = sign_and_verify(
        payload_bytes,
        private_key_path,
        expected_pub_pem=expected_pub_pem,
        expect_pub_substring=expect_pub_substring,
    )
    key = f"BS3D-{b64u_encode(payload_bytes)}.{b64u_encode(sig_bytes)}"

    p_b64, s_b64 = key[len("BS3D-"):].split(".", 1)
    if b64u_decode(p_b64) != payload_bytes or b64u_decode(s_b64) != sig_bytes:
        raise RuntimeError("Kiểm tra round-trip Base64URL thất bại.")
    return key, payload, derived_pub_pem


def cmd_verify(args: argparse.Namespace) -> int:
    pub_source = args.public_key or args.edition_gd or resolve_default_edition_gd()
    pub_pem = extract_pub_from_file(pub_source)

    key_str = args.key
    if args.key_file:
        key_str = args.key_file.read_text(encoding="utf-8-sig")

    expected_mid = args.mid.strip().upper() if args.mid else ""
    res = verify_bs3d_key(key_str, pub_pem, expected_mid=expected_mid, today_iso=args.today or "")

    print(f"Nguồn Public Key : {pub_source}")
    print(f"Public Key Prefix: {pem_body(pub_pem)[:48]} (sha256:{pub_fingerprint(pub_pem)})")
    print("-" * 72)
    for label, passed, detail in res["checks"]:
        mark = "PASS" if passed else "FAIL"
        print(f"[{mark}] {label}: {detail}")
    print("-" * 72)
    if res["payload"] is not None:
        print("Payload giải mã  :", json.dumps(res["payload"], ensure_ascii=False))
    if res["ok"]:
        print(f"KẾT QUẢ          : PASS (edition={res['edition']}, name='{res['name']}', exp='{res['exp']}')")
        if not expected_mid:
            print("LƯU Ý            : Chữ ký hợp lệ; hãy kiểm tra thêm với --mid <MÃ_MÁY_THẬT> trước khi giao khách.")
        return 0
    print(f"KẾT QUẢ          : FAIL — {res['error']}")
    return 1


def cmd_gen(args: argparse.Namespace) -> int:
    if not args.lifetime and args.exp is None and args.days <= 0:
        raise ValueError("--days phải lớn hơn 0.")

    expected_pub_pem = ""
    if not args.allow_mismatch:
        pub_source = args.public_key or args.edition_gd or resolve_default_edition_gd()
        if not pub_source.is_file():
            raise FileNotFoundError(
                f"Không tìm thấy file public key / edition.gd: {pub_source}. "
                "Truyền --edition-gd <đường_dẫn>, --public-key <đường_dẫn>, hoặc --allow-mismatch để bỏ qua đối chiếu."
            )
        expected_pub_pem = extract_pub_from_file(pub_source)

    mid = args.mid if args.mid else compute_mid(args.raw_id)
    if args.lifetime:
        exp = ""
    elif args.exp is not None:
        exp = args.exp
    else:
        exp = (datetime.date.today() + datetime.timedelta(days=args.days)).isoformat()

    key, payload, derived_pub_pem = build_key(
        mid=mid,
        private_key_path=args.private_key,
        edition=args.ed,
        name=args.name,
        exp=exp,
        expected_pub_pem=expected_pub_pem,
        expect_pub_substring=args.expect_pub,
    )

    verify_pub = expected_pub_pem or derived_pub_pem
    check = verify_bs3d_key(key, verify_pub, expected_mid=payload["mid"])
    if not check["ok"]:
        raise RuntimeError(f"Key sinh ra không vượt qua bước verify lại: {check['error']}")

    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(key + "\n", encoding="utf-8")

    print("PubKeyPrefix:", pem_body(derived_pub_pem)[:48], f"(sha256:{pub_fingerprint(derived_pub_pem)})")
    print("EngineMatch :", "OK (khớp public key)" if expected_pub_pem else "SKIPPED (--allow-mismatch)")
    print("Payload     :", json.dumps(payload, ensure_ascii=False))
    print("Key         :", key)
    if args.out:
        print("SavedTo     :", args.out)
    return 0


def cmd_keygen(args: argparse.Namespace) -> int:
    """Generate a new RSA-2048 PEM keypair for vendor signing or local testing."""
    priv_path: Path = args.private_out
    pub_path: Path = args.public_out
    if not args.force:
        for p in (priv_path, pub_path):
            if p.exists():
                raise FileExistsError(f"File đã tồn tại: {p} (dùng --force để ghi đè).")

    _, pub_pem = generate_rsa2048_keypair(priv_path, pub_path)
    try:
        priv_path.chmod(0o600)
    except OSError:
        pass
    print("PrivateKey  :", priv_path)
    print("PublicKey   :", pub_path)
    print("PubKeyPrefix:", pem_body(pub_pem)[:48], f"(sha256:{pub_fingerprint(pub_pem)})")
    return 0


def cmd_selftest(args: argparse.Namespace) -> int:
    """Self-test tool logic with an ephemeral test keypair (never modifies engine files)."""
    edition_gd = args.edition_gd or resolve_default_edition_gd()
    engine_pub_pem = extract_pub_from_file(edition_gd)

    with tempfile.TemporaryDirectory() as td:
        td_path = Path(td)
        priv_file = td_path / "ephemeral_priv.pem"
        pub_file = td_path / "ephemeral_pub.pem"

        _, test_pub_pem = generate_rsa2048_keypair(priv_file, pub_file)

        test_mid = "1A2B-3C4D-5E6F-7080"
        tomorrow = (datetime.date.today() + datetime.timedelta(days=1)).isoformat()
        yesterday = (datetime.date.today() - datetime.timedelta(days=1)).isoformat()

        good_key, _, _ = build_key(
            mid=test_mid,
            private_key_path=priv_file,
            edition="pro",
            name="SelfTest User",
            exp=tomorrow,
            expected_pub_pem=test_pub_pem,
        )
        expired_key, _, _ = build_key(
            mid=test_mid,
            private_key_path=priv_file,
            edition="pro",
            name="Expired User",
            exp=yesterday,
            expected_pub_pem=test_pub_pem,
        )

        p_b64, s_b64 = good_key[len("BS3D-"):].split(".", 1)
        tampered_payload_key = f"BS3D-{p_b64[:-2]}{'A' if p_b64[-2] != 'A' else 'B'}{p_b64[-1]}.{s_b64}"
        tampered_sig_key = f"BS3D-{p_b64}.{s_b64[:10]}{'x' if s_b64[10] != 'x' else 'y'}{s_b64[11:]}"

        cases: list[tuple[str, bool]] = [
            ("key rác bị từ chối", not verify_bs3d_key("hello", test_pub_pem, test_mid)["ok"]),
            ("key thiếu chữ ký bị từ chối", not verify_bs3d_key("BS3D-abc", test_pub_pem, test_mid)["ok"]),
            ("key hợp lệ đúng máy = pro", (
                verify_bs3d_key(good_key, test_pub_pem, test_mid)["ok"]
                and verify_bs3d_key(good_key, test_pub_pem, test_mid)["edition"] == "pro"
            )),
            ("key sai máy bị từ chối", not verify_bs3d_key(good_key, test_pub_pem, "0000-0000-0000-0000")["ok"]),
            ("key bị sửa payload bị từ chối", not verify_bs3d_key(tampered_payload_key, test_pub_pem, test_mid)["ok"]),
            ("key bị sửa chữ ký bị từ chối", not verify_bs3d_key(tampered_sig_key, test_pub_pem, test_mid)["ok"]),
            ("key hết hạn bị từ chối", not verify_bs3d_key(expired_key, test_pub_pem, test_mid)["ok"]),
            ("key ký bằng cặp khóa tạm bị edition.gd từ chối", not verify_bs3d_key(good_key, engine_pub_pem, test_mid)["ok"]),
        ]

        fails = 0
        for name, ok in cases:
            print(f"[{'PASS' if ok else 'FAIL'}] {name}")
            if not ok:
                fails += 1

        print("-" * 72)
        print(f"SELFTEST {'PASS' if fails == 0 else 'FAIL'} checks={len(cases)} failures={fails}")
        print(f"Engine PUBLIC_KEY_PEM ({edition_gd}):")
        print(f"  prefix={pem_body(engine_pub_pem)[:48]} sha256={pub_fingerprint(engine_pub_pem)}")
        return 0 if fails == 0 else 1


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Công cụ kiểm tra và tạo license key BlockStory3D (BS3D) theo đúng edition.gd."
    )
    sub = parser.add_subparsers(dest="command", required=True)

    # verify
    p_ver = sub.add_parser("verify", help="Kiểm tra 1 key BS3D-... với PUBLIC_KEY_PEM của engine.")
    k_grp = p_ver.add_mutually_exclusive_group(required=True)
    k_grp.add_argument("--key", help="Chuỗi license key BS3D-...")
    k_grp.add_argument("--key-file", type=Path, help="Đường dẫn file chứa key (vd: license.key)")
    p_ver.add_argument("--mid", default="", help="Mã máy thật từ 'Kích hoạt Pro…' (XXXX-XXXX-XXXX-XXXX)")
    p_ver.add_argument("--today", default="", help="Giả lập ngày hiện tại YYYY-MM-DD (mặc định hôm nay)")
    pub_grp = p_ver.add_mutually_exclusive_group()
    pub_grp.add_argument("--edition-gd", type=Path, help="Đường dẫn tới edition.gd (mặc định tự lấy trong workspace)")
    pub_grp.add_argument("--public-key", type=Path, help="Đường dẫn tới file public key PEM tùy chỉnh")
    p_ver.set_defaults(func=cmd_verify)

    # gen
    p_gen = sub.add_parser("gen", help="Tạo key BS3D-... và tự đối chiếu trực tiếp với edition.gd.")
    id_grp = p_gen.add_mutually_exclusive_group(required=True)
    id_grp.add_argument("--mid", help="Mã máy từ 'Kích hoạt Pro…' (XXXX-XXXX-XXXX-XXXX)")
    id_grp.add_argument("--raw-id", help="Raw OS unique ID để băm thành mid")
    p_gen.add_argument("--private-key", required=True, type=Path, help="Đường dẫn RSA-2048 private key PEM")
    pub_grp2 = p_gen.add_mutually_exclusive_group()
    pub_grp2.add_argument("--edition-gd", type=Path, help="Đường dẫn edition.gd (mặc định tự lấy trong workspace)")
    pub_grp2.add_argument("--public-key", type=Path, help="Đường dẫn public key PEM để đối chiếu")
    p_gen.add_argument("--allow-mismatch", action="store_true", help="Bỏ qua kiểm tra khớp edition.gd (chỉ dùng test nội bộ)")
    p_gen.add_argument("--expect-pub", default="", help="Chuỗi con bắt buộc có trong body PUBLIC_KEY_PEM")
    p_gen.add_argument("--ed", default="pro", choices=VALID_EDITIONS, help="Phiên bản (mặc định: pro)")
    p_gen.add_argument("--name", default="", help="Tên hiển thị")
    exp_grp = p_gen.add_mutually_exclusive_group()
    exp_grp.add_argument("--days", type=int, default=7, help="Số ngày hiệu lực kể từ hôm nay (mặc định: 7)")
    exp_grp.add_argument("--exp", help="Ngày hết hạn cố định YYYY-MM-DD")
    exp_grp.add_argument("--lifetime", action="store_true", help="Không hết hạn (exp='')")
    p_gen.add_argument("--out", type=Path, help="Ghi key ra file (vd: license.key, UTF-8 không BOM)")
    p_gen.set_defaults(func=cmd_gen)

    # keygen
    p_kg = sub.add_parser("keygen", help="Tạo cặp khóa RSA-2048 PEM mới (private + public).")
    p_kg.add_argument("--private-out", required=True, type=Path, help="Đường dẫn lưu private key PEM")
    p_kg.add_argument("--public-out", required=True, type=Path, help="Đường dẫn lưu public key PEM")
    p_kg.add_argument("--force", action="store_true", help="Cho phép ghi đè nếu file đã tồn tại")
    p_kg.set_defaults(func=cmd_keygen)

    # selftest
    p_st = sub.add_parser("selftest", help="Tự kiểm thử toàn bộ logic ký & xác thực bằng cặp khóa tạm.")
    p_st.add_argument("--edition-gd", type=Path, help="Đường dẫn tới edition.gd (mặc định tự lấy trong workspace)")
    p_st.set_defaults(func=cmd_selftest)

    args = parser.parse_args()
    return int(args.func(args))


def _configure_stdio_utf8() -> None:
    for stream in (sys.stdout, sys.stderr):
        reconfigure = getattr(stream, "reconfigure", None)
        if callable(reconfigure):
            try:
                reconfigure(encoding="utf-8", errors="replace")
            except Exception:
                pass


if __name__ == "__main__":
    _configure_stdio_utf8()
    try:
        sys.exit(main())
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(1)
