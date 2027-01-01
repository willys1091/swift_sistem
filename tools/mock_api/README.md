# Mock API Aglift

Backend tiruan untuk app Flutter `mobile-aglift` dan port SwiftUI-nya. Backend ini dipakai saat backend Laravel `api-aglift` tidak tersedia. Server ini menyajikan kontrak API yang sama di `http://127.0.0.1:8000/api`. Datanya contoh berbahasa Indonesia yang deterministik dan relatif terhadap tanggal server dijalankan, sehingga status terlambat, jatuh tempo hari ini, dan selesai tepat waktu maupun terlambat selalu muncul.

## Menjalankan

```bash
python3 tools/mock_api/server.py
```

Hanya butuh Python 3.11+ standar, tanpa paket tambahan. Data disimpan di memori; semua perubahan (buat, ubah, hapus, unggah) bertahan selama proses berjalan.

Opsi:

| Opsi | Kegunaan |
|---|---|
| `--host` / `--port` | alamat bind (default `127.0.0.1:8000`) |
| `--public-host` | host yang dipakai di `file_url` (mis. IP Mac saat dites dari HP) |
| `--date-style laravel\|iso\|plain` | format kolom tanggal yang di api-main di-cast `datetime` (proyek `start_date`/`deadline`, tiket `close_date`); default `laravel` = tengah malam lokal dalam UTC seperti api-main, mis. `2026-10-23T17:00:00.000000Z` untuk 24 Okt WIB |
| `--deny view_tasks,add_projects` | kembalikan permission tertentu dengan tipe 5 (tanpa akses) |
| `--backend production\|staging` | `production` (default) meniru goblock; `staging` meniru api-main branch staging, termasuk modul keuangan di bawah |
| `--app-latest-version-android\|ios`, `--app-android-url`, `--app-ios-url`, `--app-notes` | isi `GET /api/app-version` (sama dengan tabel `app_versions` api-main; env `APP_VERSION_LATEST_ANDROID`, `APP_VERSION_LATEST_IOS`, `APP_ANDROID_URL`, `APP_IOS_URL`, `APP_UPDATE_NOTES` juga dibaca), kosong = 1.0.0 / tanpa URL |
| `--app-force-update` | paksa gerbang update: min/latest dan URL toko yang tidak diisi menjadi `9.9.9` dan URL contoh |
| `--sistem-url URL` | awal `bill_url` (`{SISTEM_URL}/user-uploads/{folder}/{bill}`); default mock ini sendiri, yang juga menyajikan berkasnya. String kosong = `SISTEM_URL` api-main tidak diisi (`bill_url` null) |
| `--no-bill-storage` | unggah bukti dibalas 503 "File storage is not configured" (folder user-uploads sistem tidak terjangkau) |
| `--single-workspace` | `GET /api/workspace` hanya berisi workspace pertama, sehingga app melewati layar pemilihan entitas dan langsung ke beranda |
| `--two-factor-ttl DETIK` | masa berlaku challenge login dua langkah dan nilai `expires_in` (default 600) |
| `--delay /api/tasks=35,...` | awalan path yang dibalas terlambat sekian detik; penundaan berjalan sebelum handler rute |
| `--missing /api/approvals,...` | awalan path yang dibalas 404, untuk meniru rute yang belum ada di produksi |

## Login

- Email apa pun dengan password minimal 8 karakter, mis. `eki@aglift.app` / `password123`.
- `wrong@aglift.app` selalu ditolak dengan 401 ("Email atau password salah.").
- Setelah login, token Bearer apa pun yang tidak kosong diterima.

### Verifikasi dua langkah (login OTP)

Meniru kontrak api-main (lihat `lib/features/auth/DOCS.txt` di repo Flutter). Untuk akun di bawah ini (password apa pun minimal 8 karakter) `POST /api/login` tidak memberi token, tetapi 200 dengan `meta.next_action = "two_factor"` dan `data = {challenge_token, methods, email_sent, expires_in}`.

| Akun | `methods` (urutan = urutan tautan di app) | Catatan |
|---|---|---|
| `2fa@aglift.app` | `totp`, `recovery_code`, `email` | kode email baru "dikirim" setelah app memanggil `/resend` |
| `2fa-totp@aglift.app` | `totp`, `recovery_code` | `/resend` dibalas 400 |
| `2fa-email@aglift.app` | `email` | `email_sent: true`, kode sudah "dikirim" saat login |
| `2fa-email-pulih@aglift.app` | `email`, `recovery_code` | email metode utama tetapi `email_sent: false`: app sendiri memanggil `/resend` begitu panel tampil |
| `2fa-503@aglift.app` | - | login dibalas 503 (kunci 2FA belum disetel di server) |

