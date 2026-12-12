import 'dart:convert';
import 'package:find_my_cuak/core/storage/local_cache_service.dart';
import 'package:find_my_cuak/features/family_map/data/datasources/family_local_datasource.dart';
import 'package:find_my_cuak/features/family_map/domain/entities/family_entities.dart';
import 'package:find_my_cuak/features/geohazard/domain/entities/geohazard_assessment.dart';
import 'package:find_my_cuak/features/preparedness/data/datasources/places_local_datasource.dart';
import 'package:find_my_cuak/features/preparedness/domain/entities/important_place.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Entity fromJson factories handle malformed JSON field types without TypeError', () {
    final place = ImportantPlace.fromJson({
      'id': 42,
      'label': 123,
      'lat': null,
      'lng': 'invalid',
      'geohazard': {'lat': null, 'lng': 'bad', 'volcano_krb_level': 'two'},
    });
    expect(place.id, '42');
    expect(place.lat, 0.0);
    expect(place.lng, 0.0);

    final geo = GeohazardAssessment.fromCacheJson({
      'lat': 'bad',
      'lng': null,
      'provinsi': 999,
      'volcano_krb_level': 'high',
    });
    expect(geo.lat, 0.0);
    expect(geo.provinsi, '999');
    expect(geo.volcanoKrbLevel, isNull);

    final timeline = TimelineEntry.fromJson({
      'id': 1,
      'title': 2,
      'description': 3,
      'actor_name': 12345,
    });
    expect(timeline.actorName, '12345');

    final mutation = PendingOfflineMutation.fromJson({
      'client_event_id': 'evt-1',
      'kind': 'sos',
      'family_id': 'g1',
      'lat': 'not-a-number',
      'lng': null,
      'message': 77,
      'accuracy_m': 'bad',
      'battery_pct': 'bad',
    });
    expect(mutation.lat, isNull);
    expect(mutation.message, '77');
    expect(mutation.accuracyM, isNull);
    expect(mutation.batteryPct, isNull);
  });

  test('Local datasources skip corrupt array elements cleanly without crashing', () async {
    SharedPreferences.setMockInitialValues({
      'cuak_important_places': jsonEncode([
        'not-a-map',
        {'id': 'corrupt', 'label': 'Missing coords', 'lat': null, 'lng': 110.3},
        {
          'id': 'p-ok',
          'category': 'home',
          'label': 'Rumah Valid',
          'address': 'Sleman',
          'lat': -7.71,
          'lng': 110.35,
        },
      ]),
      'cuak_offline_queue': jsonEncode([
        42,
        {'client_event_id': '', 'kind': 'sos', 'family_id': 'g1'},
        {
          'client_event_id': 'evt-ok',
          'kind': 'sos',
          'family_id': 'g1',
          'lat': 'bad',
          'battery_pct': 'bad',
        },
      ]),
      'cuak_timeline_events': jsonEncode([
        'corrupt',
        {
          'id': 't-ok',
          'type': 'safeCheckIn',
          'title': 'Aman',
          'description': 'OK',
          'actor_name': 123,
        },
      ]),
    });

    final prefs = await SharedPreferences.getInstance();
    final cache = LocalCacheService(prefs);
    final placesDs = PlacesLocalDatasource(cache);
    final familyDs = FamilyLocalDatasource(cache);

    final places = placesDs.loadPlaces();
    expect(places.length, 1);
    expect(places.first.id, 'p-ok');

    final queue = familyDs.loadPendingQueue();
    expect(queue.length, 1);
    expect(queue.first.clientEventId, 'evt-ok');
    expect(queue.first.lat, isNull);
    expect(queue.first.batteryPct, isNull);

    final timeline = familyDs.loadTimeline();
    expect(timeline.length, 1);
    expect(timeline.first.actorName, '123');
  });
}
