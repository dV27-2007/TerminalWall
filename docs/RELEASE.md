# GitHub release materials

## Repository identity

Name: **TerminalWall**

Description: **Native live terminal widgets for the macOS desktop and Screen Saver, with a visual layout editor and privacy-aware local providers.**

Suggested topics: `macos`, `swift`, `swiftui`, `appkit`, `wallpaper`, `screensaver`, `terminal`, `widgets`, `btop`, `docker`, `customization`, `open-source`.

Release title: **TerminalWall 1.0.0-rc.1 — Your tools, always in view**

Release body: use [RELEASE-NOTES.md](RELEASE-NOTES.md). Mark it as a **pre-release**. Do not label it stable or notarized.

## Recommended repository structure

```text
.github/                 CI, issues and PR template
Config/                  schema-v3 presets and fresh defaults
Examples/                read-only scripts and disabled command presets
Resources/               icon source/assets, offline guide and runtime glue
Sources/                 native app, common model, collector, saver and optional helper
Tests/                   security/config, native lifecycle and installer tests
scripts/                 build/test/capture/package/install helpers
docs/                    guides, architecture, QA, media and article material
README.md LICENSE CHANGELOG.md CONTRIBUTING.md SECURITY.md THIRD-PARTY-NOTICES.md
```

Generated builds, runtime data, archives, logs, owner's backups and installed apps do not belong in Git. The source ZIP is an explicit whitelist; it does not contain an unavailable Git history.

## First public push — prepared commands, not executed

Create an empty repository under the intended GitHub owner first, with no generated README/license. Replace the owner below. These commands publish code when run; execute only after explicit release approval and review of staged files.

```sh
cd "$HOME/Desktop/TerminalWall"
GITHUB_OWNER="REPLACE_WITH_YOUR_GITHUB_OWNER"
git init -b main
git add .gitignore .github Sources Resources Config Examples Tests scripts docs README.md LICENSE CHANGELOG.md CONTRIBUTING.md SECURITY.md THIRD-PARTY-NOTICES.md VERSION install.sh upgrade.sh uninstall.sh "Manage TerminalWall.command"
git diff --cached --check
git diff --cached --stat
git status --short
# Inspect staged content and audit for secrets/private information before continuing.
git commit -m "Prepare TerminalWall 1.0.0-rc.1"
git remote add origin "https://github.com/$GITHUB_OWNER/TerminalWall.git"
git push -u origin main
```

If Git metadata/remotes exist by then, inspect them instead of reinitializing/overwriting a remote. The developer folder had no .git at the start of this preparation, and no remote/public repository was created.

## Tag and pre-release — only after final acceptance

The repository must already be reviewed/pushed, tests must pass and the assets/checksums must be final. The following publishes a tag and a pre-release when deliberately executed:

```sh
cd "$HOME/Desktop/TerminalWall"
GITHUB_OWNER="REPLACE_WITH_YOUR_GITHUB_OWNER"
ASSETS="/absolute/path/to/rc.1-assets"
git tag -a v1.0.0-rc.1 -m "TerminalWall 1.0.0-rc.1"
git push origin v1.0.0-rc.1
gh release create v1.0.0-rc.1 --repo "$GITHUB_OWNER/TerminalWall" --prerelease --verify-tag \
  --title "TerminalWall 1.0.0-rc.1 — Your tools, always in view" \
  --notes-file docs/RELEASE-NOTES.md \
  "$ASSETS/TerminalWall-1.0.0-rc.1-macOS-arm64.zip" \
  "$ASSETS/TerminalWall-1.0.0-rc.1-macOS-arm64.dmg" \
  "$ASSETS/TerminalWall-1.0.0-rc.1-source.zip" \
  "$ASSETS/SHA256SUMS.txt"
```

Before creating a public release, verify the chosen account, repository visibility and artifact paths. GitHub CLI sign-in and account access belong to the maintainer; no credentials are stored by the project.
