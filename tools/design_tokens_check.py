#!/usr/bin/env python3
"""Penjaga token desain aplikasi Swift (pasangan `test/design_tokens_test.dart` di proyek Flutter).

    python3 tools/design_tokens_check.py            # keluar 0 = bersih, 1 = ada pelanggaran
    python3 tools/design_tokens_check.py <folder>   # periksa salinan aglift/ di tempat lain

Cara membaca sumber (sama dengan penjaga Flutter):
- Semua pemeriksa bekerja pada `kode()`: komentar dan string sudah diganti spasi, jadi kurung, koma,
  tanda tanya atau nama argumen di dalam komentar / string tidak mengecoh.
- Argumen panggilan diambil dengan kurung seimbang (`argumen()`), dan nilainya dinilai menurut
  strukturnya (`daun()`): angka itu sendiri (`12`, `12.0`, `CGFloat(12)`), kedua cabang
  `syarat ? a : b` (juga yang bersarang), cadangan `??`, suku penjumlahan (`inset + 12`,
  `n * 48 - 14`) dan argumen `max` / `min`. Tidak dinilai: angka di syarat (`n > 3 ? ...`), pecahan
  (penyetelan halus), angka negatif (`.padding(-200)`), dan faktor kali / bagi (`lebar / 3`,
  `n * 48`: ukuran hasil hitungan).
- Deklarasi (`var spacing: CGFloat = 8`, parameter `spacing: CGFloat = 8`) bukan argumen dan tidak
  dinilai.
- Pembacanya diuji tiap kali skrip jalan (`uji_diri()`); uji mutasi yang lebih lengkap dijalankan di
  luar repo saat penjaga ini ditulis ulang (31 Des 2026): ulangi bila aturannya diubah.

Yang diperiksa di aglift/:
1. Ukuran huruf memakai `AppFontSize.<tingkat>`, bukan angka (kecuali replika gaya Material bawaan):
   `fontSize:`, font sistem (`.system(size:)`, `ofSize:`), font bernama (`fixedSize:`,
   `UIFont(name:size:)`, `.custom(_:size:)`) dan pembantu `AppFont.inter(...)` / `uiInter(...)`.
   Ditolak juga angka di cabang bersyarat, angka terbungkus (`CGFloat(15)`), dan token yang dijumlah
   / dikurangi angka (`AppFontSize.body + 1`), dan ukuran dasar mentah di dalam hitungan
   (`skala * 14`). Pengali di bawah 6 (`size * 0.6`) dan ukuran yang lewat variabel tidak dinilai.
2. Nilai jarak ada di skala: genap sampai 16, kelipatan 4 di atasnya (0, 1, 2 boleh). Diperiksa: tiap
   argumen `EdgeInsets.*(...)` / `EdgeInsets(top: ...)` (juga bentuk titik-singkat), `.padding(n)` /
   `.padding(.sisi, n)`, `Spacer().frame(height|width: n)`, `Spacer(minLength: n)`, dan `spacing:` /
   `runSpacing:`. Padding Flutter + garis 1 px ditulis sebagai jumlah (`12 + 1`), bukan angka ganjil.
   Angka yang memang harus di luar skala (replika bawaan Material, ruang untuk strip 3 px) diberi
   komentar `// luar-skala: <alasan>` di baris angkanya atau di baris awal panggilannya.
3. Sasaran ketuk memakai `.pressable { }`; `.onTapGesture` hanya di tempat yang terdaftar
   (penutup layar, penyerap ketukan, fokus kolom, isi yang juga digeser).
4. Nilai token di `Core/Theme/AppTokens.swift` dan warna pesan kuat di `Core/Constants/AppColors.swift`
   sama dengan tabel TOKEN / WARNA_KUAT di bawah. Tabel yang sama ada di tes Flutter: mengubah satu
   nilai berarti mengubahnya di kedua aplikasi (token, tabel ini, dan tabel di tes Flutter). Tiap
   anggota `static` di enum token harus terbaca sebagai `static let` bernilai angka (selain daftar
   `scale`); boleh berkomentar, boleh lebih dari satu baris, boleh merujuk token lain.
5. Warna pesan: varian kuat berkontras minimal 4,5:1 dengan teks putih; latar `SnackBar(` dan
   `showToast(` memakai varian kuat, juga di dalam `kondisi ? ... : ...`; toast berlatar menyetel
   `textColor` putih penuh (teks bar berlatar diputihkan `SnackBarLayer`). Latar lewat variabel
   (`CustomSnackbar`) tidak terbaca di tempat pemakaian: di berkas seperti itu `AppColors.success` /
   `error` / `warning` polos tidak boleh dipakai sama sekali.
"""
import os
import re
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'aglift')