Kode yang benar: totp `123456`; email `654321`, hanya setelah "dikirim" dan hangus setelah satu kali percobaan dengan metode email (benar maupun salah); pemulihan `PULIH-0001`, `PULIH-0002`, `PULIH-0003`, masing-masing sekali pakai sampai server dimulai ulang atau `POST /__mock/reset` (yang juga membuang semua challenge). Setiap kali kode email "dikirim", log server mencetak `2FA: kode email 654321 dikirim (login|kirim ulang)`.

| Rute | Keterangan |
|---|---|
| `POST /api/login/two-factor` | `{challenge_token, method, code}`. 200 `data.token` + `data.user`; 422 `errors.method` bila metode bukan milik akun; 422 `errors.code` bila kode salah; 401 bila challenge tidak dikenal, kedaluwarsa, sudah dipakai, atau pada kode salah ke-5 (challenge dibuang) |
| `POST /api/login/two-factor/resend` | `{challenge_token}`. 200 `data.expires_in` (masa berlaku challenge dimulai ulang); 400 bila akun tanpa metode email; 429 pada permintaan ke-4 dalam 60 detik; 401 bila challenge tidak berlaku |

Kode ajaib untuk memancing galat, dengan metode apa pun yang dimiliki akun: `401401` → 401 (challenge dibuang), `429429` → 429, `500500` → 500, `503503` → 503. Kode ajaib tidak dihitung sebagai percobaan salah.

Contoh untuk keadaan yang sulit dipancing dengan tangan:

```bash
python3 tools/mock_api/server.py --two-factor-ttl 10
python3 tools/mock_api/server.py --two-factor-ttl 10 --delay /api/login/two-factor=9
python3 tools/mock_api/server.py --single-workspace --delay /api/login/two-factor=3
```

Baris pertama membuat layar "waktu verifikasi habis" muncul setelah 10 detik. Baris kedua membuat challenge kedaluwarsa selagi permintaan verifikasi masih berjalan (balasannya 401). Baris ketiga memberi waktu melihat keadaan memuat, lalu masuk langsung ke beranda tanpa layar pemilihan entitas.

## Data

Ada dua workspace, jadi layar pemilihan entitas muncul:

| Workspace | Isi |
|---|---|
| PT Aglift Indonesia | 12 user, 26 task, 32 subtask, 9 komentar, 4 catatan, 16 file, 8 proyek, 14 milestone, 5 diskusi, 12 tiket, 26 balasan, 10 approval, 26 notifikasi |
| PT Lift Nusantara Jaya | 5 user, 5 task, 2 proyek, 2 milestone, 1 diskusi, 2 tiket, 3 balasan, 2 approval, 5 notifikasi |

Task membawa `dependent_task_id` seperti `TaskResource` api-main. Untuk header detail task: task 2 (AGL-2) bergantung pada task 1 yang belum selesai, tanpa file task, dengan subtask terbuka, jadi ketiga syarat penyelesaian muncul sekaligus; task 5 hanya kurang file; task 18 (AGL-18) sudah selesai dan punya satu file. Dengan `--backend staging`, `change-status` ke kolom `completed` ditolak 422 selama syarat itu belum terpenuhi (`completion_blockers`, sama dengan `TaskService::completionBlockers`).

Rute yang tidak dikenal dibalas 404 `{"message": "Not found"}` dan dicatat di log dengan awalan `MISSING`, jadi endpoint yang belum ditiru mudah ditemukan.

## Versi app (kedua backend)

`GET /api/app-version` publik (tanpa token) dan meniru `AppVersionController` api-main: `{status_code, status: "success", message: "App version retrieved", data: {min_version, latest_version, min_version_android, latest_version_android, min_version_ios, latest_version_ios, android_url, ios_url, notes}}`. Nilai per platform yang kosong ikut nilai bersama, min/latest kosong = `1.0.0`, URL dan `notes` kosong = `""`. Dengan `?platform=android|ios` (huruf besar-kecil bebas), `min_version`/`latest_version` berisi nilai platform itu; tanpa itu berisi versi terendah dari kedua platform (dibandingkan per segmen angka, abaikan `+build` dan karakter non-angka). Keluarannya sudah dicocokkan dengan controller PHP aslinya untuk 12 kombinasi konfigurasi.

