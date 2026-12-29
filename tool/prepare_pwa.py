"""Generate the offline worker after flutter build web."""
from hashlib import sha256
from pathlib import Path
from urllib.parse import quote
import json

root = Path(__file__).resolve().parents[1] / "build/web"
template = Path(__file__).with_name("pwa_worker.js").read_text()
files = [
    "index.html", "reader.js", "flutter_bootstrap.js", "main.dart.js", "manifest.json",
    "favicon.png", "sqlite3.wasm", "sqflite_sw.js", "version.json",
    "canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm",
]
for folder in ("assets", "icons"):
    files.extend(sorted(p.relative_to(root).as_posix()
                        for p in (root / folder).rglob("*") if p.is_file()))

digest = sha256(template.encode())
for name in files:
    digest.update(name.encode())
    digest.update(sha256((root / name).read_bytes()).digest())
worker = template.replace("__FILES__", json.dumps([quote(f) for f in files]))
worker = worker.replace("__VERSION__", json.dumps(digest.hexdigest()))
(root / "offline.js").write_text(worker)
print(f"Calendario offline: {len(files)} files, {digest.hexdigest()[:12]}")
