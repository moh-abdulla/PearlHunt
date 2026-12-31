PearlHunt
=========

APP NAME
--------
PearlHunt: discover, book and record hobbies and experiences in Bahrain
(IT8108 Mobile Programming, Section 2, Group 1 (S2-G1), Brief 3: Hobbies & Life Experiences Platform)


GITHUB REPOSITORY
-----------------
https://github.com/moh-abdulla/PearlHunt


GROUP MEMBERS
-------------
202403960  Jassim Thamer (Leader)  F1, F2
202405006  Mohamed Abdulla         F3, F4
202402220  Hadi Abbas              F5, F6
202305293  Ali Khamis              F7, F8
202301252  Ali Mohsin              F9, F10


LIBRARIES, PACKAGES AND EXTERNAL CODE
-------------------------------------
Swift packages (added through Swift Package Manager, Xcode downloads them automatically):
- Firebase iOS SDK 13.2.0 (FirebaseAuth, FirebaseFirestore, FirebaseCore, FirebaseDatabase)
  https://github.com/firebase/firebase-ios-sdk
- Cloudinary iOS SDK 5.2.5 (photo uploads)
  https://github.com/cloudinary/cloudinary_ios

Apple frameworks: SwiftUI, Observation, MapKit, CoreLocation, PhotosUI, Vision, VisionKit,
AVFoundation, AuthenticationServices, CryptoKit, UniformTypeIdentifiers.

Backend (in the firebase/ folder):
- Firestore security rules: firebase/firestore.rules
- Firestore index: firebase/firestore.indexes.json
- Optional Cloud Functions (Node.js 20, TypeScript): firebase-admin, firebase-functions

External content:
- Sample activity photos are free-licence images from Wikimedia Commons.
  Their credits are listed in PhotoCredits.md.


SETUP STEPS
-----------
1. Use a Mac with Xcode 26 or later.
2. Clone the repository:
     git clone https://github.com/moh-abdulla/PearlHunt.git
3. Open PearlHunt/PearlHunt.xcodeproj in Xcode.
4. Wait for Xcode to finish downloading the Swift packages (File > Packages > Resolve Package
   Versions if it doesn't start by itself).
5. Pick a simulator and press Run (Cmd + R).

The app is already connected to our Firebase project (GoogleService-Info.plist is included) and
our Cloudinary account, so no extra configuration is needed to run it.

Backend configuration (already done on our Firebase project, only needed for a new project):
- Enable Email/Password sign-in in Firebase Authentication.
- Create a Cloud Firestore database.
- Publish the rules: copy firebase/firestore.rules into Firestore > Rules and click Publish.
- Create the composite index on timeSlots (activityId ascending, startDate ascending),
  or deploy firebase/firestore.indexes.json.
- Optional: the Cloud Functions in firebase/functions reduce database reads. They need the
  Blaze plan. Steps are in firebase/DEPLOY-FUNCTIONS.md. The app works without them.


SIMULATORS USED FOR TESTING
---------------------------
- iPhone 17 Pro
- iPad (the layout also supports iPad)


TEST ACCOUNTS
-------------
Role                Email                         Password
Explorer
Activity Provider
Community Host
Admin
