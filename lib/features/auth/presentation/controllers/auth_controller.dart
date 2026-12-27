import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spendra/core/database/isar_provider.dart';
import 'package:spendra/core/providers/providers.dart';
import 'package:spendra/core/utils/result.dart';
import 'package:spendra/features/auth/domain/entities/app_user.dart';

class AppAuthState {
  const AppAuthState({
    this.user,
    this.isLoading = false,
    this.errorMessage,
    this.isSyncing = false,
  });

  final AppUser? user;
  final bool isLoading;
  final String? errorMessage;
  final bool isSyncing;

  bool get isAuthenticated => user != null;

  AppAuthState copyWith({
    AppUser? user,
    bool? isLoading,
    String? errorMessage,
    bool? isSyncing,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AppAuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isSyncing: isSyncing ?? this.isSyncing,
    );
  }
}

class AuthController extends Notifier<AppAuthState> {
  @override
  AppAuthState build() {
    final authRepo = ref.watch(authRepositoryProvider);
    ref.listen(authStateStreamProvider, (previous, next) {
      if (!next.hasValue || !ref.mounted) return;

      final user = next.requireValue;
      state = state.copyWith(user: user, clearUser: user == null);
      if (user != null) {
        unawaited(syncData());
      }
    });

    final connectivitySubscription = Connectivity().onConnectivityChanged
        .listen((results) {
          if (!ref.mounted) return;
          final isOnline = results.any((r) => r != ConnectivityResult.none);
          if (isOnline && state.isAuthenticated) {
            debugPrint('Network restored: triggering automatic cloud sync...');
            unawaited(syncData());
          }
        });
    ref.onDispose(() => unawaited(connectivitySubscription.cancel()));

    return AppAuthState(user: authRepo.currentUser);
  }

  Future<bool> signIn({required String email, required String password}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: password);
    if (!ref.mounted) return false;

    return result.when(
      success: (user) {
        state = state.copyWith(user: user, isLoading: false);
        unawaited(syncData());
        return true;
      },
      failure: (f) {
        state = state.copyWith(isLoading: false, errorMessage: f.message);
        return false;
      },
    );
  }

  Future<bool> signUp({
    required String email,
    required String password,
    String? name,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await ref
        .read(authRepositoryProvider)
        .signUp(email: email, password: password, name: name);
    if (!ref.mounted) return false;

    return result.when(
      success: (user) {
        state = state.copyWith(user: user, isLoading: false);
        unawaited(syncData());
        return true;
      },
      failure: (f) {
        state = state.copyWith(isLoading: false, errorMessage: f.message);
        return false;
      },
    );
  }

  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await ref.read(authRepositoryProvider).signInWithGoogle();
    if (!ref.mounted) return false;

    return result.when(
      success: (ok) {
        state = state.copyWith(isLoading: false);
        return ok;
      },
      failure: (f) {
        state = state.copyWith(isLoading: false, errorMessage: f.message);
        return false;
      },
    );
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    await ref.read(authRepositoryProvider).signOut();
    if (!ref.mounted) return;

    state = const AppAuthState();
  }

  Future<bool> resetPassword(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await ref.read(authRepositoryProvider).resetPassword(email);
    if (!ref.mounted) return false;

    return result.when(
      success: (_) {
        state = state.copyWith(isLoading: false);
        return true;
      },
      failure: (f) {
        state = state.copyWith(isLoading: false, errorMessage: f.message);
        return false;
      },
    );
  }

  Future<void> syncData() async {
    if (state.isSyncing) return;
    state = state.copyWith(isSyncing: true);
    try {
      final syncService = ref.read(supabaseSyncServiceProvider);
      final isar = ref.read(isarProvider);

      await syncService.pushAllLocalData(isar);
      await syncService.pullAllCloudData(isar);
    } on Exception catch (error, stackTrace) {
      debugPrint('Cloud sync failed: $error\n$stackTrace');
    } finally {
      if (ref.mounted) {
        state = state.copyWith(isSyncing: false);
      }
    }
  }

  Future<bool> updateProfileName(String name) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await ref
        .read(authRepositoryProvider)
        .updateProfile(name: name);
    if (!ref.mounted) return false;

    return result.when(
      success: (user) {
        state = state.copyWith(user: user, isLoading: false);
        return true;
      },
      failure: (f) {
        state = state.copyWith(isLoading: false, errorMessage: f.message);
        return false;
      },
    );
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}
