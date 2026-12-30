# Publishing the Firestore security rules

The Firestore rules that are live right now end with a catch-all rule:

```
match /{document=**} { allow read, write: if request.auth != null; }
```

With that rule, anyone who is signed in, including someone who just created an account with
the app or the public Firebase key in this repo, can read, change or delete **any** document.
They can also set `role: "admin"` on their own profile. `firestore.rules` replaces it with rules
for every collection the app uses.

## Steps (whoever has access to the Firebase project)

1. **Back up the current rules.** Firebase console → project **pearlhunt** → Firestore Database → **Rules**.
   Copy everything in the editor into a text file. Every published version also stays in the
   rules history (the clock icon), so you can roll back.
2. **Paste the new rules.** Select everything in the editor, delete it, and paste the whole of
   `firebase/firestore.rules`. Don't paste it inside the old rules: it replaces them completely.
3. **Check for errors.** The editor underlines any mistake in red. Fix or report it before publishing.
4. **Try a few cases in the Rules Playground** (the "Rules Playground" button above the editor).
   Pick "Authenticated" and paste a real user's uid from Authentication → Users:
   - `get` on `/databases/(default)/documents/listings/catalog_sunset-kayak-tour` as an explorer → **allowed**
   - `update` on `/databases/(default)/documents/users/<that uid>` with `role` changed to `admin` → **denied**
   - `delete` on `/databases/(default)/documents/listings/catalog_sunset-kayak-tour` as an explorer → **denied**
5. Click **Publish**. The rules take effect within about a minute.
6. **Everyone tests their own feature** with their usual accounts (the demo accounts are listed below).
   If something now fails with "Missing or insufficient permissions", send the screen and
   the action to Jassim. The fix is a small rule change, not putting the catch-all back.

| Feature | Owner | What to try |
|---|---|---|
| F1 Discovery, F2 Listings & Calendar | Jassim | browse, save, report a listing; create/edit/archive a listing, add sessions, check someone in |
| F3 Booking, F4 Hobby Log | Mohamed | book, pay, cancel, waitlist, reschedule; add an entry, earn a badge |
| F5 Auth & Settings, F6 Messaging | Hadi | sign up as each role, edit profile, provider application; direct/group/provider chats, report a message |
| F7 Reviews, F8 Social | Ali Khamis | write/edit a review, provider reply, report, admin decision; friend request, post, like, comment |
| F9 Admin, F10 Community Events | Ali Mohsin | admin screens; event chat join |

## What changes for the app

- Nobody can make themselves an admin or approve their own provider account. New admins are
  made by an existing admin, or by editing `role` in the Firebase console.
- New providers start as "pending", and an admin has to approve them before they can create listings.
- Providers can only change their own listings, sessions and attendees. Explorers can only book for themselves.
- Chats, friendships, saved activities and notifications are only readable by the people in them.
- Anything not covered is admin-only. That includes the old F15 `waitlist` collection.

Known limits are listed at the bottom of `firestore.rules`. For example, "Friends only" posts are
hidden by the app but are not blocked by the rules.

## Demo accounts (password `PearlHunt2026`)

`sara.explorer.demo`, `layla.explorer.demo`, `yousif.explorer.demo`, `noor.explorer.demo`,
`jassim.provider2` (approved provider), `mariam.provider.pending`, `khalid.provider.rejected`,
`host.demo`, `admin.demo`, `reviewadmin` — all `@pearlhunt.dev`.
