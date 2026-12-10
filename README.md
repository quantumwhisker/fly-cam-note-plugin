# Fly Notes

A Godot 4 addon for giving feedback inside a running game. Press F10 to leave the game's camera and fly around freely. Aim at anything and press N to pin a note on it, then type what should change. Each note is saved with a screenshot, the exact spot, the node it sits on and the camera view. An agent working on the game reads the notes from a folder in the project and answers on the pin.

It needs nothing from the game and costs nothing until you press the key.

## Install in a game

```sh
./install.sh /path/to/your/godot/project
```

This copies `addons/fly_notes` into the project, registers the `FlyNotes` autoload, enables the plugin and adds `/notes/` to the project's `.gitignore`. Restart the Godot editor afterwards if it was open, so it doesn't save its old copy of `project.godot` over the change.

To install by hand: copy `addons/fly_notes` into the project's `addons/` folder, then turn on **Fly Notes** in **Project Settings > Plugins**.

## Fly

Run the game from the editor and press **F10**. The game pauses and a free camera starts at the game camera's view.

| Do | Keyboard and mouse | Gamepad |
|---|---|---|
| Look | Mouse | Right stick |
| Move | W A S D or the arrow keys | Left stick |
| Up and down | E and Q (or Space and C) | Right and left trigger |
| Faster or slower | Hold Shift or Alt; the mouse wheel changes the base speed | Hold right or left bumper |
| Pin a note | N, Enter or left click | A |
| List of notes | Tab | Y |
| Show or hide pins | H | |
| Show or hide the game's own UI (hidden while flying) | U | |
| Back to the game | F10 or Esc | B |

Leaving puts back the game's camera, pause state, mouse and UI as they were.

If the game opens its own pause menu when the mouse is released, keep it shut while flying: check `FlyNotes.on` there, for example `get_node_or_null(^"/root/FlyNotes") != null and get_node(^"/root/FlyNotes").on`.

## Pin a note

Aim the crosshair at a surface and press **N**. A box opens: type the feedback, then press **Enter** to save (**Shift+Enter** adds a line, **Esc** cancels). Notes pin to any visible mesh, including props without collision.

Pins show as numbered dots: yellow is open, green is done, grey is closed without a change. Aim at a pin to read it and its reply; press N on it to edit, mark it done or delete it. **Tab** lists every note, with **Go there** to fly back to the view a note was pinned from.

## Where notes go

When the game runs from the editor, notes are written to `notes/` in the project:

- `notes/notes.json`: every note (the data).
- `notes/NOTES.md`: the same notes as a readable list, open ones first.
- `notes/shots/<id>.jpg`: the view when the note was pinned, with the pin drawn in.

A `.gdignore` in that folder keeps Godot from importing the screenshots. In exported games notes go to `user://fly_notes/` instead.

Agents: read `addons/fly_notes/AGENTS.md`. Once you've approved answered notes, `python3 addons/fly_notes/notes.py remove --done` clears them.

## Settings

In **Project Settings > Fly Notes** (turn on Advanced Settings to see them):

| Setting | Default | What it does |
|---|---|---|
| `fly_notes/toggle_key` | F10 | The key that starts and ends fly mode. |
| `fly_notes/speed` | 10 | Starting fly speed in units per second. Set it to the game's scale; the wheel changes it while flying and it is remembered. |
| `fly_notes/folder` | `res://notes` | Where notes are written on editor runs. |
| `fly_notes/in_exports` | off | Fly mode also works in exported builds. Off: only editor runs, and web builds opened with `?notes` or `?debug` in the address. |

## Give the agent context

If the current scene has a `fly_notes_context()` method that returns a Dictionary, its entries are saved with every note (the level, the checkpoint, the story beat). Or set a provider from anywhere:

```gdscript
FlyNotes.context_provider = func() -> Dictionary: return {"checkpoint": game.checkpoint_name}
```

## Test

```sh
godot --path . res://tests/run.tscn
```

It flies the demo scene, pins two notes (one on a mesh without collision), checks the files and prints `FLYNOTES PASS`.

## Licence

MIT, see `LICENSE`.
