# Verifikasi paritas Swift vs Flutter

Alat untuk membandingkan port Swift dengan app Flutter asli secara berdampingan. Mock API (`../mock_api/server.py`, port 8000) harus berjalan.

Rute yang belum ada di server produksi (per 16 Okt 2026: `/api/approvals`, `/api/change-password`, semua rute notifikasi) bisa ditiru dengan `python3 mock_api/server.py --missing /api/approvals,/api/change-password` — prefiks yang disebut dibalas 404 seperti di goblock, sedangkan rute lain tetap normal. `--delay /api/tasks=35` menunda jawaban prefiks itu (di atas batas 30 dtk klien) untuk menguji pesan "server terlalu lama merespons".

- `flutter-harness/setup.sh` — menyalin `~/StudioProjects/aglift` ke folder kerja, menimpakan `overlay/lib` (hook debug: `debug_env.dart`, seed sesi di `main.dart`, aksi `AGLIFT_ACTION`, tab `AGLIFT_*_TAB`, dll.), membangun, lalu memasang ke simulator Flutter.
- `flutter-harness/refresh_overlay.py` — dipanggil otomatis oleh `setup.sh`. Setiap berkas di `overlay/lib` adalah salinan sumber Flutter + hook debug; `overlay_base/` menyimpan versi sumber asal salinan itu. Bila sumber asli berubah, perubahannya digabung 3-arah (`git merge-file`) ke overlay dan base diperbarui; konflik menghentikan `setup.sh`. Dulu overlay dashboard/approval basi diam-diam sehingga screenshot Flutter memperlihatkan kode lama. Menambah berkas overlay baru = salin juga sumber asalnya ke `overlay_base/` dengan path yang sama.
- `capture.sh <nama> [KEY=VAL...]` — meluncurkan kedua app dengan konfigurasi yang sama lalu mengambil screenshot ke `$OUT/shots` (default `/private/tmp/aglift-parity`).
- `capture_all.sh <routes>` — `capture.sh` untuk setiap baris berkas rute (`routes.txt`, `routes_dialogs.txt`, `routes_snack.txt`, `routes_finance.txt` — yang terakhir butuh mock `--backend staging`).
- `pdiff a.png b.png` — persentase piksel berbeda; `sidebyside a b out` — gambar berdampingan.
- `edges.py`, `inkbox.py`, `rowbands.py` — pengukuran posisi (butuh Pillow).
- `video/record.sh swift|flutter <nama> [KEY=VAL...]` — merekam video simulator; `track.swift`, `pix.swift`, `probe.swift` untuk menganalisis frame. Perekam simulator bisa kehilangan frame saat mesin sibuk.

Hook untuk memotret ujung konten dan keadaan keyboard terbuka (semantik sama di kedua app; detik dihitung sejak app diluncurkan, jadi beri `WAIT` minimal detik hook + 3, atau lebih bila mesin sibuk):

- `AGLIFT_SCROLL_END=<detik>` — setelah sekian detik semua scrollable vertikal yang sedang tampil, termasuk isi sheet, digulir ke ujung bawah, lalu diulang untuk menangkap konten lazy (Flutter sekali lagi 1,5 dtk kemudian; Swift pada +0,5/1/1,5/2,5/3,5 dtk karena `LazyVStack` memakai tinggi perkiraan sehingga lompatan pertama belum tentu sampai ujung, mis. daftar My Task yang memuat halaman kedua). Beri `WAIT` ≥ detik hook + 5. Batasan: tab detail proyek (`NestedTabPage` Swift) sengaja mengabaikan perubahan offset saat fase gulir `idle`, jadi lompatan dari hook tidak mengkolapskan header seperti `NestedScrollView` Flutter (geseran jari tetap mengkolapskan); jangan bandingkan varian `_end` di layar itu. Flutter: setiap `ScrollableState` vertikal dengan `maxScrollExtent > 0` → `jumpTo(maxScrollExtent)`, route offstage (`TickerMode` mati/`Offstage`) dilewati. Swift: setiap `UIScrollView` yang tidak tersembunyi di jendela app → `contentOffset` dasar memakai `adjustedContentInset`. Contoh: `capture.sh fr_list_adv_end AGLIFT_ROUTE=financeRequests:advance AGLIFT_SCROLL_END=8`.
- `AGLIFT_FOCUS_LAST=<detik>` — memfokuskan input teks terakhir yang terlihat di layar agar keyboard software terbuka. Flutter: `EditableText` terakhir yang tidak `readOnly` → `requestKeyboard()`; Swift: `UITextField` aktif/`UITextView` yang bisa diedit terakhir → `becomeFirstResponder()`. Contoh: `capture.sh ticket_detail_2_kb AGLIFT_ROUTE=ticketDetail:2 AGLIFT_FOCUS_LAST=8`.
- `AGLIFT_TASK_INPUT=comment|note` — di detail tugas, 3 dtk setelah layar dibuka, membuka bar komentar/catatan seperti FAB-nya ditap (bar hanya muncul di tab Aktivitas, jadi pasangkan dengan `AGLIFT_TASK_TAB=2`). `comment` ikut memfokuskan field seperti FAB komentar; FAB catatan tidak memfokuskan apa pun, jadi tambahkan `AGLIFT_FOCUS_LAST` untuk keyboard. Contoh: `capture.sh task_act_comment_kb AGLIFT_ROUTE=taskDetail:5 AGLIFT_TASK_TAB=2 AGLIFT_TASK_INPUT=comment AGLIFT_FOCUS_LAST=9`.