# 1. Replika gaya Material bawaan (bukan ukuran rancangan aplikasi).
FONT_BOLEH = {
    'Core/Theme/AppTokens.swift': None,       # definisi token
    'Core/Theme/AppFont.swift': None,         # tabel TextStyle Material (bodyLarge, titleMedium, ...)
    'Shared/Components/InputField.swift': 1,  # teks isian bawaan Material (16)
    # judul pemilih tanggal Material (32)
    'Features/MyTask/Screens/TaskFormScreen.swift': 1,
    'Features/MyTask/Widgets/EditTaskSheet.swift': 1,
    'Features/MyTask/Widgets/SubTask/SubTaskCreateSheet.swift': 1,
    'Features/MyTask/Widgets/TaskFilterSheet.swift': 1,
    'Features/Project/Screens/ProjectFormScreen.swift': 1,
    'Features/Project/Widgets/ProjectFilterSheet.swift': 1,
    'Features/Ticket/Widgets/TicketFilterSheet.swift': 1,
}

# 1. Angka mentah di font sistem / font bernama yang boleh per berkas.
FONT_SISTEM_BOLEH = {
    'Shared/Components/ScaffoldMessenger.swift': 1,  # toast = replika toast Android (16)
}
# 1. Panggilan font (polanya berakhir di `(`) dan argumen ukurannya; None = argumen pertama.
FONT_PANGGILAN = [
    (re.compile(r'\.system\('), 'size'),
    (re.compile(r'(?:\bUIFont|\.custom)\('), 'size'),
    (re.compile(r'\b(?:inter|uiInter)\('), None),  # pembantu AppFont
]
FONT_LABEL = re.compile(r'\b(?:ofSize|fixedSize):')
FONT_UKURAN = re.compile(r'\bfontSize:')

# 3. Jumlah `.onTapGesture` yang boleh per berkas.
KETUK_BOLEH = {
    'App/Navigation/Presenter.swift': 3,                              # penutup lembar / dialog
    'Features/Auth/Widgets/TwoFactorPanel.swift': 1,                  # fokus kolom kode
    'Features/Dashboard/Screens/DashboardScreen.swift': 1,            # penutup menu putar
    'Features/MyTask/Screens/TaskDetailScreen.swift': 1,              # penutup menu
    'Features/MyTask/Widgets/TaskCard.swift': 1,                      # penutup menu
    'Features/MyTask/Screens/MyTaskScreen.swift': 1,                  # fokus kolom cari
    'Features/MyTask/Widgets/TaskInputWidgets.swift': 1,              # fokus kolom komentar
    'Features/Ticket/Screens/TicketDetailScreen.swift': 1,            # fokus kolom balasan
    'Features/MyTask/Widgets/ActivityTab/SwipeActivityTile.swift': 1,  # ketuk + geser
    'Features/Settlement/Widgets/SettlementDetailForm.swift': 1,      # penyerap ketukan
    'Shared/Components/InputField.swift': 1,                          # fokus kolom
    'Shared/Components/MaterialControls.swift': 2,                    # sakelar (ketuk + seret), penutup menu
    'Shared/Components/ScaffoldMessenger.swift': 2,                   # snackbar / toast
    'Shared/Components/Pressable.swift': 2,                           # pelaksananya sendiri
}

# 4. Nilai token. SAMA dengan tes 'nilai token sama dengan tabel bersama' di
#    `test/design_tokens_test.dart` (proyek Flutter); durasi di sini dalam detik.
TOKEN = {
    'AppFontSize': {'micro': 10, 'caption': 11, 'small': 12, 'body': 14, 'title': 16, 'heading': 18,
                    'display': 22, 'hero': 26},
    'AppSpacing': {'s2': 2, 's4': 4, 's6': 6, 's8': 8, 's10': 10, 's12': 12, 's14': 14, 's16': 16, 's20': 20,
                   's24': 24, 's32': 32, 's40': 40, 's48': 48,
                   'screen': 16, 'card': 16, 'cardGap': 12, 'section': 24, 'sheet': 20},
    'AppRadius': {'xs': 4, 'sm': 8, 'md': 12, 'lg': 16, 'xl': 20, 'pill': 999},
    'AppMotion': {'press': 0.09, 'fast': 0.15, 'base': 0.2, 'slow': 0.3, 'pressedScale': 0.97,
                  'pressedOpacity': 0.6},
    'AppTouch': {'min': 48, 'trailingZone': 36},
}
# Anggota enum token yang bukan angka.
TOKEN_BUKAN_ANGKA = {'AppFontSize': {'scale'}, 'AppSpacing': {'scale'}}
WARNA_KUAT = {'successStrong': 0x2E7D32, 'warningStrong': 0xB85C00, 'errorStrong': 0xD32F2F}
KONTRAS_MIN = 4.5

