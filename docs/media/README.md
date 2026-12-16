# Release media

The rc.2 PNGs and GIF come from a disposable test application built with the product views. ScreenCaptureKit records only the harness’s windows. The menu image is the actual NSStatusItem popup. The gallery and editor images show native AppKit/SwiftUI windows. The twelve theme images and nord-lock.png show 1440 × 900 gallery renderings in a borderless test window. They use current time, dates and built-in metrics. External providers remain off in these previews. None of these images proves authentication or protected-host behavior.

The previously committed lock-screen.png is the owner’s earlier showcase. It was not captured by this test. setup-map.svg is an explanatory diagram. The original icon source is in Resources/GenerateIcon.swift.

The Starter GIF is a scripted sequence of model changes, including geometry, styling and visibility. To reproduce the captures in a graphical development session, run `bash scripts/capture-media.sh BUILD_DIRECTORY OUTPUT_DIRECTORY` with an empty output folder and appropriate capture permission. Inspect media before publication. The distributed application has no screen capture feature.

The rc.3 captures classic-editor.png, add-widget.png and custom-command.png show the original monitor in its waiting state, the real chooser and an approved local date command. To refresh only these images, prefix the capture command with `TW_EDITOR_MEDIA=1`.
