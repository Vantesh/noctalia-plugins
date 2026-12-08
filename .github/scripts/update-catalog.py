import json
import subprocess
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FIELDS = (
    "id",
    "name",
    "version",
    "plugin_api",
    "author",
    "license",
    "icon",
    "description",
    "tags",
    "dependencies",
    "deprecated",
)
OLDEST_SUPPORTED_API = 3


def release_history(path, plugin):
    manifest_path = path.relative_to(ROOT).as_posix()
    # Select snapshots from main's integration history when CI runs there.
    revisions = subprocess.check_output(
        ["git", "log", "--first-parent", "--diff-filter=AM", "--format=%H", "--", manifest_path],
        cwd=ROOT,
        text=True,
    ).splitlines()
    releases = []
    lowest_api = plugin["plugin_api"]
    for revision in revisions:
        if lowest_api <= OLDEST_SUPPORTED_API:
            break
        contents = subprocess.check_output(
            ["git", "show", f"{revision}:{manifest_path}"], cwd=ROOT, text=True,
        )
        try:
            historical = tomllib.loads(contents)
        except tomllib.TOMLDecodeError:
            continue
        api = historical.get("plugin_api")
        version = historical.get("version")
        if (
            historical.get("id") != plugin["id"]
            or type(api) is not int
            or not isinstance(version, str)
            or not version
        ):
            continue
        if OLDEST_SUPPORTED_API <= api < lowest_api:
            releases.append({"plugin_api": api, "version": version, "rev": revision})
            lowest_api = api
    return releases


def render_table(name, fields):
    return f"[[{name}]]\n" + "\n".join(
        f"{key} = {json.dumps(value, ensure_ascii=False)}"
        for key, value in fields.items()
    )


def main():
    entries = []
    blocks = []
    for manifest in sorted(ROOT.glob("*/plugin.toml")):
        data = tomllib.loads(manifest.read_text(encoding="utf-8"))
        entry = {key: data[key] for key in FIELDS if key in data}
        releases = release_history(manifest, entry)
        blocks.append(render_table("plugin", entry))
        blocks.extend(render_table("plugin.release", release) for release in releases)
        if releases:
            entry["release"] = releases
        entries.append(entry)
    catalog = "# Generated from plugin manifests; do not edit.\n"
    if blocks:
        catalog += "\n" + "\n\n".join(blocks) + "\n"
    assert tomllib.loads(catalog).get("plugin", []) == entries
    (ROOT / "catalog.toml").write_text(catalog, encoding="utf-8")


if __name__ == "__main__":
    main()
