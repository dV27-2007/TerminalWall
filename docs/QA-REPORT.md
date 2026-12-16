# TerminalWall 1.0.0-rc.3 · QA

16 December 2026 · macOS 27.0.1 (26A434) · Apple Silicon · build 106

## Local automated checks

| Area | Evidence |
|---|---|
| Provenance | The current sources match 17 instrumented inputs and the baseline matches 15. The native ARM64 app, saver, collector, configuration tool and optional helper have the same Mach-O __text hashes as the previously measured release build. The embedded Quick Start was refreshed. |
| Configuration and upgrade | Valid and invalid documents, older optional fields, atomic save and apply, recovery after invalid edits, import with approvals cleared, native preset save, reload and rollback. Installer tests use disposable paths and mocked service operations for install, upgrade, failed service recovery, login controls and uninstall. |
| Editing | AppKit Classic hit testing, mouse movement, keyboard resize and independent Lock geometry. Model tests cover layering, duplicate, remove, reset positions, saving a legacy custom terminal and panel, Docker visibility, script selection, all 14 choices and nine passive templates. |
| Commands | Literal argument round trip, explicit approval, changed directory revocation, real cwd, script with spaces in its path, ANSI, nonzero exit status, timeout, cancellation and output bounds. A separate btop trial captures a frame with tmux. External templates were inspected without installing programs, contacting a Kubernetes cluster or executing user scripts. |
| Rendering | The 19 original preset files are byte-identical. SHA-256 of native bitmap data matched for 114/114 preset views across Desktop and Lock at three preview sizes. Another 36/36 matched after converting six legacy layouts. A shared real btop and Docker capture matched all six Classic views, and all six after conversion. Comparisons used a common clock, a shared measured metrics fixture, hidden hostnames and identical provider inputs. |
| Live behavior | Native menu lifecycle, retained draft, toggle, display rebuild, sleep, wake and lock callbacks, accessory policy, collector continuity, live Classic edit, Docker sample, changing btop output and rollback. The shipping app test verifies single-instance behavior and twelve live preset changes with an untouched saved draft. |
| Screen Saver | Native ScreenSaverView timer, frame change, stale recovery, hot reload, repeated stop/start and heartbeat in a disposable host. |
| Resource use | Three matched pairs for eleven scenarios and one completed 460 s Classic run plus a separate 120 s external-process sample. See [measurements](PERFORMANCE.md). |
| Cleanup | Isolated runtimes, unique sockets, process manifests, bounded test runners and a forced timeout test. PID, start identity and command checks protect unrelated services. The owner’s desktop and collector jobs were left running. |

The first guarded run inherited an Xcode SDK override that prevented loading SwiftUI macros. The runner now lets swiftc choose the matching SDK. The suite was rerun. The interruption test intentionally raises an interruption before cleanup.

## Owner acceptance still required

Test the real protected Lock Screen, Touch ID and password flow, optional LaunchServices activation, full display sleep and wake, logout/login, reboot, monitor hot-plug, Spaces, Dock and Command-Tab visibility. Check installation and rollback on a disposable real account. A test host cannot establish protected authentication behavior. The installed copy was preserved. No release was published.

A local candidate uses ad hoc signing. Gatekeeper acceptance, Developer ID signing and notarization remain separate distribution requirements. See the accompanying TEST-RESULTS.txt for the package checks performed after assembling this source archive.

## Execution details

Foreground menu case passed on 16 December.

The 460 s PID journal covered the complete tree. Resource counters for that run covered only the main application and collector due to different canonical paths for a temporary socket. The test now normalizes the path to match Foundation. The separate 120 s run measures the full tree. The session was locked during at least part of the resumed testing. These values do not establish protected Screen Saver behavior.