# 2. Panggilan yang tiap argumennya nilai jarak. Polanya berakhir di `(`.
JARAK_BLOK = [
    re.compile(r'EdgeInsets\.(?:all|symmetric|only|fromLTRB)\('),
    re.compile(r'EdgeInsets\((?=\s*top:)'),
]
# 2. Bentuk titik-singkat (`.all(8)`, `.symmetric(horizontal: 6, vertical: 2)`): dinilai bila menjadi
#    nilai `.padding(...)` atau argumen `padding:` / `margin:` / `contentPadding:`, juga di dalam cabang
#    bersyarat (`ada ? .symmetric(...) : .zero`).
JARAK_SINGKAT = re.compile(r'\.(?:all|symmetric|only|fromLTRB)\(')
JARAK_NAMA = re.compile(r'\b(?:padding|margin|contentPadding):')
# 2. Celah: satu nilai.
CELAH_FRAME = re.compile(r'\bSpacer\(\)\s*\.frame\(')  # satu argumen `height:` / `width:`
CELAH_SPACER = re.compile(r'\bSpacer\(')               # satu argumen `minLength:`
CELAH_PADDING = re.compile(r'\.padding\(')             # .padding(n), .padding(.sisi, n), .padding([.a, .b], n)
CELAH_NAMA = re.compile(r'\b(?:spacing|runSpacing):')
LUAR_SKALA = re.compile(r'//\s*luar-skala:\s*\S')
# 5.
PESAN = re.compile(r'(?<!func )\b(SnackBar|showToast)\(')
WARNA_POLOS = re.compile(r'AppColors\.(success|error|warning)\b')
PUTIH = re.compile(r'(?:Colors?)?\.white')  # putih penuh; bukan .white.withValues(...), bukan bersyarat

BUKA, TUTUP = '([{', ')]}'
AWAL_LEWAT = re.compile(r'//|/\*|#*"')
STRING_MENTAH = re.compile(r'#+"')
BATAS_KOMENTAR = re.compile(r'/\*|\*/')
BUKAN_BARIS_BARU = re.compile(r'[^\n]')
NAMA_ARGUMEN = re.compile(r'\s*(\w+)\s*:')
DEKLARASI = re.compile(r'\b(?:var|let)\s+$')
# Pembungkus yang nilainya tetap nilai argumennya: `CGFloat(12)`, `max(a, 12)`.
PEMBUNGKUS = re.compile(r'(?:CGFloat|Double|Float|Int|(?:Swift\.)?(?:max|min))\(')
ANGKA_BULAT = re.compile(r'([0-9]+)(?:\.0+)?')       # jarak: bulat, tak negatif
ANGKA = re.compile(r'[-+]?[0-9]+(?:\.[0-9]+)?')      # ukuran huruf: angka apa pun
# Angka 6 ke atas di dalam hitungan (`skala * 14`) = ukuran dasar mentah; di bawahnya pengali (`s * 0.6`).
ANGKA_BESAR = re.compile(r'(?<![\w.])(?:[6-9]|[1-9][0-9]+)(?:\.[0-9]+)?(?![\w.])')
AWAL_ANGKA = re.compile(r'\s*[0-9]')


def di_skala(v):
    return v <= 2 or (v % 2 == 0 if v <= 16 else v % 4 == 0)


# --- Pembaca sumber ---------------------------------------------------------------------------------

def akhir_komentar(teks, i):
    """Indeks sesudah `*/` penutup komentar blok yang mulai di `i` (komentar blok Swift bisa bersarang)."""
    dalam = 0
    for m in BATAS_KOMENTAR.finditer(teks, i):
        dalam += 1 if m.group(0) == '/*' else -1
        if dalam == 0:
            return m.end()
    return len(teks)


