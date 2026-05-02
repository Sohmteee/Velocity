import 'package:flutter_dotenv/flutter_dotenv.dart';

class GitHubConfig {
  static String get clientId => dotenv.env['GITHUB_CLIENT_ID'] ?? '';
  static String get clientSecret => dotenv.env['GITHUB_CLIENT_SECRET'] ?? '';
  static String get redirectUri => dotenv.env['GITHUB_REDIRECT_URI'] ?? '';
  static const String scope = 'repo read:user read:org';
}