Default-nya tanpa gerbang: versi terbaru `1.0.0` dan URL toko kosong. App wajib update bila versinya di bawah `latest_version_<platform>`, tapi hanya bila URL toko platformnya terisi. Rute ini hidup di kedua backend; untuk meniru goblock yang belum punya endpoint ini pakai `--missing /api/app-version` (404, app jalan tanpa gerbang).

Memaksa gerbang untuk screenshot:

```bash
python3 tools/mock_api/server.py --backend staging --app-force-update
python3 tools/mock_api/server.py --backend staging --app-latest-version-android 9.9.9 --app-latest-version-ios 9.9.9 \
  --app-android-url 'https://play.google.com/store/apps/details?id=com.aglift.sistem_aglift' \
  --app-ios-url 'https://apps.apple.com/app/id0000000000' --app-notes 'Versi ini wajib diperbarui.'
```

Atau tanpa restart: `POST /__mock/app-version` dengan body JSON berisi kunci `latest_android`, `latest_ios`, `android_url`, `ios_url`, `notes` (null = kosong), plus `"force": true` (isi yang masih kosong dengan nilai `--app-force-update`) atau `"reset": true` (kembali ke nilai saat start). `GET /__mock/app-version` menampilkan nilai aktif dan nilai saat start; `POST /__mock/reset` juga mengembalikan nilai saat start.

```bash
curl -s -X POST http://127.0.0.1:8000/__mock/app-version -H 'Content-Type: application/json' -d '{"force":true}'
curl -s -X POST http://127.0.0.1:8000/__mock/app-version -H 'Content-Type: application/json' -d '{"reset":true}'
```

## Notifikasi (kedua backend)

Meniru `NotificationController`/`NotificationService` api-main (commit e65afdb). Rute ini hidup di `production` maupun `staging`; untuk meniru server lama tanpa rute ini pakai `--missing /api/notifications`.

| Rute | Keterangan |
|---|---|
| `GET /api/notifications` | terbaru dulu (`created_at`, lalu `id`); `page`, `per_page` (default 15, maks 100), `unread=1\|0\|true\|false`; `meta.count/pagination/links`, link membawa query aslinya; nilai tidak valid 422 gaya Laravel |
| `GET /api/notifications/unread-count` | `{"unread": n}` |
| `POST /api/notifications/{uuid}/read` | item yang sama dengan daftar; idempoten (`read_at` lama tetap); id milik user lain 404 "Notification not found" |
| `POST /api/notifications/read-all` | tanpa `data` |

Item: `{id, type, target {kind, id, view}, subject, text, actor {id, name, avatar}\|null, extra, read_at, created_at}`. Data mentah disimpan seperti tabel `notifications` (kelas PHP + `data` asli) lalu dipetakan dengan tabel 31 tipe yang sama dengan api-main: sub-task menunjuk task induk dengan `view=sub_tasks`, `ticket_agent` memetakan nomor tiket ke id, tipe tak dikenal jadi `target.kind=none` dengan teks "New notification".

Seed untuk Eki di workspace pertama (23 baris, 10 belum dibaca, tersebar hari ini, kemarin, dan beberapa hari lalu): `task_completed`, `task_comment` (actor), `new_ticket` (actor, `ticket_number`), `new_ticket_reply`, `sub_task_assignee_added`, `birthday_reminder`, `task_updated`, `task_comment_mention`, `new_discussion`, `new_expense_admin` (advance yang menunggu HOD Eki), `new_task`, `sub_task_completed`, `sub_task_created`, `task_note`, `new_expense_status`, `new_project_member`, plus dua tipe tak dikenal (`new_appreciation`, `event_invite`). Andi (`X-User-Id: 4`) punya 3 baris termasuk `ticket_agent`; Eki di workspace kedua punya 5. Semua target menunjuk task, proyek, diskusi, tiket, dan advance yang ada di seed.

