#!/usr/bin/env python3
"""Build the Android runtime: Ubuntu 24.04 + CPython 3.12 + Freehand + git + PRoot.

Everything is assembled on any Linux host (x86_64 or arm64) without running foreign code:
archives and .deb files are unpacked, never executed. The result is a compressed root
filesystem plus the Termux PRoot binaries, packaged as Android assets.

    python3 runtime/build_runtime.py            # arm64-v8a (default)
    python3 runtime/build_runtime.py --force    # ignore cached downloads and rebuild
"""
from __future__ import annotations

import argparse
import hashlib
import json
import lzma
import os
import platform
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parent
OUT = ROOT / "out" / "android"
CACHE = ROOT / ".cache"
WORK = ROOT / ".work"
FINAL = OUT / "assets" / "runtime"

UBUNTU_VERSION = "24.04.5"
UBUNTU_ARCH = "arm64"
PYTHON_VERSION = "3.12.15"
PBS_RELEASE = "20261021"
PROOT_VERSION = "5.1.107.105"
TALLOC_VERSION = "2.5.0"
SHMEM_VERSION = "0.7"
FREEHAND_VERSION = "0.1.5"
SOURCE_DATE_EPOCH = 1767225600  # 2026-01-01T00:00:00Z

UBUNTU_BASE = f"ubuntu-base-{UBUNTU_VERSION}-base-{UBUNTU_ARCH}.tar.gz"
UBUNTU_BASE_URLS = [
    f"https://cdimage.ubuntu.com/ubuntu-base/releases/24.04/release/{UBUNTU_BASE}",
    f"https://mirrors.tuna.tsinghua.edu.cn/ubuntu-cdimage/ubuntu-base/releases/24.04/release/{UBUNTU_BASE}",
]
UBUNTU_SHA = "a91d5a93010193712d346d761372b7c9db6dfcf093893161c64ca107f05914f2"
PYTHON_NAME = f"cpython-{PYTHON_VERSION}+{PBS_RELEASE}-aarch64-unknown-linux-gnu-install_only_stripped.tar.gz"
PYTHON_URLS = [
    f"https://github.com/astral-sh/python-build-standalone/releases/download/{PBS_RELEASE}/{PYTHON_NAME}",
    f"https://registry.npmmirror.com/-/binary/python-build-standalone/{PBS_RELEASE}/{PYTHON_NAME}",
]
PYTHON_SHA = "b4567aa5a11f51b540c4dfd9e082ebf23e554f8ac17b85caa6cea23e83693394"
TERMUX = "https://packages.termux.dev/apt/termux-main"
TERMUX_EXEC = (f"{TERMUX}/pool/main/t/termux-exec/termux-exec_1%3A2.5.0-1_aarch64.deb",
                "fd6a06a6a74c6fba2d1cec56dc8b5726e6488918322b06fd19fe5cff34b28a5d")
PROOT_DEBS = {
    "proot": (f"{TERMUX}/pool/main/p/proot/proot_{PROOT_VERSION}_aarch64.deb",
              "da329490a50b9708d3be17357013cb3cd1c20b84c1849b51d437cb19ea2b1439"),
    "libtalloc": (f"{TERMUX}/pool/main/libt/libtalloc/libtalloc_{TALLOC_VERSION}_aarch64.deb",
                  "556591f43bb773ad8777e1a29522640866a55f95dab71914418b94a8c58ad5a7"),
    "libandroid-shmem": (f"{TERMUX}/pool/main/liba/libandroid-shmem/libandroid-shmem_{SHMEM_VERSION}_aarch64.deb",
                         "0da3a24d558b93c92bcf8d611e0826a99ff96e396b148e6cdf33b47c47c57ff6"),
}
UBUNTU_PORTS = "https://ports.ubuntu.com/ubuntu-ports"
FALLBACK_DEB = "https://launchpad.net/ubuntu/+archive/primary/+files"
UBUNTU_KEYRING = ROOT / "ubuntu-archive-keyring.gpg"


