import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:expense_tracker/core/network/api_client.dart';
import 'package:expense_tracker/core/network/api_endpoints.dart';
import 'package:expense_tracker/features/categories/providers/category_provider.dart';
import 'package:expense_tracker/features/travel/models/travel_model.dart';

/// Selected year for the Travel Expense widget and insights screen.
final selectedTravelYearProvider = StateProvider<int>((ref) {
  final wibNow = DateTime.now().toUtc().add(const Duration(hours: 7));
  return wibNow.year;
});

/// Fetches travel analytics (this year YTD, monthly breakdown, yearly history) for [year].
final travelAnalyticsProvider =
    FutureProvider.family<TravelAnalyticsModel, int>((ref, year) async {
  final response = await ApiClient.instance.get(
    ApiEndpoints.travelAnalytics,
    queryParameters: {'year': year.toString()},
  );
  return TravelAnalyticsModel.fromJson(response.data as Map<String, dynamic>);
});

/// Manages live Travel Mode state (GET /api/travel/mode & PATCH /api/travel/mode).
class TravelModeNotifier extends StateNotifier<AsyncValue<TravelModeModel>> {
  final Ref _ref;
  bool _isUpdating = false;

  TravelModeNotifier(this._ref) : super(const AsyncValue.loading()) {
    load();
  }

  bool get isUpdating => _isUpdating;

  Future<void> load() async {
    try {
      final response = await ApiClient.instance.get(ApiEndpoints.travelMode);
      final model = TravelModeModel.fromJson(response.data as Map<String, dynamic>);
      if (mounted) {
        state = AsyncValue.data(model);
      }
    } catch (e, st) {
      if (mounted) {
        state = AsyncValue.error(e, st);
      }
    }
  }

  /// Toggles Travel Mode on/off and optionally sets a trip label.
  /// Returns null on success or an error message on failure.
  Future<String?> setTravelMode({required bool enabled, String? tripName}) async {
    if (_isUpdating) return null;
    _isUpdating = true;

    final previous = state.valueOrNull;
    // Optimistic update for snappy UI feedback
    if (previous != null) {
      state = AsyncValue.data(
        previous.copyWith(
          enabled: enabled,
          tripName: enabled ? (tripName ?? previous.tripName) : null,
          clearTripName: !enabled || (tripName != null && tripName.trim().isEmpty),
        ),
      );
    }

    try {
      final payload = <String, dynamic>{'enabled': enabled};
      if (tripName != null) {
        payload['tripName'] = tripName.trim().isEmpty ? null : tripName.trim();
      }

      final response = await ApiClient.instance.patch(
        ApiEndpoints.travelMode,
        data: payload,
      );
      final updated = TravelModeModel.fromJson(response.data as Map<String, dynamic>);
      if (mounted) {
        state = AsyncValue.data(updated);
      }

      // Keep analytics & category list in sync
      _ref.invalidate(travelAnalyticsProvider);
      _ref.invalidate(categoriesProvider);
      return null;
    } catch (e) {
      // Revert optimistic state on failure
      if (mounted && previous != null) {
        state = AsyncValue.data(previous);
      }
      return extractApiError(e);
    } finally {
      _isUpdating = false;
    }
  }
}

final travelModeProvider =
    StateNotifierProvider<TravelModeNotifier, AsyncValue<TravelModeModel>>(
  (ref) => TravelModeNotifier(ref),
);
