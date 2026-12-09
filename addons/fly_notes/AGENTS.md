# Fly Notes, for agents

The person playing the game pins notes in the game with Fly Notes. Each note is feedback for you. Read them, act on them, then answer each one so the answer shows on its pin in the game.

## Read

- `notes/NOTES.md` in the project lists the open notes first. Each entry has the text, the scene, the node the pin sits on and the scene file it comes from, nodes near the point, the point and normal in world space, the camera view, game context and a screenshot path.
- `notes/shots/<id>.jpg` is the view at the moment of pinning, with the pin drawn where it was placed. Look at it before you change anything.
- `notes/notes.json` holds the same data. `on.node` is a path relative to the scene root; `on.source` is the `.tscn` or `.glb` the node comes from, the file to edit. `near` lists the smallest objects around the point, useful when the pin hits a merged mesh.
- The folder can be changed with the `fly_notes/folder` setting in `project.godot`.

## Answer

```sh
python3 addons/fly_notes/notes.py list
python3 addons/fly_notes/notes.py show 7
python3 addons/fly_notes/notes.py done 7 "Darker paint on the crate, and 20% smaller (commit abc123)"
python3 addons/fly_notes/notes.py wontfix 8 "Kept: the floor needs to stay readable"
python3 addons/fly_notes/notes.py reply 9 "Which corner do you mean?"
```

`done` and `wontfix` close a note with your reply, `reply` answers and keeps it open, `reopen` opens it again. Each command rewrites `NOTES.md`. Editing `notes.json` by hand works too: set `status` to `done` or `wontfix` and write `reply`. A running game picks the change up within two seconds.

Rules:

- Answer every note you act on, in one or two plain sentences: what changed and where (file, commit).
- A note you can't act on: `reply` with the question, keep it open.
- Never delete notes on your own; the person deletes them in the game, or tells you they're approved: then `python3 addons/fly_notes/notes.py remove --done` (or `remove <id>...`) deletes them and their shots. Keep a copy of the text and replies wherever the project logs its work first.