def log(message: str) -> None:
    print(f"\033[1;34m[runtime]\033[0m {message}", flush=True)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def download(urls: list[str], dest: Path, expected: str | None = None, force: bool = False) -> Path:
    if dest.is_file() and not force:
        if expected is None or sha256(dest) == expected:
            return dest
        dest.unlink()
    dest.parent.mkdir(parents=True, exist_ok=True)
    last: Exception | None = None
    for url in urls:
        try:
            log(f"download {url}")
            tmp = dest.with_suffix(dest.suffix + ".part")
            with urllib.request.urlopen(url, timeout=60) as response, tmp.open("wb") as out:
                shutil.copyfileobj(response, out, 1 << 20)
            if expected and sha256(tmp) != expected:
                tmp.unlink()
                raise RuntimeError(f"sha256 mismatch for {url}")
            tmp.replace(dest)
            return dest
        except Exception as exc:  # try the next mirror
            last = exc
            log(f"  failed: {exc}")
    raise RuntimeError(f"could not download {dest.name}: {last}")


def safe_extract_members(tar: tarfile.TarFile, dest: Path) -> None:
    """Extract a tarball without allowing absolute paths, .., or device nodes."""
    dest = dest.resolve()
    members = []
    for member in tar.getmembers():
        name = member.name
        if name.startswith("/") or ".." in Path(name).parts:
            continue
        if member.isdev():
            continue
        member.mode &= 0o7777
        members.append(member)
    tar.extractall(dest, members=members, numeric_owner=True, filter="fully_trusted")


def extract_tar(path: Path, dest: Path, strip: int = 0) -> None:
    dest.mkdir(parents=True, exist_ok=True)
    with tarfile.open(path, "r:*") as tar:
        if strip:
            for member in tar.getmembers():
                parts = Path(member.name).parts
                if len(parts) <= strip:
                    continue
                member.name = str(Path(*parts[strip:]))
                safe_extract_members_single(tar, member, dest)
        else:
            safe_extract_members(tar, dest)


def safe_extract_members_single(tar: tarfile.TarFile, member: tarfile.TarInfo, dest: Path) -> None:
    if member.name.startswith("/") or ".." in Path(member.name).parts or member.isdev():
        return
    member.mode &= 0o7777
    tar.extract(member, dest, numeric_owner=True, filter="fully_trusted")


def extract_deb(deb: Path, dest: Path) -> None:
    dest.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(["dpkg-deb", "-x", str(deb), str(dest)], capture_output=True, text=True)
    if result.returncode != 0:
        raise RuntimeError(f"dpkg-deb failed for {deb.name}: {result.stderr.strip()}")


def parse_packages(text: str) -> dict[str, dict[str, str]]:
    records: dict[str, dict[str, str]] = {}
    for block in text.split("\n\n"):
        fields: dict[str, str] = {}
        key = ""
        for line in block.splitlines():
            if line.startswith((" ", "\t")) and key:
                fields[key] += " " + line.strip()
            elif ":" in line:
                key, value = line.split(":", 1)
                fields[key] = value.strip()
        name = fields.get("Package")
        if name:
            records[name] = fields
    return records


def parse_inrelease_packages_sha256(text: str) -> str:
    in_sha = False
    for line in text.splitlines():
        if line.startswith("SHA256:"):
            in_sha = True
            continue
        if in_sha and line and not line.startswith(" "):
            in_sha = False
        if in_sha:
            parts = line.split()
            if len(parts) == 3 and parts[2] == "main/binary-arm64/Packages.xz":
                return parts[0]
    raise RuntimeError("signed InRelease does not list main/binary-arm64/Packages.xz")


