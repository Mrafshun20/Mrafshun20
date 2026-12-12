# ZLT Tool (Android + Windows, Flutter)

Setup:
    flutter create . --platforms=android,windows
    flutter pub get
    flutter run -d windows     # or an Android device
    flutter build apk / flutter build windows

Android: add <uses-permission android:name="android.permission.INTERNET"/> if missing
(release builds) and android:usesCleartextTraffic="true" is NOT needed (modem is https).

IMPORTANT: lib/modem_client.dart `defaultProfile` has TODO placeholder endpoints.
Capture the real ones from the modem panel (F12 -> Network -> export HAR),
then fill paths/bodies/status keys. Nothing else in the app needs to change.
