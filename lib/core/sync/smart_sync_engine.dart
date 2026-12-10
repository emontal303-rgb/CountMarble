import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/local_db.dart';

class SyncStatusState {
  final bool isOnline;
  final int pendingCount;
  final bool isSyncing;
  final DateTime? lastSyncedAt;

  const SyncStatusState({
    this.isOnline = true,
    this.pendingCount = 0,
    this.isSyncing = false,
    this.lastSyncedAt,
  });

  SyncStatusState copyWith({
    bool? isOnline,
    int? pendingCount,
    bool? isSyncing,
    DateTime? lastSyncedAt,
  }) =>
      SyncStatusState(
        isOnline: isOnline ?? this.isOnline,
        pendingCount: pendingCount ?? this.pendingCount,
        isSyncing: isSyncing ?? this.isSyncing,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      );
}

class SmartSyncEngine extends StateNotifier<SyncStatusState> {
  StreamSubscription? _connSub;
  RealtimeChannel? _realtimeChannel;

  SmartSyncEngine() : super(const SyncStatusState()) {
    _startConnectivityWatch();
  }

  void _startConnectivityWatch() {
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      state = state.copyWith(isOnline: online);
      if (online) flushQueue();
    });
  }

  /// Enqueue any offline mutation in strict chronological order
  Future<void> enqueue({
    required String localUuid,
    required String entityType,
    required String operation,
    required Map<String, dynamic> payload,
  }) async {
    final db = await LocalDb.instance;
    if (db != null) {
      await db.insert(
        'sync_queue',
        {
          'local_uuid': localUuid,
          'entity_type': entityType,
          'operation': operation,
          'payload_json': jsonEncode(payload),
          'status': 'pending',
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _refreshPendingCount();
    }
    if (state.isOnline) await flushQueue();
  }

  /// Flush queued offline operations to Supabase atomically (Idempotent)
  Future<void> flushQueue() async {
    if (state.isSyncing) return;
    final db = await LocalDb.instance;
    if (db == null) return;

    state = state.copyWith(isSyncing: true);
    try {
      final rows = await db.query('sync_queue', where: "status = 'pending'", orderBy: 'id ASC');
      final client = Supabase.instance.client;

      for (final row in rows) {
        final entityType = row['entity_type'] as String;
        final payload = jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
        try {
          if (entityType == 'invoice') {
            await client.rpc('rpc_commit_invoice_with_ledger', params: payload);
          } else {
            await client.from(entityType).upsert(payload);
          }
          await db.update('sync_queue', {'status': 'synced'}, where: 'id = ?', whereArgs: [row['id']]);
        } catch (_) {
          await db.rawUpdate('UPDATE sync_queue SET retry_count = retry_count + 1 WHERE id = ?', [row['id']]);
        }
      }
      state = state.copyWith(lastSyncedAt: DateTime.now());
    } finally {
      await _refreshPendingCount();
      state = state.copyWith(isSyncing: false);
    }
  }

  /// Subscribe to Supabase Realtime so all 10 linked devices see invoices instantaneously
  void subscribeTenantRealtime(String tenantId, void Function() onRemoteChange) {
    final client = Supabase.instance.client;
    _realtimeChannel?.unsubscribe();
    _realtimeChannel = client
        .channel('tenant_sync_$tenantId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'invoices',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'tenant_id', value: tenantId),
          callback: (_) => onRemoteChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'account_ledger',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'tenant_id', value: tenantId),
          callback: (_) => onRemoteChange(),
        )
        .subscribe();
  }

  Future<void> _refreshPendingCount() async {
    final db = await LocalDb.instance;
    if (db == null) return;
    final res = await db.rawQuery("SELECT COUNT(*) as c FROM sync_queue WHERE status = 'pending'");
    final count = (res.first['c'] as num?)?.toInt() ?? 0;
    state = state.copyWith(pendingCount: count);
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _realtimeChannel?.unsubscribe();
    super.dispose();
  }
}

final syncEngineProvider = StateNotifierProvider<SmartSyncEngine, SyncStatusState>((ref) => SmartSyncEngine());
