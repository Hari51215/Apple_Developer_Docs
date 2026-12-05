# Core HID

Medium article: [Core HID Puts macOS Device I/O in Swift, and Leaves the Permission Check in IOKit](https://hari51215.medium.com/core-hid-puts-macos-device-i-o-in-swift-and-leaves-the-permission-check-in-iokit-9968eb85351b)

No sample app for this topic — Core HID is macOS 15+ only and absent from the iPhoneOS SDK, so it
can't run on the iPhone this repo tests on, and the virtual-device half of the framework needs the
`com.apple.developer.hid.virtual.device` entitlement, which a free developer account can't request.
The article's Swift listings carry the teaching value an Xcode project would have.

Verification notes: every signature in the article was read from the macOS 26.1 SDK's
`CoreHID.swiftinterface` (3,960 lines) rather than from the doc pages, and all eight Swift listings
typecheck cleanly against the real `CoreHID` module under `-swift-version 6`. The `hidutil list`
excerpt is real output from this Mac. Findings that came out of the SDK rather than the docs, and
that the article uses: `HIDUsage` occupies 82% of the framework's public Swift surface;
`ButtonUsage`, `OrdinalUsage` and `MonitorEnumeratedUsage` ship empty; `HIDElement` holds its client
in an `unowned var` on a `Sendable` struct; both notification enums are non-frozen and need
`@unknown default` in Swift 6 mode; `HIDVirtualDevice.hidDevice` is gated to macOS 26.0; and Core HID
exposes no permission API at all, so Input Monitoring checks still go through IOKit.

Style pass: 3,912 words, ~14.8 minutes at 265 wpm (inside the 7–15 minute window), 13 H2 sections and
no H3s, 4 em-dashes, one intensifier, no tables.
