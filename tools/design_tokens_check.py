#!/usr/bin/env python3
"""Penjaga token desain aplikasi Swift (pasangan `test/design_tokens_test.dart` di proyek Flutter).

    python3 tools/design_tokens_check.py        # keluar 0 = bersih, 1 = ada pelanggaran

Yang diperiksa di aglift/:
1. Ukuran huruf memakai `AppFontSize.<tingkat>`, bukan angka (kecuali replika gaya Material bawaan).
2. Nilai jarak ada di skala: genap sampai 16, kelipatan 4 di atasnya (0, 1, 2 dan pecahan boleh).
   Padding Flutter + garis 1 px ditulis sebagai jumlah (`12 + 1`), bukan angka ganjil. Angka yang memang harus
   di luar skala (replika bawaan Material, ruang untuk strip 3 px) diberi komentar `// luar-skala: <alasan>`
   di baris yang sama.
3. Sasaran ketuk memakai `.pressable { }`; `.onTapGesture` hanya di tempat yang terdaftar
   (penutup layar, penyerap ketukan, fokus kolom, isi yang juga digeser).
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'aglift')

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

# 3. Jumlah `.onTapGesture` yang boleh per berkas.
KETUK_BOLEH = {
    'App/Navigation/Presenter.swift': 3,                              # penutup lembar / dialog
    'Features/Dashboard/Screens/DashboardScreen.swift': 2,            # penutup menu putar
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

ANGKA = re.compile(r'(?<![\w.\-])([0-9]+)(?![\w.])')
JARAK = [
    re.compile(r'EdgeInsets\.(?:all|symmetric|only|fromLTRB)\(([^()]*)\)'),
    re.compile(r'(?:\.padding\(\s*|\bpadding:\s*|\bmargin:\s*|\bcontentPadding:\s*)\.(?:all|symmetric|only|fromLTRB)\(([^()]*)\)'),
    re.compile(r'EdgeInsets\((top:[^()]*)\)'),
    re.compile(r'Spacer\(\)\.frame\(\s*(?:height|width):\s*([0-9]+)\s*\)'),
    re.compile(r'\b(?:spacing|runSpacing):\s*([0-9]+)\b(?!\.)'),
    re.compile(r'\.padding\(\s*([0-9]+)\s*\)'),
    re.compile(r'\.padding\(\s*\.[a-zA-Z]+,\s*([0-9]+)\s*\)'),
    re.compile(r'\.padding\(\s*\[[^\]]*\],\s*([0-9]+)\s*\)'),
]


def di_skala(v):
    return v <= 2 or (v % 2 == 0 if v <= 16 else v % 4 == 0)


def main():
    salah = []
    for d, _, fs in os.walk(ROOT):
        for f in sorted(fs):
            if not f.endswith('.swift'):
                continue
            p = os.path.join(d, f)
            rel = os.path.relpath(p, ROOT)
            teks = open(p, encoding='utf-8').read()
            baris = teks.split('\n')

            if FONT_BOLEH.get(rel, 0) is not None:
                mentah = [i + 1 for i, l in enumerate(baris) if re.search(r'fontSize:\s*[0-9]', l)]
                if len(mentah) > FONT_BOLEH.get(rel, 0):
                    salah.append(f'{rel}: fontSize angka mentah di baris {mentah} (boleh {FONT_BOLEH.get(rel, 0)}) -> pakai AppFontSize')

            if rel != 'Core/Theme/AppTokens.swift':
                for rx in JARAK:
                    for m in rx.finditer(teks):
                        no = teks.count('\n', 0, m.start()) + 1
                        if '// luar-skala:' in baris[no - 1]:
                            continue
                        for n in ANGKA.finditer(m.group(1)):
                            if not di_skala(int(n.group(1))):
                                salah.append(f'{rel}:{no}: jarak {n.group(1)} di luar skala ({m.group(0)[:60]})')

            ketuk = len(re.findall(r'\.onTapGesture\s*[({]', teks))
            if ketuk > KETUK_BOLEH.get(rel, 0):
                salah.append(f'{rel}: {ketuk} .onTapGesture (boleh {KETUK_BOLEH.get(rel, 0)}) -> pakai .pressable {{ }}')

    for s in salah:
        print(s)
    print(f'{len(salah)} pelanggaran' if salah else 'token desain: bersih')
    return 1 if salah else 0


if __name__ == '__main__':
    sys.exit(main())
