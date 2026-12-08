import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:stream_transform/stream_transform.dart';

import '../../../../core/domain/place.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/place_repository.dart';

final class PlaceQueryChanged extends Equatable {
  const PlaceQueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

enum PlaceSearchStatus { loading, success, failure }

class PlaceSearchState extends Equatable {
  const PlaceSearchState({
    this.status = PlaceSearchStatus.loading,
    this.query = '',
    this.results = const [],
    this.error,
  });

  final PlaceSearchStatus status;
  final String query;
  final List<Place> results;
  final AppException? error;

  @override
  List<Object?> get props => [status, query, results, error];
}

EventTransformer<E> debounceRestartable<E>(Duration duration) =>
    (events, mapper) => events.debounce(duration).switchMap(mapper);

class PlaceSearchBloc extends Bloc<PlaceQueryChanged, PlaceSearchState> {
  PlaceSearchBloc(
    this._searchPlaces, {
    Duration debounce = const Duration(milliseconds: 250),
  }) : super(const PlaceSearchState()) {
    on<PlaceQueryChanged>(_onQueryChanged, transformer: debounceRestartable(debounce));
  }

  final SearchPlaces _searchPlaces;

  Future<void> _onQueryChanged(
    PlaceQueryChanged event,
    Emitter<PlaceSearchState> emit,
  ) async {
    emit(PlaceSearchState(query: event.query, results: state.results));
    try {
      final results = await _searchPlaces(event.query);
      emit(PlaceSearchState(
        status: PlaceSearchStatus.success,
        query: event.query,
        results: results,
      ));
    } on AppException catch (e) {
      emit(PlaceSearchState(
        status: PlaceSearchStatus.failure,
        query: event.query,
        error: e,
      ));
    }
  }
}
