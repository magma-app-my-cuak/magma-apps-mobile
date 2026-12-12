import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_provider.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../domain/entities/hazard_entities.dart';

enum HazardSourceMode {
  backendLive,
  backendSimulation,
  magmaProxy,
  localReference;

  String get label => switch (this) {
        HazardSourceMode.backendLive => 'Live Backend MAGMA',
        HazardSourceMode.backendSimulation => 'Simulasi Backend (Seed)',
        HazardSourceMode.magmaProxy => 'Live Proxy MAGMA',
        HazardSourceMode.localReference => 'Data Referensi Lokal',
      };
}

class HazardSnapshot {
  const HazardSnapshot({
    required this.volcanoes,
    required this.earthquakes,
    required this.groundMovements,
    required this.fetchedAt,
    required this.sourceMode,
    this.isStale = false,
  });

  final List<VolcanoInfo> volcanoes;
  final List<EarthquakeInfo> earthquakes;
  final List<GroundMovementInfo> groundMovements;
  final DateTime fetchedAt;
  final HazardSourceMode sourceMode;
  final bool isStale;
}

class HazardInfoRepository {
  HazardInfoRepository({
    required Dio backendDio,
    Dio? proxyDio,
  })  : _backendDio = backendDio,
        _proxyDio = proxyDio;

  final Dio _backendDio;
  final Dio? _proxyDio;

  /// Mengambil feed kebencanaan dengan urutan prioritas:
  /// 1) Backend Find My CUAK Sprint 3–4 (`/api/v1/hazards/{volcanoes,earthquakes,ground-movements}`) saat login live.
  /// 2) Proxy MAGMA opsional (`MAGMA_PROXY_BASE_URL`).
  /// 3) Dataset referensi PVMBG lokal saat offline / Mode Preview.
  Future<HazardSnapshot> fetchHazards({required bool useLiveBackend}) async {
    if (useLiveBackend) {
      final fromBackend = await _fetchFromCuakBackend();
      if (fromBackend != null) return fromBackend;
    }

    if (_proxyDio != null) {
      try {
        final results = await Future.wait([
          _proxyDio.get<dynamic>(ApiEndpoints.proxyVolcanoList),
          _proxyDio.get<dynamic>(ApiEndpoints.proxyEarthquakeList),
        ]);
        final volcanoes = _parseProxyVolcanoes(results[0].data);
        final earthquakes = _parseProxyEarthquakes(results[1].data);
        if (volcanoes.isNotEmpty || earthquakes.isNotEmpty) {
          return HazardSnapshot(
            volcanoes: volcanoes.isNotEmpty ? volcanoes : _fallbackVolcanoes(),
            earthquakes:
                earthquakes.isNotEmpty ? earthquakes : _fallbackEarthquakes(),
            groundMovements: _fallbackGroundMovements(),
            fetchedAt: DateTime.now(),
            sourceMode: HazardSourceMode.magmaProxy,
          );
        }
      } catch (_) {
        // Fallback ke dataset referensi PVMBG jika proxy tidak aktif/offline.
      }
    }

    return HazardSnapshot(
      volcanoes: _fallbackVolcanoes(),
      earthquakes: _fallbackEarthquakes(),
      groundMovements: _fallbackGroundMovements(),
      fetchedAt: DateTime.now(),
      sourceMode: HazardSourceMode.localReference,
    );
  }

