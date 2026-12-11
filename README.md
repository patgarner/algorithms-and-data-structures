# Algorithms & Data Structures

A free, open-source app for iPhone, iPad and Mac that teaches algorithms and data structures with the
[Swift Algorithm Club](https://github.com/kodecocodes/swift-algorithm-club) articles, **side by side with their Swift
implementations**, and works **fully offline**.

> **Status:** being revived. The content pipeline is done. The SwiftUI app so far is a browsing shell: you can
> navigate every topic, but the article and code views aren't built yet. Progress is on the
> [project board](https://github.com/users/patgarner/projects/15), and the plan is in [docs/SPEC.md](docs/SPEC.md).

## Goals

- **Offline-first.** Articles, images and Swift sources all ship in the app. Reading never needs the network.
- **Article and code together.** Every topic has a Code view with its Swift implementation.
- **Correct content.** Broken links, outdated Swift and wrong claims get fixed in a tracked overlay, so every change
  to the original articles is reviewable.
- **New material** SAC never covered, such as ropes, Timsort/Powersort, pdqsort and Swift Collections.
- **Free, with no tracking, ads or accounts.** Native SwiftUI on iPhone, iPad and Mac (iOS, iPadOS and macOS 26).

## How it works

```
content/upstream/   Swift Algorithm Club, a git submodule pinned to one commit
content/overlay/    our corrections (patches or replacement files) and new articles
content/catalog.yml what SAC's README doesn't carry: icons, short titles, placements, hidden topics
        │
        ▼  tools/build-content (Swift package)
build/Content.bundle   articles with links rewritten, images, Swift sources,
                       manifest.json and search-index.json, bundled into the app
```

The outline (categories, ordering, subtitles) comes straight from SAC's README, so the app can't drift from it
the way the 2020 app's hand-copied list did. The build fails on any broken link, missing image, upstream topic
that isn't placed, misspelled SF Symbol or oversized file. See [content/README.md](content/README.md) for the details,
including how to correct an article.

## Building

You'll need Xcode 26 (Swift 6.2 or later) on macOS 26.

```bash
git clone --recurse-submodules https://github.com/patgarner/algorithms-and-data-structures.git
```

In an existing clone:

```bash
git submodule update --init
```

Open the app in Xcode and run the **AlgorithmsAndDataStructures** scheme on a Mac, iPhone or iPad destination. Its
Build Content phase builds `Content.bundle` and copies it into the app, so there's no separate step.

```bash
open App/AlgorithmsAndDataStructures.xcodeproj
```

To build just the content bundle into `build/Content.bundle`:

```bash
swift run --package-path tools/build-content build-content bundle
```

Run CI: the package tests, content validation, and unsigned app builds for macOS and the iOS Simulator. It runs
locally only, because hosted macOS runners cost too much for a Mac/iOS app.

```bash
scripts/ci
```

To run CI before every push:

```bash
git config core.hooksPath .githooks
```

## Reporting a content problem

Open an [issue](https://github.com/patgarner/algorithms-and-data-structures/issues) naming the topic and what's
wrong. Fixes go in `content/overlay/`, never in `content/upstream/`, and
[content/README.md](content/README.md#correcting-upstream) shows how.

## Credits

- **The original app**, "Algorithms & Data Structures" (2018–2020), was created by **Alexander Murphy**. Its UIKit
  source is kept in [legacy/](legacy/) for reference until v2.0 ships.
  [Screenshots of the 2020 app](legacy/Images/mockups.jpg).
- **The content** is the [Swift Algorithm Club](https://github.com/kodecocodes/swift-algorithm-club), created by
  Matthijs Hollemans and written by its many contributors. Each article's own byline is kept and shown in the app.
  This project isn't affiliated with or endorsed by Kodeco.

## Licence

[MIT](LICENSE), © 2020 Alexander Murphy and © 2026 Pat Garner. Swift Algorithm Club content is MIT, © 2016 Matthijs
Hollemans and contributors. See [its licence](https://github.com/kodecocodes/swift-algorithm-club/blob/master/LICENSE.txt).
