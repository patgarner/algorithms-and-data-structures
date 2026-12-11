# Algorithms & Data Structures: Revival Spec

Status: Draft v0.1 (2026-12-11)
Owner: Pat Garner

## 1. Summary

Bring back the free, open-source "Algorithms & Data Structures" app (bundle
`com.thexande.swift-algorithms`, originally by Alexander Murphy) as a modern
SwiftUI app for iPhone, iPad and Mac. It presents the Swift Algorithm Club
(SAC) articles **together with their Swift implementations**, works **fully
offline**, corrects content problems, and adds newer algorithms and data
structures that SAC never covered.

## 2. Provenance (verified)

| Evidence | Finding |
|---|---|
| Bundle ID / team | `com.thexande.swift-algorithms`, team `9L49SS68XP` (fastlane/Appfile, pbxproj) |
| Author | 189 of 207 commits by Alexander Murphy (`thexande`), 2018-08 → 2020-04; v1.17.0 last bump |
| Original repo | `thexande/SwiftAlgorithms` is gone (user has 0 public repos). GitHub re-rooted the fork network on `KheangSenghort/SwiftAlgorithms`, which stopped at 2018-09. **Our fork (`patgarner/SwiftAlgorithms`, branch `develop`) carries the full history through 2020, including PRs #49–#52**, so it's the most complete surviving copy. Its full history was mirrored into this repo, `patgarner/algorithms-and-data-structures`. |
| App Store | iTunes lookup for the bundle ID returns 0 results: the app has been removed. |
| Licence | Modules are MIT, © 2020 Alexander Murphy. **The repo root has no LICENSE file**, so a root MIT LICENSE now keeps his copyright line. SAC content is MIT (kodecocodes/swift-algorithm-club). |

Still open: get the old App Store ID and screenshots from the Wayback Machine
to confirm the shipped name and feature set.

## 3. How the existing app works (and why it fails offline)

- UIKit + CocoaPods (Anchorage, Hero, DeviceKit, lottie-ios, Cache). Targets iOS 11/12 with Swift 5.0. It has a Mac Catalyst build.
- The catalogue is hard-coded in Swift enums (`SwiftAlgorithmsDataLayer/Models`), with 93 entries. Each entry points at
  `raw.githubusercontent.com/raywenderlich/swift-algorithm-club/master/<Topic>/README.markdown`.
  All 93 still return 200 through GitHub's redirect to `kodecocodes`.
- `StringNetworkService` downloads the markdown with a blocking `String(contentsOf:)` and caches the text **only after you've viewed an item**.
  Images get rewritten to absolute remote URLs, so they're never cached.
- The markdown renders in a `WKWebView` with a bundled webpack JS renderer. Relative links (`file://`), which include the links to `.swift`
  source files, are swallowed. **The app never shows the Swift implementation.**
- On failure it does nothing (`case .failure: return`), so the loading spinner spins forever.
- SAC topics that aren't in the app: A-Star, AVL Tree, Bounded Priority Queue, Bucket Sort, Closest Pair,
  CounterClockWise, Genetic, Hashed Heap, LRU Cache, Minimum Edit Distance, MST (Unweighted), Myers Diff,
  Points/Lines/Planes, Radix Tree, Set Cover (Unweighted), Singly Linked List, Sorted Set, Ternary Search Tree, Treap.

