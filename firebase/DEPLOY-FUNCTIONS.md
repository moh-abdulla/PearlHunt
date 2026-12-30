# Deploying the Cloud Functions (listing stats)

## Why

Discover used to read every session of every activity (~500 documents) and every review on
each launch, which used up the free daily quota of 50,000 Firestore reads. Three functions in
`functions/src/index.ts` now keep one small `listingStats/{listingId}` document per listing:
its rating, review count and its sessions for the next 3 weeks. Discover reads those instead,
about 30 reads per launch.

| Function | Runs when | Keeps up to date |
|---|---|---|
| `onTimeSlotWritten` | a session is added, removed, booked, cancelled, waitlisted or rescheduled | sessions, spots left |
| `onReviewWritten` | a review is written, edited, deleted or has its rating removed | rating, review count |
| `rebuildListingStats` | every night at 00:05 (Riyadh time) | everything (drops past sessions, adds new ones) |

Booking (F3) and Reviews (F7) don't change any code. The functions react to the documents
they already write. Until everything below is done, the app keeps working the old way: it
falls back automatically when `listingStats` is empty or can't be read.

## One-time setup (whoever owns the Firebase project)

1. **Blaze plan.** Firebase console → project **pearlhunt** → ⚙️ → Usage and billing → Details
   & settings → Modify plan → **Blaze**. Cloud Functions need it. At this app's size it stays
   inside the free monthly allowance (2M function calls, 50k reads/day), so the cost is about $0.
2. **Budget alert.** On the same page → Budgets & alerts → set **$5**. Google emails you at
   50%, 90% and 100%. (It's an alert, not a hard cap.)
3. **Install the tools** on your Mac:
   ```sh
   brew install node@20
   npm install -g firebase-tools
   firebase login
   ```
4. **Check the region.** Firebase console → Firestore Database: the location is shown at the
   top of the Data tab (for example `nam5` or `eur3`). Open `functions/src/index.ts` and set the
   `region` in `setGlobalOptions`: `nam5` → `us-central1`, `eur3` → `europe-west1`, other locations
   → the region with the same name (for example `me-central1`).

## Deploy

From the `firebase/` folder of the repo:

```sh
cd functions && npm install && cd ..
firebase deploy --only functions,firestore:indexes
```

The first deploy takes a few minutes and may ask to enable APIs (Cloud Functions, Cloud Build,
Artifact Registry, Eventarc, Cloud Scheduler). Answer **yes**. The index (`timeSlots`:
`activityId` + `startDate`) takes a few minutes to build. Until it's ready the session trigger
logs an index error, and the nightly run fixes the data.

## Publish the rule

`firestore.rules` now has a `listingStats` block (read for signed-in users, no writes from the
app). Publish it the same way as before (see `PUBLISH-RULES.md`), or from the terminal:

```sh
firebase deploy --only firestore:rules
```

## Fill the stats once (backfill)

Google Cloud console → **Cloud Scheduler** (project pearlhunt) → the job for
`rebuildListingStats` → **⋮ → Force run**. After about a minute, Firestore → Data should show a
`listingStats` collection with one document per listing. This costs ~600 reads once.

## Check it worked

- Open Discover in the app. Ratings and "This weekend" show as before.
- Book a session, then go back to Discover. "Popular this week" updates within a few seconds
  without pulling to refresh.
- Firebase console → Firestore → **Usage**: opening the app should add about 30–60 reads, not 550.
- Logs: `firebase functions:log`, or Firebase console → Functions → Logs.

## Undo

`firebase functions:delete onTimeSlotWritten onReviewWritten rebuildListingStats`, then delete the
`listingStats` collection. The app goes back to the old way by itself.
