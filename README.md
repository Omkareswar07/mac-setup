# mac-setup: interactive Mac setup

A trimmed-down, interactive take on [mac-dev-setup](https://github.com/parsamivehchi/mac-dev-setup) (MIT). Run it, pick what you want from a checklist, and it installs only that.

```bash
./setup.sh --dry-run   # try the menu, change nothing
./setup.sh             # for real
```

| Key | Action |
|---|---|
| ↑ / ↓ | move (headings are stops too) |
| 1 – 5 | jump to a section (the number is shown next to each heading) |
| space | tick / untick; on a **section heading** it ticks or unticks the whole section |
| k / j | move the item up / down inside its section (= install priority) |
| a / n | tick / untick everything in the **current section** |
| A / N | tick / untick everything in **all** sections |
| enter | install the ticked items, top to bottom |
| q | quit without installing |

Sections: **Core** (Homebrew, always runs first), **Programming languages**, **CLI tools**, **Setup tasks**, **Apps**.

Rust (`rustup`) and Java (`openjdk`) get set up automatically after install: the Rust stable toolchain plus a PATH line in `~/.zshrc`, and the JDK linked into `/Library/Java` (asks for your password). `[–]` on a heading means only some of its items are ticked.

- `packages.txt`: the list (`core` = Homebrew, `lang` = language, `cask` = app, `brew` = CLI tool, `task` = script in `tasks/`). Edit it to add or remove things.
- `tasks/`: setup scripts (`git-config`, `macos-defaults`). Add `tasks/foo.sh` plus a `task foo ...` line to make a new one.
- Already-installed items are skipped, so it's safe to re-run.
