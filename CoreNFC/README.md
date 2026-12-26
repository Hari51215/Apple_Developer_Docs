# Core NFC

Medium article: [Core NFC on iPhone: Reader Sessions, Tag Types, NDEF Bytes and the Gated Corners](https://hari51215.medium.com/core-nfc-on-iphone-reader-sessions-tag-types-ndef-bytes-and-the-gated-corners-b99816998280)

There's no sample app for this topic. Every Core NFC feature needs a real NFC reader: the
simulator, iPad and Mac have none. On top of that, `NFCVASReaderSession`, `NFCPaymentTagReaderSession`
and `CardSession` need entitlements Apple grants case by case, and the last two only work in the
EU/EEA. A demo app would show one NDEF scan and hide everything else. The article was verified with
SDK headers, the `.swiftinterface` files, Apple's documentation JSON, throwaway Swift probes on the
iOS simulator and Mac Catalyst, and `swiftc -typecheck` runs of every snippet in Swift 5 and Swift 6
language modes. Nothing was tested against a physical tag.

Written and verified against Xcode 26.1 (17B55) and the iOS 26.1 SDK and simulator runtime.
Availability claims were checked against `CoreNFC.framework` (headers, apinotes, swiftinterface)
and `_CoreNFC_UIKit.framework` in the iOS 26.1 SDK, plus the macOS, visionOS and watchOS 26.1 SDKs.

**Findings from the probes and the headers:**

- **`wellKnownTypeTextPayload(string:locale:)` writes UTF-16.** The status byte is `0x82` (bit 7 =
  UTF-16), followed by `en`, a `FF FE` byte-order mark and two bytes per character. "Water me on
  Sunday" gave a 41-byte payload and a 45-byte message; a hand-built UTF-8 record gave 21 and 25.
  Core NFC's decoder reads the UTF-8 version back correctly.
- **The URI helper compresses prefixes.** `https://example.com/plant/42` encodes as `0x04` +
  `example.com/plant/42`.
- **Long payloads switch record header size.** A 300-byte media payload produced a 330-byte message
  (4-byte length field instead of 1).
- **`NFCNDEFMessage(data: Data())` isn't `nil`.** It returns a message with one TNF `empty` record.
- **The simulator doesn't fail silently.** All `readingAvailable` properties are `false`, and an NDEF
  session's `begin()` invalidates almost immediately with `NFCErrorDomain` code 1 ("Feature not
  supported"). `isReady` reads `false` right after `begin()`.
- **`NFCTagReaderSession`'s failable Swift `init?` returns a real object on the simulator**, even
  though no reader exists.
- **The Swift `NFCTagReaderSessionDelegate` makes all three methods required.** The Objective-C
  header marks `tagReaderSessionDidBecomeActive:` and `tagReaderSession:didDetectTags:` optional,
  but the apinotes mark the ObjC protocol `SwiftPrivate` and the Swift overlay redefines it.
- **Mac Catalyst compiles and runs, but reports no hardware.** A Catalyst executable printed
  `readingAvailable == false` and `CardSession.isSupported == false`. macOS, visionOS and watchOS
  SDKs don't ship the module at all ("no such module 'CoreNFC'").
- **`NFCWindowSceneDelegate`/`NFCWindowSceneEvent` live in `_CoreNFC_UIKit`**, a cross-import overlay
  that only appears when a file imports both UIKit and CoreNFC.
- **`CardSession.Event` is non-frozen.** A `switch` without `@unknown default` is a warning in Swift 5
  and an error in Swift 6. Apple's own `CardSession` documentation sample omits it.
- **`NFCPaymentTagReaderSession` (iOS 26) and `NFCReaderError` codes `ineligible` /
  `accessNotAccepted` (iOS 26) are new in this SDK.** The payment session forces ISO 14443 polling
  and is EU-only per the docs.
- **The `NFCVASReaderSession` initializer comment is stale.** It documents an
  `invalidateAfterFirstRead` parameter the method doesn't have.
- **MIFARE Classic is out.** `sendMiFareCommand` documents that Crypto1 isn't supported.
- **The entitlement docs list only `TAG`** for `com.apple.developer.nfc.readersession.formats`
  (plus `PACE` per the tag-session header). Older projects carrying `NDEF` have hit App Store
  validation errors ("NDEF is disallowed").
