class OfflineSafetyGuide {
  const OfflineSafetyGuide({
    required this.id,
    required this.title,
    required this.hazardType,
    required this.source,
    required this.beforeSteps,
    required this.duringSteps,
    required this.afterSteps,
  });

  final String id;
  final String title;
  final String hazardType;
  final String source;
  final List<String> beforeSteps;
  final List<String> duringSteps;
  final List<String> afterSteps;
}

class EmergencyHotline {
  const EmergencyHotline({
    required this.label,
    required this.number,
    required this.description,
  });

  final String label;
  final String number;
  final String description;
}

/// Bundel panduan keselamatan resmi yang selalu tersedia tanpa internet (PRD F-08).
const List<OfflineSafetyGuide> kOfflineSafetyGuides = [
  OfflineSafetyGuide(
    id: 'guide-volcano',
    title: 'Menghadapi Erupsi Gunung Api',
    hazardType: 'Gunung Api',
    source: 'PVMBG – Badan Geologi ESDM & BNPB',
    beforeSteps: [
      'Kenali status KRB (Kawasan Rawan Bencana) rumah dan tentukan Titik Kumpul di luar KRB.',
      'Siapkan Tas Siaga Bencana: masker N95/medis, kacamata pelindung, air minum, senter, obat, dan dokumen penting.',
    ],
    duringSteps: [
      'Segera jauhi radius bahaya sesuai rekomendasi PVMBG dan hindari lembah atau aliran sungai berhulu di puncak (jalur lahar).',
      'Gunakan masker dan baju lengan panjang saat terjadi hujan abu; jangan menyalakan AC kendaraan saat berkendara di abu tebal.',
      'Tekan tombol SAYA AMAN atau SOS di Find My CUAK agar keluarga tahu posisi terakhir Anda.',
    ],
    afterSteps: [
      'Bersihkan atap dari tumpukan abu vulkanik tebal agar tidak roboh.',
      'Tunggu pengumuman resmi PVMBG/BPBD sebelum kembali ke zona evakuasi.',
    ],
  ),
  OfflineSafetyGuide(
    id: 'guide-earthquake',
    title: 'Menghadapi Gempa Bumi',
    hazardType: 'Gempa Bumi',
    source: 'PVMBG – Badan Geologi ESDM & BNPB',
    beforeSteps: [
      'Pastikan lemari tinggi dan barang berat menempel aman pada dinding.',
      'Sepakati titik kumpul terbuka yang jauh dari bangunan tinggi, tiang listrik, dan pohon besar.',
    ],
    duringSteps: [
      'Lakukan DROP – COVER – HOLD ON: runduk, lindungi kepala di bawah meja kokoh, dan berpegangan sampai guncangan berhenti.',
      'Jangan menggunakan lift. Jika di luar ruangan, jauhi gedung, jembatan, dan kabel listrik.',
    ],
    afterSteps: [
      'Keluar menuju area terbuka dengan tertib, waspadai gempa susulan.',
      'Periksa kebocoran gas/listrik dan segera konfirmasi status SAYA AMAN ke grup keluarga.',
    ],
  ),
  OfflineSafetyGuide(
    id: 'guide-tsunami',
    title: 'Menghadapi Potensi Tsunami',
    hazardType: 'Tsunami',
    source: 'PVMBG – Badan Geologi ESDM & BNPB',
    beforeSteps: [
      'Cek apakah rumah/sekolah berada di KRB Tsunami melalui Find My CUAK dan hafalkan jalur menuju tempat tinggi.',
    ],
    duringSteps: [
      'Jika merasakan gempa kuat di pesisir (>20 detik) atau melihat air laut surut tiba-tiba, JANGAN TUNGGU sirene — segera lari ke dataran tinggi (>20 m) atau bangunan evakuasi vertikal.',
      'Utamakan menyelamatkan diri dengan berjalan/berlari cepat; kendaraan sering terjebak macet.',
    ],
    afterSteps: [
      'Tetap berada di tempat tinggi sampai peringatan tsunami resmi dicabut karena gelombang susulan bisa lebih besar.',
    ],
  ),
  OfflineSafetyGuide(
    id: 'guide-landslide',
    title: 'Menghadapi Gerakan Tanah (Longsor)',
    hazardType: 'Gerakan Tanah',
    source: 'PVMBG – Badan Geologi ESDM',
    beforeSteps: [
      'Perhatikan tanda awal di zona kerentanan tinggi: retakan tanah memanjang, pohon/tiang miring, mata air keruh mendadak.',
    ],
    duringSteps: [
      'Saat hujan deras berlangsung >2 jam di lereng curam, segera mengungsi sementara ke area datar/titik kumpul.',
      'Jika terdengar suara gemuruh dari atas bukit, segera menjauh tegak lurus dari arah jalur luncuran longsor.',
    ],
    afterSteps: [
      'Hindari area bekas longsor karena lereng masih labil dan rawan longsor susulan.',
    ],
  ),
];

const List<EmergencyHotline> kEmergencyHotlines = [
  EmergencyHotline(
    label: 'Layanan Darurat Nasional',
    number: '112',
    description: 'Bebas pulsa 24 jam (terintegrasi BPBD/Polisi/Medis)',
  ),
  EmergencyHotline(
    label: 'BASARNAS (SAR)',
    number: '115',
    description: 'Pencarian dan pertolongan darurat bencana',
  ),
  EmergencyHotline(
    label: 'Ambulans / Medis (PSC)',
    number: '119',
    description: 'Layanan gawat darurat kesehatan Kemenkes',
  ),
  EmergencyHotline(
    label: 'Pemadam Kebakaran',
    number: '113',
    description: 'Penyelamatan & evakuasi darurat',
  ),
];
