# Content

- `upstream/`: git submodule of [kodecocodes/swift-algorithm-club](https://github.com/kodecocodes/swift-algorithm-club) (MIT), pinned to one commit. Never edit it in place. Put corrections in `overlay/`.
- `overlay/`: our corrections and new articles (coming in later milestones).
- `catalog.yml`: taxonomy the SAC README doesn't carry (coming in #10).

See [docs/SPEC.md](../docs/SPEC.md) §6 for how the content pipeline combines these.

## Checking out

```bash
git submodule update --init
```

## Moving the pin

Moving the pin is a deliberate PR, separate from other work. In the PR, list what changed upstream.

```bash
git submodule update --remote content/upstream
git -C content/upstream log --oneline <old-sha>..HEAD
git add content/upstream
```

Current pin: `05c6d0bc5fa9484dd29eb324603b3452f4f44f39` (SAC `master`, 2024-12-06).