def akhir_string(teks, i):
    """Indeks sesudah penutup string yang mulai di `i` (`"`, `\"\"\"`, atau `#"` mentah)."""
    n = len(teks)
    pagar = 0
    while teks[i + pagar] == '#':
        pagar += 1
    j = i + pagar
    tiga = teks.startswith('"""', j)
    j += 3 if tiga else 1
    tutup = ('"""' if tiga else '"') + '#' * pagar
    lolos = '\\' + '#' * pagar  # di string mentah `\` biasa bukan tanda lolos; yang berlaku `\#`
    while j < n:
        if teks.startswith(lolos, j):
            j += len(lolos)
            if j < n and teks[j] == '(':
                # Interpolasi: isinya kode (boleh memuat string) sampai `)` pasangannya.
                dalam = 0
                while j < n:
                    c = teks[j]
                    if c == '"' or (c == '#' and STRING_MENTAH.match(teks, j)):
                        j = akhir_string(teks, j)
                        continue
                    if c == '(':
                        dalam += 1
                    elif c == ')':
                        dalam -= 1
                        if dalam == 0:
                            j += 1
                            break
                    j += 1
            else:
                j += 1
        elif teks.startswith(tutup, j):
            return j + len(tutup)
        elif not tiga and teks[j] == '\n':
            return j  # string satu baris yang tidak ditutup: berhenti di akhir baris
        else:
            j += 1
    return n


def kode(teks):
    """Sumber Swift dengan komentar dan string literal diganti spasi; panjang dan nomor baris tetap.

    Paham `//`, `/* */` bersarang, string biasa, tiga kutip, string mentah (`#"..."#`), dan
    interpolasi `\\(...)` (yang boleh memuat string). Literal regex `/.../` tidak dikenali.
    """
    keluar, i, n = [], 0, len(teks)
    while True:
        m = AWAL_LEWAT.search(teks, i)
        if not m:
            keluar.append(teks[i:])
            break
        a = m.start()
        if m.group(0) == '//':
            b = teks.find('\n', a)
            b = n if b < 0 else b
        elif m.group(0) == '/*':
            b = akhir_komentar(teks, a)
        else:
            b = akhir_string(teks, a)
        keluar.append(teks[i:a])
        keluar.append(BUKAN_BARIS_BARU.sub(' ', teks[a:b]))
        i = b
    return ''.join(keluar)


def penutup(k, buka):
    """Indeks kurung penutup pasangan kurung pembuka di `buka`; -1 bila tidak ada."""
    dalam = 0
    for i in range(buka, len(k)):
        c = k[i]
        if c in BUKA:
            dalam += 1
        elif c in TUTUP:
            dalam -= 1
            if dalam == 0:
                return i
    return -1


def akhir_nilai(k, awal):
    """Indeks akhir nilai yang mulai di `awal`: koma tingkat atas atau kurung penutup panggilannya."""
    dalam = 0
    for i in range(awal, len(k)):
        c = k[i]
        if c in BUKA:
            dalam += 1
        elif c in TUTUP:
            if dalam == 0:
                return i
            dalam -= 1
        elif c == ',' and dalam == 0:
            return i
    return len(k)


def argumen(k, buka, tutup):
    """Argumen tingkat atas panggilan `k[buka..tutup]` (`(` ... `)`): (nama | None, awal, akhir nilai)."""
    hasil, i = [], buka + 1
    while i < tutup:
        b = min(akhir_nilai(k, i), tutup)
        m = NAMA_ARGUMEN.match(k, i, b)
        a = m.end() if m else i
        if m or k[a:b].strip():
            hasil.append((m.group(1) if m else None, a, b))
        i = b + 1
    return hasil


def nilai_bernama(k, buka, tutup, nama):
    """Rentang nilai argumen `nama:` milik panggilan itu sendiri, bukan milik view di dalamnya."""
    for n, a, b in argumen(k, buka, tutup):
        if n == nama:
            return a, b
    return None


def deklarasi(k, i):
    """Apakah nama di indeks `i` dideklarasikan (`var spacing: CGFloat = 8`), bukan argumen."""
    return DEKLARASI.search(k, max(0, i - 16), i) is not None


def rapikan(k, a, b):
    """Rentang tanpa spasi tepi dan tanpa kurung pembungkus."""
    while True:
        while a < b and k[a].isspace():
            a += 1
        while b > a and k[b - 1].isspace():
            b -= 1
        if b - a >= 2 and k[a] == '(' and penutup(k, a) == b - 1:
            a, b = a + 1, b - 1
        else:
            return a, b


def pisah(k, a, b, pemisah):
    """Rentang potongan `k[a:b]` di antara `pemisah` tingkat atas."""
    hasil, dalam, awal, i = [], 0, a, a
    while i < b:
        c = k[i]
        if c in BUKA:
            dalam += 1
        elif c in TUTUP:
            dalam -= 1
        elif dalam == 0 and k.startswith(pemisah, i):
            hasil.append((awal, i))
            i += len(pemisah)
            awal = i
            continue
        i += 1
    hasil.append((awal, b))
    return hasil


