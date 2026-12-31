App name
PearlHunt

GitHub link (public repository)
https://github.com/moh-abdulla/PearlHunt

Group members (S2-G1)
Jassim Thamer (Leader) - 202403960
Mohamed Abdulla - 202405006
Hadi Abbas - 202402220
Ali Khamis - 202305293
Ali Mohsin - 202301252

Libraries, packages and external code
- Firebase iOS SDK 13.2.0 (Swift Package Manager): FirebaseAuth, FirebaseFirestore, FirebaseCore, FirebaseDatabase
- Cloudinary iOS SDK 5.2.5 (Swift Package Manager): photo uploads
- Apple frameworks: SwiftUI, Observation, MapKit, CoreLocation, PhotosUI, Vision, VisionKit, AVFoundation, UniformTypeIdentifiers, LinkPresentation, UIKit
- Sample activity photos: free-licence images from Wikimedia Commons (credits in PhotoCredits.md)

Steps to set up the project
1. Use a Mac with Xcode that includes the iOS 27 SDK (the app needs iOS 27 or later).
2. Unzip the project (or clone https://github.com/moh-abdulla/PearlHunt.git).
3. Open PearlHunt/PearlHunt.xcodeproj in Xcode.
4. Wait for the Swift packages to download (if needed: File > Packages > Resolve Package Versions).
5. Pick a simulator and press Run (Cmd + R).
The app is already connected to our Firebase project (GoogleService-Info.plist is included) and our Cloudinary account, so no extra configuration is needed.
Backend (already set up on our Firebase project; only needed for a new project): enable Email/Password sign-in in Firebase Authentication, create a Cloud Firestore database, publish firebase/firestore.rules, and create the timeSlots index (activityId ascending, startDate ascending) or deploy firebase/firestore.indexes.json.

Simulators used for testing
- iPhone 18 Pro (iOS 27)
- iPad (A16) (iOS 27)

Test accounts and login credentials (you can also log in with the part before the @ as the username)
Explorer: sara.explorer.demo@pearlhunt.dev / PearlHunt2026
Activity Provider: jassim.provider2@pearlhunt.dev / PearlHunt2026
Community Host: host.demo@pearlhunt.dev / PearlHunt2026
Admin: admin.demo@pearlhunt.dev / PearlHunt2026
