# Legacy app (2020)

The original UIKit + CocoaPods app, kept for reference until v2.0 of the revival ships.
Nothing in the new app depends on anything in this folder. See [docs/SPEC.md](../docs/SPEC.md) §3
for how this app worked and why it fails offline.

All paths here are relative, so it still opens from this folder:

```bash
cd legacy
bundle install
bundle exec pod install
open swift_algorithms.xcworkspace
```

This folder will be deleted after v2.0 ships. It stays in git history.
