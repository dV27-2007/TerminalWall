# Third-party notices and audit

TerminalWall source is MIT licensed. The rc.1 source and app package contain no vendored third-party source libraries, package-manager dependencies, Docker binaries, tmux binaries or btop binaries. Swift, AppKit, SwiftUI, CoreGraphics and ScreenSaver are Apple SDK/runtime components linked from the system; Apple SDK terms apply to their use and redistribution.

External optional executables are discovered at runtime rather than redistributed:

| Dependency inspected on development machine | License file inspected | Result |
|---|---|---|
| btop 1.4.8 | Homebrew Cellar btop/1.4.8/LICENSE | Apache License 2.0 |
| tmux 3.8a | Homebrew Cellar tmux/3.8a/COPYING | ISC-style permissive notice, Copyright Various Authors |
| Docker CLI / engines | Not bundled | User supplies their own installation; audit its actual package before any future redistribution |

The shipped btop.conf, tmux.conf and watchdog are application configuration/glue, not copies of these executables. No third-party executable redistribution is authorized by this audit. If bundling any external executable later, include its precise license, notices, dependencies and corresponding-source obligations where applicable; do a new audit of that artifact. GitHub Actions pins refer to GitHub-hosted checkout and upload-artifact actions, which are not shipped in the application.

No repository .git metadata was present at the start of this work. The audit therefore concerns the visible source/package contents, not unavailable historical commits or Git tracking state. Before first publication, scan the actual Git history and release archive as part of the release checklist.

The icon artwork and generation source are original project work under MIT. Actual application screenshots/GIF show an isolated public Starter layout and contain no third-party process or container output. The setup map is project-authored schematic artwork. No screenshot is an Apple marketing image.

CI-only components are pinned to reviewed release commits: [actions/checkout v4.2.2](https://github.com/actions/checkout/commit/11bd71901bbe5b1630ceea73d27597364c9af683) and [actions/upload-artifact v4.6.2](https://github.com/actions/upload-artifact/commit/ea165f8d65b6e75b540449e92b4886f43607fa02). Their source licenses remain with the respective repositories; these actions and their dependencies are not included in the downloadable app. Pinning identifies reviewed versions, not a claim that they are the newest versions or that remote CI has already run.
