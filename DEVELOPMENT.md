# Developing Arcanum Forever

Arcanum Forever targets WoW: Forever 1.60.1, interface 16001. The public project
name differs from the stable in-game folder name, `Arcanum`.

## Project layout

- `Arcanum/`: addon source, manifest, native keybindings, UI artwork, and license.
- `branding/`: approved project logo and its generation notes.
- `tests/`: real Lua 5.1 execution with a mock WoW environment.
- `tools/`: packaging and artwork-generation utilities.
- `README.md`: player documentation.
- `CHANGELOG.md`: release history.
- `RELEASE.md`: release validation and upload guidance.

Local caches, ZIPs, logs, installation backups, and personal publishing helpers
are excluded from Git. No account credentials or player saved variables belong
in the repository.

## Running checks

Use Python 3.9 or later. From the repository root:

```sh
python -m pip install --target work/test-runtime -r requirements-dev.txt
python tests/run.py
```

The runner loads the addon in a real Lua 5.1 runtime supplied by Lupa, with mocked
game APIs and UI widgets. It covers learned spells, ranks, secure attributes,
protected values, combat deferral, food/water trade moves, reminders, preparation,
character settings, history persistence, dropdowns, and Ignite. It also checks
that native keybinding declarations match their secure buttons and labels.

These checks complement in-game testing; they cannot reproduce Blizzard's full
secure execution environment. The project owner tested in game after each
development release through version 0.8.0.

## Talent guide audit

Run this read-only comparison weekly, before each publish or release and after a
Forever patch. Use Python with the test dependencies above. On Windows the
bundled Codex interpreter is available in PowerShell as
`& "$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe"`.
The Icy Veins calculators render in a browser. A plain HTTP response may contain
only a challenge. Never treat an unavailable page as a removed build.

1. Run `python tools/talent_guides.py --urls`. Use the returned URLs as the
   `urls` array below. Use a fresh background browser tab in Computer Use and
   bind it to `guideTab`. Check the first guide's visible calculator, byline,
   section headings and Open in Calculator links before batching. Read only
   public guide data. Use this recipe with the tab's documented Playwright API.

```js
const snapshot = {pages: {}}
for (const url of urls) {
    if (await guideTab.url() !== url) await guideTab.goto(url)
    const pw = guideTab.playwright
    await pw.getByText("Open in Calculator", {exact:true}).first().waitFor({state:"visible", timeoutMs:15000})
    const result = await pw.evaluate(() => {
        const builds = []
        let section
        for (const el of document.querySelectorAll('h2[id],a[href*="#tc-"]')) {
            if (el.tagName === "H2") {
                if (el.id) section = el.id
            } else {
                builds.push([section, el.hash.split("~")[0].slice(4)])
            }
        }
        const author = document.body.innerText.split("Last Updated:")[1].trim().split("\n")[2]
        const mapping = Array.from(document.querySelectorAll("#talentcalculator-1 li input"), i =>
            [i.dataset.talenturlid, i.labels[0].className.split("--mage--")[1].split(" ")[0], i.max].join(":")
        ).join(" ")
        return {mapping, author, builds}
    })
    if (!result.mapping || snapshot.mapping && snapshot.mapping !== result.mapping)
        throw Error("Inconsistent talent calculator on " + url)
    snapshot.mapping = result.mapping
    snapshot.pages[url.split("/").pop()] = [result.author, result.builds]
}
nodeRepl.write(JSON.stringify(snapshot))
```

2. Write the returned JSON as data to `work/guide-capture.json`. Run
   `python tools/talent_guides.py --capture work/guide-capture.json`. Never
   regenerate a live capture from the bundled Lua or a previous audit. If a
   guide is inaccessible, record an incomplete check and retry later.
3. Exit 0 means matching guides. Exit 1 indicates review is needed. Exit 2
   indicates incomplete verification. The no-argument command rechecks the
   cached capture against the current Lua, date and installed client build.
   Compare the previous audit's client field before replacing it. For a new
   client patch, check relevant Forever talent changes and validate in game.
4. Run `python tests/guide_audit.py` and `python tests/run.py`. Report changed
   point positions, rank deltas, new or missing builds and source links. Keep
   unreviewed changes out of the addon. After approval edit
   `Arcanum/Data/Talents.lua`, increment only changed revisions, update the
   verification date after a full review, and check the independent final rank
   fixtures in `tests/talents.lua`. Repeat the audit and tests. Nothing in
   this check installs, publishes or spends points.

## Packaging

```sh
python tools/package-addon.py
```

For a release, run the live audit first and use `python tools/package-addon.py --release`.
This checks the same-day capture before writing the ZIP. Development packaging
and local installs warn if verification is pending and can work offline.

This produces `dist/Arcanum-Forever-<version>.zip` and its SHA-256 checksum. It
uses an explicit runtime-file list, validates the TOC and archive contents, and
includes the MIT license and player README. It does not bundle tests, developer
dependencies, personal scripts, source-control files, or settings/backups.

Extract the ZIP into the Forever client's `Interface/AddOns` directory. Restart
the game when adding files or bindings; existing-file changes can use `/reload`.

## Implementation notes

The addon uses Blizzard secure templates for casting and item consumption.
Every cast requires player input, and Arcanum never confirms trades. Defer secure
action rebinding and circle layout changes until combat ends.

Treat protected game values as opaque. Pass protected numeric display values
directly to native formatting/widgets, and never perform arithmetic or branch on
them. When aura information cannot be identified safely, suppress the relevant
alert instead of inferring a buff or stack count.

Keep `ArcanumDB` character records and the `Arcanum` folder stable across updates
unless a deliberate migration is included. Use the selected version in the TOC
as the source of truth for packages.

`tools/generate-art.py` recreates the orb, mask, and ring assets without external
dependencies. The approved CurseForge logo is maintained separately in `branding`.
