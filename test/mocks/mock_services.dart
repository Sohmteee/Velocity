import 'package:mocktail/mocktail.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:velocity/core/services/git_service.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/core/services/gemini_service.dart';
import 'package:velocity/core/services/openai_service.dart';
import 'package:velocity/core/services/notification_service.dart';
import 'package:velocity/core/services/firestore_service.dart';
import 'package:velocity/core/services/http_firestore_service.dart';
import 'package:velocity/core/services/watcher_service.dart';
import 'package:velocity/core/services/ip_location_service.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/feedback/data/services/feedback_service.dart';

// Core service mocks
class MockGitService extends Mock implements GitService {}

class MockGitHubApiService extends Mock implements GitHubApiService {}

class MockGitHubAuthService extends Mock implements GitHubAuthService {}

class MockGeminiService extends Mock implements GeminiService {}

class MockOpenAIService extends Mock implements OpenAIService {}

class MockNotificationService extends Mock implements NotificationService {}

class MockFirestoreService extends Mock implements FirestoreService {}

class MockHttpFirestoreService extends Mock implements HttpFirestoreService {}

class MockWatcherService extends Mock implements WatcherService {}

class MockIpLocationService extends Mock implements IpLocationService {}

// External dependency mocks
class MockHttpClient extends Mock implements http.Client {}

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

// Feature service mocks
class MockAuthService extends Mock implements AuthService {}

class MockFeedbackService extends Mock implements FeedbackService {}

// Fake classes for mocktail registerFallbackValue
class FakeUri extends Fake implements Uri {}

class FakeHttpRequest extends Fake implements http.Request {}
