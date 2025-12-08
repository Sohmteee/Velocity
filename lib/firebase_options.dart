import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

/// Firebase configuration options for HTTP-based Firestore.
/// No longer depends on firebase_core package.
class FirebaseConfig {
  final String projectId;
  final String apiKey;

  const FirebaseConfig({required this.projectId, required this.apiKey});
}

/// Default [FirebaseConfig] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseConfig get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        return linux;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseConfig macos = FirebaseConfig(
    apiKey: 'AIzaSyCpohrJ7gDkZeVZJiSPYfCSJnaaPeLe9no',
    projectId: 'velocity-56d59',
  );

  static const FirebaseConfig windows = FirebaseConfig(
    apiKey: 'AIzaSyDTAYKJ6P5TzsOKc6tOTKzc1JwCEVdeIZc',
    projectId: 'velocity-56d59',
  );

  // Linux uses the same web API key as Windows
  static const FirebaseConfig linux = FirebaseConfig(
    apiKey: 'AIzaSyDTAYKJ6P5TzsOKc6tOTKzc1JwCEVdeIZc',
    projectId: 'velocity-56d59',
  );
}
