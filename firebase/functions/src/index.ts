/**
 * PearlHunt Cloud Functions: keep `listingStats/{listingId}` up to date.
 *
 * Discover (F1) used to read every session of every activity (~500 documents) and every
 * review, on every launch. Instead it now reads one small stats document per listing:
 *
 *   listingStats/{listingId} = {
 *     rating, reviewCount,                       // from reviews/{listingId}/entries (F7)
 *     sessions: [{ id, start, end, capacity, booked, waitlist }],   // next 21 days (F2 / F3)
 *     sessionsUpdatedAt, ratingUpdatedAt
 *   }
 *
 * Only these functions write it (the security rules make it read-only for the app), so
 * booking counts and ratings can't be faked by a modified app. Booking (F3) and Reviews (F7)
 * need no changes: the functions react to the documents they already write.
 */
import { initializeApp } from "firebase-admin/app";
import {
  AggregateField,
  FieldValue,
  getFirestore,
  QueryDocumentSnapshot,
  Timestamp,
} from "firebase-admin/firestore";
import { logger, setGlobalOptions } from "firebase-functions/v2";
import { onDocumentWritten } from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";

initializeApp();
const db = getFirestore();

// Must match the Firestore database's location (Firebase console → Firestore → the location
// shown at the top). "nam5" (United States) uses us-central1; "eur3" (Europe) uses europe-west1.
setGlobalOptions({ region: "us-central1", maxInstances: 5 });

/** How far ahead sessions are summarised. Matches `DiscoveryService.sessionWindow` in the app. */
const SESSION_WINDOW_DAYS = 21;
const DAY_MS = 24 * 60 * 60 * 1000;

const LISTINGS = "listings";
const TIME_SLOTS = "timeSlots";
const REVIEWS = "reviews";
const STATS = "listingStats";

interface SessionSummary {
  id: string;
  start: Timestamp;
  end: Timestamp;
  capacity: number;
  booked: number;
  waitlist: number;
}

function windowEnd(now: Timestamp): Timestamp {
  return Timestamp.fromMillis(now.toMillis() + SESSION_WINDOW_DAYS * DAY_MS);
}

function asNumber(value: unknown): number {
  return typeof value === "number" && Number.isFinite(value) ? value : 0;
}

function toSummary(doc: QueryDocumentSnapshot): SessionSummary | null {
  const data = doc.data();
  if (!(data.startDate instanceof Timestamp)) return null;
  return {
    id: doc.id,
    start: data.startDate,
    end: data.endDate instanceof Timestamp ? data.endDate : data.startDate,
    capacity: asNumber(data.capacity),
    booked: asNumber(data.bookedCount),
    waitlist: asNumber(data.waitlistCount),
  };
}

/** Live rating, counted the same way as the Reviews screen: no deleted reviews, no removed ratings. */
async function computeRating(listingId: string): Promise<{ rating: number; reviewCount: number }> {
  const snapshot = await db
    .collection(REVIEWS).doc(listingId).collection("entries")
    .where("isDeleted", "==", false)
    .where("ratingRemoved", "==", false)
    .aggregate({ count: AggregateField.count(), average: AggregateField.average("rating") })
    .get();
  const { count, average } = snapshot.data();
  return { rating: count > 0 ? average ?? 0 : 0, reviewCount: count };
}

/**
 * Rebuilds one listing's session summary. Runs in a transaction so two bookings landing at the
 * same moment can't leave an older summary written last.
 */
async function refreshSessions(listingId: string): Promise<void> {
  const statsRef = db.collection(STATS).doc(listingId);
  await db.runTransaction(async (transaction) => {
    const now = Timestamp.now();
    const query = db.collection(TIME_SLOTS)
      .where("activityId", "==", listingId)
      .where("startDate", ">", now)
      .where("startDate", "<", windowEnd(now))
      .orderBy("startDate");
    const slots = await transaction.get(query);
    await transaction.get(statsRef);   // makes concurrent refreshes of this listing retry instead of overwrite
    const sessions = slots.docs.map(toSummary).filter((s): s is SessionSummary => s !== null);
    transaction.set(statsRef, { sessions, sessionsUpdatedAt: FieldValue.serverTimestamp() }, { merge: true });
  });
}

