# Rebel Hairstyle (TrimPro) - Phases 1-4

Do NOT put lib/firebase_options.dart in this zip: it is yours and already on GitHub.

## Update steps
1. Upload the folders lib, test, .github and the file firestore.rules to your GitHub repo (same names, replace).
2. Firebase Console -> Firestore -> Rules -> paste firestore.rules -> Publish. (IMPORTANT)
3. GitHub -> Actions -> Build APK -> download the APK from Artifacts.

## Super Admin
Firebase Console -> Authentication -> Add user (your email) -> copy UID ->
Firestore -> collection platform_admins -> document id = UID -> field name = "Admin".