Bagian beranda (`--backend staging`): `GET /api/approvals?status=pending` berisi 4 dokumen (3 di workspace kedua), `GET /api/tasks?scope=assigned&due=overdue` 4 task, dan `due=upcoming&due_days=7` 5 task, 3 di antaranya juga masuk jendela 3 hari `upcoming` di `/api/dashboard`.

## Keuangan: Advance, Reimbursement, Petty Cash (khusus `--backend staging`)

Rute di bagian ini hanya hidup dengan `--backend staging` dan meniru kontrak api-main (controller `Finances/*`, `FinanceRequestService`, resource `Finances/*`). Dengan `--backend production` semuanya dibalas 404 `{"message": "Not found"}` dan dicatat `MISSING`, sama seperti goblock produksi yang belum punya endpoint ini. `GET /api/expenses/{id}` dan `GET /api/expenses/category-details` tetap memakai bentuk lama di produksi karena dipakai settlement.

`{path}` = `expenses` (Advance), `reimbursements`, atau `pettycashes`:

| Rute | Keterangan |
|---|---|
| `GET /api/{path}` | daftar; `status`, `search` (kode/nama item), `scope=mine\|to_approve`, `from`, `to`, `sort`, `order`, `page`, `per_page` (maks 100) |
| `GET /api/{path}/form-options` | kategori header (`is_detail`), mata uang + `default_currency_id`, client, project, `payment_types`, `urgencies` (petty cash selalu `[]`) |
| `GET /api/{path}/categories` | kategori header lengkap |
| `GET /api/{path}/category-details` | kategori rincian; untuk `expenses` bertipe `K`/`NK` dan bisa difilter `?type=` |
| `POST /api/{path}` | buat draft, 201 + `meta.next_action` `create_detail` atau `generate_approval` |
| `GET /api/{path}/{id}` | header + `{kind}_detail` + `{kind}_approval` + client, project, user |
| `PUT /api/{path}/{id}` | ubah draft milik sendiri; ganti harga/kategori/urgensi menghapus approval yang sudah dibuat |
| `DELETE /api/{path}/{id}` | hapus draft, 204 tanpa body |
| `GET\|POST /api/{path}/{id}/details` | daftar / tambah rincian `{category_id, remarks, amount, estdate}`; hanya draft dengan kategori `is_detail=1` |
| `GET\|PUT\|DELETE /api/{path}/details/{id}` | lihat / ubah (body kosong 400) / hapus (204) rincian; harga header ikut dihitung ulang |
| `POST /api/{path}/{id}/generate-approval` | bangun rantai approver, `next_action` `submit_{kind}` |
| `POST /api/{path}/{id}/submit` | `{remarks?}`; membangun ulang approval lalu menjalankan "Author Submit", status jadi `on progress` |
| `GET /api/{path}/{id}/available-action` | aksi approver pada state berjalan; 404 bila user bukan approver state itu, 422 bila draft atau sudah diproses |
| `POST /api/{path}/{id}/approval-action` | `{action_id, remarks?}`; aksi "Copy Document" penulis pada dokumen ditolak menyalin dokumen (201) |
| `POST /api/{path}/{id}/copy` | salin dokumen `rejected` milik sendiri menjadi draft baru (201); kedua kalinya 422 |

Envelope mengikuti api-main: sukses `{status_code, status: "success", message, data, meta?}`, daftar berpaginasi memakai `meta.count`, `meta.pagination` dan `meta.links`, error `{status_code, status: "failed", message, errors?}` dengan pesan validasi gaya Laravel ("... (and 2 more errors)"). Di resource, `category_id` dan `currency_id` berupa objek, `price` angka desimal, `amount` rincian berupa string, tanggal (`purchase_date`, `estdate`, `fin_date`) polos `yyyy-mm-dd`, `approval_date` berupa `Y-m-d H:i:s` waktu lokal, dan status baris approval `approve`, `decline`, atau `null`.

