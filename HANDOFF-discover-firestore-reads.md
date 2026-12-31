# Handoff: Discover's Firestore reads (F1)

**Owner:** Jassim (F1, F2) · **Written:** 31 Dec 2026 · **Status:** code is on `main`, Cloud Functions **not deployed**

## 1. The problem

On 30 Dec the project hit Firestore's free limit of **50,000 reads a day**, and the app stopped
loading data. The cause was the Discover tab:

| What Discover read on every load | Reads |
|---|---|
| Every session in the next 3 weeks (~30 sample activities × several sessions a day) | ~500+ |
| Every review of every listing (one query per listing, one after another) | ~30 + every review |
| All approved listings | ~30 |

That's about **600 reads per load**. Every app launch, every Xcode Run on every teammate's
phone or simulator, every pull-to-refresh, and coming back to Discover after a minute all did
a full load. About 85 loads a day used up the quota. Browsing data in the Firebase console
counts too.

## 2. What was done (all on `main`)

| Commit | What |
|---|---|
| `f1ece48` | Sessions limited to the next 3 weeks instead of 6 (earlier fix) |
| `cb11c8e` → `8d33674` on main | Cloud Functions + `listingStats`, live listeners, fallback (below) |
| `949a076` | Sample sessions are published 3 weeks ahead, the same window Discover reads |

### App side (Swift, F1 only)
- `Services/Discovery/DiscoveryService.swift`
  - **Ratings:** one `count()` + `average("rating")` aggregation per listing, run in parallel,
    instead of downloading every review. About 1 read per listing.
  - **Sessions:** a live snapshot listener instead of re-reading every session. After the first
    read, Firestore only charges for sessions that change.
  - `listenToListingStats(...)` and the `ListingStats` model read the new `listingStats` collection.
  - Sample-session top-up only writes sessions that are really missing, so existing bookings are
    never overwritten.
- `Features/Discovery/ViewModels/DiscoveryStore.swift`
  - Tries `listingStats` first (about 30 reads per launch).
  - **Falls back automatically** to the session listener + rating aggregations when `listingStats`
    is empty or can't be read, so the app works whether or not the functions are deployed.
  - `refreshSlots()` was removed. Booking counts stay up to date through the listener.
- `Services/Firebase/FirestoreCollections.swift`: adds `listingStats`.
- `Features/Discovery/Views/DiscoveryHomeView.swift`: removed the `.onAppear` that re-read sessions.
  This landed inside `4b1a825` (the tap-target audit commit), not in `cb11c8e`.

### Server side (`firebase/`, not deployed)
- `functions/src/index.ts` (TypeScript) writes `listingStats/{listingId}`, which holds `rating`,
  `reviewCount` and `sessions` for the next 21 days:
  - `onTimeSlotWritten`: runs when a session is added, booked, cancelled, waitlisted or rescheduled
  - `onReviewWritten`: runs when a review is written, edited, deleted or has its rating removed
  - `rebuildListingStats`: runs nightly at 00:05 Riyadh time. Running it once by hand is also the backfill.
- `firestore.rules`: `listingStats` is **read-only** for the app (`allow write: if false`).
- `firestore.indexes.json`: index on `timeSlots` (`activityId` + `startDate`).
- `firebase.json`, `.firebaserc` (project `pearlhunt`), `functions/package.json`, `tsconfig.json`.
- **`DEPLOY-FUNCTIONS.md`**: step-by-step deploy guide for whoever owns the Firebase project.

**Booking (F3) and Reviews (F7) code is unchanged.** The functions react to the documents
those features already write.

## 3. Expected reads per Discover launch

| | Before | Now (not deployed) | After deploy |
|---|---|---|---|
| Sessions | ~500+ | ~500 first time, then only changes | ~0 (inside stats) |
| Ratings | ~30 + every review | ~30 | ~0 (inside stats) |
| Listings | ~30 | ~30 | ~30 |
| `listingStats` | — | — | ~30 |
| **Total** | **~600 per load** | **~550 first load, ~30 per refresh** | **~60** |

These are estimates from the catalog schedule, not measurements.

## 4. Not verified yet (be honest about these)

1. **The functions have never been compiled or run.** There's no Node on Jassim's Mac. They may
   need small type fixes when `npm run build` runs.
2. **The new Discover logic has never been run on a device.** It compiled with 0 errors and 0
   warnings on `feature/f1-f2-polish`. After the merge to main only per-file checks were run, not
   a full build.
3. **The function region is a guess** (`us-central1` in `setGlobalOptions`). It must match the
   Firestore location (Firebase console → Firestore).
4. **The ratings assume every review has `ratingRemoved` saved.** The app always writes it, but
   reviews added by a script or by hand may not have it, and they would be left out of the count.
5. **Free-tier and pricing numbers are from memory.** Check them on firebase.google.com/pricing.

## 5. Next steps

**Firebase project owner**
- [ ] Switch to the **Blaze** plan and set a **$5 budget alert**
- [ ] Check the Firestore location and set the `region` in `firebase/functions/src/index.ts` to match
- [ ] `cd firebase/functions && npm install && npm run build` (fix any type errors)
- [ ] `firebase deploy --only functions,firestore:indexes`
- [ ] Publish `firestore.rules` (it already contains `listingStats` and `usernames`)
- [ ] Force-run `rebuildListingStats` once in Cloud Scheduler, then check that the `listingStats` collection exists

**Jassim (F1)**
- [ ] Do a full Xcode build on `main`
- [ ] Open Discover once: ratings, "This weekend" and "Popular this week" should show. Watch Firebase → Usage.
- [ ] Book a session and go back to Discover: "Popular this week" should update by itself
- [ ] Spot-check `reviews/<listing>/entries` documents for the `ratingRemoved` field
- [ ] Once the functions are live and verified, remove the legacy fallback in `DiscoveryStore`

**Whole team**
- Every Xcode Run costs a full Discover load. Don't leave the Firestore console's Data tab open.
- Optional, recommended: use a separate dev Firebase project or the Firestore emulator for development.
- Mohamed tests F1: retest Discover after the deploy.

## 6. Notes
- **Course fit:** this is infrastructure for F1, not a new feature. The Final Feature List still
  says "no additional features", and that stays true. The marked work is the Swift app.
- **Without the deploy:** if the functions are never deployed, the app still works and keeps the
  in-app savings.
- **Known limit:** once stats are live, the app only adds sample sessions *later* than the latest
  one already listed. A future change to `ExplorerCatalog` that adds times on days already in the
  3-week window won't be written until those days roll in.
- **Undo:** `firebase functions:delete onTimeSlotWritten onReviewWritten rebuildListingStats`, then
  delete the `listingStats` collection. The app goes back to the old way by itself.
