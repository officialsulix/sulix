#!/usr/bin/env python3
"""Put the SuliX name and icon into the installer. Usage: brand-installer.py ROOTFS

Stops the build if Fedora changed a text or file this relies on.
"""
import gzip
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
webui = root / "usr/share/cockpit/anaconda-webui"

# An installed SuliX is detected as Fedora, and so is a real Fedora. "Replace
# with" is true for both.
TEXTS = {
    "Welcome to Fedora Linux": "Welcome to SuliX",
    "Fedora linux requires at least": "SuliX requires at least",
    "Reinstall Fedora": "Replace with SuliX",
}

script = webui / "index.js.gz"
code = gzip.decompress(script.read_bytes()).decode()
for old, new in TEXTS.items():
    if old not in code and new not in code:
        sys.exit(f"installer text not found: {old}")
    code = code.replace(old, new)
script.write_bytes(gzip.compress(code.encode(), mtime=0))

# Translations. "Reinstall" is left without one, so it shows the English text.
for path in sorted(webui.glob("po.*.js.gz")):
    code = gzip.decompress(path.read_bytes()).decode()
    code = re.sub(r"Fedora( [Ll]inux)?", "SuliX", code)
    path.write_bytes(gzip.compress(code.encode(), mtime=0))

launcher = root / "usr/share/applications/liveinst.desktop"
text, count = re.subn(r"(?m)^Icon=.*$", "Icon=sulix-install", launcher.read_text())
if count != 1:
    sys.exit("liveinst.desktop has no single Icon line")
launcher.write_text(text)
