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

## Plugin development guidelines

- Keep each plugin in one top-level directory named after the part of its
  `id` after `/`. Put the manifest, Luau entry scripts, assets, and README there.
  Use the [official example](https://github.com/noctalia-dev/official-plugins/tree/main/example)
  for structure and the [stable API docs](https://docs.noctalia.dev/noctalia/v5.6.0/plugins/development/)
  for compatibility.
- Bump the changed plugin's version when preparing a release. `plugin_api`
  sets the minimum host API. The catalog generator uses Git history to keep
  older compatible revisions installable from Git sources. Use a full checkout
  when previewing the catalog locally.
- Document the plugin and entry IDs, the panel command, launcher prefix, and
  any settings or dependencies. Put new translatable strings in
  `translations/en.json`; every manifest `label_key` and `description_key`
  must resolve there. For UI changes, include a screenshot and note which
  compositor, bar position, or display scale you tested.
- Plugins run with the user's access. Declare external dependencies and
  document new network requests, file writes, or subprocesses in the PR.

Before submitting to the Noctalia store, follow the
[community repository checklist](https://github.com/noctalia-dev/community-plugins#submitting)
and run its policy validator as well as shell lint. Store metadata includes a
960×540 `thumbnail.webp` (at most 512 KiB), `translations/en.json`, and
a README with `Plugin` and `Usage` sections. For editor completion, use
upstream's [`noctalia.d.luau`](https://github.com/noctalia-dev/official-plugins/blob/main/noctalia.d.luau)
as a local, gitignored definition file; it may describe APIs newer than the
stable shell.

## Local validation

Run the existing tests for the plugin in your checkout:

```sh
lua aula-f75/tests/operations.lua &&
lua aula-f75/tests/status.lua &&
lua aula-f75/tests/ui.lua
```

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