def ternary(k, a, b):
    """Letak `?` dan `:` ekspresi bersyarat tingkat atas di `k[a:b]`; None bila bukan.

    `?` ternary Swift didahului spasi; `x?.y`, `T?`, `as?` menempel pada kata sebelumnya, `??` dilewati.
    """
    dalam, tanya, bersarang, i = 0, None, 0, a
    while i < b:
        c = k[i]
        if c in BUKA:
            dalam += 1
        elif c in TUTUP:
            dalam -= 1
        elif dalam == 0 and c == '?':
            if k.startswith('??', i):
                i += 2
                continue
            if i > a and k[i - 1].isspace():
                if tanya is None:
                    tanya = i
                else:
                    bersarang += 1
        elif dalam == 0 and c == ':' and tanya is not None:
            if bersarang == 0:
                return tanya, i
            bersarang -= 1
        i += 1
    return None


def suku(k, a, b):
    """Rentang suku-suku `k[a:b]` di antara `+` / `-` biner tingkat atas."""
    hasil, dalam, awal = [], 0, a
    for i in range(a, b):
        c = k[i]
        if c in BUKA:
            dalam += 1
        elif c in TUTUP:
            dalam -= 1
        elif dalam == 0 and c in '+-':
            sebelum = k[awal:i].rstrip()
            # Tanda di depan suku (minus uner) bukan pemisah.
            if not sebelum or sebelum[-1] in '*/%<>=!&|?:,+-~^':
                continue
            hasil.append((awal, i))
            awal = i + 1
    hasil.append((awal, b))
    return hasil


def daun(k, a, b):
    """Rentang ekspresi yang berperan sebagai NILAI di `k[a:b]` (lihat penjelasan di kepala berkas)."""
    a, b = rapikan(k, a, b)
    t = ternary(k, a, b)
    if t:
        return daun(k, t[0] + 1, t[1]) + daun(k, t[1] + 1, b)
    bagian = pisah(k, a, b, '??')
    if len(bagian) > 1:
        return [d for x, y in bagian for d in daun(k, x, y)]
    bagian = suku(k, a, b)
    if len(bagian) > 1:
        return [d for x, y in bagian for d in daun(k, x, y)]
    m = PEMBUNGKUS.match(k, a, b)
    if m and penutup(k, m.end() - 1) == b - 1:
        return [d for _, x, y in argumen(k, m.end() - 1, b - 1) for d in daun(k, x, y)]
    return [(a, b)]


def berangka(k, a, b):
    """Apakah nilai ukuran huruf `k[a:b]` memuat angka mentah."""
    return AWAL_ANGKA.match(k, a, b) is not None or any(
        ANGKA.fullmatch(k, x, y) or ANGKA_BESAR.search(k, x, y) for x, y in daun(k, a, b))


def pernyataan(k, a, b):
    """Rentang pernyataan tingkat atas di `k[a:b]`: dipisah baris baru / `;` di luar kurung.

    Baris yang berakhir dengan `=`, operator atau koma disambung dengan baris berikutnya, begitu pula
    baris yang mulai dengan operator.
    """
    kasar, dalam, awal = [], 0, a
    for i in range(a, b):
        c = k[i]
        if c in BUKA:
            dalam += 1
        elif c in TUTUP:
            dalam -= 1
        elif dalam == 0 and c in '\n;':
            isi = k[awal:i].strip()
            if c == '\n' and isi and isi[-1] in '=+-*/%,':
                continue
            if isi:
                kasar.append((awal, i))
            awal = i + 1
    if k[awal:b].strip():
        kasar.append((awal, b))
    hasil = []
    for x, y in kasar:
        if hasil and k[x:y].lstrip()[:1] in tuple('=+-*/%.?:'):
            hasil[-1] = (hasil[-1][0], y)
        else:
            hasil.append((x, y))
    return hasil


# --- Pemeriksa --------------------------------------------------------------------------------------