def verify_inrelease(suite: str, inrelease: Path) -> str:
    result = subprocess.run(
        ["gpgv", "--keyring", str(UBUNTU_KEYRING), str(inrelease)],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        raise RuntimeError(f"Ubuntu InRelease signature check failed for {suite}: {result.stderr.strip()}")
    return parse_inrelease_packages_sha256(inrelease.read_text(encoding="utf-8"))


def install_ubuntu_packages(rootfs: Path, force: bool) -> None:
    """Install current arm64 packages by name. The checked-in lock records the *set*; versions
    are re-resolved because Ubuntu removes superseded point releases from the archive."""
    import re
    lock = json.loads((ROOT / "ubuntu-noble-arm64.json").read_text())
    wanted = []
    for item in lock["packages"]:
        match = re.match(r"(.+?)_[^_]+_[^_]+\.deb$", Path(item["filename"]).name)
        if match:
            wanted.append(match.group(1))
    # Documentation and Perl helpers are not needed for the git operations Freehand performs.
    skip = {"git-man", "liberror-perl", "perl", "perl-modules-5.38"}
    wanted = [name for name in wanted if name not in skip]

    available: dict[str, dict[str, str]] = {}
    for suite in ("noble", "noble-updates", "noble-security"):
        inrelease = CACHE / "ubuntu" / f"{suite}-InRelease"
        download([f"{UBUNTU_PORTS}/dists/{suite}/InRelease"], inrelease, force=True)
        packages_sha = verify_inrelease(suite, inrelease)
        dest = CACHE / "ubuntu" / f"{suite}-Packages.xz"
        download([f"{UBUNTU_PORTS}/dists/{suite}/main/binary-arm64/Packages.xz"], dest, packages_sha, force=force)
        available.update(parse_packages(lzma.decompress(dest.read_bytes()).decode("utf-8")))

    for name in wanted:
        record = available.get(name)
        if record is None:
            log(f"  skip {name}: not in the current archive")
            continue
        filename = record.get("Filename")
        digest = record.get("SHA256")
        if not filename or not digest:
            continue
        deb = download([f"{UBUNTU_PORTS}/{filename}", f"{FALLBACK_DEB}/{Path(filename).name}"],
                       CACHE / "ubuntu" / Path(filename).name, digest, force)
        extract_deb(deb, rootfs)
        log(f"  {name} {record.get('Version', '')}")


def write(path: Path, text: str, mode: int = 0o644) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    path.chmod(mode)


def make_tar_xz(source: Path, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if shutil.which("tar") and shutil.which("xz"):
        tmp = dest.with_name(dest.name.removesuffix(".xz"))
        if tmp.exists():
            tmp.unlink()
        subprocess.run([
            "tar", "-C", str(source), "--numeric-owner", "--owner=0", "--group=0",
            "--sort=name", f"--mtime=@{SOURCE_DATE_EPOCH}", "-cf", str(tmp), ".",
        ], check=True)
        subprocess.run(["xz", "-3", "-T", "2", "-f", str(tmp)], check=True)
        xz = tmp.with_name(tmp.name + ".xz")
        if xz != dest:
            xz.replace(dest)
        return
    # Portable fallback (used on this phone): deterministic Python tar + lzma.
    entries: list[Path] = []
    for base, dirs, files in os.walk(source):
        dirs.sort()
        for name in sorted(dirs + files):
            entries.append(Path(base) / name)
    with lzma.open(dest, "wb", preset=3) as raw, tarfile.open(fileobj=raw, mode="w") as tar:
        for path in entries:
            rel = path.relative_to(source)
            info = tar.gettarinfo(str(path), arcname=str(rel))
            info.uid = info.gid = 0
            info.uname = info.gname = "root"
            info.mtime = SOURCE_DATE_EPOCH
            info.mode = (info.mode & 0o7777) or 0o644
            if info.isfile():
                with path.open("rb") as f:
                    tar.addfile(info, f)
            else:
                tar.addfile(info)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--force", action="store_true", help="re-download and rebuild")
    parser.add_argument("--keep-work", action="store_true")
    args = parser.parse_args()

    if platform.system() != "Linux":
        raise SystemExit("The runtime is assembled on Linux only.")
    for tool in ("dpkg-deb", "gpgv", "tar"):
        if shutil.which(tool) is None:
            raise SystemExit(f"missing host tool: {tool}")
    if not UBUNTU_KEYRING.is_file():
        raise SystemExit(f"missing Ubuntu archive keyring: {UBUNTU_KEYRING}")

    started = time.time()
    WORK.mkdir(parents=True, exist_ok=True)
    if args.force and WORK.exists():
        shutil.rmtree(WORK)
    rootfs = WORK / "rootfs"
    if rootfs.exists():
        shutil.rmtree(rootfs)
    rootfs.mkdir(parents=True)

    ubuntu = download(UBUNTU_BASE_URLS, CACHE / UBUNTU_BASE, UBUNTU_SHA, args.force)
    python = download(PYTHON_URLS, CACHE / PYTHON_NAME, PYTHON_SHA, args.force)
    proot_debs = {name: download([url], CACHE / name, digest, args.force) for name, (url, digest) in PROOT_DEBS.items()}
    termux_exec_deb = download([TERMUX_EXEC[0]], CACHE / "termux-exec.deb", TERMUX_EXEC[1], args.force)

    log("unpack Ubuntu base")
    extract_tar(ubuntu, rootfs)

    log("unpack CPython")
    extract_tar(python, rootfs / "opt", strip=1)  # replaces /opt/python? see below

    # python-build-standalone's archive root is "python/"; strip=1 put bin/ and lib/ into /opt.
    # Move that layout under /opt/python.
    stage = rootfs / "opt"
    py = stage / "python"
    if not py.exists():
        py.mkdir()
        for entry in list(stage.iterdir()):
            if entry.name in ("python",):
                continue
            shutil.move(str(entry), str(py / entry.name))
    if not (py / "bin" / "python3").exists():
        raise RuntimeError("CPython layout not recognised")

    log("resolve and unpack git, certificates and tzdata")
    install_ubuntu_packages(rootfs, args.force)
    if not (rootfs / "usr/bin/git").is_file():
        raise RuntimeError("git was not installed into the runtime")

    log("unpack Freehand")
    target = rootfs / "opt" / "freehand"
    target.mkdir(parents=True)
    shutil.copytree(ROOT / "freehand" / "src" / "freehand", target / "freehand",
                    ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
    # The package data the runtime reads from its own directory.
    for extra in ("prompt.md", "model-icons.json", "model-metadata.json"):
        source = ROOT / "freehand" / "src" / "freehand" / extra
        if source.exists():
            shutil.copy2(source, target / "freehand" / extra)

    log("install Python dependencies (aarch64 wheels)")
    deps = target / "deps"
    deps.mkdir()
    pip_cmd = [
        sys.executable, "-m", "pip", "install", "--quiet", "--no-compile",
        "--target", str(deps), "--platform", "manylinux2014_aarch64",
        "--platform", "manylinux_2_28_aarch64",
        "--python-version", "3.12", "--implementation", "cp", "--abi", "cp312",
        "--only-binary=:all:", "--require-hashes", "-r", str(ROOT / "freehand" / "requirements.txt"),
        "--disable-pip-version-check",
    ]
    pip = subprocess.run(pip_cmd, capture_output=True, text=True)
    if pip.returncode != 0:
        raise RuntimeError(f"pip failed: {pip.stderr[-4000:]}")
    for cache in deps.rglob("__pycache__"):
        shutil.rmtree(cache, ignore_errors=True)

    log("write guest configuration")
    write(rootfs / "etc/passwd", "root:x:0:0:root:/root:/bin/bash\nnobody:x:65534:65534:nobody:/nonexistent:/usr/sbin/nologin\n")
    write(rootfs / "etc/group", "root:x:0:\nnogroup:x:65534:\n")
    write(rootfs / "etc/hostname", "freehand\n")
    write(rootfs / "etc/hosts", "127.0.0.1 localhost\n::1 localhost\n")
    write(rootfs / "etc/resolv.conf", "nameserver 1.1.1.1\nnameserver 8.8.8.8\n")
    write(rootfs / "etc/environment", "LANG=C.UTF-8\nTZ=UTC\n")
    write(rootfs / "etc/profile", "export LANG=C.UTF-8\nexport PATH=/opt/python/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\n")
    write(rootfs / "root/.bashrc", "export LANG=C.UTF-8\nexport PATH=/opt/python/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\nexport PS1='\\u@freehand:\\w\\$ '\nalias ll='ls -alF'\n")
    write(rootfs / "root/.gitconfig", "[user]\n\tname = Freehand\n\temail = freehand@localhost\n[init]\n\tdefaultBranch = main\n[safe]\n\tdirectory = *\n")
    write(rootfs / "opt/freehand/run.sh", """#!/bin/sh
set -eu
export HOME=/root
export LANG=C.UTF-8
export LC_ALL=C.UTF-8
export PYTHONPATH=/opt/freehand:/opt/freehand/deps
export PYTHONUNBUFFERED=1
cd /root/workspace
exec /opt/python/bin/python3 -c 'from freehand.cli import main; raise SystemExit(main())' web --json --no-open --port "${PORT:-0}" "$@"
""", 0o755)
    (rootfs / "root/workspace").mkdir(parents=True, exist_ok=True)
    (rootfs / "root/.freehand").mkdir(parents=True, exist_ok=True)

    # Trusted CA roots: update-ca-certificates cannot run at build time, so ship the bundle.
    host_bundle = Path("/etc/ssl/certs/ca-certificates.crt")
    certs = rootfs / "etc/ssl/certs"
    certs.mkdir(parents=True, exist_ok=True)
    if host_bundle.is_file():
        shutil.copy2(host_bundle, certs / "ca-certificates.crt")
    else:
        raise RuntimeError(f"host CA bundle not found at {host_bundle}")
    if (certs / "ca-certificates.crt").stat().st_size < 10000:
        raise RuntimeError("CA bundle is suspiciously small")
    (rootfs / "etc/ssl/cert.pem").symlink_to("certs/ca-certificates.crt")

    # Time zone data is optional but Git and the agent's clock messages look better with it.
    if not (rootfs / "etc/localtime").exists():
        zone = rootfs / "usr/share/zoneinfo/Etc/UTC"
        if zone.exists():
            (rootfs / "etc/localtime").symlink_to("/usr/share/zoneinfo/Etc/UTC")

    log("prune documentation and caches")
    for pattern in ("usr/share/doc/*", "usr/share/man/*", "usr/share/info/*"):
        for path in rootfs.glob(pattern):
            shutil.rmtree(path, ignore_errors=True) if path.is_dir() else path.unlink(missing_ok=True)
    for pattern in ("usr/lib/apt/lists/*", "var/lib/apt/lists/*", "var/cache/apt/*", "tmp/*"):
        for path in rootfs.glob(pattern):
            shutil.rmtree(path, ignore_errors=True) if path.is_dir() else path.unlink(missing_ok=True)
    for cache in list(rootfs.rglob("__pycache__")) + list(rootfs.rglob("*.pyc")):
        if cache.is_dir():
            shutil.rmtree(cache, ignore_errors=True)
        else:
            cache.unlink(missing_ok=True)

    log("package PRoot")
    proot_dir = FINAL / "proot"
    if proot_dir.exists():
        shutil.rmtree(proot_dir)
    proot_dir.mkdir(parents=True)
    unpacked = WORK / "proot-deb"
    for name, deb in proot_debs.items():
        stage_dir = unpacked / name
        extract_deb(deb, stage_dir)
    prefix = unpacked / "proot" / "data" / "data" / "com.termux" / "files" / "usr"
    shutil.copy2(prefix / "bin" / "proot", proot_dir / "proot")
    shutil.copy2(prefix / "libexec" / "proot" / "loader", proot_dir / "loader")
    talloc = list((unpacked / "libtalloc" / "data/data/com.termux/files/usr/lib").glob("libtalloc.so.*"))
    talloc = [p for p in talloc if p.is_file() and not p.is_symlink()]
    if not talloc:
        raise RuntimeError("libtalloc not found in its .deb")
    shutil.copy2(talloc[0], proot_dir / "libtalloc.so.2")
    shutil.copy2(unpacked / "libandroid-shmem" / "data/data/com.termux/files/usr/lib" / "libandroid-shmem.so",
                 proot_dir / "libandroid-shmem.so")
    exec_stage = unpacked / "termux-exec"
    extract_deb(termux_exec_deb, exec_stage)
    termux_exec = exec_stage / "data/data/com.termux/files/usr/lib/libtermux-exec.so"
    if not termux_exec.is_file():
        raise RuntimeError("libtermux-exec.so not found in its .deb")
    shutil.copy2(termux_exec, proot_dir / "libtermux-exec.so")
    for binary in ("proot", "loader"):
        (proot_dir / binary).chmod(0o755)
    for lib in ("libtalloc.so.2", "libandroid-shmem.so"):
        (proot_dir / lib).chmod(0o755)

    def patch_runpath(path: Path) -> None:
        data = path.read_bytes()
        old = b"/data/data/com.termux/files/usr/lib"
        if old + b"\x00" not in data:
            return
        replacement = b"$ORIGIN" + b"\x00" * (len(old) + 1 - len(b"$ORIGIN"))
        path.write_bytes(data.replace(old + b"\x00", replacement))

    patch_runpath(proot_dir / "proot")
    patch_runpath(proot_dir / "loader")

    # Android can execute native libraries from nativeLibraryDir even on modern releases, so
    # ship PRoot there too. APKs only extract lib*.so, and the linker needs the original SONAME
    # spelled with the same name it has on disk.
    jni = OUT / "jniLibs" / "arm64-v8a"
    if jni.exists():
        shutil.rmtree(jni)
    jni.mkdir(parents=True)
    shutil.copy2(proot_dir / "proot", jni / "libproot.so")
    shutil.copy2(proot_dir / "loader", jni / "libproot-loader.so")
    shutil.copy2(proot_dir / "libandroid-shmem.so", jni / "libandroid-shmem.so")
    shutil.copy2(proot_dir / "libtermux-exec.so", jni / "libtermux-exec.so")
    talloc_bytes = (proot_dir / "libtalloc.so.2").read_bytes()
    (jni / "libtalloc.so").write_bytes(talloc_bytes)
    for name in ("libproot.so", "libtalloc.so"):
        data = (jni / name).read_bytes()
        patched = data.replace(b"libtalloc.so.2\x00", b"libtalloc.so\x00\x00\x00")
        if patched == data:
            raise RuntimeError(f"could not patch libtalloc SONAME in {name}")
        (jni / name).write_bytes(patched)
    patch_runpath(jni / "libproot.so")
    patch_runpath(jni / "libproot-loader.so")
    for file in jni.iterdir():
        file.chmod(0o755)
    log(f"jniLibs: {jni}")

    log("compress root filesystem (this is the slow part)")
    rootfs_asset = FINAL / "rootfs-arm64.tar.xz"
    make_tar_xz(rootfs, rootfs_asset)

    freehand_commit = (ROOT / "freehand" / "UPSTREAM").read_text().split("commit=")[1].split()[0]
    manifest = {
        "schema": 1,
        "abi": "arm64-v8a",
        "builtAt": int(time.time()),
        "ubuntu": UBUNTU_VERSION,
        "python": PYTHON_VERSION,
        "freehand": FREEHAND_VERSION,
        "freehandCommit": freehand_commit,
        "proot": PROOT_VERSION,
        "rootfs": {
            "asset": "runtime/rootfs-arm64.tar.xz",
            "bytes": rootfs_asset.stat().st_size,
            "sha256": sha256(rootfs_asset),
        },
        "prootFiles": {
            "proot": "runtime/proot/proot",
            "loader": "runtime/proot/loader",
            "libtalloc": "runtime/proot/libtalloc.so.2",
            "libandroidShmem": "runtime/proot/libandroid-shmem.so",
            "libtermuxExec": "runtime/proot/libtermux-exec.so",
        },
        "launch": {
            "python": "/opt/python/bin/python3",
            "module": "freehand.cli",
            "args": ["web", "--json", "--no-open", "--port", "0"],
        },
    }
    (FINAL / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")

    log(f"done in {time.time() - started:.0f}s")
    log(f"rootfs: {rootfs_asset.stat().st_size / 1e6:.1f} MB -> {rootfs_asset}")
    log(f"assets: {FINAL}")
    if not args.keep_work:
        shutil.rmtree(WORK, ignore_errors=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
