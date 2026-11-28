<p align="center">
  <img src="assets/logo.png" alt="Terminersi" width="720">
</p>

# Terminersi

Othello (Reversi) you can play in the terminal with the arrow keys and Enter. It is written in pure Bash and needs no extra runtime or packages.

## Features

* **Direct controls**: Move the cursor with the arrow keys (`↑` `↓` `←` `→`) and place a disc with `Enter` or `Space`. `WASD` and `HJKL` also move the cursor.

* **Three game modes**:

  * One player as Black (first) against the CPU

  * One player as White (second) against the CPU

  * Two players on the same machine

* **A CPU that looks ahead**: In the opening and midgame it weighs board position and the opponent's number of legal moves (mobility). In the endgame it plays for disc count.

* **Help while you play**:

  * Highlight legal moves (`G` toggles this on and off)

  * Emphasize the disc placed on the previous turn

  * Take back one move (`U`)

## Requirements

* **Bash** (Bash 3.2 shipped with macOS, Linux, WSL, Git Bash, and similar)

## Install and play

### One-liner

On macOS and Linux, this installs `terminersi` to `~/.local/bin`.

```bash
curl -fsSL https://raw.githubusercontent.com/econanringo/Terminersi/main/install.sh | bash
```

If `~/.local/bin` is not on your `PATH`, add the line the installer prints to your shell config. Start the game with `terminersi`.

### Homebrew

```bash
brew tap econanringo/tap https://github.com/econanringo/Terminersi
brew trust econanringo/tap
brew install terminersi
```

### From the repository

```bash
chmod +x main.sh
./main.sh
```

You can also start it without the executable bit: `bash main.sh`.

## Controls

### Menu

| Key | Action |
| --- | --- |
| `↑` / `↓` (or `W` / `S`, `K` / `J`) | Choose a mode |
| `Enter` / `Space` | Start the selected mode |
| `Q` | Quit |

### Board

| Key | Action |
| --- | --- |
| `↑` / `↓` / `←` / `→` (or `WASD` / `HJKL`) | Move the cursor (it wraps around the edges) |
| `Enter` / `Space` | Place a disc at the cursor |
| `U` | Take back one move |
| `G` | Toggle the legal-move guide (`..`) |
| `M` / `Esc` | Return to the menu |
| `Q` / `Ctrl+C` | Quit and restore the terminal |
