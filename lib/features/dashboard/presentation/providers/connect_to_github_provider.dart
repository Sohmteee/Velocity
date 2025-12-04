import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/dashboard/domain/models/github_repo.dart';

class ConnectToGithubState {
  final bool isLoading;
  final bool isCheckingAuth; // New flag
  final String loadingText;
  final List<GitHubRepo> repos;
  final List<GitHubRepo> filteredRepos;
  final GitHubRepo? selectedRepo;
  final String? error;
  final String searchQuery;

  ConnectToGithubState({
    this.isLoading = false,
    this.isCheckingAuth = true, // Default to true to show loading initially
    this.loadingText = '',
    this.repos = const [],
    this.filteredRepos = const [],
    this.selectedRepo,
    this.error,
    this.searchQuery = '',
  });

  ConnectToGithubState copyWith({
    bool? isLoading,
    bool? isCheckingAuth,
    String? loadingText,
    List<GitHubRepo>? repos,
    List<GitHubRepo>? filteredRepos,
    GitHubRepo? selectedRepo,
    String? error,
    String? searchQuery,
  }) {
    return ConnectToGithubState(
      isLoading: isLoading ?? this.isLoading,
      isCheckingAuth: isCheckingAuth ?? this.isCheckingAuth,
      loadingText: loadingText ?? this.loadingText,
      repos: repos ?? this.repos,
      filteredRepos: filteredRepos ?? this.filteredRepos,
      selectedRepo: selectedRepo ?? this.selectedRepo,
      error: error ?? this.error,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }

  // Helper to clear error
  ConnectToGithubState clearError() {
    return ConnectToGithubState(
      isLoading: isLoading,
      isCheckingAuth: isCheckingAuth,
      loadingText: loadingText,
      repos: repos,
      filteredRepos: filteredRepos,
      selectedRepo: selectedRepo,
      error: null,
      searchQuery: searchQuery,
    );
  }
}

class ConnectToGithubNotifier extends Notifier<ConnectToGithubState> {
  @override
  ConnectToGithubState build() {
    return ConnectToGithubState();
  }

  void setSearchQuery(String query) {
    final filtered = state.repos.where((repo) {
      return repo.name.toLowerCase().contains(query.toLowerCase());
    }).toList();
    state = state.copyWith(searchQuery: query, filteredRepos: filtered);
  }

  void selectRepo(GitHubRepo? repo) {
    state = state.copyWith(selectedRepo: repo);
  }

  void setError(String error) {
    state = state.copyWith(
      error: error,
      isLoading: false,
      isCheckingAuth: false,
      loadingText: '',
    );
  }

  void setLoading(bool loading, {String text = ''}) {
    state = state.copyWith(isLoading: loading, loadingText: text);
  }

  Future<void> loadRepos() async {
    state = state
        .copyWith(isLoading: true, loadingText: 'Loading repositories...')
        .clearError();
    try {
      final apiService = ref.read(gitHubApiServiceProvider);
      final repos = await apiService.getRepositories(perPage: 100);
      state = state.copyWith(
        isLoading: false,
        isCheckingAuth: false,
        loadingText: '',
        repos: repos,
        filteredRepos: repos,
      );
      // Re-apply filter if query exists
      if (state.searchQuery.isNotEmpty) {
        setSearchQuery(state.searchQuery);
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isCheckingAuth: false,
        loadingText: '',
        error: 'Failed to load repositories: $e',
      );
    }
  }

  Future<void> connect() async {
    state = state
        .copyWith(isLoading: true, loadingText: 'Connecting to GitHub...')
        .clearError();
    try {
      // Use AuthService to ensure full sign-in (Firebase + Firestore)
      final authService = ref.read(authServiceProvider);
      await authService.signInWithGithub();

      // After successful sign-in, load repos
      await loadRepos();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        loadingText: '',
        error: 'Error connecting to GitHub: $e',
      );
    }
  }

