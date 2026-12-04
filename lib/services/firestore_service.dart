import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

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
