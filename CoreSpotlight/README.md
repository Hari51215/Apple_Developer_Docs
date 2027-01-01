# Core Spotlight

Medium article: [Core Spotlight in Practice: Indexing, Querying and Maintaining Your App's Search Data](https://hari51215.medium.com/core-spotlight-in-practice-indexing-querying-and-maintaining-your-apps-search-data-ab306d203a1e)

There's no sample app for this topic. The interesting behaviour of Core Spotlight (batching rules,
update semantics, query syntax, client state) shows up in what the index does, not in UI. A demo app
would mostly be a list and a search field. Instead, each part was exercised with throwaway Swift probes
built as tiny ad-hoc-signed macOS `.app` bundles (a bundle identifier is required, since a bare
command-line tool can index but its queries return nothing). Every article snippet was checked with
`swiftc -typecheck` against the iOS SDK in Swift 5 and Swift 6 language modes.

Written and verified against Xcode 26.1 (17B55) and the iOS 26.1 / macOS 26.1 SDKs, with probes run on
macOS 26.7.1 on an M2 Pro.

**Findings from the probes and the headers:**

- **Batching on `CSSearchableIndex.default()` crashes** with an uncaught `NSException` ("Batching is not
  supported for ... CSSearchableIndexShared"). The restriction appears only as a header comment.
  Named indexes batch fine.
- **Async `fetchLastClientState()` returns empty `Data` on a fresh index**; the completion-handler
  form returns `nil`. Client state of 300 bytes was accepted despite the header's "< 250 bytes".
  Wrong expected state → `-1006` (mismatched client state), old state kept. `deleteAllSearchableItems()`
  on the named index resets the state.
- **Swift name mismatch**: `endBatch(withClientState:)` vs
  `endIndexBatch(expectedClientState:newClientState:)` (explicit `NS_SWIFT_NAME`). The header places the
  latter in a category marked macOS 14 / iOS 17 while the method says macOS 15 / iOS 18.
- **In-batch index completions fire immediately** (+0.000 s); the batch commits at `endBatch`.
- **Default `expirationDate` is one month, rounded to 00:00 UTC.** Imported as `Date!`
  (`null_resettable`); `.distantFuture` stored as year 4001. Items already past expiry were still
  returned 8 s after indexing.
- **Re-indexing replaces the whole item**; `isUpdate = true` merges. An `isUpdate` item that doesn't
  exist is dropped with no error. Deleting a non-existent identifier succeeds silently.
- **Domain deletes are segment-based**: deleting `acct1.in` removed nothing; `acct1` removed `acct1`,
  `acct1.inbox`, `acct1.archive` but not `acct10.inbox`.
- **Named indexes share one item store** with the default index for queries.
- **Cross-process deletes were unpredictable** between several ad-hoc binaries sharing a bundle ID:
  sometimes a `deleteAll` reported success and changed nothing, sometimes it worked. Within one
  process, deletes were always immediate.
- **Speed**: 3,000 items journaled in 0.036 s and were all queryable on the first check; 10,000 in
  ~0.1 s; walking 10,000 query results ~0.4 s. One unreproducible run returned 0 results right after a
  large batch.
- **`mdfind` can't see Core Spotlight items**; app content and file metadata are separate stores.
- **`CSSearchQuery` syntax**: case-sensitive by default; `c`, `d`, `w` modifiers as documented;
  `domainIdentifier` is queryable; `kMDItemTitle` aliases `title`; a bare word fails with `-2002`; an
  unclosed quote was tolerated. Unfetched attributes come back `nil`.
- **`CSSearchQuery.Results.Item.id` is a fresh UUID per query**, not the unique identifier.
  `Comparable` / `compare(byRank:)` order ignored `rankingHint` (5, 90, 40, 70 → 40, 5, 70, 90).
  `compareByRank` is renamed `compare(byRank:)` in Swift.
- **`CSUserQuery`**: case-insensitive prefix matching without modifiers; empty string returns all
  items; no semantic matches and no suggestions for a 4-item index from an ad-hoc bundle.
- **`CSCustomAttributeKey(keyName:)` never returned nil** (spaces, `kMDItem` prefix, leading underscore
  all accepted). Numeric comparisons on custom keys work in queries.
- **Swift 6 friction**: no Core Spotlight class is `Sendable`, so global `let`s of `CSSearchableIndex`
  or `CSCustomAttributeKey` are errors, and `CSIndexExtensionRequestHandler` overrides warn about
  capturing the acknowledgement handler.
- **`textContent` lives in the Messaging category header**, not General.
- **Docs ahead of SDK**: `SpotlightSearchTool`, `CSSearchableIndexDescription` and `SearchableItem` are
  documented as iOS/macOS 27.0 and absent from the 26.1 SDK; covered in prose only, untested.
