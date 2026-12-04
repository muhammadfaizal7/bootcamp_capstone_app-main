import 'dart:async';

import 'package:capstone_app/services/auth_service.dart';
import 'package:capstone_app/services/firestore_service.dart';
import 'package:capstone_app/utils/ui_state.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/analysis_history.dart';

class HomeProvider extends ChangeNotifier {
  final FirestoreService _firestoreService;
  final AuthService _authService;

  late User? _user;

  User? get user => _user;

  HomeProvider(this._firestoreService, this._authService);

  UiState<List<AnalysisHistory>> _uiState = UiNoneState();

  UiState<List<AnalysisHistory>> get uiState => _uiState;

  Timer? _debounce;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  final Duration _debounceDuration = const Duration(milliseconds: 500);
  bool? _lastDeleteWasSynced;

  bool? get lastDeleteWasSynced => _lastDeleteWasSynced;

  final _analysisHistoryList = <AnalysisHistory>[];
  final _filteredAnalysisHistoryList = <AnalysisHistory>[];

  List<AnalysisHistory> get filteredAnalysisHistoryList =>
      _filteredAnalysisHistoryList;

  void initUserData() {
    _user = _authService.currentUser;
    _connectivitySubscription ??= Connectivity().onConnectivityChanged.listen((
      results,
    ) {
      final hasConnection = results.any(
        (result) =>
            result == ConnectivityResult.mobile ||
            result == ConnectivityResult.wifi ||
            result == ConnectivityResult.ethernet ||
            result == ConnectivityResult.vpn,
      );
      final userId = _authService.currentUser?.uid;
      if (hasConnection && userId != null) {
        unawaited(_syncAndRefresh(userId));
      }
    });
  }

  Future<void> _syncAndRefresh(String userId) async {
    try {
      await _firestoreService.syncPendingAnalysisHistory(userId);
      if (_authService.currentUser?.uid == userId) {
        await fetchAnalysisHistoryList();
      }
    } catch (error) {
      debugPrint('Automatic analysis sync failed: $error');
    }
  }

  Future<void> fetchAnalysisHistoryList() async {
    _uiState = UiLoadingState();
    notifyListeners();

    try {
      final analysisHistory = await _firestoreService.getAnalysisHistoryList(
        _authService.currentUser!.uid,
      );
      _analysisHistoryList.clear();
      _filteredAnalysisHistoryList.clear();
      if (analysisHistory.isEmpty) {
        _uiState = UiEmptyState(
          'Belum Ada Riwayat Analisis',
          'Untuk mulai melakukan pengecekan dengan menekan tombol +. Riwayat analisis yang disimpan akan muncul di sini',
        );
      } else {
        _analysisHistoryList.clear();
        _analysisHistoryList.addAll(analysisHistory);
        _filterAnalysisHistoryList('');

        _uiState = UiSuccessState(_filteredAnalysisHistoryList);
      }
    } catch (e) {
      _uiState = UiErrorState('Terjadi Kesalahan', e.toString());
    } finally {
      notifyListeners();
    }
  }

  void searchAnalysisHistory(String keyword) {
    if (_debounce?.isActive ?? false) {
      _debounce?.cancel();
    }

    _debounce = Timer(_debounceDuration, () {
      _filterAnalysisHistoryList(keyword);
    });
  }

  void _filterAnalysisHistoryList(String keyword) {
    _uiState = UiLoadingState<List<AnalysisHistory>>();
    notifyListeners();

    _filteredAnalysisHistoryList.clear();
    _filteredAnalysisHistoryList.addAll(
      _analysisHistoryList.where(
        (element) => element.name.toLowerCase().contains(keyword.toLowerCase()),
      ),
    );

    if (_filteredAnalysisHistoryList.isEmpty) {
      _uiState = UiEmptyState(
        'Nama Anak Tidak Ditemukan',
        'Pastikan ejaan nama anak yang Anda masukkan benar, atau coba dengan nama anak lainnya',
      );
      notifyListeners();
    } else {
      _uiState = UiSuccessState(_filteredAnalysisHistoryList);
      notifyListeners();
    }
  }

  Future<bool> deleteAnalysisHistory(String analysisHistoryId) async {
    final userId = _authService.currentUser?.uid;
    if (userId == null) return false;

    try {
      final result = await _firestoreService.deleteAnalysisHistory(
        userId,
        analysisHistoryId,
      );
      _lastDeleteWasSynced = result.isSynced;
      return true;
    } catch (error) {
      debugPrint('Unable to queue analysis deletion: $error');
      return false;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}
