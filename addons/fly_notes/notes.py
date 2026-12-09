#!/usr/bin/env python3
import argparse
import datetime
import json
import re
import sys
from pathlib import Path

HEAD = """# Notes

Pinned in the game with Fly Notes. Each note is feedback from a player for the agent working on the game: the text, where it was pinned, what it sits on, a screenshot of the view.
Answer a note by setting its "status" ("done" or "wontfix") and "reply" in notes.json, or with `python3 addons/fly_notes/notes.py done <id> "what changed"`. The game shows the reply on the pin.
"""


def folder(project):
    config = Path(project) / "project.godot"
    found = re.search(r'^fly_notes/folder="res://([^"]*)"', config.read_text(), re.M) if config.exists() else None
    return Path(project) / (found.group(1) if found else "notes")


def load(base):
    path = base / "notes.json"
    if not path.exists():
        return {"version": 1, "notes": []}
    return json.loads(path.read_text())


def vec(v):
    return "(%.1f, %.1f, %.1f)" % tuple(float(x) for x in v[:3]) if isinstance(v, list) and len(v) >= 3 else "?"


def entry(n):
    out = [f"### #{int(n.get('id', 0))} · {n.get('status', 'open')} · {n.get('created', '')}", ""]
    out += ["> " + line for line in str(n.get("text", "")).split("\n")]
    out += ["", f"- Scene: `{n.get('scene', '')}`"]
    on = n.get("on") or {}
    if on:
        out.append(f"- On: `{on.get('node', '')}`" + (f" from `{on['source']}`" if on.get("source") else ""))
    near = n.get("near") or []
    if near:
        out.append("- Near: " + ", ".join(f"`{m.get('node', '')}`" + (f" (`{m['source']}`)" if m.get("source") else "") for m in near))
    out.append(f"- Point: {vec(n.get('point', []))}, normal {vec(n.get('normal', []))}" + ("" if n.get("surface", True) else " (in the air, no surface under the crosshair)"))
    eye = n.get("camera") or {}
    if eye:
        out.append(f"- Camera: at {vec(eye.get('position', []))} looking {vec(eye.get('forward', []))}")
    context = n.get("context") or {}
    if context:
        out.append("- Context: " + ", ".join(f"{k} {v}" for k, v in context.items()))
    if n.get("shot"):
        out.append(f"- Shot: `{n['shot']}`")
    if n.get("reply"):
        out.append("- Reply: " + str(n["reply"]).replace("\n", " "))
    out.append("")
    return out


def digest(data):
    notes = data.get("notes", [])
    open_notes = [n for n in notes if n.get("status", "open") == "open"]
    rest = [n for n in notes if n.get("status", "open") != "open"]
    lines = HEAD.rstrip("\n").split("\n") + ["", f"## Open ({len(open_notes)})", ""]
    for n in open_notes:
        lines += entry(n)
    lines += [f"## Answered ({len(rest)})", ""]
    for n in rest:
        lines += entry(n)
    return "\n".join(lines) + "\n"


def save(base, data):
    (base / "notes.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    (base / "NOTES.md").write_text(digest(data))


def find(data, ident):
    for n in data.get("notes", []):
        if int(n.get("id", 0)) == ident:
            return n
    sys.exit(f"no note #{ident}")


def main():
    parser = argparse.ArgumentParser(description="Read and answer Fly Notes pinned in a Godot game.")
    parser.add_argument("--project", default=".", help="the Godot project folder (default: here)")
    sub = parser.add_subparsers(dest="command", required=True)
    shown = sub.add_parser("list", help="open notes (--all for every note)")
    shown.add_argument("--all", action="store_true")
    one = sub.add_parser("show", help="one note in full")
    one.add_argument("id", type=int)
    for name, text in (("done", "mark a note done with a reply"), ("wontfix", "close a note without a change, with a reply"), ("reply", "answer a note and keep it open"), ("reopen", "open a note again")):
        cmd = sub.add_parser(name, help=text)
        cmd.add_argument("id", type=int)
        if name != "reopen":
            cmd.add_argument("text")
    gone = sub.add_parser("remove", help="delete notes and their shots once the person has approved them (--done: every answered note)")
    gone.add_argument("ids", type=int, nargs="*")
    gone.add_argument("--done", action="store_true")
    sub.add_parser("digest", help="write NOTES.md again from notes.json")
    args = parser.parse_args()
    base = folder(args.project)
    data = load(base)
    if args.command == "list":
        picked = [n for n in data["notes"] if args.all or n.get("status", "open") == "open"]
        for n in picked:
            first = str(n.get("text", "")).split("\n")[0]
            print(f"#{int(n.get('id', 0))}\t{n.get('status', 'open')}\t{(n.get('on') or {}).get('node', 'in the air')}\t{first}")
        if not picked:
            print("no open notes" if not args.all else "no notes")
        return
    if args.command == "show":
        print("\n".join(entry(find(data, args.id))))
        return
    if args.command == "digest":
        save(base, data)
        return
    if args.command == "remove":
        doomed = {int(n.get("id", 0)) for n in data["notes"] if int(n.get("id", 0)) in args.ids or (args.done and n.get("status", "open") != "open")}
        for ident in sorted(doomed):
            shot = base / "shots" / f"{ident}.jpg"
            if shot.exists():
                shot.unlink()
        data["notes"] = [n for n in data["notes"] if int(n.get("id", 0)) not in doomed]
        save(base, data)
        print("removed", ", ".join(f"#{i}" for i in sorted(doomed)) or "nothing")
        return
    note = find(data, args.id)
    if args.command == "reopen":
        note["status"] = "open"
    else:
        note["reply"] = args.text
        note["replied"] = datetime.datetime.now().isoformat(timespec="seconds")
        if args.command in ("done", "wontfix"):
            note["status"] = args.command
    save(base, data)
    print(f"#{int(note['id'])} {note.get('status', 'open')}")


if __name__ == "__main__":
    main()
