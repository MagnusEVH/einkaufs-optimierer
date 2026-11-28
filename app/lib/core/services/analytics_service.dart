// app/lib/core/services/analytics_service.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/analytics_event.dart';
import 'supabase_service.dart';
import 'telemetry.dart';

class AnalyticsService {
  static const _uuid = Uuid();
  static String? _currentSessionId;
  static DateTime? _sessionStartTime;

  /// Initializes a new session when the app launches or returns to foreground
  static void startSession({String entryScreen = 'shopping_list'}) {
    _currentSessionId = _uuid.v4();
    _sessionStartTime = DateTime.now();

    trackEvent(
      'app_session_started',
      category: 'app_lifecycle',
      properties: {
        'entry_screen': entryScreen,
        'platform': defaultTargetPlatform.name,
      },
    );

    debugPrint('[Analytics] Session started: $_currentSessionId (Entry: $entryScreen)');
  }

  /// Ends current session and logs duration
  static Future<void> endSession() async {
    if (_currentSessionId == null || _sessionStartTime == null) return;

    final durationSeconds = DateTime.now().difference(_sessionStartTime!).inSeconds;

    await trackEvent(
      'app_session_ended',
      category: 'app_lifecycle',
      properties: {
        'duration_seconds': durationSeconds,
      },
    );

    if (SupabaseService.legacyBackend && SupabaseService.client != null) {
      try {
        await SupabaseService.client!.from('user_sessions').insert({
          'id': _currentSessionId,
          'user_id': SupabaseService.currentUserId,
          'started_at': _sessionStartTime!.toIso8601String(),
          'ended_at': DateTime.now().toIso8601String(),
          'duration_seconds': durationSeconds,
          'platform': defaultTargetPlatform.name,
        });
      } catch (e) {
        debugPrint('[Analytics] Error saving session to Supabase: $e');
      }
    }

    _currentSessionId = null;
    _sessionStartTime = null;
  }

  /// General event tracking method
  static Future<void> trackEvent(
    String eventName, {
    required String category,
    Map<String, dynamic> properties = const {},
  }) async {
    final event = AnalyticsEvent(
      id: _uuid.v4(),
      userId: SupabaseService.currentUserId,
      sessionId: _currentSessionId,
      eventName: eventName,
      category: category,
      properties: properties,
      createdAt: DateTime.now(),
    );


    debugPrint('[Analytics Track] [$category] $eventName: $properties');

    if (SupabaseService.legacyBackend && SupabaseService.client != null) {
      try {
        await SupabaseService.client!.from('analytics_events').insert(event.toJson());
      } catch (e) {
        debugPrint('[Analytics] Supabase event insert error: $e');
      }
    }
  }

  // ==========================================================================
  // Screen Views & Clicks Tracking
  // ==========================================================================

  static void trackScreenView(String screenName) {
    trackEvent(
      'screen_viewed',
      category: 'navigation',
      properties: {'screen_name': screenName},
    );
  }

  static void trackButtonClick(String buttonName, {String? screen, Map<String, dynamic> extra = const {}}) {
    trackEvent(
      'button_clicked',
      category: 'interaction',
      properties: {
        'button_name': buttonName,
        if (screen != null) 'screen_name': screen,
        ...extra,
      },
    );
  }

  // ==========================================================================
  // Domain-Specific Business Event Helpers
  // ==========================================================================

  static void trackOnboardingStep(int stepIndex, {bool skipped = false}) {
    trackEvent(
      skipped ? 'onboarding_skipped' : 'onboarding_step_viewed',
      category: 'onboarding',
      properties: {
        'step_index': stepIndex,
        'skipped': skipped,
      },
    );
  }

  static void trackShoppingListCreated(int itemCount) {
    trackEvent(
      'shopping_list_created',
      category: 'shopping_list',
      properties: {'initial_items_count': itemCount},
    );
  }

  static void trackShoppingListItemAdded(String productName, {String? category}) {
    // Dashboard: ohne Artikelnamen
    Telemetry.track('item_added', props: {if (category != null) 'category': category});
    Telemetry.first('first_item_added');
    trackEvent(
      'shopping_list_item_added',
      category: 'shopping_list',
      properties: {
        'product_name': productName,
        if (category != null) 'category': category,
      },
    );
  }

  static void trackShoppingListItemCompleted(String productName, {required bool isChecked}) {
    trackEvent(
      isChecked ? 'shopping_list_item_checked' : 'shopping_list_item_unchecked',
      category: 'shopping_list',
      properties: {'product_name': productName},
    );
  }

  static void trackShoppingRouteStarted({required int stopCount, required double totalDistanceKm}) {
    Telemetry.track('plan_shown', props: {'stops': stopCount});
    trackEvent(
      'shopping_route_started',
      category: 'routing',
      properties: {
        'stop_count': stopCount,
        'distance_km': totalDistanceKm,
      },
    );
  }

  static void trackShoppingRouteCompleted({
    required int stopCount,
    required int totalSavingsCents,
    required int itemsPurchasedCount,
    required int itemsSkippedCount,
  }) {
    Telemetry.track('trip_completed_legacy', props: {
      'stops': stopCount,
      'bought': itemsPurchasedCount,
      'skipped': itemsSkippedCount,
    });
    trackEvent(
      'shopping_route_completed',
      category: 'routing',
      properties: {
        'stop_count': stopCount,
        'total_savings_cents': totalSavingsCents,
        'items_purchased': itemsPurchasedCount,
        'items_skipped': itemsSkippedCount,
      },
    );
  }

  static void trackCouponSyncSuccess({required String chain, required int importedCount}) {
    trackEvent(
      'coupon_sync_success',
      category: 'wallet',
      properties: {
        'chain': chain,
        'imported_coupons': importedCount,
      },
    );
  }

  static Future<void> reportAppError({
    required String category,
    required String title,
    required String description,
    Map<String, dynamic> metadata = const {},
  }) async {
    final report = {
      'id': _uuid.v4(),
      'user_id': SupabaseService.currentUserId,
      'category': category,
      'title': title,
      'description': description,
      'metadata': metadata,
      'status': 'open',
      'created_at': DateTime.now().toIso8601String(),
    };

    trackEvent(
      'error_reported_by_user',
      category: 'feedback',
      properties: {'report_category': category, 'title': title},
    );

    if (SupabaseService.legacyBackend && SupabaseService.client != null) {
      try {
        await SupabaseService.client!.from('app_error_reports').insert(report);
      } catch (e) {
        debugPrint('[Analytics] Error submitting report: $e');
      }
    }
  }

}
