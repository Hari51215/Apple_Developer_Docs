# Core MIDI

Medium article: [Core MIDI from the Byte Up: Clients, Ports, UMP and MIDI 2.0 in Swift](https://hari51215.medium.com/core-midi-from-the-byte-up-clients-ports-ump-and-midi-2-0-in-swift-6c7ac594af4d)

There's no sample app for this topic. Core MIDI has no UI of its own, and what's worth showing about
it is bytes, conversions, timing and failure codes. A SwiftUI screen would show none of that better
than printed output, and there was no MIDI hardware to test against. Everything was checked with
throwaway Swift command-line harnesses using virtual sources, destinations and ports, plus one small
app bundle on the iOS simulator. Every number in the article comes from those runs.

Written and verified against Xcode 26.1 (17B55), Swift 6.2.1, macOS 26.7.1 (25G241) on Apple
silicon, and the iOS 26.1 simulator runtime (23B86). Availability claims were checked against the
`CoreMIDI.framework` headers and the `CoreMIDI.swiftinterface` overlay. The macOS and iOS 26.1 SDK
headers are identical.

**Findings from the experiments and the headers:**

- **`MIDIEventList.Builder(inProtocol:wordSize:)` traps when `wordSize` < 69.** `wordSize` counts the
  whole `MIDIEventList` struct (276 bytes) in 32-bit words, not the payload. In the same way,
  `MIDIPacketList.Builder(byteSize:)` traps below 272 bytes (`MemoryLayout<MIDIPacketList>.size`).
- **Virtual endpoints get a different unique ID every launch.** Setting a colliding ID returns
  `kMIDIIDNotUnique` (-10843). Virtual endpoints have no entity: `MIDIEndpointGetEntity` returns
  `kMIDIObjectNotFound` (-10842).
- **`kMIDIPropertyPrivate = 1` hides a source from the owning process too**, not only from other
  clients.
- **Future timestamps are held by the server** for both `MIDISendEventList` to a virtual destination
  and `MIDIReceivedEventList` on a virtual source (500 ms stamp → delivered after ~500 ms).
  Timestamp 0 stays 0 on arrival.
- **`MIDIFlushOutput(virtualDestination)` didn't cancel a scheduled event** (3/3 runs).
  `MIDIFlushOutput(0)` did.
- **Thru connection `lowVelocity` without `highVelocity` drops every note.** `lowVelocity = 20`,
  `highVelocity = 0` passed nothing, which contradicts the header ("if it is not 0"). Setting
  `highVelocity = 127` gives the expected window.
- **Disposing a thru connection with a held note emits a malformed release.** Held note 62 on channel
  3 → legacy bytes `08 3E 40` (should be `82 3E 40`) at a MIDI 1.0 destination, and UMP word
  `00000000` (NOOP) at a MIDI 2.0 destination.
- **`MIDIThruConnectionFind` / `GetParams` take a non-optional `Unmanaged<CFData>` out-param** in
  Swift. It has to be seeded with a placeholder.
- **iOS virtual endpoints need `UIBackgroundModes` → `audio`.** Without it,
  `MIDISourceCreateWithProtocol` and `MIDIDestinationCreateWithProtocol` return `kMIDINotPermitted`
  (-10844) on the iOS 26.1 simulator. Client and output port creation still succeed.
- **Reconfiguring a *static* mutable function block doesn't throw.** The local object reports the
  new first group, but `MIDIUMPEndpointManager`'s cached copy keeps the old one.
- **`kMIDIPropertyUMPActiveGroupBitmap` read `0b1111`** for an endpoint whose only function block
  spans 2 groups. This wasn't explained, so it's left out of the article.
- **Deprecations:** the `MIDIPacketList` / `MIDIReadBlock` / `MIDISend` / `MIDIReceived` /
  `MIDISourceCreate` family is `API_TO_BE_DEPRECATED`. `MIDICISession`, `MIDICIDiscoveryManager`
  and `MIDICIResponder` are deprecated in macOS 15 / iOS 18 ("No longer supported for CoreMIDI") in
  favour of `MIDICIDeviceManager`. Whole-setup `MIDISetup*` functions died in macOS 10.6.
- **`MIDI_REALTIME_API` now expands to Clang's `nonblocking` attribute** on receive blocks and the
  event-list functions.
- **The docs are ahead of the local SDK.** developer.apple.com lists `kMIDIPropertyUMPEnabled`, which
  isn't in the Xcode 26.1 headers.
- **On tvOS/watchOS** only the message helpers and `MIDIEventListForEachEvent` are available.

Measured behaviour quoted in the article:

| Experiment | Result |
|---|---|
| MIDI 1.0 velocity 64 / 127 / 100 / 1 → MIDI 2.0 port | `0x8000` / `0xFFFF` / `0xC924` / `0x0200` |
| MIDI 1.0 Note On velocity 0 → MIDI 2.0 port | MIDI 2.0 Note Off, velocity `0x8000` |
| MIDI 2.0 velocity `0xFFFF` / `0x8000` → MIDI 1.0 port | 127 / 64 |
| MIDI 2.0 velocity `0x0200` / `0x0001` / `0x0000` → MIDI 1.0 port | 1 / 1 / 1 |
| MIDI 1.0 CC 64 → MIDI 2.0 port | `0x80000000` |
| MIDI 2.0 per-note pitch bend → MIDI 1.0 port | dropped |
| 20-byte SysEx via legacy `MIDISend` → UMP destination | 3 SysEx7 packets (start/continue/end), `F0`/`F7` stripped |
| 128-word `MIDIEventList.Builder`, 2-word messages | 61 with one shared timestamp, 25 with distinct timestamps |
| 500 sends, output port → in-process virtual destination | median 0.014 ms, p99 0.037 ms, max 0.114 ms |
| Device list on a Mac with nothing plugged in | IAC Driver (offline), Bluetooth, Network, UMP Network |
