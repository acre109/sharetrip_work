import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps database operations in one place. Business rules that affect money,
/// seat capacity, dispatch order, and ride status are enforced by SQL RPCs.
class ShareTripService {
  ShareTripService._();

  static final ShareTripService instance = ShareTripService._();

  SupabaseClient get _client => Supabase.instance.client;
  String get _userId => _client.auth.currentUser?.id ?? '';

  Future<Map<String, dynamic>?> getMyProfile() async {
    if (_userId.isEmpty) return null;
    final result = await _client.from('profiles').select().eq('id', _userId).maybeSingle();
    return result;
  }

  Future<Map<String, dynamic>> createRideRequest({
    required String pickupAddress,
    required double pickupLatitude,
    required double pickupLongitude,
    required String destinationAddress,
    required double destinationLatitude,
    required double destinationLongitude,
    required String vehicleType,
    required int passengerCount,
  }) async {
    final response = await _client.functions.invoke('create-ride-request', body: {
      'pickup_address': pickupAddress,
      'pickup_latitude': pickupLatitude,
      'pickup_longitude': pickupLongitude,
      'destination_address': destinationAddress,
      'destination_latitude': destinationLatitude,
      'destination_longitude': destinationLongitude,
      'vehicle_type': vehicleType,
      'passenger_count': passengerCount,
    });
    if (response.status < 200 || response.status >= 300) {
      throw Exception(response.data?.toString() ?? 'Unable to create ride request.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>?> getActiveStudentRequest() async {
    if (_userId.isEmpty) return null;
    return _client
        .from('ride_requests')
        .select('*, driver:profiles!ride_requests_assigned_driver_id_fkey(full_name, contact_number, vehicle_type, plate_number, last_latitude, last_longitude)')
        .eq('student_id', _userId)
        .inFilter('status', [
          'searching', 'pending', 'accepted', 'driver_en_route',
          'arrived', 'boarding_confirmed', 'in_progress'
        ])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  Future<List<Map<String, dynamic>>> getStudentRequests() async {
    return _client
        .from('ride_requests')
        .select('*, driver:profiles!ride_requests_assigned_driver_id_fkey(full_name, contact_number, vehicle_type, plate_number, last_latitude, last_longitude)')
        .eq('student_id', _userId)
        .order('created_at', ascending: false);
  }

  Stream<List<Map<String, dynamic>>> watchStudentRequests() {
    return _client
        .from('ride_requests')
        .stream(primaryKey: ['id'])
        .eq('student_id', _userId)
        .order('created_at', ascending: false);
  }

  Future<List<Map<String, dynamic>>> getDriverDispatches() async {
    return _client
        .from('driver_dispatches')
        .select('id, request_id, status, offered_at, expires_at, request:ride_requests!inner(*)')
        .eq('driver_id', _userId)
        .eq('status', 'offered')
        .order('offered_at', ascending: false);
  }

  Future<Map<String, dynamic>> getDispatchDetails(String dispatchId) async {
    return _client
        .from('driver_dispatches')
        .select('id, request_id, status, expires_at, request:ride_requests!inner(*, student:profiles!ride_requests_student_id_fkey(full_name, contact_number, course))')
        .eq('id', dispatchId)
        .single();
  }

  Stream<List<Map<String, dynamic>>> watchDriverDispatches() {
    return _client
        .from('driver_dispatches')
        .stream(primaryKey: ['id'])
        .eq('driver_id', _userId)
        .order('offered_at', ascending: false);
  }

  Future<Map<String, dynamic>> respondToDispatch({
    required String dispatchId,
    required bool accept,
  }) async {
    final result = await _client.rpc('respond_to_dispatch', params: {
      'p_dispatch_id': dispatchId,
      'p_accept': accept,
    });
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> advanceExpiredDispatch(String requestId) async {
    await _client.rpc('advance_expired_dispatch', params: {
      'p_request_id': requestId,
    });
  }

  Future<void> setDriverPresence({
    required bool online,
    double? latitude,
    double? longitude,
  }) async {
    await _client.rpc('set_driver_presence', params: {
      'p_is_online': online,
      'p_latitude': latitude,
      'p_longitude': longitude,
    });
  }

  Future<void> updateDriverLocation(double latitude, double longitude) async {
    await setDriverPresence(online: true, latitude: latitude, longitude: longitude);
  }

  Future<void> updateDriverVehicle({
    required String vehicleType,
    required int capacity,
    required String plateNumber,
    required String makeModel,
    required String vehicleColor,
  }) async {
    await _client.rpc('update_driver_vehicle', params: {
      'p_vehicle_type': vehicleType,
      'p_vehicle_capacity': capacity,
      'p_plate_number': plateNumber,
      'p_make_model': makeModel,
      'p_vehicle_color': vehicleColor,
    });
  }

  Future<List<Map<String, dynamic>>> getDriverRequests() async {
    return _client
        .from('ride_requests')
        .select('*, student:profiles!ride_requests_student_id_fkey(full_name, contact_number, course)')
        .eq('assigned_driver_id', _userId)
        .order('created_at', ascending: false);
  }

  Future<void> updateRideStatus(String requestId, String status) async {
    await _client.rpc('driver_update_ride_status', params: {
      'p_request_id': requestId,
      'p_new_status': status,
    });
  }

  Future<void> confirmBoarding(String requestId) async {
    await _client.rpc('student_confirm_boarding', params: {
      'p_request_id': requestId,
    });
  }

  Future<void> cancelDriverRequest(String requestId) async {
    await _client.rpc('driver_cancel_ride_request', params: {
      'p_request_id': requestId,
    });
  }

  Future<void> cancelStudentRequest(String requestId) async {
    await _client.rpc('cancel_ride_request', params: {
      'p_request_id': requestId,
    });
  }

  Future<void> submitRating({
    required String requestId,
    required int stars,
    String? comment,
  }) async {
    await _client.rpc('submit_ride_rating', params: {
      'p_request_id': requestId,
      'p_stars': stars,
      'p_comment': comment,
    });
  }

  Future<List<Map<String, dynamic>>> getTariffs() async {
    return _client.from('tariff_rules').select().order('vehicle_type');
  }

  Future<void> saveTariff({
    required String vehicleType,
    required double baseFare,
    required double includedKm,
    required double perKmRate,
    required double extraPassengerFee,
    required double fuelEfficiencyKmPerLiter,
    required double fuelPricePerLiter,
    required bool active,
  }) async {
    await _client.from('tariff_rules').upsert({
      'vehicle_type': vehicleType,
      'base_fare': baseFare,
      'included_km': includedKm,
      'per_km_rate': perKmRate,
      'extra_passenger_fee': extraPassengerFee,
      'fuel_efficiency_km_per_liter': fuelEfficiencyKmPerLiter,
      'fuel_price_per_liter': fuelPricePerLiter,
      'is_active': active,
      'updated_by': _userId,
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'vehicle_type');
  }

  Future<List<Map<String, dynamic>>> getDriversForAdmin() async {
    final result = await _client.rpc('admin_list_drivers');
    return List<Map<String, dynamic>>.from(result as List);
  }

  Future<void> setDriverVerified(String driverId, bool verified) async {
    await _client.rpc('admin_set_driver_verified', params: {
      'p_driver_id': driverId,
      'p_verified': verified,
    });
  }

  Future<List<Map<String, dynamic>>> getCourseAnalytics({DateTime? startDate, DateTime? endDate}) async {
    String? dateOnly(DateTime? value) => value == null ? null : '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    final result = await _client.rpc('get_course_analytics', params: {
      'p_start_date': dateOnly(startDate),
      'p_end_date': dateOnly(endDate),
    });
    return List<Map<String, dynamic>>.from(result as List);
  }
}