  Future<void> checkAuthAndLoad() async {
    // Ensure we start with checking state
    state = state.copyWith(isCheckingAuth: true);

    final authService = ref.read(authServiceProvider);
    // Check if user is already signed in (Firebase)
    // We can also check existing token if we want to be double sure,
    // but authService.currentUser should be populated if persisted,
    // OR we might need to wait for authStateChanges.
    // However, AuthService constructor calls _checkAuthStatus which checks token.
    // So we can just check if currentUser is not null OR wait a bit?
    // Better: let's check the underlying token existence via AuthService's method if exposed,
    // or just trust the process.
    // Actually, AuthService exposes `currentUser`. But it might be null initially before async check finishes.
    // Let's use the same logic as AuthService: check token existence.
    // But AuthService is the source of truth now.

    // Let's assume AuthService initializes quickly or we can listen to it.
    // For now, let's just try to load repos. If it fails due to no token, we show connect.
    // But we want to avoid showing connect if we HAVE a token but just haven't fetched repos yet.

    // Let's check if we have a token first (using the underlying service or just try loading)
    // If we try loading and it returns 401, then we show connect.
    // But loadRepos checks getAccessToken internally.

    // So, let's just call loadRepos. If it returns empty list, it might mean no repos OR no auth.
    // We need to know if we are authenticated.

    // Let's check auth status via AuthService (we might need to expose isAuthenticated there or check currentUser)
    // AuthService doesn't expose isAuthenticated directly, but it has currentUser.
    // Let's add a small delay or check token directly via the underlying service for speed?
    // No, let's stick to AuthService.

    // Actually, we can just try to load repos. If we have a token, it works.
    // If we don't, loadRepos returns empty.
    // But we need to distinguish "empty repos" from "not logged in".

    // Let's check token existence first.
    // We need access to GitHubAuthService for that, or expose it in AuthService.
    // AuthService has it private.
    // Let's just use the provider directly here since we are in the presentation layer
    // and we want to know if we should show "Connect".

    // Wait, `connect_to_github_provider.dart` imports `github_auth_service.dart`.
    // So we can use `gitHubAuthServiceProvider` to check `isAuthenticated`.

    final gitHubAuth = ref.read(gitHubAuthServiceProvider);
    final isAuthenticated = await gitHubAuth.isAuthenticated();

    if (isAuthenticated) {
      await loadRepos();
    } else {
      state = state.copyWith(isCheckingAuth: false);
    }
  }

  Future<void> linkProjectToRepo(String projectPath) async {
    if (state.selectedRepo == null) return;

    state = state
        .copyWith(isLoading: true, loadingText: 'Linking project...')
        .clearError();

    try {
      final gitService = ref.read(gitServiceProvider);
      final selectedRepo = state.selectedRepo!;

      // 1. Initialize Git
      state = state.copyWith(loadingText: 'Initializing Git...');
      await gitService.init(projectPath);

      // 2. Add or Update Remote
      state = state.copyWith(loadingText: 'Configuring remote...');
      final existingRemote = await gitService.getRemote(projectPath);
      if (existingRemote != null) {
        await gitService.runGitCommand([
          'remote',
          'set-url',
          'origin',
          selectedRepo.cloneUrl,
        ], projectPath);
      } else {
        await gitService.addRemote(projectPath, selectedRepo.cloneUrl);
      }

      // 3. Commit local changes to avoid "untracked files overwritten" error
      state = state.copyWith(loadingText: 'Committing local changes...');
      try {
        await gitService.add(projectPath);
        // Check if there are changes to commit
        final status = await gitService.runGitCommand([
          'status',
          '--porcelain',
        ], projectPath);
        if (status.trim().isNotEmpty) {
          await gitService.commit(projectPath, 'Initial commit before linking');
        }
      } catch (e) {
        // Ignore commit errors (e.g. if nothing to commit) but log it
        // debugPrint('LinkProject: Failed to commit local changes: $e');
      }

      // 4. Fetch from remote to check for existing commits
      state = state.copyWith(loadingText: 'Fetching from remote...');
      await gitService.runGitCommand(['fetch', 'origin'], projectPath);

      final defaultBranch = selectedRepo.defaultBranch;

      // Check if remote branch exists
      bool remoteBranchExists = false;
      try {
        await gitService.runGitCommand([
          'rev-parse',
          '--verify',
          'origin/$defaultBranch',
        ], projectPath);
        remoteBranchExists = true;
      } catch (_) {
        remoteBranchExists = false;
      }

      if (remoteBranchExists) {
        // Remote is not empty, pull with unrelated histories
        state = state.copyWith(loadingText: 'Pulling remote changes...');
        await gitService.runGitCommand([
          'pull',
          'origin',
          defaultBranch,
          '--allow-unrelated-histories',
        ], projectPath);
      } else {
        // Remote is empty, set branch name and push
        state = state.copyWith(loadingText: 'Pushing to remote...');
        await gitService.runGitCommand([
          'branch',
          '-M',
          defaultBranch,
        ], projectPath);
        await gitService.runGitCommand([
          'push',
          '-u',
          'origin',
          defaultBranch,
        ], projectPath);
      }

      state = state.copyWith(isLoading: false, loadingText: '');
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        loadingText: '',
        error: 'Failed to link project: $e',
      );
      rethrow; // Rethrow to let UI handle navigation or show specific error
    }
  }
}

final connectToGithubProvider =
    NotifierProvider<ConnectToGithubNotifier, ConnectToGithubState>(() {
      return ConnectToGithubNotifier();
    });