Conclusion: rewrite the app rather than port it. The UIKit layer is thin, the useful asset is the
catalogue taxonomy (itself a copy of SAC's README, see §6), and every dependency is obsolete or now built into the platform.

## 4. Goals

1. **Offline-first.** All content ships in the app bundle: text, images and Swift source. The network is never needed to read.
2. **Article + implementation side by side.** Each topic has a "Code" view that shows the SAC `.swift` sources, syntax-highlighted.
3. **Content correctness.** Typos, broken links, outdated Swift (Swift 3/4 idioms), wrong complexity claims and missing images get fixed in a
   tracked overlay, not by silently editing the originals.
4. **New material** that SAC doesn't cover (see §8).
5. **Free, no tracking, no ads, no accounts.**
6. Native on iPhone, iPad and Mac (multiplatform SwiftUI, not Catalyst).

### Non-goals (v1)

- Running arbitrary user-written Swift on device.
- Accounts, sync servers or analytics.
- Android or web.

## 5. Platform & architecture

| Area | Decision | Notes |
|---|---|---|
| UI | SwiftUI, `NavigationSplitView` (sidebar → list → detail) | UIKit's `UISplitViewController`/tab bar coordinator stack collapses to one view. The column layout adapts on its own to compact width. |
| Min OS | iOS / iPadOS / macOS 26 *(decided 2026-12-11)* | Gives us SwiftUI's native `WebView`/`WebPage` (replaces `WKWebView` wrapping), `@Observable`, and Swift 6 strict concurrency with no back-deploy shims. |
| Language | Swift 6 language mode | |
| Dependencies | SPM only; aim for zero third-party at runtime | Replaces CocoaPods. Candidates if needed: `swift-markdown` (Apple) for parsing/search indexing. |
| Rendering | Bundled HTML/CSS/JS renderer in `WebView`, loaded from the bundle via a custom URL scheme handler *(decided 2026-12-11)*. Markdown is rendered to HTML at build time by `tools/build-content` (`ArticleRenderer`, on `swift-markdown`), so the app ships no markdown parser or third-party JS *(#15, 2026-12-11)* | Keeps table/image fidelity for SAC markdown (it has no footnotes). The app serves `ads-content://bundle/…` and its stylesheet, `/_reader/article.css`. On macOS the sandboxed app has the outgoing-network entitlement (`com.apple.security.network.client`), because WebKit's helper processes won't launch without it; articles still can't reach the network, since each page's Content-Security-Policy allows only the bundle. Code highlighting is bundled (no CDN). Native `AttributedString` rendering may be revisited after v2.0. |
| Content | Build-time pipeline → `Content.bundle` (see §6) | |
| Persistence | SwiftData for bookmarks/progress/notes; CloudKit sync optional later | |
| Search | In-memory index built from the manifest (titles, tags, body text), plus Core Spotlight donation | |
| Tests | Swift Testing for model/pipeline; XCUITest smoke for navigation | |

Repo layout (proposed):

```
App/                  multiplatform SwiftUI app target
Packages/
  ContentKit/         manifest models, loader, search index (SPM)
  Implementations/    compiled Swift implementations used by visualizers/benchmarks
content/
  upstream/           git submodule: kodecocodes/swift-algorithm-club @ pinned SHA
  overlay/            our corrections + new articles (markdown, swift, images)
  catalog.yml         taxonomy: categories, ordering, tags, complexity, difficulty
tools/build-content/  Swift CLI: upstream + overlay + catalog → Content.bundle
legacy/               the 2020 UIKit app, kept for reference until v2.0 ships
```

## 6. Content pipeline

1. `content/upstream` is a submodule pinned to a SAC commit. Updating it is a deliberate PR.
2. **The outline comes from SAC's top-level `README.markdown`.** The old app's home screen and categories were a
   hand-copied version of that README, and the copy drifted: 19 topics were missed. Here's how the README maps to the app:
   - "Important links" → the Introduction section. These are four root-level articles (`What are Algorithms.markdown`,
     `Why Algorithms.markdown`, `Big-O Notation.markdown`, `Algorithm Design.markdown`), and the README's one-line blurbs become their subtitles.
   - "Where to start?" → the Getting Started section.
   - Each `###` heading becomes a category, and each bullet a topic. The link gives the folder, and the text after the
     link becomes the subtitle. Sorting's sub-lists (Basic/Fast/Hybrid/Special-purpose/Bad) become its subsections.
   - "How to contribute" points at SAC's `.github/CONTRIBUTING.md`, which is about contributing to SAC. **Leave it out**
     and replace it with our own page explaining how to report content problems or contribute to this app.
3. `catalog.yml` replaces the hard-coded enums, but **only holds what the README doesn't**: icons, short nav titles,
   tags, time/space complexity, difficulty, related topics, overrides (renames, reordering, hidden topics), and our
   new topics and categories from the overlay. The merged catalogue is the README outline plus `catalog.yml`.
4. `tools/build-content` (a Swift package executable, run as an Xcode build-tool plugin or a pre-build script) does this:
   - parses the README outline (with `swift-markdown`) and merges `catalog.yml` into it. **A topic folder in upstream
     that's in neither the README nor the catalogue fails the build**, so no topic can quietly go missing again.
   - reads each topic's `README.markdown`, and copies its `Images/` and `*.swift` (sources from playgrounds included) into `Content.bundle/<id>/`
   - applies overlay files: whole-file replacement, or a `.patch` to keep diffs reviewable
   - rewrites relative links: images go to bundle paths, `.swift` links go to an in-app `code://<id>/<file>`, and links to other topics go to `topic://<id>`
   - validates: every link resolves, every image exists, every topic in the catalogue has content. The build fails on errors.
   - renders each article to `Content.bundle/<id>/index.html`, with GitHub-style heading ids so `topic://<id>#fragment` links land
   - emits `manifest.json` and a search index.
5. Attribution: the per-topic upstream authors (from the README footers) and the SAC licence are kept and shown in the app.
   SAC's `LICENSE.txt` is copied to the bundle root (`manifest.upstream.licenseFile`), since MIT requires the notice in
   every copy. A missing licence is a build error.

**Size** *(measured 2026-12-11, SAC pin `05c6d0b`)*: `Content.bundle` is **9.0 MB** on disk and **7.1 MB** zipped
(roughly what it adds to the IPA). It holds 642 files. PNGs are 6.5 MB (73%), Swift sources 0.8 MB, articles 0.8 MB,
and the manifest and search index 0.6 MB. The largest image is 360 KB.

- **Budget:** 12 MB for the whole bundle and 512 KB for any one content file. `build-content bundle` enforces both,
  so local CI fails if either is exceeded. The generated indexes count only towards the total. The budget lives in
  `SizeBudget.swift`.
- **PNG recompression: not needed yet.** A lossless `pngcrush -reduce` trial would save about 3.1 MB (48% of the
  PNGs). But Xcode's bundled `pngcrush` crashed on 23 of 199 files, and the bundle is well within budget. If it's
  ever needed, recompress in the overlay with a reliable tool such as `oxipng`, and check the output pixel for pixel.
- **For the app target (#13):** copy `Content.bundle` as a folder reference or with a script phase. Xcode's
  iOS-only PNG optimisation is meant for `UIImage`, not for images a web view loads, so it must not run on these files.

## 7. Features

### v2.0 (relaunch, "MVP")
- Home screen built from the merged catalogue: Introduction (the 4 SAC intro articles), Getting Started, then the categories.
- Browse by category: Sorting, Searching, String Search, Trees, Graphs, Math, Compression,
  Machine Learning, Misc, Puzzles, plus the 19 missing SAC topics.
- Article view with the bundled renderer, light/dark, and Dynamic Type scaling.
- Code tab: the list of source files, syntax-highlighted, with copy and share.
- Search across titles, tags and body.
- Bookmarks and "recently viewed".
- About/Credits: the original app author, SAC contributors and licences.
- Zero network entitlement use for content. External links open in Safari.
- Accessibility: VoiceOver labels and Dynamic Type, with full keyboard navigation on Mac.

### v2.x (fun & useful)
- **Complexity cheat sheet**: a sortable table of every topic's best/average/worst/space complexity.
- **Step-through visualizers** for sorting, searching, trees and graphs, driven by real implementations in `Packages/Implementations`
  that emit step events.
- **Sort race**: run N algorithms on the same input (random, nearly-sorted, reversed, few-unique) on device and chart the timings.
- **Compare view**: two implementations side by side.
- Quizzes/flashcards per topic.
- Spotlight, App Intents ("Show me heap sort"), widgets ("Algorithm of the day").
- Personal notes per topic.

## 8. New content candidates

Each new topic needs an article, a Swift implementation with tests, complexity, and references.

| Topic | Why |
|---|---|
| Rope | Text editors; O(log n) insert/delete in long strings |
| Timsort / Powersort | Swift's own `sort()` is a Timsort variant; Python 3.11 switched to Powersort merge policy |
| pdqsort | Pattern-defeating quicksort; basis of Rust's unstable sort and others |
| Driftsort / ipnsort | Rust std's 2024 stable/unstable sorts |
| Introsort (refresh) | Exists in SAC: modernize and connect to pdqsort |
| Fluxsort / Quadsort | Modern branchless hybrid sorts |
| Fractional cascading, exponential/interpolation search refresh | Search hybrids |
| Finger tree | Persistent sequences |
| HAMT / CHAMP | Behind Swift Collections' `TreeDictionary`/`TreeSet` |
| Swift Collections tour | `Deque`, `Heap`, `OrderedSet`, `BitSet`, `TreeDictionary`, with links to SAC equivalents |
| Cuckoo filter, XOR filter | Successors to Bloom filters |
| HyperLogLog, Count-Min Sketch | Probabilistic counting |
| B-tree / B+-tree, LSM tree | Storage engines |
| Skip list refresh, Treap | Randomized structures |
| Consistent hashing, Rendezvous hashing | Distributed systems |
| Myers diff (exists), Patience diff | How `git diff` works |
| CRDTs (G-Counter, RGA) | Collaborative editing; pairs with Rope |

## 9. Content corrections process

- Each issue uses the "Content fix" template: topic, problem, source line, and the proposed fix.
- A fix lands in `content/overlay/`. If SAC still accepts PRs, the fix also goes upstream and the overlay is dropped once the pin moves past it.
- Phase 0 audit: lint all SAC Swift sources against Swift 6 (does it compile?), check links, check images, and spot-check complexity claims.

## 10. Distribution

- New bundle ID under Pat's team (the original belongs to team `9L49SS68XP`).
- Name: avoid "Swift Algorithms", which collides with Apple's `apple/swift-algorithms` package, and avoid implying
  Kodeco endorsement. Working title: **Algorithms & Data Structures**, the original display name.
  As of 2026-12-11 no live iOS or Mac app uses "Algorithms & Data Structures" or "Algorithms and Data Structures"
  (the closest is "Data Structures and Algorithms"). The search API only sees live apps, so creating the App Store
  Connect record is the definitive check, and it reserves the name.
- Free, with the privacy label "Data Not Collected". TestFlight beta, then App Store.
- CI: local only *(decided 2026-12-11)*. `scripts/ci` runs the build, tests and content validation, and a
  pre-push hook can run it automatically. No GitHub Actions: hosted macOS runners cost too much for a Mac/iOS app.

## 11. Milestones

| Milestone | Scope |
|---|---|
| M0 Foundations | Repo hygiene (LICENSE, README, enable Issues), move legacy app to `legacy/`, SAC submodule, README outline parser plus `catalog.yml` (carrying over the old enums' icons and short titles, and fixing the missing "Why Learn?" icon), content build tool, CI |
| M1 Offline reader (v2.0) | SwiftUI shell, article and code views, search, bookmarks, about/credits, all 112 topics |
| M2 Content quality | Swift 6 audit of SAC sources, corrections overlay, missing images/links |
| M3 New content | Rope, Timsort/Powersort, pdqsort, Swift Collections tour, … (§8) |
| M4 Interactive | Visualizers, sort race, cheat sheet, quizzes |
| M5 Ship | App Store assets, privacy, TestFlight, release |

## 12. Open questions

1. ~~**Repo home.**~~ Decided: new repo `patgarner/algorithms-and-data-structures`. It has the full history mirrored from the fork, and the old fork can be archived.
2. ~~**Minimum OS.**~~ Decided: iOS / iPadOS / macOS 26.
3. ~~**Renderer.**~~ Decided: a bundled HTML/CSS/JS renderer in SwiftUI's `WebView`, for fidelity with SAC's tables, footnotes and images. Native SwiftUI markdown may be revisited after v2.0.
4. ~~**Contact the original author.**~~ Decided: no. This is a new app, and the MIT licence and credits cover attribution.
5. **SAC upstream health.** The last push was 2024-12. If it's dormant, we own corrections in our overlay for good.
