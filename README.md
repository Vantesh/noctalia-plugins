# Noctalia Plugins

Personal plugins for [Noctalia Shell](https://noctalia.dev), requiring plugin API 56
(Noctalia v5.6.0 or newer).

| Plugin           | Purpose |
| ---------------- | ------- |
| Hyprbinds        | Read-only Hyprland Lua keybindings cheatsheet |
| Topgrade Updater | Pacman/AUR or NixOS Tack pin counts and on-demand updates |
| AULA F75         | Guarded wired keyboard lighting controls |

## Installation

Add the published Git source and enable the plugin you want:

```sh
noctalia msg plugins source add noctalia-plugins git https://github.com/Vantesh/noctalia-plugins
noctalia msg plugins enable vantesh/topgrade-updater
```

For local development, use a path source pointing at the checkout root instead:

```sh
noctalia msg plugins source add noctalia-plugins path /absolute/path/to/noctalia-plugins
```

`catalog.toml` is generated after merges to `main`; the PR check rejects changes
to it. Edit `plugin.toml` instead. For a local preview, run
`python3 .github/scripts/update-catalog.py` (Python 3.11+); keep the output out of PRs.

## Local validation

Run the existing tests for the plugin in your checkout:

```sh
(cd hyprbinds && lua tests/parser-fresh.lua && lua tests/fonts.lua && lua tests/ui.lua)
```

```sh
lua topgrade-updater/tests/run.lua &&
lua topgrade-updater/tests/completion.lua &&
lua topgrade-updater/tests/notifications.lua &&
lua topgrade-updater/tests/panel.lua &&
lua topgrade-updater/tests/sources.lua &&
lua topgrade-updater/tests/widget.lua
```

Then run `noctalia plugins lint .`, `luau-compile --null` on the plugin's `.luau`
files, and `git diff --check`. Tests require Lua 5.4+; Topgrade subprocess tests
also use Linux, POSIX utilities, and util-linux `flock`. Tests use mocks and
harmless fixtures, not real upgrades.

## License

[MIT](LICENSE). See each plugin for additional notices and attribution.
