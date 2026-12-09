#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
target="${1:?usage: install.sh /path/to/godot/project}"
config="$target/project.godot"
[[ -f "$config" ]] || { echo "no project.godot in $target" >&2; exit 1; }
mkdir -p "$target/addons/fly_notes"
find "$here/addons/fly_notes" -maxdepth 1 -type f ! -name '*.uid' -exec cp {} "$target/addons/fly_notes/" \;
python3 - "$config" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text()


def section(text, name):
    if re.search(rf"^\[{re.escape(name)}\]\s*$", text, re.M):
        return text
    return text.rstrip("\n") + f"\n\n[{name}]\n\n"


def put(text, name, key, line):
    text = section(text, name)
    body = re.search(rf"^\[{re.escape(name)}\]\s*\n(.*?)(?=^\[|\Z)", text, re.M | re.S)
    block = body.group(1)
    if re.search(rf"^{re.escape(key)}=", block, re.M):
        block = re.sub(rf"^{re.escape(key)}=.*$", line, block, flags=re.M)
    else:
        block = block.rstrip("\n") + ("\n" if block.strip() else "") + line + "\n\n"
    return text[:body.start(1)] + block + text[body.end(1):]


text = put(text, "autoload", "FlyNotes", 'FlyNotes="*res://addons/fly_notes/fly_notes.gd"')
found = re.search(r'^enabled=PackedStringArray\((.*)\)$', text, re.M)
plugin = '"res://addons/fly_notes/plugin.cfg"'
if found is None:
    text = put(text, "editor_plugins", "enabled", f"enabled=PackedStringArray({plugin})")
elif plugin not in found.group(1):
    items = found.group(1).strip()
    text = text[:found.start()] + f"enabled=PackedStringArray({items + ', ' if items else ''}{plugin})" + text[found.end():]
path.write_text(text)
PY
ignore="$target/.gitignore"
if ! grep -qx '/notes/' "$ignore" 2>/dev/null; then
	printf '/notes/\n' >> "$ignore"
fi
echo "Fly Notes installed in $target. Restart the Godot editor if it is open."
