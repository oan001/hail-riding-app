import '../../../core/domain/place.dart';

abstract interface class PlaceRepository {
  Future<List<Place>> search(String query);
  Future<Place> currentLocation();
}

class SearchPlaces {
  const SearchPlaces(this._repository);

  final PlaceRepository _repository;

  Future<List<Place>> call(String query) => _repository.search(query.trim());
}

class GetCurrentLocation {
  const GetCurrentLocation(this._repository);

  final PlaceRepository _repository;

  Future<Place> call() => _repository.currentLocation();
}
