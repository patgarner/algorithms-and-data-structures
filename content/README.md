# Content

- `upstream/`: git submodule of [kodecocodes/swift-algorithm-club](https://github.com/kodecocodes/swift-algorithm-club) (MIT), pinned to one commit. Never edit it in place. Put corrections in `overlay/`.
- `overlay/`: our corrections and new articles, at the same paths as upstream.
- `catalog.yml`: taxonomy the SAC README doesn't carry: placements for topics the README misses, hidden topics, and (from #10) icons and short titles.

See [docs/SPEC.md](../docs/SPEC.md) §6 for how the content pipeline combines these.

## Checking out

```bash
git submodule update --init
```

## Building the bundle

```bash
swift run --package-path tools/build-content build-content bundle
```

This writes `build/Content.bundle`. It fails on any broken local link, missing image, topic without an article,
or upstream topic folder that's in neither the README nor `catalog.yml`. Warnings (external images, links to
non-topic files) don't fail it. `build-content outline` checks just the outline, which is faster.

`scripts/ci` runs this along with the submodule check and the build-content tests. It's this project's CI,
which runs locally only. To run it before every push:

```bash
git config core.hooksPath .githooks
```

## Correcting upstream

Never edit `upstream/`. In `overlay/`, at the upstream file's path, add one of these:

- `<path>.patch`: a unified diff against the upstream file. Prefer this for fixes, because it keeps the change reviewable.
- `<path>`: a whole replacement file, or a new file (new articles and topics live only in the overlay).

To make a patch:

```bash
cp "content/upstream/A-Star/README.md" /tmp/fixed.md
# edit /tmp/fixed.md
diff -u --label a/A-Star/README.md --label b/A-Star/README.md "content/upstream/A-Star/README.md" /tmp/fixed.md > "content/overlay/A-Star/README.md.patch"
```

If the pin moves and a patch no longer applies, the build fails and names the patch.

## Moving the pin

Moving the pin is a deliberate PR, separate from other work. In the PR, list what changed upstream.

```bash
git submodule update --remote content/upstream
git -C content/upstream log --oneline <old-sha>..HEAD
git add content/upstream
```

Current pin: `05c6d0bc5fa9484dd29eb324603b3452f4f44f39` (SAC `master`, 2024-12-06).
