import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/services/github_api_service.dart';
import 'package:velocity/core/services/github_auth_service.dart';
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

  /// Organizations the authenticated user belongs to.
  final List<GitHubOrg> orgs;

  /// Owner filter: null = all, 'personal' = user-owned, or an org login.
  final String? selectedOwner;

  /// The authenticated user's GitHub login (used to identify personal repos).
  final String? userLogin;

  ConnectToGithubState({
    this.isLoading = false,
    this.isCheckingAuth = true, // Default to true to show loading initially
    this.loadingText = '',
    this.repos = const [],
    this.filteredRepos = const [],
    this.selectedRepo,
    this.error,
    this.searchQuery = '',
    this.orgs = const [],
    this.selectedOwner,
    this.userLogin,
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
    List<GitHubOrg>? orgs,
    String? selectedOwner,
    bool clearSelectedOwner = false,
    String? userLogin,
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
      orgs: orgs ?? this.orgs,
      selectedOwner:
          clearSelectedOwner ? null : (selectedOwner ?? this.selectedOwner),
      userLogin: userLogin ?? this.userLogin,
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
      orgs: orgs,
      selectedOwner: selectedOwner,
      userLogin: userLogin,
    );
  }
}

class ConnectToGithubNotifier extends Notifier<ConnectToGithubState> {
  @override
  ConnectToGithubState build() {
    return ConnectToGithubState();
  }

  /// Applies both the search query and the owner filter to produce
  /// [filteredRepos].
  void _applyFilters() {
    final query = state.searchQuery.toLowerCase();
    final owner = state.selectedOwner;
    final userLogin = state.userLogin;

    final filtered = state.repos.where((repo) {
      // Owner filter
      if (owner == 'personal') {
        if (userLogin != null && repo.ownerLogin != userLogin) return false;
      } else if (owner != null) {
        if (repo.ownerLogin != owner) return false;
      }

      // Search filter
      if (query.isNotEmpty) {
        return repo.name.toLowerCase().contains(query) ||
            repo.fullName.toLowerCase().contains(query);
      }

      return true;
    }).toList();

    state = state.copyWith(filteredRepos: filtered);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    _applyFilters();
  }

  void setOwnerFilter(String? owner) {
    state = state.copyWith(
      selectedOwner: owner,
      clearSelectedOwner: owner == null,
    );
    _applyFilters();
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

      // Fetch repos, orgs, and user profile in parallel.
      final results = await Future.wait([
        apiService.getRepositories(perPage: 100),
        apiService.getOrganizations(),
        apiService.getUserProfile(),
      ]);

      final repos = results[0] as List<GitHubRepo>;
      final orgs = results[1] as List<GitHubOrg>;
      final profile = results[2] as Map<String, dynamic>?;
      final userLogin = profile?['login'] as String?;

      state = state.copyWith(
        isLoading: false,
        isCheckingAuth: false,
        loadingText: '',
        repos: repos,
        filteredRepos: repos,
        orgs: orgs,
        userLogin: userLogin,
      );

      // Re-apply filters (search + owner).
      _applyFilters();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isCheckingAuth: false,
        loadingText: '',
        repos: [], // Clear repos on error
        error: 'Failed to load repositories: $e',
      );
    }
  }

  /// Connect via GitHub Device Flow. The UI passes `acquireToken` so the
  /// dialog can be hosted in the right BuildContext.
  Future<void> connect({Future<String?> Function()? acquireToken}) async {
    state = state
        .copyWith(isLoading: true, loadingText: 'Signing in to GitHub...')
        .clearError();
    try {
      // Use AuthService to ensure full sign-in (Firebase + Firestore)
      final authService = ref.read(authServiceProvider);
      await authService.signInWithGithub(acquireToken: acquireToken);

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

    final gitHubAuth = ref.read(gitHubAuthServiceProvider);
    final isAuthenticated = await gitHubAuth.isAuthenticated();

    if (isAuthenticated) {
      await loadRepos();
    } else {
      state = state.copyWith(
        isCheckingAuth: false,
        repos: [], // Clear repos if not authenticated
      );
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

      // 4. Configure git to handle large transfers better (helps with RPC errors)
      try {
        await gitService.runGitCommand([
          'config',
          'http.postBuffer',
          '524288000',
        ], projectPath);
      } catch (_) {}

      // 5. Fetch from remote to check for existing commits
      // Retry fetch up to 3 times on network failures
      state = state.copyWith(loadingText: 'Fetching from remote...');
      bool fetchSucceeded = false;
      for (int attempt = 1; attempt <= 3; attempt++) {
        try {
          await Future.any([
            gitService.runGitCommand(['fetch', 'origin'], projectPath),
            Future.delayed(const Duration(seconds: 30)).then((_) {
              throw TimeoutException('Fetch timed out after 30 seconds');
            }),
          ]);
          fetchSucceeded = true;
          break;
        } catch (e) {
          debugPrint('LinkProject: Fetch attempt $attempt failed: $e');
          if (attempt < 3) {
            await Future.delayed(const Duration(seconds: 2));
          }
        }
      }

      final defaultBranch = selectedRepo.defaultBranch;

      // Ensure we're on the correct branch
      try {
        await gitService.runGitCommand([
          'branch',
          '-M',
          defaultBranch,
        ], projectPath);
      } catch (_) {
        // Branch might already exist, ignore error
      }

      // Check if remote branch exists (only reliable if fetch succeeded)
      bool remoteBranchExists = false;
      if (fetchSucceeded) {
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
      }

      // Helper to run git with timeout
      Future<void> runWithTimeout(List<String> args) async {
        await Future.any([
          gitService.runGitCommand(args, projectPath),
          Future.delayed(const Duration(seconds: 30)).then((_) {
            throw TimeoutException('Git command timed out');
          }),
        ]);
      }

      bool syncSucceeded = false;

      // Try pull if remote has commits
      if (remoteBranchExists) {
        state = state.copyWith(loadingText: 'Pulling remote changes...');
        try {
          await runWithTimeout([
            'pull',
            'origin',
            defaultBranch,
            '--allow-unrelated-histories',
            '--no-rebase',
          ]);
        } catch (e) {
          debugPrint('LinkProject: Pull failed: $e');
        }
      }

      // Try push
      state = state.copyWith(loadingText: 'Pushing to remote...');
      try {
        await runWithTimeout(['push', '-u', 'origin', defaultBranch]);
        syncSucceeded = true;
      } catch (e) {
        debugPrint('LinkProject: Push failed: $e');

        // Try pull then push with timeout
        state = state.copyWith(loadingText: 'Syncing with remote...');
        try {
          await runWithTimeout([
            'pull',
            'origin',
            defaultBranch,
            '--allow-unrelated-histories',
            '--no-rebase',
          ]);
          await runWithTimeout(['push', '-u', 'origin', defaultBranch]);
          syncSucceeded = true;
        } catch (syncError) {
          debugPrint('LinkProject: Sync failed: $syncError');
          // Don't force push - just complete linking. User can sync later.
        }
      }

      // Always complete - set upstream if possible, even if push failed
      if (!syncSucceeded) {
        try {
          await gitService.runGitCommand([
            'branch',
            '--set-upstream-to=origin/$defaultBranch',
            defaultBranch,
          ], projectPath);
        } catch (_) {}
        debugPrint(
          'LinkProject: Remote configured but sync failed. User may need to sync manually.',
        );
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
