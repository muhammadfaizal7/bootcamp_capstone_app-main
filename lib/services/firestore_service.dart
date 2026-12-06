import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/child_profile.dart';
import '../models/analysis_history.dart';
import '../utils/connection_utils.dart';
import 'offline_analysis_store.dart';

class AnalysisSyncResult {
  final bool isSynced;

  const AnalysisSyncResult({required this.isSynced});
}

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final OfflineAnalysisStore _offlineStore;

  FirestoreService(this._offlineStore);

  CollectionReference<Map<String, dynamic>> _historyCollection(String userId) {
    return _db.collection('users').doc(userId).collection('analysisHistory');
  }

  CollectionReference<Map<String, dynamic>> _childCollection(String userId) {
    return _db.collection('users').doc(userId).collection('children');
  }

  Future<ChildProfile> createChildProfile({
    required String userId,
    required String name,
    required String gender,
  }) async {
    final profile = ChildProfile(
      id: _offlineStore.newRecordId(),
      name: name.trim(),
      gender: gender,
      createdAt: DateTime.now(),
      isSynced: false,
    );
    final data = profile.toJson();
    await _offlineStore.saveChildProfile(
      userId: userId,
      profileId: profile.id,
      data: data,
      syncState: 'pending_upsert',
    );

    try {
      if (await checkInternetConnection()) {
        await _childCollection(userId).doc(profile.id).set(data);
        await _offlineStore.markChildProfileSynced(userId, profile.id);
        return ChildProfile.fromJson(data, profile.id);
      }
    } catch (error) {
      debugPrint(
        'Saving child profile ${profile.id} to Firestore failed: $error',
      );
    }

    return profile;
  }

  Future<List<ChildProfile>> getChildProfiles(String userId) async {
    var isConnected = false;
    try {
      isConnected = await checkInternetConnection();
    } catch (error) {
      debugPrint('Connectivity check failed: $error');
    }

    Object? remoteError;
    if (isConnected) {
      try {
        await syncPendingChildProfiles(userId);
        final snapshot = await _childCollection(userId).get();
        final pending = await _offlineStore.getPendingChildProfiles(userId);
        final pendingIds = pending.map((record) => record.id).toSet();
        for (final document in snapshot.docs) {
          if (pendingIds.contains(document.id)) continue;
          await _offlineStore.saveChildProfile(
            userId: userId,
            profileId: document.id,
            data: document.data(),
            syncState: 'synced',
          );
        }
      } catch (error) {
        remoteError = error;
        debugPrint('Loading child profiles from Firestore failed: $error');
      }
    }

    final localProfiles = await _offlineStore.getUserChildProfiles(userId);
    if (localProfiles.isEmpty && !isConnected) {
      throw StateError(
        'Perangkat sedang offline dan belum ada profil anak tersimpan.',
      );
    }
    if (localProfiles.isEmpty && remoteError != null) {
      if (remoteError is FirebaseException &&
          remoteError.code == 'permission-denied') {
        throw StateError(
          'Firestore menolak akses ke profil anak. Pastikan aturan '
          'firestore.rules sudah dipublikasikan dan pengguna yang masuk '
          'memiliki UID yang sesuai.',
        );
      }
      throw StateError(
        'Profil anak tidak dapat dimuat. Periksa koneksi internet. '
        'Detail: $remoteError',
      );
    }

    final profiles =
        localProfiles
            .map(
              (record) => ChildProfile.fromJson(
                record.data,
                record.id,
                isSynced: record.syncState == 'synced',
              ),
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return profiles;
  }

  Future<List<AnalysisHistory>> getChildMeasurements(
    String userId,
    String childId,
  ) async {
    final histories = await getAnalysisHistoryList(userId);
    final childHistories =
        histories.where((history) => history.childId == childId).toList()
          ..sort((a, b) => a.ageInMonth.compareTo(b.ageInMonth));
    return childHistories;
  }

  Future<AnalysisSyncResult> saveAnalysisHistory(
    String userId,
    AnalysisHistory analysisHistory,
  ) async {
    final collection = _historyCollection(userId);
    final document = analysisHistory.id == null
        ? collection.doc()
        : collection.doc(analysisHistory.id);
    final data = analysisHistory.toJson();

    await _offlineStore.save(
      userId: userId,
      recordId: document.id,
      data: data,
      syncState: 'pending_upsert',
    );

    return _syncWrite(userId, document, data);
  }

  Future<List<AnalysisHistory>> getAnalysisHistoryList(String userId) async {
    var isConnected = false;
    try {
      isConnected = await checkInternetConnection();
    } catch (error) {
      debugPrint('Connectivity check failed: $error');
    }

    Object? remoteError;
    if (isConnected) {
      try {
        await syncPendingAnalysisHistory(userId);
        final snapshot = await _historyCollection(
          userId,
        ).orderBy('date', descending: true).get();
        final pending = await _offlineStore.getPendingRecords(userId);
        final pendingIds = pending.map((record) => record.id).toSet();

        for (final document in snapshot.docs) {
          if (pendingIds.contains(document.id)) continue;
          await _offlineStore.save(
            userId: userId,
            recordId: document.id,
            data: document.data(),
            syncState: 'synced',
          );
        }
      } catch (error) {
        remoteError = error;
        debugPrint('Loading analysis history from Firestore failed: $error');
      }
    }

    final localRecords = await _offlineStore.getUserRecords(userId);
    if (localRecords.isEmpty && !isConnected) {
      throw StateError(
        'Perangkat sedang offline dan belum ada riwayat yang tersimpan di '
        'perangkat ini.',
      );
    }
    if (localRecords.isEmpty && remoteError != null) {
      throw StateError(
        'Riwayat tidak dapat dimuat. Periksa koneksi internet. '
        'Detail: $remoteError',
      );
    }

    final histories =
        localRecords
            .map(
              (record) => AnalysisHistory.fromJson(
                record.data,
                record.id,
                isSynced: record.syncState == 'synced',
              ),
            )
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    return histories;
  }

  Future<void> syncPendingAnalysisHistory(String userId) async {
    if (!await checkInternetConnection()) return;

    await syncPendingChildProfiles(userId);
    final pending = await _offlineStore.getPendingRecords(userId);
    for (final record in pending) {
      final document = _historyCollection(userId).doc(record.id);
      try {
        if (record.syncState == 'pending_delete') {
          await document.delete();
          await _offlineStore.remove(userId, record.id);
        } else if (record.syncState == 'pending_upsert') {
          await document.set(record.data);
          await _offlineStore.markSynced(userId, record.id);
        } else {
          throw StateError('Unknown local sync state: ${record.syncState}');
        }
      } catch (error) {
        debugPrint('Sync failed for analysis ${record.id}: $error');
      }
    }
  }

  Future<void> syncPendingChildProfiles(String userId) async {
    final pending = await _offlineStore.getPendingChildProfiles(userId);
    for (final record in pending) {
      try {
        if (record.syncState != 'pending_upsert') {
          throw StateError(
            'Unknown child profile sync state: ${record.syncState}',
          );
        }
        await _childCollection(userId).doc(record.id).set(record.data);
        await _offlineStore.markChildProfileSynced(userId, record.id);
      } catch (error) {
        debugPrint('Sync failed for child profile ${record.id}: $error');
      }
    }
  }

  Future<AnalysisSyncResult> _syncWrite(
    String userId,
    DocumentReference<Map<String, dynamic>> document,
    Map<String, dynamic> data,
  ) async {
    try {
      if (!await checkInternetConnection()) {
        return const AnalysisSyncResult(isSynced: false);
      }
      await document.set(data);
      await _offlineStore.markSynced(userId, document.id);
      return const AnalysisSyncResult(isSynced: true);
    } catch (error) {
      debugPrint('Saving analysis ${document.id} to Firestore failed: $error');
      return const AnalysisSyncResult(isSynced: false);
    }
  }

  Future<AnalysisSyncResult> deleteAnalysisHistory(
    String userId,
    String docId,
  ) async {
    await _offlineStore.markDeletePending(userId, docId);
    try {
      if (!await checkInternetConnection()) {
        return const AnalysisSyncResult(isSynced: false);
      }
      await _historyCollection(userId).doc(docId).delete();
      await _offlineStore.remove(userId, docId);
      return const AnalysisSyncResult(isSynced: true);
    } catch (error) {
      debugPrint('Deleting analysis $docId from Firestore failed: $error');
      return const AnalysisSyncResult(isSynced: false);
    }
  }

  Future<AnalysisSyncResult> updateAnalysisHistory(
    String userId,
    AnalysisHistory analysisHistory,
  ) async {
    final id = analysisHistory.id;
    if (id == null || id.isEmpty) {
      throw ArgumentError('An analysis ID is required for an update.');
    }

    final document = _historyCollection(userId).doc(id);
    final data = analysisHistory.toJson();
    await _offlineStore.save(
      userId: userId,
      recordId: id,
      data: data,
      syncState: 'pending_upsert',
    );
    return _syncWrite(userId, document, data);
  }
}
