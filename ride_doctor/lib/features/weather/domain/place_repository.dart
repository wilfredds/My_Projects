import 'package:ride_doctor/features/weather/domain/place.dart';

/// The town the rider chose for the weather. Location data: kept only with
/// the location consent (docs/PRIVACY.md).
abstract interface class PlaceRepository {
  Stream<Place?> watchPlace();
  Future<void> savePlace(Place place);

  /// Removes the town and the forecast fetched for it.
  Future<void> clearPlace();
}
