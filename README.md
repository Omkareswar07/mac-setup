# mac-setup

An interactive setup script for a new dev Mac. Run it, tick the things you want from a checklist, and it installs only those.

## Quick start

Clone the repo and go into it:

```bash
git clone https://github.com/Omkareswar49/mac-setup && cd mac-setup
```

Then run the script:

```bash
./setup.sh --dry-run   # browse the menu and see what would happen, change nothing
./setup.sh             # choose and install
```

Requires macOS and Bash (the script is written for the Bash 3.2 that ships with macOS). Homebrew is installed by the script if it's missing.

![Menu: Core, Programming languages and CLI tools](assets/1.png)

![Menu: Setup tasks and Apps](assets/2.png)

## What you can install

| Section | Contents |
|---|---|
| **Core** | Xcode CLI tools and Homebrew (always runs first) |
| **Programming languages** | C/C++ (gcc, cmake), Python, Go, Rust, Node.js, Bun, TypeScript, Swift, Kotlin, Java, PARI/GP |
| **CLI tools** | bat, btop, eza, fd, fzf, gh, git, htop, jq, lazygit, ripgrep, tmux, uv, yq, zoxide, and more |
| **Setup tasks** | Git name/email and SSH key, macOS defaults (Dock, Finder, keyboard) |
| **Apps** | Browsers, editors, terminals, and utilities, installed as Homebrew casks |

Some languages get an extra step after install: Rust gets its stable toolchain and PATH set up, and Java is linked into macOS.

## Keys

| Key | Action |
|---|---|
| ↑ / ↓ | Move (section headings are stops too) |
| 1 – 9 | Jump to a section |
| space | Tick or untick an item. On a section heading, ticks or unticks the whole section |
| k / j | Move the item up or down within its section (this sets install order) |
| a / n | Tick or untick everything in the current section |
| A / N | Tick or untick everything in all sections |
| enter | Install the ticked items, top to bottom |
| q | Quit without installing |

`[–]` on a heading means only some of its items are ticked.

## Customizing

- **`packages.txt`** is the list. Each line is `<type> <name> <description>`, where type is `core`, `lang`, `brew`, `cask`, or `task`. Add or remove lines freely. Lines starting with `#` are comments.
- **`tasks/`** holds setup scripts. To add one, create `tasks/foo.sh` and add a `task foo ...` line to `packages.txt`.

## Contributing

1. Fork the repo and create a branch for your change.
2. Test it with `./setup.sh --dry-run`, and check that `packages.txt` stays sorted within each section.
3. Open a pull request against `main` that says what changed and why.