def kontras_putih(rgb):
    def kanal(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    terang = 0.2126 * kanal(rgb >> 16 & 255) + 0.7152 * kanal(rgb >> 8 & 255) + 0.0722 * kanal(rgb & 255)
    return 1.05 / (terang + 0.05)


def baca(rel):
    p = os.path.join(ROOT, rel)
    return open(p, encoding='utf-8').read() if os.path.exists(p) else None


def nomor(k, i):
    return k.count('\n', 0, i) + 1


def periksa_token(salah):
    berkas = 'Core/Theme/AppTokens.swift'
    teks = baca(berkas)
    if teks is None:
        salah.append(f'{berkas}: berkas token tidak ada')
        return
    k = kode(teks)
    ada = {}
    kelompok = re.compile(r'^[ \t]*(?:(?:public|internal|fileprivate|private|final)\s+)*'
                          r'(?:enum|struct|class|extension)\s+(\w+)[^{\n]*\{', re.M)
    anggota = re.compile(r'static let (\w+)(?:\s*:\s*[\w.\[\]<>? ]+?)?\s*=\s*(.+)')
    for g in kelompok.finditer(k):
        buka = g.end() - 1
        tutup = penutup(k, buka)
        if tutup < 0:
            salah.append(f'{berkas}:{nomor(k, buka)}: {g.group(1)} tidak tertutup')
            continue
        kini = ada.setdefault(g.group(1), {})
        bukan_angka = TOKEN_BUKAN_ANGKA.get(g.group(1), set())
        for a, b in pernyataan(k, buka + 1, tutup):
            isi = ' '.join(k[a:b].split())
            if not isi.startswith('static '):
                continue
            m = anggota.fullmatch(isi)
            nama, nilai = (m.group(1), m.group(2).strip()) if m else (None, '')
            angka = kini.get(nilai)
            if angka is None:
                try:
                    angka = float(nilai)
                except ValueError:
                    angka = None
            if nama and angka is not None:
                kini[nama] = angka
            elif nama not in bukan_angka:
                no = nomor(k, a + len(k[a:b]) - len(k[a:b].lstrip()))
                salah.append(f'{berkas}:{no}: baris token tidak terbaca penjaga ({isi}) '
                             '-> tulis sebagai satu angka, atau perbarui penjaga')
    for nama_kelompok in sorted(set(ada) - set(TOKEN)):
        if ada[nama_kelompok]:
            salah.append(f'{berkas}: kelompok token {nama_kelompok} belum ada di tabel TOKEN '
                         '(tambahkan di sini dan di tes Flutter)')
    for nama_kelompok, harap in TOKEN.items():
        nyata = ada.get(nama_kelompok, {})
        for nama in sorted(set(harap) | set(nyata)):
            if nama not in nyata:
                salah.append(f'{berkas}: {nama_kelompok}.{nama} tidak ada (tabel: {harap[nama]})')
            elif nama not in harap:
                salah.append(f'{berkas}: {nama_kelompok}.{nama} = {nyata[nama]:g} belum ada di tabel TOKEN '
                             '(tambahkan di sini dan di tes Flutter)')
            elif abs(nyata[nama] - harap[nama]) > 1e-9:
                salah.append(f'{berkas}: {nama_kelompok}.{nama} = {nyata[nama]:g}, tabel bersama '
                             f'Flutter + Swift = {harap[nama]:g}')

    k = kode(baca('Core/Constants/AppColors.swift') or '')
    for nama, harap in WARNA_KUAT.items():
        m = re.search(r'static let %s = Color\(hex: 0xFF([0-9A-Fa-f]{6})\)' % nama, k)
        if not m:
            salah.append(f'Core/Constants/AppColors.swift: {nama} tidak ditemukan')
            continue
        rgb = int(m.group(1), 16)
        if rgb != harap:
            salah.append(f'Core/Constants/AppColors.swift: {nama} = {rgb:06X}, tabel bersama Flutter + Swift = {harap:06X}')
        if kontras_putih(rgb) < KONTRAS_MIN:
            salah.append(f'Core/Constants/AppColors.swift: {nama} {rgb:06X} hanya {kontras_putih(rgb):.2f}:1 '
                         f'dengan teks putih (minimal {KONTRAS_MIN})')


def periksa_huruf(rel, k, salah):
    boleh = FONT_BOLEH.get(rel, 0)
    if boleh is None:
        return
    mentah = []
    for m in FONT_UKURAN.finditer(k):
        if not deklarasi(k, m.start()) and berangka(k, m.end(), akhir_nilai(k, m.end())):
            mentah.append(nomor(k, m.start()))
    if len(mentah) > boleh:
        salah.append(f'{rel}: fontSize angka mentah di baris {mentah} (boleh {boleh}) -> pakai AppFontSize')

    sistem = set()
    for rx, nama in FONT_PANGGILAN:
        for m in rx.finditer(k):
            buka = m.end() - 1
            tutup = penutup(k, buka)
            if tutup < 0:
                continue
            bagian = argumen(k, buka, tutup)
            if nama is None:
                nilai = [(a, b) for n, a, b in bagian[:1] if n is None]
            else:
                nilai = [(a, b) for n, a, b in bagian if n == nama]
            if any(berangka(k, a, b) for a, b in nilai):
                sistem.add(nomor(k, m.start()))
    for m in FONT_LABEL.finditer(k):
        if berangka(k, m.end(), akhir_nilai(k, m.end())):
            sistem.add(nomor(k, m.start()))
    boleh = FONT_SISTEM_BOLEH.get(rel, 0)
    if len(sistem) > boleh:
        salah.append(f'{rel}: ukuran font sistem berangka di baris {sorted(sistem)} '
                     f'(boleh {boleh}) -> pakai AppFontSize')


def periksa_jarak(rel, teks, k, baris, salah):
    terlapor = set()

    def periksa(a, b, mulai, akhir, singkat=False, angka=True):
        """Nilai jarak di `k[a:b]`; `mulai..akhir` = panggilannya (komentar luar-skala + tampilan).

        `singkat`: daun berbentuk titik-singkat ikut dibuka; `angka`: angka polos ikut dinilai.
        """
        for x, y in daun(k, a, b):
            m = JARAK_SINGKAT.match(k, x, y) if singkat else None
            if m and penutup(k, m.end() - 1) == y - 1:
                for _, p, q in argumen(k, m.end() - 1, y - 1):
                    periksa(p, q, mulai, akhir)
                continue
            m = ANGKA_BULAT.fullmatch(k, x, y) if angka else None
            if not m or di_skala(int(m.group(1))) or x in terlapor:
                continue
            no = nomor(k, x)
            if LUAR_SKALA.search(baris[no - 1]) or LUAR_SKALA.search(baris[nomor(k, mulai) - 1]):
                continue
            terlapor.add(x)
            tampil = ' '.join(teks[mulai:akhir].split())[:60]
            salah.append(f'{rel}:{no}: jarak {m.group(1)} di luar skala ({tampil})')

    def blok(m):
        """(tutup, argumen) panggilan yang polanya berakhir di `(`; None bila tidak berpasangan."""
        buka = m.end() - 1
        tutup = penutup(k, buka)
        if tutup < 0:
            salah.append(f'{rel}:{nomor(k, m.start())}: {m.group(0)} tidak terbaca penjaga '
                         '(kurung tidak berpasangan)')
            return None
        return tutup, argumen(k, buka, tutup)

    for rx in JARAK_BLOK:
        for m in rx.finditer(k):
            b = blok(m)
            if b:
                for _, x, y in b[1]:
                    periksa(x, y, m.start(), b[0] + 1)
    for m in CELAH_FRAME.finditer(k):
        b = blok(m)
        if b and len(b[1]) == 1 and b[1][0][0] in ('height', 'width'):
            periksa(b[1][0][1], b[1][0][2], m.start(), b[0] + 1)
    for m in CELAH_SPACER.finditer(k):
        b = blok(m)
        if b and len(b[1]) == 1 and b[1][0][0] == 'minLength':
            periksa(b[1][0][1], b[1][0][2], m.start(), b[0] + 1)
    for m in CELAH_PADDING.finditer(k):
        b = blok(m)
        if not b:
            continue
        bagian = b[1]
        if len(bagian) == 1 and bagian[0][0] is None:
            periksa(bagian[0][1], bagian[0][2], m.start(), b[0] + 1, singkat=True)
        elif len(bagian) == 2 and bagian[0][0] is None and k[bagian[0][1]:bagian[0][2]].lstrip()[:1] in ('.', '['):
            periksa(bagian[1][1], bagian[1][2], m.start(), b[0] + 1)
    for m in JARAK_NAMA.finditer(k):
        if not deklarasi(k, m.start()):
            akhir = akhir_nilai(k, m.end())
            periksa(m.end(), akhir, m.start(), akhir, singkat=True, angka=False)
    for m in CELAH_NAMA.finditer(k):
        if not deklarasi(k, m.start()):
            akhir = akhir_nilai(k, m.end())
            periksa(m.end(), akhir, m.start(), akhir)


def periksa_pesan(rel, k, salah):
    lewat_variabel = False
    for m in PESAN.finditer(k):
        no = nomor(k, m.start())
        buka = m.end() - 1
        tutup = penutup(k, buka)
        if tutup < 0:
            salah.append(f'{rel}:{no}: {m.group(1)}( tidak terbaca penjaga (kurung tidak berpasangan)')
            continue
        # Hanya pesan yang menyetel latar, dan yang dinilai hanya nilai latarnya.
        latar = nilai_bernama(k, buka, tutup, 'backgroundColor')
        if latar is None:
            continue
        nilai = k[latar[0]:latar[1]]
        polos = sorted({w.group(0) for w in WARNA_POLOS.finditer(nilai)})
        if polos:
            salah.append(f'{rel}:{no}: latar pesan {", ".join(polos)} -> pakai varian Strong (teks putih)')
        if re.fullmatch(r'\s*\w+\s*', nilai):
            lewat_variabel = True
        if m.group(1) == 'showToast':
            warna = nilai_bernama(k, buka, tutup, 'textColor')
            if not warna or not PUTIH.fullmatch(k[warna[0]:warna[1]].strip()):
                salah.append(f'{rel}:{no}: toast berlatar warna tanpa textColor: .white')
    if lewat_variabel:
        for w in WARNA_POLOS.finditer(k):
            salah.append(f'{rel}:{nomor(k, w.start())}: {w.group(0)} di berkas yang latar pesannya lewat '
                         f'variabel (tidak bisa ditelusuri penjaga) -> pakai {w.group(0)}Strong, atau '
                         'pindahkan pemakaian yang bukan latar pesan ke berkas lain')


def uji_diri(salah):
    """Pembaca sumber diuji tiap kali penjaga jalan: kalau salah baca, pemeriksa diam-diam melewatkan
    pelanggaran. Tiap bentuk yang pernah mengecohnya dipaku di sini."""
    def rapat(s):
        return ' '.join(kode(s).split())

    def nama(s):
        return [n for n, _, _ in argumen(s, 0, len(s) - 1)]

    def nilai(e):
        cocok = [ANGKA_BULAT.fullmatch(e, x, y) for x, y in daun(e, 0, len(e))]
        return [int(m.group(1)) for m in cocok if m]

    kasus = [
        (rapat('a() // b(")\nc()'), 'a() c()'),
        (rapat('a(/* x /* y */ ) */ 1)'), 'a( 1)'),
        (rapat('f("\\(n > 0 ? "(" : "")x", 2)'), 'f( , 2)'),
        (rapat('f(#"a("b)"#, 2)'), 'f( , 2)'),
        (rapat('f("""\n a "b" (\n """, 2)'), 'f( , 2)'),
        (kode('a /* x\ny */ b').count('\n'), 1),
        (nama('(m, style: s, color: [true: a, false: b][ok])'), [None, 'style', 'color']),
        (nama('(content: { Text(x) }, backgroundColor: a ? b : c)'), ['content', 'backgroundColor']),
        (nilai('12'), [12]), (nilai('12.0'), [12]), (nilai('1.5'), []), (nilai('-200'), []),
        (nilai('a ? 8 : n > 5 ? 7 : 4'), [8, 7, 4]),
        (nilai('g ?? 13'), [13]),
        (nilai('x as? CGFloat ?? 12'), [12]),
        (nilai('inset + 13'), [13]),
        (nilai('CGFloat(n) * 48 - 14'), [14]),
        (nilai('max(13, x)'), [13]),
        (nilai('CGFloat(13)'), [13]),
        (nilai('lebar ? w / 3 : 12'), [12]),
        (nilai('n * 48'), []),
    ]
    for i, (nyata, harap) in enumerate(kasus, 1):
        if nyata != harap:
            salah.append(f'tools/design_tokens_check.py: uji diri pembaca #{i} gagal: {nyata!r}, seharusnya {harap!r}')


def main():
    salah = []
    uji_diri(salah)
    periksa_token(salah)
    for d, ds, fs in os.walk(ROOT):
        ds.sort()
        for f in sorted(fs):
            if not f.endswith('.swift'):
                continue
            p = os.path.join(d, f)
            rel = os.path.relpath(p, ROOT)
            teks = open(p, encoding='utf-8').read()
            k = kode(teks)

            periksa_huruf(rel, k, salah)
            if rel != 'Core/Theme/AppTokens.swift':
                periksa_jarak(rel, teks, k, teks.split('\n'), salah)

            ketuk = len(re.findall(r'\.onTapGesture\s*[({]', k))
            if ketuk > KETUK_BOLEH.get(rel, 0):
                salah.append(f'{rel}: {ketuk} .onTapGesture (boleh {KETUK_BOLEH.get(rel, 0)}) -> pakai .pressable {{ }}')

            periksa_pesan(rel, k, salah)

    for s in salah:
        print(s)
    print(f'{len(salah)} pelanggaran' if salah else 'token desain: bersih')
    return 1 if salah else 0


if __name__ == '__main__':
    sys.exit(main())
