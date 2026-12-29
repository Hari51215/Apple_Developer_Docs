# Core Services

Medium article: [What's Inside Core Services on macOS: FSEvents, Spotlight, Search Kit, Launch Services and the Carbon Leftovers](https://hari51215.medium.com/whats-inside-core-services-on-macos-fsevents-spotlight-search-kit-launch-services-and-the-33341c989651)

There's no sample app for this topic. Core Services is an umbrella over nine unrelated Mac
sub-frameworks (FSEvents, Metadata, SearchKit, DictionaryServices, LaunchServices, AE, OSServices,
CarbonCore, SharedFileList), and on iOS it's only the deprecated UTType C API. One demo app would
show one corner and hide the other eight. Each API was instead exercised with a throwaway Swift
command-line probe on macOS, and every article snippet was checked with `swiftc -typecheck` in Swift 5
and Swift 6 language modes.

Written and verified against Xcode 26.1 (17B55) and the macOS 26.1 / iOS 26.1 SDKs, with probes run on
macOS 26.7.1 (25G241).

**Findings from the probes and the headers:**

- **Swift hides everything deprecated in macOS 10.9 or earlier.** `Gestalt`, `MPProcessors`,
  `UpdateSystemActivity`, `GetCPUSpeed` and `WSMethodInvocationCreate` give "cannot find in scope".
  A constant (`kLSSharedFileListGlobalLoginItems`) gives the real reason: "APIs deprecated as of macOS
  10.9 and earlier are unavailable in Swift". `Gestalt` works from C (it returned 26 / 7).
- **iOS `CoreServices.framework` is two headers**, `UTType.h` and `UTCoreTypes.h`. `MobileCoreServices.h`
  just imports it. `DictionaryServices.h` annotates `ios(5.0)` and FSEvents flags carry `__IPHONE_`
  availability, but neither header ships in the iOS SDK.
- **FSEvents without `FileEvents` is directory-level**: 8 events, one callback after the 1 s latency,
  folder paths only, zero flags.
- **FSEvents file-level flags accumulate**: a deleted file arrived as `created | removed | modified`.
  Renames arrive as two events tied only by the inode (extended data). Atomic writes show a
  `.sb-xxxx` temp file renamed into place. Paths come back as `/private/var/...` for a `/var/...` watch.
- **`kMDItemUseCount` has no SDK constant**, though `MDItemCopyAttribute` returns it (12 on
  `CLAUDE.md`, which had 34 attributes). A malformed `MDQueryCreate` string returns `nil` with no error.
- **Search Kit:** document count is 0 until `SKIndexFlush`; no stemming ("chilli" misses "chillies",
  "chilli*" hits); spaces default to AND; matching is case-insensitive; `SKSearchFindMatches` results
  aren't sorted by score (order flipped between runs); there's no `kSKSubstringIndexing` key; the
  4-document in-memory index was 8 KB; the summarizer picked the last 2 of 7 sentences.
- **Dictionary Services:** `DCSGetTermRangeInString` expands "give" to "give up" and "New" to "New
  York", but `DCSCopyTextDefinition` on "give up" returns the entry for "give". Nonsense words → `nil`.
- **Launch Services:** deprecated `LSCopyDefaultApplicationURLForURL` and
  `NSWorkspace.urlForApplication(toOpen:)` agree. Unclaimed URL schemes return `nil`.
  `LSCanURLAcceptURL` says Calculator can't open `/etc/hosts`.
- **Quarantine:** writing `quarantineProperties` with a data URL kept the type and agent, added an
  event ID and timestamp, and dropped the data URL. The xattr is `0081;<hex time>;<agent>;<UUID>`.
- **Dynamic UTIs encode conformance**: for `xyzq`, legacy API with `nil` conformance gave
  `dyn.age81u8p4se`, `UTType(filenameExtension:)` gave `dyn.ah62d4rv4ge81u8p4se` (implicit
  `public.data`), and `conformingTo: .content` gave a third. 20,000 `UTType` lookups took 57 ms.
  `UTType.swiftSource.preferredMIMEType` is `nil`.
- **Backup Core:** a sticky `CSBackupSetItemExcluded` exclusion is visible through
  `URLResourceValues.isExcludedFromBackup` and stored as a `com.apple.metadata:com_apple_backup_excludeItem` xattr.
- **Apple Events:** `AEDeterminePermissionToAutomateTarget` for Finder from a command-line tool,
  without prompting, returned -1744 (`errAEEventWouldRequireUserConsent`).
- **CSIdentity:** the current-user query returned one user identity (POSIX ID 502). The local `admin`
  group resolved to GID 80.
- **SharedFileList:** every list constant is deprecated as of 10.11. Login items point to
  ServiceManagement (`SMAppService` on macOS 13+).
