import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/domain/models/user_model.dart';

final authStateProvider = StreamProvider<User?>((ref) async* {
  final authService = ref.watch(authServiceProvider);
  yield authService.currentUser;
  yield* authService.authStateChanges;
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authStateProvider).value;
});