Format tanggal mengikuti api-main (20 Okt 2026): kelas A = kolom DATE yang di-cast `datetime`, terkirim sebagai UTC ISO tengah malam lokal (`--date-style`): proyek `start_date`/`deadline`, tiket `close_date`. Kelas B = timestamp asli dalam UTC ISO: semua `created_at`/`updated_at`, `completed_on` task, subtask, dan proyek (proyek kini menyimpan jam selesai, seed 06.15 lokal sehingga tanggal UTC-nya hari sebelumnya), `read_at`. Kelas C = string lokal apa adanya: `start_date`/`due_date` task dan subtask, milestone `start_date`/`end_date`, `purchase_date`, `estdate`, `fin_date` (`yyyy-mm-dd`), `approval_date`, `requested_at`, `decided_at` (`Y-m-d H:i:s`). Input: `start_date`/`deadline` proyek hanya menerima `Y-m-d`, `d-m-Y`, atau `d/m/Y` (selain itu 422, seperti `NormalizesCompanyDates`); tanggal task dan subtask diambil apa adanya dari string sehingga nilai ber-`Z` terpotong ke tanggal UTC-nya (mundur sehari untuk tengah malam WIB) seperti cast `date` Laravel; `completed_on` di body subtask diabaikan, server mengisi `now()` saat status berubah jadi `complete` dan mempertahankan nilai lama saat kembali `incomplete`.

Rantai approval meniru tabel `approval_state`/`approval_act` di DB `sistem`. Setiap dokumen punya baris "Document Created" (penulis), state approver, lalu "Document Approved" dan "Document Rejected" (penulis, yang terakhir berisi aksi "Copy Document"):

| Dokumen | Normal, tanpa rincian | Normal, dengan rincian | Urgent |
|---|---|---|---|
| Advance | HOD, Finance, Tax, CFO | HOD, HR, Finance, CFO | HOD, CFO |
| Reimbursement | HOD, Finance, Tax, Acc (tanpa tolak), CFO | HOD, HR, Finance, Tax, Acc, CFO | HOD, CFO |
| Petty cash | HOD, Finance | HOD, HR, Finance | - |

Petty cash dibatasi total 1.000.000; di atasnya generate/submit dibalas 422. Kode dokumen memakai format api-main, mis. `PANK012610180007` (PA/PP/PC, N/U, K/N, id company, yymmdd, urutan).

Approver per workspace:

| Workspace | HOD | HR | Finance, Tax, Acc | CFO |
|---|---|---|---|---|
| PT Aglift Indonesia | Eki untuk Andi, Rizky, Fajar, Budi; Budi untuk lainnya | Nur Aisyah | Siti Rahmawati | Budi Santoso |
| PT Lift Nusantara Jaya | Eki untuk Rina, Yusuf, Bayu; Yusuf untuk Eki dan Lina | Rina Marlina | Lina Kartika | Yusuf Hidayat |

Untuk menjalankan alur sampai disetujui, kirim header `X-User-Id` milik approver state berjalan (lihat `user_id` di `{kind}_approval` pada `state_id` dokumen), dan `X-Company-Id: 2` untuk workspace kedua.

Seed per workspace (tanggal relatif, "bawahan" = user yang HOD-nya Eki):

| Jenis | Dokumen |
|---|---|
| Advance | `draft` milik sendiri dengan 3 rincian; `active` urgent; `on progress` bawahan dengan 2 rincian yang menunggu HOD Eki; `on progress` milik sendiri yang sudah lewat HOD; `approved` bawahan yang disetujui Eki; `rejected` milik sendiri (ditolak HOD, bisa disalin); `rejected` bawahan dengan rincian yang ditolak Eki; `paid` |
| Reimbursement | `draft` dengan 2 rincian; `active`; `on progress` urgent bawahan dengan 3 rincian yang menunggu HOD Eki; `on progress` bawahan yang sudah disetujui Eki di HOD; `approved` dengan 2 rincian; `rejected` milik sendiri (ditolak Finance, bisa disalin); `paid` |
| Petty cash | `draft` dengan 2 rincian; `active`; `on progress` bawahan dengan 2 rincian yang menunggu HOD Eki; `approved`; `rejected` milik sendiri dengan 2 rincian (bisa disalin); `rejected` bawahan yang ditolak Eki; `done` |

Kategori header: Kekaryawanan (`is_detail=1`), Non-Kekaryawanan (`is_detail=0`), dan di workspace pertama Operasional Proyek (`is_detail=1`). Mata uang IDR (default), USD, SGD (workspace kedua IDR dan USD). Client: 5 di workspace pertama, 3 di workspace kedua; project diambil dari daftar proyek yang ada. Di workspace pertama, tujuh advance lama milik settlement (`ADV-...`) ikut tampil sebagai `paid` lengkap dengan rincian dan riwayat approval; `ADV-...-0015` tidak punya rincian (NK) sehingga settlement baru di atasnya memakai kategori NK. Workspace kedua mendapat satu advance `paid` baru sebagai gantinya.

