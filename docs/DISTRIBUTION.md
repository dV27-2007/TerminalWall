# Distribution, compatibility and signing

Prepared release: **1.0.0-rc.3**. The existing GitHub project and rc.1 tag are unchanged by this local build. Do not promote to stable 1.0.0 until final acceptance.

## Assets

- TerminalWall-1.0.0-rc.3-macOS-arm64.zip — one main application with embedded runtime/helpers.
- TerminalWall-1.0.0-rc.3-macOS-arm64.dmg — application and first-run instructions.
- TerminalWall-1.0.0-rc.3-source.zip — clean source, documentation and media, without Git history or runtime data.
- SHA256SUMS.txt — checksums of those three archives.
- Release notes, QA report and screenshots/GIF accompany the assets.

The DMG is a distribution container, not a privileged package installer. Open the app and use General → Install / Upgrade for a per-user installation. The downloadable application does not need a compiler or the repository. Source builds require Xcode command-line tools and Python 3.

## Compatibility matrix

| Platform | Evidence |
|---|---|
| Apple Silicon M4 Pro, macOS 27.0.1 (26A434) | Native build and automated graphical/integration tests run here; owner manually confirmed installed beta.3 functionality |
| macOS 14.0–26.x | Deployment target is 14.0, but these versions were not runtime-certified in this preparation |
| Intel / x86_64 | Not tested; no universal or Intel binary is claimed |
| Other Apple Silicon models | No model-specific manual certification in this run |

The package is ARM64. The loader minimum is not a compatibility guarantee. Report the exact OS and hardware when filing an issue. GitHub Actions describes additional checks but is not claimed to have run before the repository is pushed.

## Gatekeeper and signing

The build uses **ad hoc local code signatures**. It is **not Developer ID signed** and **not Apple notarized**. Strict codesign verification checks local signature integrity; it does not establish publisher identity or Apple approval. A downloaded/quarantined build may be blocked by Gatekeeper.

Verify `shasum -a 256 -c SHA256SUMS.txt` from the asset directory and obtain the files from the intended project release. If you choose to trust the app, use Apple's app-specific Privacy & Security flow as documented in [Safely open apps on your Mac](https://support.apple.com/en-us/102445). Do not disable Gatekeeper globally, remove SIP, change native password requirements or run blanket quarantine-removal commands. Do not override an explicit malware warning.

Developer ID signing/notarization requires a maintainer's Apple identity and a separate release decision. No credentials were requested or embedded. Distribution should state this limitation prominently until that work is completed.

## Reproduce packaging

```sh
bash scripts/test.sh
bash scripts/build.sh /tmp/terminalwall-rc3-build
bash scripts/test-integration.sh /tmp/terminalwall-rc3-build
bash scripts/package-release.sh /tmp/terminalwall-rc3-build /tmp/terminalwall-rc3-assets
```

Build output must be empty initially. Packaging verifies the app, tests the extracted ZIP signature, creates/verifies a read-only compressed DMG, and creates checksums. It performs no installation or network publication. Reproduce screenshots separately with scripts/capture-media.sh; never record private process or container output for public media.

## Recover interrupted QA runs

Use `python3 scripts/test-guard.py run 220 regression bash scripts/test.sh` for the isolated regression suite. Integration tests guard each scenario separately. Run `python3 scripts/test-guard.py clean` to stop or recover only recorded QA runs, including after interruption. Use the same absolute, private `TW_QA_DIRECTORY` if overridden. Manifests store local test commands and PID identities. Keep them private. The guard checks process start times and command lines, follows test descendants, and recognizes the unique runtime in detached tmux arguments. Never use global process-name termination.
