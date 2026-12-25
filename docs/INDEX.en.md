# Optional local music index

Use the file browser directly if you do not need album or artist groups. To build the groups, use Python 3.9 or newer on your computer. Create a local folder matching the card's MUSIC directory. A typical path is `MUSIC/Artist/Album/01 Title.flac`. The index uses names and paths, not embedded tags or artwork.

Run from Pivot-Docs in the Full ZIP or from tools in the source tree. Use a new destination on your computer. Do not run the tool against the player.

```sh
python3 pivot_index.py "./MUSIC" "./lists"
```

On Windows use `py -3 pivot_index.py ".\MUSIC" ".\lists"`. Exit Pivot. Copy the music to the card's MUSIC folder without changing its structure. Back up any previous index, then copy the complete new lists directory into `/.rockbox/Pivot/`. Check that `/.rockbox/Pivot/lists/a.tsv` exists. Eject the player and reopen Pivot. Rebuild the index after moving, adding or renaming tracks. The generated files expose library names and paths. Keep them private.
