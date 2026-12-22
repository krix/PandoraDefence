#!/usr/bin/env python3
"""Builds the web app (PWA) for tablets into build/web. Needs Godot 4.8 with its web export templates.

    python3 tools/build_web.py            # build
    python3 tools/build_web.py --serve    # build, then try it on http://localhost:8060

The result is a folder of plain files for any host with HTTPS.
"""
import gzip
import hashlib
import http.server
import json
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW = ROOT / "build" / "web_raw"
OUT = ROOT / "build" / "web"
PART = 16_000_000  # Some hosts refuse files above 25 MB.


def split(source: pathlib.Path, name: str, packed: bool) -> dict:
    data = source.read_bytes()
    if packed:
        data = gzip.compress(data, 9, mtime=0)
    parts = []
    for i in range(0, len(data), PART):
        part = f"{name}-{len(parts)}.bin"
        (OUT / part).write_bytes(data[i:i + PART])
        parts.append(part)
    return {"parts": parts, "bytes": len(data), "gzip": packed}


def build() -> None:
    for folder in (RAW, OUT):
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir(parents=True)
    subprocess.run(["godot", "--headless", "--import"], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
    subprocess.run(["godot", "--headless", "--export-release", "Web", str(RAW / "index.html")], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
    # The models are compressed already, so only the engine gets smaller.
    files = {"wasm": split(RAW / "index.wasm", "engine", True), "pack": split(RAW / "index.pck", "game", False)}
    page = (RAW / "index.html").read_text("utf-8")
    page = page.replace("<script>\nstart(", f"<script>\nwindow.PANDORA_FILES = {json.dumps(files)};\nstart(")
    assert "PANDORA_FILES" in page, "web/shell.html no longer calls start()"
    (OUT / "index.html").write_text(page, "utf-8")
    for path in [*RAW.glob("*.js"), *(ROOT / "web").iterdir()]:
        if path.name not in ("shell.html", "worker.js", ".gdignore"):
            shutil.copy(path, OUT / path.name)
    prints = {path.name: hashlib.sha256(path.read_bytes()).hexdigest()[:12] for path in sorted(OUT.iterdir())}
    worker = (ROOT / "web" / "worker.js").read_text("utf-8")
    assert "const FILES = {};" in worker
    (OUT / "worker.js").write_text(worker.replace("const FILES = {};", f"const FILES = {json.dumps(prints)};"), "utf-8")
    shutil.rmtree(RAW)
    total = sum(path.stat().st_size for path in OUT.iterdir())
    print(f"{OUT}: {len(prints) + 1} files, {total / 1e6:.0f} MB")


if __name__ == "__main__":
    build()
    if "--serve" in sys.argv:
        handler = lambda *args: http.server.SimpleHTTPRequestHandler(*args, directory=str(OUT))
        print("http://localhost:8060")
        http.server.ThreadingHTTPServer(("127.0.0.1", 8060), handler).serve_forever()