  /// Parsing sesuai persis kontrak `domain/dto/hazard_dto.go` di `magma-apps-be`:
  /// `{ request_id, payload: { feed, source, data_mode, status, stale, fetched_at, coverage, items: [...] } }`
  Future<HazardSnapshot?> _fetchFromCuakBackend() async {
    try {
      final responses = await Future.wait([
        _backendDio.get<Map<String, dynamic>>(ApiEndpoints.hazardsVolcanoes),
        _backendDio.get<Map<String, dynamic>>(ApiEndpoints.hazardsEarthquakes),
        _backendDio.get<Map<String, dynamic>>(ApiEndpoints.hazardsGroundMovements),
      ]);

      final volPayload = _extractPayload(responses[0].data);
      final eqPayload = _extractPayload(responses[1].data);
      final gmPayload = _extractPayload(responses[2].data);

      final volcanoes = _parseBackendVolcanoes(volPayload);
      final earthquakes = _parseBackendEarthquakes(eqPayload);
      final groundMovements = _parseBackendGroundMovements(gmPayload);

      final anyData = volcanoes.isNotEmpty ||
          earthquakes.isNotEmpty ||
          groundMovements.isNotEmpty;
      if (!anyData) return null;

      final isSimulation = [volPayload, eqPayload, gmPayload]
          .any((p) => p?['data_mode']?.toString() == 'simulation');
      final isStale = [volPayload, eqPayload, gmPayload]
          .any((p) => p?['stale'] == true);

      final fetchedAtRaw = volPayload?['fetched_at'] ??
          eqPayload?['fetched_at'] ??
          gmPayload?['fetched_at'];
      final fetchedAt = fetchedAtRaw != null
          ? (DateTime.tryParse(fetchedAtRaw.toString()) ?? DateTime.now())
          : DateTime.now();

      return HazardSnapshot(
        volcanoes: volcanoes,
        earthquakes: earthquakes,
        groundMovements: groundMovements,
        fetchedAt: fetchedAt,
        sourceMode: isSimulation
            ? HazardSourceMode.backendSimulation
            : HazardSourceMode.backendLive,
        isStale: isStale,
      );
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? _extractPayload(Map<String, dynamic>? root) {
    if (root == null) return null;
    final payload = root['payload'];
    return payload is Map<String, dynamic> ? payload : null;
  }

  List<VolcanoInfo> _parseBackendVolcanoes(Map<String, dynamic>? payload) {
    final items = payload?['items'];
    if (items is! List) return const [];
    final mode = payload?['data_mode']?.toString() ?? 'live';
    final fetchedRaw = payload?['fetched_at']?.toString();
    final fetchedAt = fetchedRaw != null ? DateTime.tryParse(fetchedRaw) : null;

    return items.whereType<Map>().map((raw) {
      final m = Map<String, dynamic>.from(raw);
      final lat = (m['lat'] as num?)?.toDouble();
      final lng = (m['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;
      final level = (m['level'] as num?)?.toInt() ?? 1;
      return VolcanoInfo(
        code: m['id']?.toString() ?? 'UNK',
        name: m['title']?.toString() ?? 'Gunung Api',
        province: mode == 'simulation' ? 'Wilayah Simulasi BE' : 'Indonesia (MAGMA)',
        kabupaten: 'Sinkronisasi Backend CUAK',
        lat: lat,
        lng: lng,
        elevationM: 0,
        statusLevel: level,
        varSummary: mode == 'simulation'
            ? 'Snapshot simulasi gunung api dari database backend (seed-demo).'
            : 'Data aktivitas gunung api resmi yang disinkronkan oleh worker backend dari MAGMA PVMBG.',
        recommendation:
            'Ikuti rekomendasi radius bahaya resmi PVMBG dan pastikan status anggota keluarga di sekitar gunung.',
        updatedAtLabel: fetchedAt != null
            ? 'BE MAGMA · ${GeoUtils.formatRelativeTime(fetchedAt)}'
            : 'BE MAGMA',
      );
    }).whereType<VolcanoInfo>().toList();
  }

  List<EarthquakeInfo> _parseBackendEarthquakes(Map<String, dynamic>? payload) {
    final items = payload?['items'];
    if (items is! List) return const [];

    return items.whereType<Map>().map((raw) {
      final m = Map<String, dynamic>.from(raw);
      final lat = (m['lat'] as num?)?.toDouble();
      final lng = (m['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;
      final occurredRaw = m['occurred_at']?.toString();
      final occurredAt =
          occurredRaw != null ? DateTime.tryParse(occurredRaw) : null;
      final tsunami = m['tsunami'] == true;
      return EarthquakeInfo(
        id: m['id']?.toString() ?? 'eq',
        title: m['title']?.toString() ?? 'Kajian Gempa Bumi MAGMA',
        magnitude: (m['magnitude'] as num?)?.toDouble() ?? 5.0,
        depthKm: 10,
        lat: lat,
        lng: lng,
        location: '${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(3)}',
        intensityMmi: 'Lihat kajian PVMBG',
        tsunamiPotential: tsunami,
        recommendation: tsunami
            ? 'BERPOTENSI TSUNAMI — Segera jauhi pantai dan menuju tempat tinggi (>20 m)!'
            : 'Tidak berpotensi tsunami. Tetap waspada gempa susulan dan konfirmasi status SAYA AMAN.',
        datetimeWib: occurredAt != null
            ? GeoUtils.formatRelativeTime(occurredAt)
            : 'Terkini (BE)',
      );
    }).whereType<EarthquakeInfo>().toList();
  }

  List<GroundMovementInfo> _parseBackendGroundMovements(
    Map<String, dynamic>? payload,
  ) {
    final items = payload?['items'];
    if (items is! List) return const [];

    return items.whereType<Map>().map((raw) {
      final m = Map<String, dynamic>.from(raw);
      final lat = (m['lat'] as num?)?.toDouble();
      final lng = (m['lng'] as num?)?.toDouble();
      final occurredRaw = m['occurred_at']?.toString();
      final occurredAt =
          occurredRaw != null ? DateTime.tryParse(occurredRaw) : null;
      return GroundMovementInfo(
        id: m['id']?.toString() ?? 'gm',
        title: m['title']?.toString() ?? 'Tanggapan Gerakan Tanah',
        province: payload?['data_mode']?.toString() == 'simulation'
            ? 'Wilayah Simulasi BE'
            : 'Indonesia',
        city: lat != null && lng != null
            ? '${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(3)}'
            : 'Ringkasan Tanpa Koordinat',
        district: 'MAGMA PVMBG',
        lat: lat,
        lng: lng,
        vulnerability: 'Waspada',
        description: lat != null && lng != null
            ? 'Kejadian gerakan tanah terdeteksi dari feed backend MAGMA Indonesia.'
            : 'Laporan gerakan tanah ringkasan (tanpa koordinat titik spesifik) dari backend MAGMA.',
        recommendation:
            'Waspadai retakan tanah dan jauhi lereng curam saat hujan deras berlangsung lebih dari 2 jam.',
        datetimeLabel: occurredAt != null
            ? GeoUtils.formatRelativeTime(occurredAt)
            : 'Terkini (BE)',
      );
    }).toList();
  }

  List<VolcanoInfo> _parseProxyVolcanoes(dynamic raw) {
    final list = raw is List
        ? raw
        : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
    return list.take(25).map((item) {
      final m = item as Map<String, dynamic>;
      return VolcanoInfo(
        code: (m['ga_code'] ?? m['code'] ?? 'UNK').toString(),
        name: (m['ga_nama_gapi'] ?? m['name'] ?? 'Gunung Api').toString(),
        province: (m['ga_prov_gapi'] ?? m['province'] ?? '-').toString(),
        kabupaten: (m['ga_kab_gapi'] ?? m['kabupaten'] ?? '-').toString(),
        lat: double.tryParse('${m['ga_lat_gapi'] ?? m['lat'] ?? 0}') ?? 0,
        lng: double.tryParse('${m['ga_lon_gapi'] ?? m['lng'] ?? 0}') ?? 0,
        elevationM: int.tryParse('${m['ga_elev_gapi'] ?? 0}') ?? 0,
        statusLevel: int.tryParse('${m['ga_status'] ?? m['status'] ?? 1}') ?? 1,
        varSummary:
            'Pantauan aktivitas gunung api berkala dari MAGMA Indonesia PVMBG.',
        recommendation:
            'Ikuti rekomendasi radius bahaya resmi dari pos pengamatan PVMBG setempat.',
        updatedAtLabel: 'Tersinkronisasi MAGMA API',
      );
    }).where((v) => v.lat != 0 && v.lng != 0).toList();
  }

  List<EarthquakeInfo> _parseProxyEarthquakes(dynamic raw) {
    final list = raw is List
        ? raw
        : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
    return list.take(15).map((item) {
      final m = item as Map<String, dynamic>;
      return EarthquakeInfo(
        id: (m['id'] ?? '').toString(),
        title: (m['judul'] ?? m['title'] ?? 'Kajian Gempa Bumi').toString(),
        magnitude: double.tryParse('${m['magnitude'] ?? 5.0}') ?? 5.0,
        depthKm: double.tryParse('${m['kedalaman'] ?? 10}') ?? 10,
        lat: double.tryParse('${m['latitude'] ?? 0}') ?? 0,
        lng: double.tryParse('${m['longitude'] ?? 0}') ?? 0,
        location: (m['lokasi'] ?? m['kota_terdekat'] ?? '-').toString(),
        intensityMmi: (m['intensitas'] ?? 'III–IV MMI').toString(),
        tsunamiPotential: m['berpotensi_tsunami'] == true,
        recommendation: (m['rekomendasi'] ??
                'Tetap tenang dan ikuti arahan resmi PVMBG/BPBD setempat.')
            .toString(),
        datetimeWib: (m['local_datetime'] ?? m['date'] ?? 'Terkini').toString(),
      );
    }).where((e) => e.lat != 0 && e.lng != 0).toList();
  }

  List<VolcanoInfo> _fallbackVolcanoes() => const [
        VolcanoInfo(
          code: 'MER',
          name: 'Gunung Merapi',
          province: 'DI Yogyakarta & Jawa Tengah',
          kabupaten: 'Sleman, Magelang, Boyolali, Klaten',
          lat: -7.5407,
          lng: 110.4457,
          elevationM: 2968,
          statusLevel: 3,
          vonaColorCode: 'ORANGE',
          varSummary:
              'Teramati guguran lava ke arah barat daya (Kali Bebeng) jarak luncur maks. 1.600 m. Suplai magma masih berlangsung.',
          recommendation:
              'Masyarakat agar tidak melakukan kegiatan apa pun di daerah potensi bahaya sektor selatan–barat daya maksimal 7 km dan mewaspadai lahar saat hujan.',
          updatedAtLabel: 'VAR PVMBG · Diperbarui 6 jam berkala',
        ),
        VolcanoInfo(
          code: 'SMR',
          name: 'Gunung Semeru',
          province: 'Jawa Timur',
          kabupaten: 'Lumajang, Malang',
          lat: -8.1080,
          lng: 112.9220,
          elevationM: 3676,
          statusLevel: 3,
          vonaColorCode: 'ORANGE',
          varSummary:
              'Teramati letusan eksplosif berkala dengan kolom abu 600–900 m di atas puncak condong ke arah tenggara.',
          recommendation:
              'Tidak beraktivitas di sektor tenggara sepanjang Besuk Kobokan sejauh 13 km dari puncak.',
          updatedAtLabel: 'VAR PVMBG · Diperbarui 6 jam berkala',
        ),
        VolcanoInfo(
          code: 'LWL',
          name: 'Gunung Lewotobi Laki-laki',
          province: 'Nusa Tenggara Timur',
          kabupaten: 'Flores Timur',
          lat: -8.5420,
          lng: 122.7750,
          elevationM: 1584,
          statusLevel: 4,
          vonaColorCode: 'RED',
          varSummary:
              'Aktivitas erupsi tinggi disertai lontaran material pijar dan hujan abu tebal di sekitar lereng.',
          recommendation:
              'Warga dan wisatawan tidak beraktivitas dalam radius 6 km dari pusat erupsi serta sektoral 7 km.',
          updatedAtLabel: 'VEN & VONA PVMBG · Prioritas Tinggi',
        ),
      ];

  List<EarthquakeInfo> _fallbackEarthquakes() => const [
        EarthquakeInfo(
          id: 'eq-bantul-1',
          title: 'Kajian Gempa M 5,2 — 29 km Barat Daya Bantul, DIY',
          magnitude: 5.2,
          depthKm: 18,
          lat: -8.1150,
          lng: 110.2750,
          location: '29 km Barat Daya Bantul, DI Yogyakarta',
          intensityMmi: 'III–IV MMI di Bantul & Kota Yogyakarta',
          tsunamiPotential: false,
          recommendation:
              'Tidak berpotensi tsunami. Masyarakat diimbau tetap tenang, waspada gempa susulan, dan memeriksa keretakan bangunan sebelum kembali masuk.',
          datetimeWib: 'Hari ini, 09:42 WIB',
        ),
        EarthquakeInfo(
          id: 'eq-cilacap-2',
          title: 'Kajian Gempa M 5,6 — 84 km Tenggara Cilacap, Jawa Tengah',
          magnitude: 5.6,
          depthKm: 24,
          lat: -8.3500,
          lng: 109.4200,
          location: 'Samudra Hindia Selatan Jawa Tengah',
          intensityMmi: 'III MMI di Cilacap & Kebumen',
          tsunamiPotential: false,
          recommendation:
              'Tidak berpotensi tsunami. Hindari bangunan tua atau tebing curam yang berpotensi longsor akibat guncangan.',
          datetimeWib: 'Kemarin, 21:14 WIB',
        ),
      ];

  List<GroundMovementInfo> _fallbackGroundMovements() => const [
        GroundMovementInfo(
          id: 'gm-imogiri-1',
          title: 'Tanggapan Gerakan Tanah Kec. Imogiri, Kab. Bantul',
          province: 'DI Yogyakarta',
          city: 'Kabupaten Bantul',
          district: 'Imogiri',
          lat: -7.9212,
          lng: 110.3915,
          vulnerability: 'Tinggi',
          description:
              'Longsoran bahan rombakan pada tebing jalan perbukitan struktural akibat curah hujan intensitas tinggi berdurasi lama.',
          recommendation:
              'Warga di lereng terjal agar segera mengungsi sementara bila muncul retakan tanah baru atau hujan deras berlangsung lebih dari 2 jam.',
          datetimeLabel: 'Kemarin, 16:15 WIB',
        ),
      ];
}

final hazardInfoRepositoryProvider = Provider<HazardInfoRepository>((ref) {
  return HazardInfoRepository(
    backendDio: ref.watch(backendDioProvider),
    proxyDio: ref.watch(magmaProxyDioProvider),
  );
});
