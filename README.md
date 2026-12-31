# PearlHunt

**PearlHunt: discover, book and record hobbies and experiences in Bahrain**

IT8108 Mobile Programming · Section 2 · Group 1 (S2-G1) · Brief 3: Hobbies & Life Experiences Platform

## GitHub repository

https://github.com/moh-abdulla/PearlHunt

## Group members

| Student ID | Name | Features |
|---|---|---|
| 202403960 | Jassim Thamer (Leader) | F1, F2 |
| 202405006 | Mohamed Abdulla | F3, F4 |
| 202402220 | Hadi Abbas | F5, F6 |
| 202305293 | Ali Khamis | F7, F8 |
| 202301252 | Ali Mohsin | F9, F10 |

## Libraries, packages and external code

**Swift packages** (added through Swift Package Manager, Xcode downloads them automatically):
- [Firebase iOS SDK](https://github.com/firebase/firebase-ios-sdk) 13.2.0: FirebaseAuth, FirebaseFirestore, FirebaseCore, FirebaseDatabase
- [Cloudinary iOS SDK](https://github.com/cloudinary/cloudinary_ios) 5.2.5: photo uploads

**Apple frameworks:** SwiftUI, Observation, MapKit, CoreLocation, PhotosUI, Vision, VisionKit, AVFoundation, UniformTypeIdentifiers, LinkPresentation, UIKit.

**Backend** (in the `firebase/` folder):
- Firestore security rules: `firebase/firestore.rules`
- Firestore index: `firebase/firestore.indexes.json`
- Optional Cloud Functions (Node.js 20, TypeScript): `firebase-admin`, `firebase-functions`. These are included in the repo but not deployed.

**External content:** the sample activity photos are free-licence images from Wikimedia Commons. Their credits are listed in [PhotoCredits.md](PhotoCredits.md).

## Setup steps

1. Use a Mac with an Xcode version that includes the iOS 27 SDK. The app needs iOS 27 or later.
2. Clone the repository:
   ```
   git clone https://github.com/moh-abdulla/PearlHunt.git
   ```
3. Open `PearlHunt/PearlHunt.xcodeproj` in Xcode.
4. Wait for Xcode to finish downloading the Swift packages. If it doesn't start by itself, use **File > Packages > Resolve Package Versions**.
5. Pick a simulator and press **Run** (Cmd + R).

The app is already connected to our Firebase project (`GoogleService-Info.plist` is included) and our Cloudinary account, so no extra configuration is needed to run it.

**Backend configuration** (already done on our Firebase project, only needed for a new project):
- Enable Email/Password sign-in in Firebase Authentication.
- Create a Cloud Firestore database.
- Publish the rules: copy `firebase/firestore.rules` into **Firestore > Rules** and click **Publish**.
- Create the composite index on `timeSlots` (`activityId` ascending, `startDate` ascending), or deploy `firebase/firestore.indexes.json`.
- Optional: the Cloud Functions in `firebase/functions` reduce database reads. They need the Blaze plan, and the steps are in `firebase/DEPLOY-FUNCTIONS.md`. They are **not deployed** on our project, which uses the free Spark plan, so the app uses its built-in fallback and works without them.

## Simulators used for testing

- iPhone 18 Pro (iOS 27)
- iPad (iOS 27)

## Test accounts

| Role | Email | Password |
|---|---|---|
| Explorer | sara.explorer.demo@pearlhunt.dev | PearlHunt2026 |
| Activity Provider | jassim.provider2@pearlhunt.dev | PearlHunt2026 |
| Community Host | host.demo@pearlhunt.dev | PearlHunt2026 |
| Admin | admin.demo@pearlhunt.dev | PearlHunt2026 |