### Approval inbox dan settlement (staging)

- `GET /api/approvals` di staging meniru inbox api-main: hanya modul `expense`, `settlement`, `reimbursement`, `pettycash`; tanpa `status` berisi semua yang menunggu user plus riwayat keputusannya (`history_limit`, default 30), dengan `status=pending|history` berpaginasi; filter `module` dan `search`. `id` = `document_id * 10 + kode modul` (1 advance, 2 settlement, 3 reimbursement, 4 petty cash), setiap item membawa `document_id`, `module_label`, `requested_by`, `amount`, `currency`, `document_status`, `state_name` dan salinannya di `data`.
- `POST /api/approvals/{id}/approve` (`remarks?`), `POST /api/approvals/{id}/reject` (`reason?`/`remarks?`), `POST /api/approvals/{id}/action` (`action_id`), `GET /api/approvals/{id}` (item, actions, timeline, document) dan `GET /api/approvals/summary`; `approvals` di `/api/dashboard` staging memakai ringkasan yang sama. Di produksi `/api/approvals` tetap daftar approval lama.
- Settlement yang menunggu Eki (status `active`, approver Eki) ikut masuk inbox dan bisa disetujui dari sana.
- `GET /api/settlements/category-details?settlement_id=` (staging saja) mengembalikan kategori `K` bila advance settlement itu `is_detail=1`, selain itu `NK`. Di produksi 404, sehingga klien jatuh ke `GET /api/expenses/category-details`.

Permission tambahan (ditambahkan di akhir daftar supaya id lama tetap): `edit_expenses`, `delete_expenses`, `view|add|edit|delete_reimbursements`, `view|add|edit|delete_pettycashes`. Permission yang di-`--deny` membuat rute keuangan terkait membalas 403 "Permission denied"; approver tetap bisa membuka dokumen yang ia setujui walau tanpa `view_*`.

### Bukti (bill), staging

Meniru `SistemUploadService` api-main: berkas masuk "user-uploads" web sistem dan langsung tampil di web. Folder: `expense-invoice`, `reimbursement-invoice`, `pettycash-invoice`, `settlement-invoice` (bukti settlement ada per baris rincian, header tidak punya).

| Rute | Keterangan |
|---|---|
| `POST /api/{path}` | selain JSON kini juga multipart dengan field yang sama + file opsional `bill` |
| `POST /api/{path}/{id}/bill` | multipart `bill` wajib; ganti bukti draft milik sendiri (`edit_*`); 200 "Bill uploaded successfully" + header lengkap |
| `DELETE /api/{path}/{id}/bill` | hapus bukti draft, 204 (juga bila tidak ada bukti) |
| `POST /api/settlements/{id}/details` | multipart dengan `bill` opsional |
| `POST /api/settlements/details/{id}/bill` | ganti bukti rincian settlement draft; 200 + resource rincian |
| `DELETE /api/settlements/details/{id}/bill` | 204 |
| `GET /user-uploads/{folder}/{nama}` | berkas bukti (publik, tanpa token), tujuan `bill_url` |

Header finance dan rincian settlement membawa `bill` (nama acak 32 hex + ekstensi) dan `bill_url` (null bila tanpa bukti). `GET /api/approvals/{id}` untuk settlement kini menyertakan `document.settlement_detail.{count,data}` sehingga `bill_url` per rincian ikut terbaca. Validasi berkas: ekstensi dari daftar `ALLOWED_EXTENSIONS` web (tanpa `svg`), mime `text/x-php`/`application/x-php`/`text/x-shellscript` ditolak, ukuran > 10 byte dan ≤ 10 MB; galat 422 `errors.bill`, bukan draft 422 `errors.status`, tanpa file di `/bill` 422 "The bill field is required.". Berkas lama dihapus hanya bila tidak ada dokumen/rincian lain yang memakainya; salin dokumen/settlement tidak menyalin bukti.

Seed: semua reimbursement dan petty cash punya bukti (PDF/JPG), advance sebagian (termasuk draft milik Eki), rincian settlement semuanya kecuali "Transport lokal". Dengan `--backend production` rincian settlement tidak membawa `bill`, file multipart dibuang, dan rute `/bill` dibalas 404 seperti goblock sekarang.
