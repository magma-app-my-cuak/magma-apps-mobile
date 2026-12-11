# Find My CUAK — Mobile App (Flutter)

**Cek, Update, Amankan Keluarga** — Aplikasi mobile berbasis Flutter (Riverpod, Clean Architecture, Dio) untuk pemantauan lokasi keluarga secara langsung yang terintegrasi dengan backend **Find My CUAK (`magma-apps-be`)** dan data kebencanaan resmi **MAGMA Indonesia (PVMBG – Kementerian ESDM)**.

## Fitur Utama
- **Peta Keluarga Interaktif (`flutter_map`):** Menggunakan basemap **CARTO Positron** dan layer **WMS langsung PVMBG/VSI** (`pmbgi:krb_tsunami_indonesia`, `stakeholder_pvmbg:Jabar_Zonasi`) — 100% seragam dengan Web Console `magma-apps-fe` (branch `fahmiy`).
- **Analisis Risiko 5 Kawasan Otomatis:** Memanggil endpoint publik resmi `GET https://vsi.esdm.go.id/data/api/public/geohazard/my-location?lat=&lng=` dengan cache 6 jam (pembulatan 3 desimal) untuk KRB Gunung Api, Advisory Lahar, Gerakan Tanah, KRB Gempa (MMI), dan KRB Tsunami.
- **Safety Check-In & SOS:** Tombol besar `SAYA AMAN` (1 ketuk, optimistic update) & `SOS` (dengan konfirmasi + Fallback SMS `sms:`), `Idempotency-Key` sesuai OpenAPI v0.2.0, serta antrean otomatis saat offline.
- **Feed Bencana MAGMA Terpersonalisasi:** Filter relevan keluarga berdasarkan jarak Haversine ke gunung api aktif, gempa bumi (+ indikator `berpotensi_tsunami`), dan gerakan tanah.
- **Siaga, Titik Kumpul & Panduan Offline:** Validasi titik kumpul evakuasi via MAGMA `/my-location`, log kronologi darurat, nomor hotline 1 ketuk (`112`, `115`, `119`, `113`), dan panduan keselamatan resmi PVMBG/BNPB yang selalu tersedia tanpa internet.
- **Grup Keluarga Privat & Privasi UU PDP:** Pemilih grup, QR Code & kode undangan, serta mode berbagi lokasi (*Berkala / Hanya Saat Darurat / Dijeda*).

## Menjalankan Aplikasi

```bash
flutter pub get
flutter run
```

### Menghubungkan ke Backend Live & Proxy MAGMA
Gunakan `--dart-define` agar URL dan token tidak di-hardcode:

```bash
flutter run \
  --dart-define=BACKEND_API_URL=http://10.0.2.2:8080 \
  --dart-define=MAGMA_PROXY_BASE_URL=http://10.0.2.2:3000/api/magma \
  --dart-define=DEMO_MOBILE_TOKEN=isi_demo_token_min_32_karakter
```

## Pengujian
```bash
flutter analyze
flutter test
```