Simulator menyembunyikan keyboard software selama keyboard hardware Mac dianggap tersambung. Cara yang teruji (19 Okt 2026, langsung berlaku tanpa reboot maupun menu Simulator) adalah preferensi keyboard per simulator; catat nilai lamanya dulu dan kembalikan setelah selesai (`-bool true` bila sebelumnya 1, `defaults delete com.apple.keyboard.preferences <kunci>` bila sebelumnya tidak ada):

```
xcrun simctl spawn $SIM defaults read com.apple.keyboard.preferences
xcrun simctl spawn $SIM defaults write com.apple.keyboard.preferences AutomaticMinimizationEnabled -bool false
xcrun simctl spawn $SIM defaults write com.apple.keyboard.preferences HardwareKeyboardLastSeen -bool false
xcrun simctl spawn $SIM defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
```

Kunci terakhir mencegah layar perkenalan "Speed up your typing by sliding your finger…" menutupi keyboard pada pemakaian pertama (muncul di simulator Flutter yang baru dibuat). Jalankan untuk `SWIFT_SIM` dan `FLUTTER_SIM` agar kedua sisi sama.

Simulator: Swift `3F069A36-B1DE-4E00-9601-34B36867CF90` (ubah lewat `SWIFT_SIM`). Simulator Flutter acuan (dulu "Flutter Ref 18 Pro") sudah dihapus 14 Okt 2026; `setup.sh`, `capture.sh`, dan `record.sh` kini wajib diberi `FLUTTER_SIM=<UDID>` — buat dulu lewat `xcrun simctl create "Flutter Ref 18 Pro" "iPhone 18 Pro"`, lalu jalankan `flutter-harness/setup.sh`.

Simulator acuan (iPhone 18 Pro) lebarnya 402pt sehingga pemotongan teks di HP sempit tidak terlihat. Untuk baris yang bisa terpotong (mis. "d MMM · KODE" + nominal di kartu finance) cek juga di iPhone 13 mini (375pt): `xcrun simctl create aglift-375-swift com.apple.CoreSimulator.SimDeviceType.iPhone-13-mini com.apple.CoreSimulator.SimRuntime.iOS-27-0` (dan satu lagi untuk Flutter), pasang app Swift dari derived data, `FLUTTER_SIM=<UDID> WORK=<folder> DD=<folder> flutter-harness/setup.sh`, lalu `capture.sh` dengan `SWIFT_SIM`/`FLUTTER_SIM` keduanya. `simctl launch` kadang menggantung di simulator baru; bungkus `capture.sh` dengan `perl -e 'alarm shift; exec @ARGV' 100 ...` lalu ulangi rute yang gagal.

Base URL app Swift adalah `https://goblock.aglift.app/api`. Build DEBUG membaca env `AGLIFT_BASE_URL` (diisi otomatis oleh `capture.sh`/`record.sh` ke `http://127.0.0.1:8000/api`) agar perbandingan tetap memakai mock; build Release tidak membawa override ini. App Flutter juga menunjuk ke `https://goblock.aglift.app/api`, jadi `flutter-harness/setup.sh` mengganti `baseUrl` di salinan kerja ke `MOCK_URL` (default `http://127.0.0.1:8000/api`) dan berhenti kalau penggantian gagal.
