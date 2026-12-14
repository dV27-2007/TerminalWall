# Contributing

Use English for public issues, documentation and code review. Keep changes small and preserve the Classic renderer and native authentication boundary. Never add a web settings server or a direct LaunchAgent private Lock trigger.

On macOS with Xcode command-line tools and Python 3:

```sh
bash scripts/test.sh
bash scripts/build.sh /tmp/terminalwall-review-build
```

The test suite covers schema/legacy migration, commands and descendant cleanup, import trust, layout bounds, atomic apply/rollback, snapshots, service mocks, installer transactions and the native Screen Saver lifecycle. Native lifecycle tests need a graphical session. Use disposable runtime paths for integration tests; do not modify another developer's installed runtime. Record OS/architecture and exact manual verification results, particularly protected Lock Screen tests.

New providers must use the shared collector, explicit argv, bounded execution and privacy-safe import behavior. Include regression tests for actual failure modes. Do not add tests that merely restate implementation. Do not include generated binaries, logs, snapshots, personal paths, container names or secrets in a commit. Audit licenses before adding third-party code or bundled executables.

Reproduce actual release screenshots with scripts/capture-media.sh in a graphical session; use only the isolated safe Starter layout. The capture utility uses ScreenCaptureKit for its own window and is not part of normal runtime collection. Package with scripts/package-release.sh. Keep owner-confirmed manual results separate from automated rc.1 evidence, and do not claim CI ran until the remote workflow actually completes.
