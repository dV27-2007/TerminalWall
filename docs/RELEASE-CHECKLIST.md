# 1.0.0-rc.3 acceptance and publication checklist

Completed evidence and remaining checks are recorded in QA-REPORT.md. Keep owner-confirmed installed beta.3 behavior separate from automated rc.3 evidence.

- [ ] Run full tests, native build, live integration and package verification on the final source.
- [ ] Review actual dark/light screenshots, every GIF frame and the clean source archive for private data.
- [ ] Check the menu on light and dark menu bars, VoiceOver, ⌘W, minimization, reopening and Quit. Confirm no Dock or app-switcher entry.
- [ ] Check rc.3 Welcome, empty state, all widget types, arguments/approval, fonts/colors/transparency, keyboard editing, independent surfaces, reset positions, import/export and Save/Apply status.
- [ ] In a disposable macOS account, verify real fresh install, upgrade/config preservation, launch-at-login, uninstall and explicit restore. Mocks are failure-routing evidence, not OS certification.
- [ ] Reconfirm native preview, Hot Corner and repeated lock/unlock after the rc.3 upgrade, with explicit opt-in before experimental activation. Do not infer authentication correctness from a private API return value.
- [ ] Test sleep/wake, logout/login, reboot and external display changes on each claimed supported OS.
- [ ] Confirm actual CPU/RSS and cleanup; make no unmeasured battery/energy claims.
- [ ] Decide whether ad hoc/unnotarized rc distribution is acceptable; complete Developer ID/notarization separately if required. Do not claim Intel or older macOS testing not performed.
- [ ] Recheck third-party notices and actual archive contents. Do not bundle optional btop/tmux/Docker without a new redistribution audit.
- [ ] Review the actual staged Git files and any history for secrets/private paths. Review any local screenshots individually before staging.
- [ ] Confirm the GitHub owner and inspect repository description/topics/release notes.
- [ ] Obtain explicit publication authorization before pushing a public repository, tag or release.
- [ ] Promote to stable 1.0.0 only after final acceptance.

Release commands in RELEASE.md are prepared for the maintainer; none have been executed against GitHub by this work.
