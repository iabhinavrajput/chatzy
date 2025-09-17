# Chatzy - Flutter Chat Application

A feature-rich chat application built with Flutter and Firebase.

## Features

- Real-time messaging
- Group chats
- Voice and video calling
- Status updates
- Media sharing
- Contact synchronization
- Push notifications
- Biometric authentication
- Multi-language support

## Prerequisites

- Flutter SDK (3.0 or higher)
- Dart SDK
- Android Studio or Xcode
- Firebase account

## Getting Started

1. Clone the repository:
   ```
   git clone <repository-url>
   ```

2. Navigate to the project directory:
   ```
   cd chatzy
   ```

3. Install dependencies:
   ```
   flutter pub get
   ```

4. Set up Firebase:
   - Create a new Firebase project at https://console.firebase.google.com/
   - Add Android and iOS apps to your Firebase project
   - Download `google-services.json` and place it in `android/app/`
   - Download `GoogleService-Info.plist` and place it in `ios/Runner/`
   - Run `flutterfire configure` to generate `lib/firebase_options.dart`

5. Run the application:
   ```
   flutter run
   ```

## Firebase Configuration

This project uses several Firebase services:
- Firebase Authentication
- Cloud Firestore
- Firebase Storage
- Firebase Cloud Messaging
- Firebase Remote Config

Make sure all required Firebase services are enabled in your Firebase console.

## Project Structure

```
lib/
├── common/              # Shared utilities and constants
├── controllers/         # Business logic controllers
├── models/              # Data models
├── routes/              # Navigation routes
├── screens/             # UI screens
├── utils/               # Utility functions
└── widgets/             # Reusable widgets
```

## Troubleshooting

### Firebase Initialization Error
If you encounter "A Firebase App named "[DEFAULT]" already exists" error:
1. Ensure Firebase is only initialized once in `main.dart`
2. Check that `DefaultFirebaseOptions.currentPlatform` is used for configuration
3. Verify no duplicate initialization calls in background handlers

### Git Large File Issues
If you encounter file size limits when pushing to GitHub:
1. Make sure `.gitignore` properly excludes build artifacts
2. Run `flutter clean` before committing
3. Consider using Git LFS for large binary files

## Contributing

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Create a pull request

## License

This project is proprietary and not open source. All rights reserved.