// MARK: Triggers

/** A session was added, removed, booked, cancelled, waitlisted or rescheduled (F2 / F3). */
export const onTimeSlotWritten = onDocumentWritten(`${TIME_SLOTS}/{slotId}`, async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();

  // Only the fields shown in the summary matter; skip other edits.
  const fields = ["activityId", "startDate", "endDate", "capacity", "bookedCount", "waitlistCount"];
  const same = (a: unknown, b: unknown) =>
    a instanceof Timestamp && b instanceof Timestamp ? a.isEqual(b) : a === b;
  if (before && after && fields.every((f) => same(before[f], after[f]))) return;

  const listingIds = new Set<string>();
  for (const data of [before, after]) {
    if (typeof data?.activityId === "string" && data.activityId.length > 0) listingIds.add(data.activityId);
  }
  await Promise.all([...listingIds].map(refreshSessions));
});

/** A review was written, edited, deleted, or had its rating removed by an admin (F7). */
export const onReviewWritten = onDocumentWritten(`${REVIEWS}/{listingId}/entries/{authorId}`, async (event) => {
  const listingId = event.params.listingId;
  const { rating, reviewCount } = await computeRating(listingId);
  await db.collection(STATS).doc(listingId).set(
    { rating, reviewCount, ratingUpdatedAt: FieldValue.serverTimestamp() },
    { merge: true },
  );
});

// MARK: Nightly rebuild

/**
 * Every night: drop sessions that have passed, add the ones that moved into the 21-day window,
 * and recompute every rating. Also the backfill: run it once by hand after the first deploy
 * (Google Cloud console → Cloud Scheduler → "Run now").
 * Costs about one read per listing plus one per upcoming session (~600 reads a night).
 */
export const rebuildListingStats = onSchedule(
  { schedule: "every day 00:05", timeZone: "Asia/Riyadh", timeoutSeconds: 300 },
  async () => {
    const now = Timestamp.now();
    const [listings, slots] = await Promise.all([
      db.collection(LISTINGS).select().get(),   // ids only
      db.collection(TIME_SLOTS)
        .where("startDate", ">", now)
        .where("startDate", "<", windowEnd(now))
        .orderBy("startDate")
        .get(),
    ]);

    const sessionsByListing = new Map<string, SessionSummary[]>();
    for (const doc of slots.docs) {
      const listingId = doc.get("activityId");
      const summary = toSummary(doc);
      if (typeof listingId !== "string" || !summary) continue;
      const list = sessionsByListing.get(listingId) ?? [];
      list.push(summary);
      sessionsByListing.set(listingId, list);
    }

    const writer = db.bulkWriter();
    let failed = 0;
    // A few listings at a time, so the aggregation queries don't all fire at once.
    const ids = listings.docs.map((doc) => doc.id);
    for (let start = 0; start < ids.length; start += 10) {
      await Promise.all(ids.slice(start, start + 10).map(async (listingId) => {
        try {
          const { rating, reviewCount } = await computeRating(listingId);
          void writer.set(db.collection(STATS).doc(listingId), {
            sessions: sessionsByListing.get(listingId) ?? [],
            rating,
            reviewCount,
            sessionsUpdatedAt: FieldValue.serverTimestamp(),
            ratingUpdatedAt: FieldValue.serverTimestamp(),
          }, { merge: true });
        } catch (error) {
          failed += 1;
          logger.error("Couldn't rebuild stats", { listingId, error });
        }
      }));
    }
    await writer.close();
    logger.info("Rebuilt listing stats", { listings: ids.length, sessions: slots.size, failed });
  },
);
