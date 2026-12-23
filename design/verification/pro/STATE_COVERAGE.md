# Pro app: screen x state coverage

Evidence: `apps/zangar_pro/test/state_coverage_test.dart` (fakes: `test/support/scripted_api.dart`, a `FakeApi` whose read endpoints can be held or failed per endpoint).
Legend: PASS = already correct, now locked by a test; FIXED = gap found by the test, fixed in this change; GAP = not fixed, reason given; n/a = state does not exist for the screen.
Columns: L loading (skeleton, no empty/error flash), E empty (honest, no fake data), R error + retry (localized, no raw text, retry reloads, success after retry), O offline (distinct from server error), 401 (retryable error, one call, no loop), K failed pull-to-refresh keeps loaded data and (all screens below except Jobs list and Profile) says so in a snackbar.

| Screen | L | E | R | O | 401 | K | Notes |
|---|---|---|---|---|---|---|---|
| Dashboard | PASS | n/a | PASS | PASS | PASS | PASS | home always has content once `me` loads |
| Jobs list + segments/filter | PASS | PASS | PASS | PASS | PASS | PASS | segment and filter are kept in state across reload (`JobsViewMemory`); silent auto-refresh failure keeps the list |
| Job details | n/a | n/a | PASS | PASS | n/a | n/a | takes a loaded `Job`; estimates/photos load failures stay quiet and page remains usable; action 403 -> localized failure, 404 -> reload + "status changed", 404 with job gone -> screen closes, offline action -> message without raw text |
| Estimate detail / editor | n/a | n/a | PASS | n/a | n/a | n/a | no load of its own (data passed in); submit errors are mapped to localized messages (existing `estimate_detail_test`) |
| Photos (upload section) | PASS | PASS | PASS | PASS | n/a | n/a | load failure shows localized text + reload button |
| Schedule | PASS | PASS | FIXED | PASS | PASS | PASS | server error now shared `ProLoadErrorState`; company schedule failure is informational |
| Availability | n/a | n/a | n/a | n/a | n/a | n/a | save failure -> localized snackbar (existing code); no read state |
| Reviews | PASS | PASS | PASS | FIXED | PASS | PASS | offline was shown as a server error |
| Disputes list | PASS | PASS | PASS | FIXED | PASS | PASS | same |
| Support list | PASS | PASS | PASS | FIXED | PASS | PASS | same |
| Support thread / dispute thread (`ThreadView`) | PASS | PASS (existing "threadEmpty") | PASS | FIXED | PASS | FIXED | offline was shown as a server error; no pull-to-refresh, K covers the reload after sending |
| Support new | n/a | n/a | PASS | n/a | n/a | n/a | submit error shown inline (`support-error` key, existing) |
| Notifications | PASS | PASS | PASS | FIXED | PASS | FIXED | a failed refresh replaced the loaded feed with the error page; now keeps the feed and shows a snackbar; offline has its own title |
| Profile / company | n/a | n/a | n/a | n/a | n/a | PASS | `me`/job count failures fall back to the generic title (honest, no fake data) |
| Completion / final report | n/a | n/a | PASS | PASS | n/a | n/a | submit errors pop an offline/error result handled by `JobScreen` |

## Fixes
- `lib/ui/load_error_state.dart` (new): `ProLoadErrorState` shows the offline state for `JobsApiException.offline`, otherwise the generic error; used by schedule, reviews, disputes, support list and `ThreadView`. Existing strings only (`offlineTitle/offlineBody/loadFailedTitle/loadFailedBody/retry`), so RU/KK/EN are already covered.
- `lib/ui/notifications_screen.dart`: failed refresh no longer wipes the loaded feed; offline vs server error on first load.
- `showRefreshFailed` (in `load_error_state.dart`): a failed refresh on dashboard, schedule, reviews, disputes, support list, thread and notifications keeps the content and shows a snackbar ("could not refresh" or the offline title). The silent dashboard auto-refresh stays quiet.
- `loadFailedTitle` is neutral in RU/KK/EN ("could not load data"); the Jobs list keeps its own server-error page.

## Known remaining gaps
- GAP (minor): a failed pull-to-refresh or refresh button on the Jobs list keeps the data but shows no message.
- 401 handling: the session layer (`IdentitySession.send`) refreshes once; a persisting 401 surfaces here as a retryable error with no automatic reload loop (tested). Sign-out on expiry is handled in `app.dart` and covered elsewhere.
