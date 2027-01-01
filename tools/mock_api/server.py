"""Mock backend for the Aglift Flutter app and its SwiftUI port.

Python 3.11+ standard library only. Serves the Laravel "api-aglift" contract under /api on
http://127.0.0.1:8000 with deterministic Indonesian sample data (relative to the start date)
held in memory. See README.md for endpoints, credentials and options.
"""

import argparse
import json
import mimetypes
import os
import re
import struct
import sys
import threading
import time as _time
import uuid
import zlib
from datetime import date, datetime, time, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, quote, unquote, urlencode, urlsplit

HOST = "127.0.0.1"
PORT = 8000
BASE_URL = "http://127.0.0.1:8000"
DATE_STYLE = "laravel"
DENIED = set()
BACKEND = "production"
MISSING = []
SISTEM_URL = None
BILL_STORAGE = True
SINGLE_WORKSPACE = False
TWO_FACTOR_TTL = 600
TWO_FACTOR_ACCOUNTS = {
    "2fa@aglift.app": ["totp", "recovery_code", "email"],
    "2fa-totp@aglift.app": ["totp", "recovery_code"],
    "2fa-email@aglift.app": ["email"],
    "2fa-email-pulih@aglift.app": ["email", "recovery_code"],
}
TWO_FACTOR_TOTP = "123456"
TWO_FACTOR_EMAIL_CODE = "654321"
TWO_FACTOR_RECOVERY_START = ("PULIH-0001", "PULIH-0002", "PULIH-0003")
TWO_FACTOR_RECOVERY = set(TWO_FACTOR_RECOVERY_START)
TWO_FACTOR_MAGIC = {
    "401401": (401, "Sesi verifikasi sudah tidak berlaku. Silakan login ulang."),
    "429429": (429, "Too Many Attempts."),
    "500500": (500, "Server Error"),
    "503503": (503, "Verifikasi dua langkah belum dikonfigurasi di server."),
}
TWO_FACTOR = {}
DELAYS = []
APP_VERSION = {}
APP_VERSION_START = {}
APP_VERSION_ARGS = [
    ("latest_android", "--app-latest-version-android", "APP_VERSION_LATEST_ANDROID"),
    ("latest_ios", "--app-latest-version-ios", "APP_VERSION_LATEST_IOS"),
    ("android_url", "--app-android-url", "APP_ANDROID_URL"),
    ("ios_url", "--app-ios-url", "APP_IOS_URL"),
    ("notes", "--app-notes", "APP_UPDATE_NOTES"),
]
APP_VERSION_FORCE = {
    "latest_android": "9.9.9", "latest_ios": "9.9.9",
    "android_url": "https://play.google.com/store/apps/details?id=com.aglift.sistem_aglift",
    "ios_url": "https://apps.apple.com/app/id0000000000",
}
LOCAL_TZ = datetime.now().astimezone().tzinfo
LOCK = threading.RLock()
STATE = None

PERMISSIONS = [
    ("view_tasks", "tasks"), ("add_tasks", "tasks"), ("edit_tasks", "tasks"), ("delete_tasks", "tasks"),
    ("create_unassigned_tasks", "tasks"), ("change_status", "tasks"), ("task_labels", "tasks"),
    ("view_sub_tasks", "tasks"), ("add_sub_tasks", "tasks"), ("edit_sub_tasks", "tasks"),
    ("delete_sub_tasks", "tasks"),
    ("view_task_comments", "tasks"), ("add_task_comments", "tasks"), ("edit_task_comments", "tasks"),
    ("delete_task_comments", "tasks"),
    ("view_task_notes", "tasks"), ("add_task_notes", "tasks"), ("edit_task_notes", "tasks"),
    ("delete_task_notes", "tasks"),
    ("view_task_files", "tasks"), ("add_task_files", "tasks"), ("delete_task_files", "tasks"),
    ("view_projects", "projects"), ("add_projects", "projects"), ("edit_projects", "projects"),
    ("delete_projects", "projects"), ("view_project_members", "projects"), ("add_project_members", "projects"),
    ("view_project_milestones", "projects"), ("add_project_milestones", "projects"),
    ("edit_project_milestones", "projects"), ("delete_project_milestones", "projects"),
    ("view_project_files", "projects"), ("add_project_files", "projects"), ("delete_project_files", "projects"),
    ("view_leave", "leaves"), ("add_leave", "leaves"), ("approve_or_reject_leaves", "leaves"),
    ("view_expenses", "expenses"), ("add_expenses", "expenses"), ("approve_expenses", "expenses"),
    ("view_timelogs", "timelogs"), ("add_timelogs", "timelogs"), ("approve_timelogs", "timelogs"),
    ("view_invoices", "invoices"), ("view_payments", "payments"), ("view_finance_dashboard", "dashboards"),
    ("view_tickets", "tickets"), ("add_tickets", "tickets"), ("edit_tickets", "tickets"),
    ("delete_tickets", "tickets"),
    ("view_employees", "employees"), ("view_attendance", "attendance"),
    ("manage_role_permission_setting", "settings"),
    ("edit_expenses", "expenses"), ("delete_expenses", "expenses"),
    ("view_reimbursements", "reimbursements"), ("add_reimbursements", "reimbursements"),
    ("edit_reimbursements", "reimbursements"), ("delete_reimbursements", "reimbursements"),
    ("view_pettycashes", "pettycashes"), ("add_pettycashes", "pettycashes"),
    ("edit_pettycashes", "pettycashes"), ("delete_pettycashes", "pettycashes"),
]

CURRENCIES = {
    "IDR": {"id": 1, "currency_code": "IDR", "currency_symbol": "Rp", "currency_name": "Rupiah"},
    "USD": {"id": 2, "currency_code": "USD", "currency_symbol": "$", "currency_name": "US Dollar"},
    "SGD": {"id": 3, "currency_code": "SGD", "currency_symbol": "S$", "currency_name": "Singapore Dollar"},
    "EUR": {"id": 4, "currency_code": "EUR", "currency_symbol": "€", "currency_name": "Euro"},
}

TICKET_STATUSES = ["open", "pending", "on progress", "review", "approved", "rejected", "resolved", "closed"]
TICKET_PRIORITIES = ["low", "medium", "high", "urgent"]
PROJECT_STATUSES = ["not started", "in progress", "on hold", "completed", "cancelled", "canceled", "finished"]
TASK_PRIORITIES = ["low", "medium", "high"]
CLOSED_SLUGS = ("completed", "cancelled")
UPCOMING_DAYS = 3
LOCKED_MESSAGE = ("This task is completed. Change its status to something other than complete before adding or "
                  "editing its content.")


class NotFound(Exception):
    pass


class Invalid(Exception):
    def __init__(self, errors):
        super().__init__("invalid")
        self.errors = errors


class Fail(Exception):
    def __init__(self, status, text, errors=None):
        super().__init__(text)
        self.status = status
        self.text = text
        self.errors = errors


class Resp:
    def __init__(self, status=200, payload=None, raw=None, ctype=None, headers=None):
        self.status = status
        self.payload = payload
        self.raw = raw
        self.ctype = ctype
        self.headers = headers or {}


def now():
    return datetime.now(LOCAL_TZ)


def utc_iso(dt):
    if dt is None:
        return None
    return dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")


def fmt_date(d):
    if d is None:
        return None
    if DATE_STYLE == "plain":
        return d.isoformat()
    if DATE_STYLE == "laravel":
        return utc_iso(datetime.combine(d, time(0, 0), LOCAL_TZ))
    return d.isoformat() + "T00:00:00.000000Z"


def ymd(d):
    return d.isoformat() if d else None


def parse_datetime(value):
    if value is None:
        return None
    s = str(value).strip()
    if not s:
        return None
    m = re.match(r"^(\d{1,2})-(\d{1,2})-(\d{4})(?:[ T](\d{1,2}):(\d{2})(?::(\d{2}))?)?$", s)
    if m:
        d, mo, y, hh, mi, ss = m.groups()
        try:
            return datetime(int(y), int(mo), int(d), int(hh or 0), int(mi or 0), int(ss or 0), tzinfo=LOCAL_TZ)
        except ValueError:
            return None
    try:
        dt = datetime.fromisoformat(s[:-1] + "+00:00" if s.endswith("Z") else s)
    except ValueError:
        return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=LOCAL_TZ)
    return dt


def parse_date(value):
    if value is None:
        return None
    s = str(value).strip()
    m = re.match(r"^(\d{4})-(\d{1,2})-(\d{1,2})$", s)
    if m:
        try:
            return date(int(m.group(1)), int(m.group(2)), int(m.group(3)))
        except ValueError:
            return None
    dt = parse_datetime(s)
    return dt.astimezone(LOCAL_TZ).date() if dt else None


def parse_carbon_date(value):
    dt = parse_datetime(value)
    return dt.date() if dt else parse_date(value)


def parse_project_date(value):
    s = str(value).strip() if value is not None else ""
    m = re.match(r"^(\d{4})-(\d{2})-(\d{2})$", s)
    if m:
        y, mo, d = m.groups()
    else:
        m = re.match(r"^(\d{1,2})[-/](\d{1,2})[-/](\d{4})$", s)
        if not m:
            return None
        d, mo, y = m.groups()
    try:
        return date(int(y), int(mo), int(d))
    except ValueError:
        return None


def to_int(value):
    if value is None or isinstance(value, bool):
        return None
    if isinstance(value, int):
        return value
    if isinstance(value, float):
        return int(value)
    try:
        return int(str(value).strip())
    except ValueError:
        return None


def to_bool(value):
    if isinstance(value, bool):
        return value
    if isinstance(value, (int, float)):
        return value != 0
    if isinstance(value, str):
        return value.strip().lower() in ("1", "true", "yes", "on")
    return False


def to_float(value):
    if value is None or value == "":
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def num(value):
    if value is None:
        return None
    return int(value) if float(value).is_integer() else value


def id_list(value):
    if value is None:
        return []
    if not isinstance(value, list):
        value = [value]
    out = []
    for v in value:
        if isinstance(v, dict):
            v = v.get("user_id", v.get("id"))
        i = to_int(v)
        if i is not None and i not in out:
            out.append(i)
    return out


def png_bytes(width, height, row_fn):
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        raw.extend(row_fn(y))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")


def mix(rgb, other, t):
    return tuple(int(a + (b - a) * t) for a, b in zip(rgb, other))


def avatar_png(rgb):
    size = 128
    light = mix(rgb, (255, 255, 255), 0.62)
    bg = bytes(rgb)
    fg = bytes(light)

    def row(y):
        out = bytearray()
        for x in range(size):
            head = (x - 64) ** 2 + (y - 50) ** 2 <= 24 ** 2
            body = y >= 84 and (x - 64) ** 2 + (y - 128) ** 2 <= 46 ** 2
            out.extend(fg if head or body else bg)
        return out

    return png_bytes(size, size, row)


def picture_png(width, height, bg, accent):
    light = bytes(mix(bg, (255, 255, 255), 0.82))
    bgb = bytes(bg)
    header = height // 7
    block = max(height // 6, 24)
    margin = width // 12
    rows = {
        "a": bytes(accent) * width,
        "b": bgb * width,
        "c": bgb * margin + light * (width - 2 * margin) + bgb * margin,
    }

    def row(y):
        if y < header:
            return rows["a"]
        yy = (y - header) % block
        return rows["c"] if 10 <= yy < block - 10 else rows["b"]

    return png_bytes(width, height, row)


def pdf_bytes(title, lines):
    def esc(s):
        return s.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")

    ops = ["BT", "/F1 18 Tf", "56 780 Td", "(%s) Tj" % esc(title), "/F1 11 Tf", "0 -30 Td"]
    for line in lines:
        ops.append("(%s) Tj" % esc(line))
        ops.append("0 -16 Td")
    ops.append("ET")
    stream = "\n".join(ops).encode("latin-1", "replace")
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>",
        b"<< /Length %d >>\nstream\n" % len(stream) + stream + b"\nendstream",
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    ]
    out = bytearray(b"%PDF-1.4\n")
    offsets = []
    for i, obj in enumerate(objects, 1):
        offsets.append(len(out))
        out += b"%d 0 obj\n" % i + obj + b"\nendobj\n"
    xref = len(out)
    out += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objects) + 1)
    for off in offsets:
        out += b"%010d 00000 n \n" % off
    out += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objects) + 1, xref)
    return bytes(out)


def content_type_for(filename):
    ctype, _ = mimetypes.guess_type(filename)
    return ctype or "application/octet-stream"


def is_image_name(filename):
    return filename.lower().rsplit(".", 1)[-1] in ("jpg", "jpeg", "png", "gif", "webp")


class Ids:
    def __init__(self):
        self.counters = {}

    def next(self, kind):
        value = self.counters.get(kind, 0) + 1
        self.counters[kind] = value
        return value


class Company:
    def __init__(self, cid, name, app_name, email, me, short):
        self.id = cid
        self.name = name
        self.app_name = app_name
        self.email = email
        self.me = me
        self.short = short
        self.users = {}
        self.departments = {}
        self.designations = {}
        self.columns = {}
        self.categories = {}
        self.labels = {}
        self.tasks = {}
        self.subtasks = {}
        self.comments = {}
        self.notes = {}
        self.files = {}
        self.project_categories = {}
        self.projects = {}
        self.project_members = {}
        self.milestones = {}
        self.discussion_categories = {}
        self.discussions = {}
        self.replies = {}
        self.ticket_groups = {}
        self.ticket_types = {}
        self.ticket_channels = {}
        self.tag_catalog = {}
        self.tickets = {}
        self.ticket_replies = {}
        self.ticket_tags = {}
        self.approvals = {}
        self.expense_detail_categories = {}
        self.expenses = {}
        self.settlements = {}
        self.settlement_details = {}
        self.settlement_seq = 0
        self.clients = {}
        self.fin_header_categories = {}
        self.fin_docs = {"expense": self.expenses, "reimbursement": {}, "pettycash": {}}
        self.fin_details = {"expense": {}, "reimbursement": {}, "pettycash": {}}
        self.fin_detail_categories = {"expense": self.expense_detail_categories, "reimbursement": {}, "pettycash": {}}
        self.fin_detail_type = {}
        self.legacy_detail_ids = set()
        self.fin_rows = {"expense": {}, "reimbursement": {}, "pettycash": {}}
        self.fin_acts = {"expense": {}, "reimbursement": {}, "pettycash": {}}
        self.fin_seq = {"expense": 0, "reimbursement": 0, "pettycash": 0}
        self.fin_hod = {}
        self.fin_roles = {}
        self.fin_currencies = []
        self.default_currency = "IDR"
        self.task_seq = 0
        self.ticket_seq = 1000
        self.notifications = {}


class State:
    def __init__(self):
        self.ids = Ids()
        self.companies = {}
        self.blobs = {}
        self.started = now()
        self.today = self.started.date()

    def company_list(self):
        return list(self.companies.values())


def day(offset):
    return STATE.today + timedelta(days=offset)


def at(offset, hour, minute=0):
    return datetime.combine(day(offset), time(hour, minute), LOCAL_TZ)


def ago(minutes):
    return STATE.started - timedelta(minutes=minutes)


def find_user(uid):
    for co in STATE.company_list():
        if uid in co.users:
            return co.users[uid]
    return None


def avatar_url(u):
    return "%s/storage/avatars/%d.png" % (BASE_URL, u["id"]) if u.get("avatar") else None


def user_ref(uid):
    u = find_user(uid) if uid is not None else None
    if not u:
        return None
    return {"id": u["id"], "name": u["name"], "email": u["email"], "image": avatar_url(u)}


def user_brief(uid):
    u = find_user(uid) if uid is not None else None
    if not u:
        return None
    return {"id": u["id"], "name": u["name"], "email": u["email"]}


def add_user(co, uid, name, email, dept, designation, rgb, avatar=False, role="employee", mobile=None, gender="male"):
    if dept not in co.departments.values():
        co.departments[STATE.ids.next("department")] = dept
    if designation not in co.designations.values():
        co.designations[STATE.ids.next("designation")] = designation
    co.users[uid] = {
        "id": uid, "name": name, "email": email, "dept": dept, "designation": designation, "rgb": rgb,
        "avatar": avatar, "role": role, "mobile": mobile, "gender": gender, "company_id": co.id,
    }


def add_column(co, name, slug, color):
    cid = STATE.ids.next("column")
    co.columns[cid] = {"id": cid, "column_name": name, "slug": slug, "label_color": color,
                       "priority": len(co.columns) + 1}
    return cid


def column_by_slug(co, slug):
    for col in co.columns.values():
        if col["slug"] == slug:
            return col
    return None


def add_blob(file_id, data, ctype):
    STATE.blobs[file_id] = (data, ctype)


def add_file(co, task_id, filename, uploader, created, status="success", sub_task_id=None, data=None,
             external_link=None, external_link_name=None, description=None, url=True, hashname=True):
    fid = STATE.ids.next("file")
    co.files[fid] = {
        "id": fid, "task_id": task_id, "sub_task_id": sub_task_id, "filename": filename,
        "hashname": (uuid.uuid5(uuid.NAMESPACE_URL, "aglift-%d-%s" % (fid, filename)).hex + "." +
                     filename.rsplit(".", 1)[-1].lower()) if hashname else None,
        "size": len(data) if data is not None else None, "description": description, "status": status,
        "has_url": url, "external_link": external_link, "external_link_name": external_link_name,
        "uploaded_by": uploader, "created_at": created, "updated_at": created,
    }
    if data is not None:
        add_blob(fid, data, content_type_for(filename))
    return fid


def sample_bytes(filename, title, rgb=(106, 90, 205)):
    ext = filename.lower().rsplit(".", 1)[-1]
    if ext in ("png", "jpg", "jpeg", "gif", "webp"):
        return picture_png(360, 640, mix(rgb, (255, 255, 255), 0.55), rgb)
    if ext == "pdf":
        return pdf_bytes(title, [
            "Dokumen contoh dari mock API Aglift.",
            "Berkas: %s" % filename,
            "Dibuat otomatis untuk pengujian tampilan dan unduhan.",
        ])
    if ext == "csv":
        return ("termin,nilai,status\n1,555000000,lunas\n2,555000000,belum ditagih\n3,740000000,belum ditagih\n").encode()
    return ("%s\n\n%s\nBerkas contoh dari mock API Aglift.\n" % (title, filename)).encode()


def build_state():
    global STATE
    STATE = State()
    seed_main_company()
    seed_second_company()


def seed_main_company():
    co = Company(1, "PT Aglift Indonesia", "AGLIFT", "info@aglift.app", 1, "AGL")
    STATE.companies[co.id] = co
    people = [
        (1, "Eki Pratama", "eki@aglift.app", "Teknologi Informasi", "Lead Developer", (106, 90, 205), False, "admin", "0812-1111-2020"),
        (2, "Budi Santoso", "budi.santoso@aglift.app", "Operasional", "Manajer Operasional", (38, 166, 154), True, "employee", "0813-2222-3030"),
        (3, "Siti Rahmawati", "siti.rahmawati@aglift.app", "Keuangan", "Staf Keuangan", (239, 108, 0), False, "employee", None),
        (4, "Andi Wijaya", "andi.wijaya@aglift.app", "Teknologi Informasi", "Backend Developer", (33, 150, 243), False, "employee", None),
        (5, "Dewi Lestari", "dewi.lestari@aglift.app", "Desain", "UI/UX Designer", (233, 30, 99), True, "employee", None),
        (6, "Rizky Ramadhan", "rizky.ramadhan@aglift.app", "Teknologi Informasi", "DevOps Engineer", (0, 150, 136), False, "employee", None),
        (7, "Putri Ayu Maharani", "putri.maharani@aglift.app", "Pemasaran", "Digital Marketing", (156, 39, 176), True, "employee", None),
        (8, "Agus Setiawan", "agus.setiawan@aglift.app", "Teknik", "Teknisi Lift Senior", (121, 85, 72), False, "employee", "0815-3333-4040"),
        (9, "Nur Aisyah", "nur.aisyah@aglift.app", "Sumber Daya Manusia", "HR Generalist", (0, 188, 212), False, "employee", None),
        (10, "Fajar Nugroho", "fajar.nugroho@aglift.app", "Teknologi Informasi", "Mobile Developer", (63, 81, 181), False, "employee", None),
        (11, "Maya Sari", "maya.sari@aglift.app", "Pemasaran", "Content Writer", (255, 87, 34), False, "employee", None),
        (12, "Hendra Kurniawan", "hendra.kurniawan@aglift.app", "Teknik", "Teknisi Lift", (96, 125, 139), False, "employee", None),
    ]
    for uid, name, email, dept, desig, rgb, avatar, role, mobile in people:
        gender = "female" if uid in (3, 5, 7, 9, 11) else "male"
        add_user(co, uid, name, email, dept, desig, rgb, avatar, role, mobile, gender)

    cols = {
        "incomplete": add_column(co, "Incomplete", "incomplete", "#d21010"),
        "to_do": add_column(co, "To Do", "to_do", "#2196f3"),
        "doing": add_column(co, "Doing", "doing", "#ffc107"),
        "review": add_column(co, "Review", "review", "#9c27b0"),
        "completed": add_column(co, "Completed", "completed", "#679c0d"),
    }

    cats = {}
    for key, name in [("dev", "Pengembangan"), ("design", "Desain"), ("ops", "Operasional"),
                      ("mkt", "Pemasaran"), ("admin", "Administrasi")]:
        cid = STATE.ids.next("task_category")
        co.categories[cid] = {"id": cid, "category_name": name}
        cats[key] = cid

    labels = {}
    for key, name, color, desc in [
        ("bug", "Bug", "#e11d48", "Kesalahan yang perlu diperbaiki"),
        ("feature", "Fitur", "#16a34a", "Fitur baru"),
        ("urgent", "Urgent", "#f97316", "Harus segera dikerjakan"),
        ("docs", "Dokumentasi", "#0ea5e9", None),
        ("research", "Riset", "#8b5cf6", None),
        ("client", "Klien", "#eab308", "Berhubungan langsung dengan klien"),
    ]:
        lid = STATE.ids.next("label")
        co.labels[lid] = {"id": lid, "label_name": name, "color": color, "description": desc}
        labels[key] = lid

    pcats = {}
    for key, name in [("software", "Pengembangan Software"), ("install", "Instalasi Lift"),
                      ("maint", "Perawatan"), ("mkt", "Pemasaran"), ("internal", "Internal")]:
        pid = STATE.ids.next("project_category")
        co.project_categories[pid] = {"id": pid, "category_name": name}
        pcats[key] = pid

    projects = {}
    milestones = {}
    project_specs = [
        dict(key="mobile", name="Aplikasi Mobile Aglift", code="AMA", status="in progress", start=-60, deadline=30,
             pct=72, budget=250000000, hours=1200, cat="software", admin=1, members=[1, 4, 5, 6, 10], created=-62,
             summary="Pengembangan aplikasi mobile internal untuk manajemen task, proyek, dan approval lintas divisi.",
             notes="Rilis beta internal dijadwalkan sebelum akhir bulan. Prioritaskan stabilitas login dan notifikasi.",
             milestones=[
                 ("mobile_ui", "Desain UI/UX", "Wireframe, design system, dan prototipe.", 35000000, "complete", -60, -30),
                 ("mobile_core", "Pengembangan Fitur Inti", "Task, proyek, approval, dan notifikasi.", 120000000, "incomplete", -30, 15),
                 ("mobile_release", "Uji Coba & Rilis", "UAT bersama divisi dan rilis ke store.", 25000000, "incomplete", 10, 30),
             ]),
        dict(key="graha", name="Instalasi Lift Gedung Graha Sentosa", code="IGS", status="in progress", start=-40,
             deadline=14, pct=45, budget=1850000000, hours=2400, cat="install", admin=2, members=[1, 2, 3, 8, 12],
             created=-45, summary="Pemasangan 4 unit lift penumpang dan 1 lift barang di Gedung Graha Sentosa, Jakarta Selatan.",
             notes=None,
             milestones=[
                 ("graha_survey", "Survei & Pengukuran", "Pengukuran hoistway dan pit.", 45000000, "complete", -40, -30),
                 ("graha_install", "Pemasangan Rel & Mesin", None, 1350000000, "incomplete", -29, 5),
                 ("graha_handover", "Commissioning & Serah Terima", "Uji beban dan sertifikasi Disnaker.", 150000000, "incomplete", 6, 14),
             ]),
        dict(key="maint", name="Maintenance Rutin Q4", code="MRQ", status="not started", start=5, deadline=90, pct=0,
             budget=95000000, hours=None, cat="maint", admin=12, members=[2, 8, 12], created=-3,
             summary="Perawatan berkala 18 unit lift pelanggan kontrak tahunan.", notes=None,
             milestones=[("maint_oct", "Inspeksi Bulan Pertama", None, 30000000, "incomplete", 5, 30)]),
        dict(key="web", name="Website Company Profile", code="WCP", status="completed", start=-120, deadline=-20,
             completed=-25, pct=100, budget=45000000, hours=300, cat="software", admin=5, members=[1, 5, 7, 11],
             created=-125, summary="Redesain website perusahaan dengan katalog produk lift.",
             notes="Sudah live di aglift.app.",
             milestones=[
                 ("web_content", "Konten & Copywriting", None, 10000000, "complete", -120, -80),
                 ("web_build", "Desain & Implementasi", None, 35000000, "complete", -79, -20),
             ]),
        dict(key="migr", name="Migrasi Server & Backup", code="MSB", status="on hold", start=-30, deadline=-3, pct=30,
             budget=60000000, hours=400, cat="internal", admin=6, members=[1, 4, 6], created=-32,
             summary="Pemindahan server aplikasi ke data center baru beserta skema backup harian.",
             notes="Ditahan sementara menunggu pengadaan storage tambahan.",
             milestones=[
                 ("migr_inv", "Inventaris Server", None, 5000000, "complete", -30, -20),
                 ("migr_data", "Migrasi Data", None, 55000000, "incomplete", -19, -3),
             ]),
        dict(key="campaign", name="Kampanye Digital Akhir Tahun", code="KDA", status="in progress", start=-10,
             deadline=45, pct=15, budget=75000000, hours=None, cat="mkt", admin=7, members=[5, 7, 11], created=-12,
             summary="Kampanye media sosial dan iklan digital untuk promo perawatan lift akhir tahun.", notes=None,
             milestones=[("camp_content", "Produksi Konten", None, 40000000, "incomplete", -10, 30)]),
        dict(key="audit", name="Audit Keuangan Internal", code="AKI", status="cancelled", start=-50, deadline=-10,
             pct=50, budget=None, hours=None, cat="internal", admin=3, members=[3, 9], created=-55,
             summary="Audit internal arus kas dan pengadaan semester pertama.",
             notes="Dibatalkan karena audit dialihkan ke auditor eksternal.", milestones=[]),
        dict(key="spare", name="Pengadaan Sparepart Lift", code="PSL", status="in progress", start=-25, deadline=-1,
             pct=88, budget=320000000, hours=None, cat="install", admin=2, members=[2, 3, 8], created=-27,
             summary="Pengadaan sparepart untuk proyek instalasi dan stok perawatan.", notes=None,
             milestones=[
                 ("spare_order", "Pemesanan ke Vendor", None, 300000000, "complete", -25, -12),
                 ("spare_receive", "Penerimaan Barang", None, 20000000, "incomplete", -11, -1),
             ]),
    ]
    rates = {1: 150000, 2: 120000, 3: 90000, 4: 125000, 5: 110000, 6: 125000, 7: 95000, 8: 100000,
             9: 85000, 10: 120000, 11: 80000, 12: 90000}
    for spec in project_specs:
        pid = STATE.ids.next("project")
        co.projects[pid] = {
            "id": pid, "name": spec["name"], "short_code": spec["code"], "summary": spec["summary"],
            "status": spec["status"], "start": day(spec["start"]), "start_time": "09:00:00",
            "deadline": day(spec["deadline"]) if spec["deadline"] is not None else None,
            "completed_on": at(spec["completed"], 6, 15) if spec.get("completed") is not None else None,
            "notes": spec["notes"], "pct": spec["pct"], "budget": spec["budget"], "hours": spec["hours"],
            "category_id": pcats[spec["cat"]], "currency": "IDR", "admin_id": spec["admin"],
            "created_at": at(spec["created"], 8, 30), "updated_at": at(max(spec["created"], -2), 16, 0),
        }
        projects[spec["key"]] = pid
        for uid in spec["members"]:
            mid = STATE.ids.next("project_member")
            co.project_members[mid] = {"id": mid, "project_id": pid, "user_id": uid, "hourly_rate": rates.get(uid)}
        for mkey, title, summary, cost, status, ms, me in spec["milestones"]:
            msid = STATE.ids.next("milestone")
            co.milestones[msid] = {
                "id": msid, "project_id": pid, "title": title, "summary": summary, "cost": cost, "status": status,
                "start": day(ms), "end": day(me), "add_to_budget": cost is not None and cost > 100000000,
                "created_at": at(spec["created"], 9, 0),
            }
            milestones[mkey] = msid

    task_specs = [
        dict(key="crash", heading="Perbaiki crash saat login di Android", col="doing", prio="high", start=-5, due=-2,
             project="mobile", ms="mobile_core", cat="dev", labels=["bug", "urgent"], users=[1, 4, 6], created=(-6, 9, 15),
             est=(8, 0), desc="Aplikasi force close ketika pengguna login memakai akun SSO di Android 12 ke bawah. Cek AuthRepository dan alur refresh token."),
        dict(key="push", heading="Integrasi API notifikasi push", col="doing", prio="high", start=-3, due=0,
             project="mobile", ms="mobile_core", cat="dev", labels=["feature"], users=[1, 10], created=(-4, 10, 30),
             est=(12, 0), start_time="08:00:00", desc="Hubungkan aplikasi dengan FCM dan APNs untuk notifikasi task, approval, dan tiket."),
        dict(key="dash", heading="Desain ulang halaman dashboard", col="review", prio="medium", start=-7, due=0,
             project="mobile", ms="mobile_core", cat="design", labels=["feature"], users=[5, 1], created=(-8, 13, 0),
             desc="Ringkasan task hari ini, tenggat terdekat, dan pintasan modul dalam satu layar."),
        dict(key="survey", heading="Survei lokasi Graha Sentosa lantai 12", col="to_do", prio="high", start=-1, due=0,
             project="graha", ms="graha_install", cat="ops", labels=["client"], users=[2, 12, 1], created=(-2, 8, 0),
             start_time="09:30:00", desc="Cek kesiapan shaft lantai 12 sebelum pemasangan rel."),
        dict(key="weekly", heading="Siapkan laporan progres mingguan", col="incomplete", prio="low", start=0, due=1,
             cat="admin", labels=["docs"], users=[1], created=(-1, 16, 10),
             desc="<p>Rangkum progres semua proyek aktif untuk rapat manajemen hari <strong>Senin</strong>:</p>"
                  "<ol><li data-list=\"ordered\">Instalasi Graha Sentosa &ndash; progres rel</li>"
                  "<li data-list=\"ordered\">Migrasi server &amp; backup</li></ol>"
                  "<p><em>Catatan:</em> lampirkan foto lapangan.</p><p><br></p><p>Referensi: "
                  "<a href=\"https://sistem.aglift.app\" target=\"_blank\">dashboard web</a></p>"),
        dict(key="contract", heading="Review kontrak vendor sparepart", col="to_do", prio="medium", start=-2, due=2,
             project="spare", ms="spare_receive", cat="admin", labels=["client"], users=[3, 1], created=(-3, 11, 0),
             desc=None),
        dict(key="load", heading="Uji beban server staging", col="to_do", prio="medium", start=1, due=3,
             project="migr", ms="migr_data", cat="dev", labels=["research"], users=[6, 10, 1], created=(-5, 14, 20),
             desc="Simulasikan 500 pengguna aktif bersamaan sebelum migrasi data produksi."),
        dict(key="apidoc", heading="Update dokumentasi API v2", col="incomplete", prio="low", start=2, due=5,
             project="mobile", ms="mobile_core", cat="dev", labels=["docs"], users=[4, 1], created=(-4, 9, 45),
             desc="Lengkapi contoh request dan response untuk endpoint task, subtask, dan tiket."),
        dict(key="coord", heading="Rapat koordinasi tim instalasi", col="to_do", prio="medium", start=6, due=6,
             project="graha", ms="graha_install", cat="ops", labels=[], users=[2, 8, 12, 1], created=(-2, 10, 0),
             start_time="10:00:00", due_time="12:00:00", desc="Evaluasi progres pemasangan rel dan pembagian shift teknisi."),
        dict(key="social", heading="Buat konten media sosial November", col="doing", prio="medium", start=-3, due=10,
             project="campaign", ms="camp_content", cat="mkt", labels=[], users=[7, 11], created=(-9, 15, 0),
             desc="Kalender konten, desain feed, dan caption untuk satu bulan."),
        dict(key="calib", heading="Kalibrasi sensor beban lift unit B", col="to_do", prio="high", start=10, due=14,
             project="graha", ms="graha_handover", cat="ops", labels=[], users=[8, 12], created=(-6, 8, 40),
             desc=None),
        dict(key="research", heading="Riset kompetitor aplikasi manajemen proyek", col="incomplete", prio="low",
             start=7, due=21, project="mobile", ms="mobile_release", cat="dev", labels=["research"], users=[1, 5],
             created=(-10, 10, 0), desc="Bandingkan fitur, harga, dan pengalaman pengguna tiga aplikasi sejenis."),
        dict(key="license", heading="Perpanjang lisensi software kantor", col="incomplete", prio="medium", start=-2,
             due=None, cat="admin", labels=[], users=[9, 1], created=(-2, 9, 0),
             desc="Microsoft 365 dan antivirus untuk 40 perangkat."),
        dict(key="archive", heading="Rapikan arsip dokumen proyek lama", col="to_do", prio="low", start=None,
             due=None, cat="admin", labels=["docs"], users=[1], created=(-15, 14, 0), desc=None),
        dict(key="backup", heading="Backup database harian otomatis", col="doing", prio="high", start=-10, due=-5,
             project="migr", ms="migr_data", cat="dev", labels=["urgent"], users=[6, 1], created=(-11, 9, 0),
             desc="Jadwalkan backup terenkripsi setiap pukul 02.00 dan uji proses restore."),
        dict(key="formval", heading="Perbaiki validasi form pendaftaran", col="review", prio="medium", start=-4, due=-1,
             project="mobile", ms="mobile_core", cat="dev", labels=["bug"], users=[4, 10, 1], created=(-5, 10, 0),
             desc="Nomor telepon dengan awalan +62 masih ditolak."),
        dict(key="invoice", heading="Kirim invoice termin 2 ke klien", col="incomplete", prio="high", start=-6, due=-4,
             project="graha", ms=None, cat="admin", labels=["client"], users=[3, 1], created=(-7, 13, 0),
             desc="Invoice termin 2 sebesar 30% nilai kontrak beserta BAST termin 1."),
        dict(key="cicd", heading="Setup CI/CD pipeline", col="completed", prio="high", start=-9, due=-3,
             project="mobile", ms="mobile_core", cat="dev", labels=["feature"], users=[10, 6, 1], created=(-10, 9, 0),
             completed=(-4, 16, 20), desc="Build otomatis Android dan iOS setiap merge ke branch main."),
        dict(key="brake", heading="Pengecekan rem darurat unit A", col="completed", prio="high", start=-8, due=-6,
             project="graha", ms="graha_install", cat="ops", labels=["urgent"], users=[8, 12], created=(-9, 8, 0),
             completed=(-2, 11, 5), desc=None),
        dict(key="logo", heading="Finalisasi desain logo baru", col="completed", prio="medium", start=-25, due=-15,
             project="web", ms="web_build", cat="design", labels=[], users=[5, 7], created=(-26, 10, 0),
             completed=(-16, 14, 40), desc="Logo utama, versi monokrom, dan panduan penggunaan."),
        dict(key="email", heading="Migrasi email ke server baru", col="completed", prio="medium", start=-12, due=-8,
             project="migr", ms="migr_inv", cat="dev", labels=[], users=[6], created=(-13, 9, 0),
             completed=(-5, 9, 30), desc=None),
        dict(key="training", heading="Training penggunaan aplikasi untuk teknisi", col="completed", prio="low",
             start=0, due=0, project="mobile", ms="mobile_release", cat="ops", labels=[], users=[1, 2, 8],
             created=(-3, 11, 0), completed="today", desc="Sesi pengenalan aplikasi untuk 15 teknisi lapangan."),
        dict(key="cable", heading="Pemesanan kabel baja 12 mm", col="to_do", prio="medium", start=0, due=4,
             project="spare", ms="spare_receive", cat="ops", labels=[], users=[2, 3], created=(-1, 9, 20), desc=None),
        dict(key="vendor", heading="Evaluasi kinerja vendor Q3", col="incomplete", prio="low", start=14, due=30,
             cat="admin", labels=[], users=[9, 3, 1], created=(-4, 15, 0), private=True,
             desc="Penilaian ketepatan waktu, kualitas, dan harga vendor kuartal ketiga."),
        dict(key="query", heading="Optimasi query laporan absensi", col="doing", prio="medium", start=-1, due=8,
             project="mobile", ms="mobile_core", cat="dev", labels=["feature"], users=[4, 1], created=(-6, 11, 30),
             est=(6, 30), desc="Laporan bulanan butuh lebih dari 10 detik, targetkan di bawah 2 detik."),
        dict(key="sop", heading="Penyusunan SOP perawatan lift", col="review", prio="low", start=1, due=12,
             project="maint", ms="maint_oct", cat="ops", labels=["docs"], users=[12, 2], created=(-2, 14, 0),
             desc=None, billable=True),
    ]
    tasks = {}
    for spec in task_specs:
        completed = None
        if spec.get("completed") == "today":
            completed = max(STATE.started - timedelta(minutes=20), at(0, 0, 1))
        elif spec.get("completed"):
            completed = at(*spec["completed"])
        created = at(*spec["created"])
        tid = add_task(co, heading=spec["heading"], description=spec.get("desc"), priority=spec["prio"],
                       column_id=cols[spec["col"]],
                       start=day(spec["start"]) if spec.get("start") is not None else None,
                       due=day(spec["due"]) if spec.get("due") is not None else None,
                       start_time=spec.get("start_time"), due_time=spec.get("due_time"),
                       project_id=projects.get(spec.get("project")), milestone_id=milestones.get(spec.get("ms")),
                       category_id=cats.get(spec.get("cat")), label_ids=[labels[k] for k in spec["labels"]],
                       user_ids=spec["users"], created_by=spec["users"][0], created_at=created,
                       completed_on=completed, is_private=spec.get("private", False),
                       billable=spec.get("billable", False), est=spec.get("est"))
        tasks[spec["key"]] = tid
    co.tasks[tasks["push"]]["dependent_task_id"] = tasks["crash"]

    def sub(task_key, title, users, created, parent=None, status="incomplete", completed=None, start=None,
            due=None, desc=None, added_by=1):
        return add_subtask(co, tasks[task_key], title, users, created, parent=parent, status=status,
                           completed=completed, start=start, due=due, desc=desc, added_by=added_by)

    a = sub("crash", "Reproduksi bug di perangkat uji", [4], at(-5, 9, 30), status="complete",
            completed=at(-3, 14, 10), start=-5, due=-3, desc="Gunakan akun SSO uji dan catat langkah reproduksi.")
    sub("crash", "Samsung Galaxy A52 (Android 13)", [4], at(-5, 9, 35), parent=a, status="complete",
        completed=at(-3, 11, 0))
    a2 = sub("crash", "Xiaomi Redmi Note 11 (Android 12)", [6], at(-5, 9, 40), parent=a, due=-1)
    sub("crash", "Ambil log crash via adb logcat", [6], at(-4, 10, 0), parent=a2, added_by=6)
    b = sub("crash", "Analisis stack trace", [4, 1], at(-4, 11, 0), start=-3, due=-1,
            desc="Fokus pada NullPointerException di modul autentikasi.")
    b1 = sub("crash", "Cek null pointer di AuthRepository", [4], at(-3, 9, 0), parent=b, added_by=4)
    sub("crash", "Tambahkan unit test untuk token kosong", [4, 1], at(-3, 9, 10), parent=b1, due=1, added_by=4)
    sub("crash", "Validasi alur refresh token", [1], at(-3, 9, 20), parent=b1, status="complete",
        completed=at(-1, 16, 45))
    sub("crash", "Deploy hotfix ke Play Store (internal track)", [6, 1], at(-4, 11, 30), due=1)

    pa = sub("push", "Konfigurasi Firebase Cloud Messaging", [10], at(-4, 11, 0), status="complete",
             completed=at(-2, 10, 0))
    pb = sub("push", "Endpoint simpan device token", [10, 1], at(-4, 11, 10), due=0,
             desc="POST /devices dengan platform dan token.")
    sub("push", "Migrasi tabel user_devices", [1], at(-3, 9, 0), parent=pb, status="complete",
        completed=at(-1, 15, 20))
    sub("push", "Validasi token duplikat", [10], at(-3, 9, 5), parent=pb, added_by=10)
    sub("push", "Uji notifikasi di iOS & Android", [10], at(-4, 11, 20), start=0, due=1)

    sub("dash", "Wireframe layout baru", [5], at(-8, 14, 0), status="complete", completed=at(-5, 10, 0), added_by=5)
    sub("dash", "Revisi warna kartu ringkasan", [5, 1], at(-8, 14, 5), due=0, added_by=5)

    coord_items = [
        ("Konfirmasi kehadiran tim teknisi", [12], "complete"),
        ("Siapkan agenda rapat", [1], "complete"),
        ("Booking ruang rapat lantai 3", [2], "incomplete"),
        ("Rekap kendala lapangan minggu lalu", [8], "incomplete"),
        ("Kumpulkan foto progres pemasangan", [12, 8], "incomplete"),
        ("Susun jadwal shift pemasangan", [2], "incomplete"),
        ("Kirim notulen ke manajemen", [1], "incomplete"),
    ]
    for i, (title, users, status) in enumerate(coord_items):
        sub("coord", title, users, at(-2, 10, 5 + i), status=status,
            completed=at(-1, 9, 10 + i) if status == "complete" else None, due=6 if i >= 5 else None)

    sub("invoice", "Hitung nilai termin 2 (30%)", [3], at(-7, 13, 10), status="complete", completed=at(-6, 10, 0),
        added_by=3)
    sub("invoice", "Minta tanda tangan direktur", [3, 1], at(-7, 13, 15), due=-4, added_by=3)

    for i, title in enumerate(["Buat workflow GitHub Actions", "Signing key Android & iOS", "Notifikasi build ke Slack"]):
        sub("cicd", title, [10], at(-9, 10, i), status="complete", completed=at(-5, 15, i * 10), added_by=10)

    sub("load", "Siapkan skenario JMeter", [6], at(-5, 14, 30), start=1, due=2, added_by=6)

    sub("social", "Kalender konten November", [7], at(-9, 15, 10), status="complete", completed=at(-4, 11, 0),
        added_by=7)
    sub("social", "Desain 8 feed Instagram", [7], at(-9, 15, 15), due=5, added_by=7)
    sub("social", "Caption & hashtag", [11], at(-9, 15, 20), due=7, added_by=7)

    def comment(task_key, uid, text, created, reactions=None, updated=None):
        cid = STATE.ids.next("comment")
        co.comments[cid] = {"id": cid, "task_id": tasks[task_key], "user_id": uid, "comment": text,
                            "created_at": created, "updated_at": updated or created, "reactions": reactions or {}}

    comment("weekly", 4, "<p><span class=\"mention\">\ufeff<span><span class=\"ql-mention-denotation-char\">@</span>"
            "<a href=\"https://sistem.aglift.app/account/employees/1\">Eki Pratama</a></span>\ufeff</span> "
            "data proyek <strong>Graha</strong> sudah saya update.</p><ul><li>Rel lantai 12</li><li>Foto shaft</li></ul>",
            at(-1, 9, 5))
    comment("crash", 4, "Sudah bisa direproduksi di Redmi Note 11, crash terjadi saat token SSO kosong.",
            at(-2, 10, 12), {1: "thumbs-up", 6: "thumbs-up"})
    comment("crash", 1, "Oke, tolong lampirkan log lengkapnya ya. Saya cek bagian refresh token.", at(-2, 10, 40),
            {4: "thumbs-up"})
    comment("crash", 6, "Log sudah saya upload di lampiran. Kemungkinan race condition saat aplikasi resume.",
            at(-1, 9, 5), {10: "thumbs-down"}, updated=at(-1, 9, 20))
    comment("crash", 1, "Hotfix saya targetkan masuk internal track besok pagi.", ago(95))
    comment("push", 10, "FCM sudah jalan di Android, iOS masih menunggu sertifikat APNs.", at(-1, 14, 0))
    comment("push", 1, "Sertifikat APNs sudah saya minta ke tim infrastruktur.", at(-1, 14, 30), {10: "thumbs-up"})
    comment("dash", 5, "Mockup v2 sudah di lampiran, mohon feedback sebelum besok siang.", at(-1, 16, 0),
            {1: "thumbs-up", 7: "thumbs-up"})
    comment("survey", 2, "Akses lantai 12 sudah dikonfirmasi pengelola gedung.", ago(30))
    comment("backup", 6, "Script cron sudah siap, tinggal uji restore di server baru.", at(-4, 11, 0))

    def note(task_key, uid, text, created, updated=None):
        nid = STATE.ids.next("note")
        co.notes[nid] = {"id": nid, "task_id": tasks[task_key], "user_id": uid, "note": text,
                         "created_at": created, "updated_at": updated or created}

    note("crash", 1, "Prioritas utama sprint ini. Koordinasi dengan tim QA sebelum rilis hotfix.", at(-3, 17, 0))
    note("push", 1, "Gunakan topik per divisi agar notifikasi tidak terkirim ke semua user.", at(-2, 9, 0))
    note("invoice", 3, "Nomor PO klien: PO/GS/2026/0912. Lampirkan BAST termin 1.", at(-5, 13, 30))
    note("invoice", 1, "Sudah follow up via email ke bagian keuangan klien.", at(-4, 10, 0), updated=at(-4, 10, 30))

    def tfile(task_key, filename, uploader, created, status="success", rgb=(106, 90, 205)):
        data = sample_bytes(filename, filename, rgb) if status == "success" else None
        return add_file(co, tasks[task_key], filename, uploader, created, status=status, data=data)

    tfile("crash", "screenshot_crash.png", 4, at(-2, 10, 15), rgb=(229, 57, 53))
    tfile("crash", "log_crash_redmi.txt", 6, at(-1, 9, 0))
    tfile("crash", "laporan_bug_login.pdf", 1, at(-2, 11, 0))
    tfile("crash", "rekaman_layar.mp4", 4, ago(10), status="queued")
    tfile("crash", "spesifikasi_sso.docx", 1, at(-1, 13, 0), status="failed")
    add_file(co, tasks["crash"], "Figma - Alur Login", 5, at(-3, 15, 0), url=False, hashname=False,
             external_link="https://www.figma.com/file/aglift-alur-login", external_link_name="Figma - Alur Login",
             description="Prototipe alur login SSO")
    tfile("dash", "mockup_dashboard_v2.png", 5, at(-1, 15, 50), rgb=(106, 90, 205))
    tfile("dash", "palet_warna.png", 5, at(-2, 11, 0), rgb=(233, 30, 99))
    tfile("dash", "brief_desain.pdf", 1, at(-7, 9, 0))
    tfile("invoice", "invoice_termin_2.pdf", 3, at(-6, 14, 0))
    tfile("invoice", "rekap_termin.csv", 3, at(-6, 14, 5))
    tfile("cicd", "pipeline_berhasil.png", 10, at(-4, 16, 10), rgb=(76, 175, 80))

    def sfile(task_key, sub_id, filename, uploader, created, rgb=(38, 166, 154)):
        data = sample_bytes(filename, filename, rgb)
        image = is_image_name(filename)
        return add_file(co, tasks[task_key], filename, uploader, created, sub_task_id=sub_id, data=data,
                        url=image, external_link=None if image else "https://gofile.io/d/" + uuid.uuid5(
                            uuid.NAMESPACE_URL, filename).hex[:6],
                        external_link_name=None if image else filename)

    sfile("crash", a, "hasil_reproduksi.png", 4, at(-3, 14, 0), rgb=(33, 150, 243))
    sfile("crash", a, "catatan_uji.pdf", 4, at(-3, 14, 5))
    sfile("crash", b, "stacktrace.txt", 4, at(-2, 9, 30))
    sfile("push", pa, "fcm_config.png", 10, at(-2, 9, 50), rgb=(255, 160, 0))

    dcats = {}
    for key, name, color in [("umum", "Umum", "#6A5ACD"), ("teknis", "Teknis", "#2196F3"),
                             ("desain", "Desain", "#E91E63"), ("klien", "Klien", "#FF9800")]:
        did = STATE.ids.next("discussion_category")
        co.discussion_categories[did] = {"id": did, "name": name, "color": color}
        dcats[key] = did

    def discussion(project_key, cat_key, title, uid, created, replies):
        did = STATE.ids.next("discussion")
        last = replies[-1][2] if replies else created
        co.discussions[did] = {"id": did, "project_id": projects[project_key],
                               "category_id": dcats.get(cat_key), "title": title, "user_id": uid,
                               "created_at": created, "updated_at": last}
        for ruid, body, rcreated, *rest in replies:
            rid = STATE.ids.next("discussion_reply")
            co.replies[rid] = {"id": rid, "discussion_id": did, "user_id": ruid, "body": body,
                               "created_at": rcreated, "updated_at": rest[0] if rest else rcreated}

    discussion("mobile", "teknis", "Pemilihan library state management", 4, at(-12, 9, 50), [
        (4, "Saya usul tetap pakai Provider supaya konsisten dengan modul lain.", at(-12, 10, 0)),
        (10, "Setuju, tapi untuk modul offline mungkin perlu Riverpod. Bisa dibahas di sprint depan.", at(-12, 11, 20)),
        (1, "Kita tetap Provider dulu. Riverpod dievaluasi setelah rilis beta.", at(-11, 9, 0), at(-11, 9, 15)),
    ])
    discussion("mobile", "desain", "Revisi warna tema gelap", 5, at(-4, 14, 50), [
        (5, "Kontras teks sekunder di tema gelap masih kurang, saya naikkan opacity ke 70%.", at(-4, 15, 0)),
        (1, "Sip, sekalian cek warna badge status ya.", at(-3, 9, 30)),
    ])
    discussion("mobile", "klien", "Jadwal demo ke klien", 1, at(-1, 11, 0), [
        (2, "Klien bisa tanggal 15, jam 10 pagi di kantor mereka.", at(-1, 13, 0)),
    ])
    discussion("graha", "umum", "Akses lokasi proyek untuk teknisi", 2, at(-6, 8, 0), [
        (2, "ID card teknisi sudah diajukan ke pengelola gedung.", at(-6, 8, 10)),
        (8, "Mohon info jam operasional bongkar muat barang.", at(-5, 7, 45)),
        (2, "Bongkar muat hanya pukul 22.00 sampai 05.00.", at(-5, 9, 0)),
    ])
    discussion("graha", None, "Kendala pengiriman rel lift", 12, at(-2, 16, 0), [
        (12, "Rel dari vendor terlambat 3 hari, estimasi tiba hari Jumat.", at(-2, 16, 5)),
    ])

    groups = {}
    for key, name, agents in [("tech", "Dukungan Teknis", [4, 6, 10]), ("cs", "Layanan Pelanggan", [2, 7, 11]),
                              ("fin", "Keuangan", [3, 9]), ("field", "Teknisi Lapangan", [8, 12])]:
        gid = STATE.ids.next("ticket_group")
        co.ticket_groups[gid] = {"id": gid, "group_name": name, "agents": agents}
        groups[key] = gid
    types = {}
    for key, name in [("question", "Pertanyaan"), ("problem", "Masalah"), ("feature", "Permintaan Fitur"),
                      ("incident", "Insiden")]:
        tid = STATE.ids.next("ticket_type")
        co.ticket_types[tid] = {"id": tid, "type": name}
        types[key] = tid
    channels = {}
    for key, name in [("email", "Email"), ("phone", "Telepon"), ("wa", "WhatsApp"), ("web", "Portal Web")]:
        chid = STATE.ids.next("ticket_channel")
        co.ticket_channels[chid] = {"id": chid, "channel_name": name}
        channels[key] = chid
    tags = {}
    for name in ["lift", "aplikasi", "tagihan", "garansi", "instalasi", "login", "darurat"]:
        tgid = STATE.ids.next("ticket_tag_list")
        co.tag_catalog[tgid] = {"id": tgid, "tag_name": name}
        tags[name] = tgid

    ticket_specs = [
        dict(subject="Tidak bisa login ke aplikasi mobile", status="open", prio="high", user=1, agent=4, group="tech",
             type="problem", channel="web", tags=["aplikasi", "login"], created=at(-1, 9, 0), replies=[
                 (1, "Sejak update terakhir saya tidak bisa login, muncul pesan sesi berakhir terus.", at(-1, 9, 0)),
                 (4, "Halo Pak Eki, boleh info versi aplikasi dan tipe HP-nya?", at(-1, 10, 30)),
                 (1, "Versi 1.0.0 di iPhone 13, iOS 18.", at(-1, 10, 45), at(-1, 10, 50)),
                 (4, "Terima kasih, sedang kami cek di sisi server.", ago(60)),
             ]),
        dict(subject="Lift unit B berbunyi saat berhenti di lantai 5", status="on progress", prio="urgent", user=2,
             agent=8, group="field", type="incident", channel="phone", tags=["lift", "darurat"],
             mobile="0813-2222-3030", created=at(-2, 7, 45), replies=[
                 (2, "Penghuni melaporkan bunyi gesekan keras setiap lift berhenti di lantai 5.", at(-2, 7, 45)),
                 (8, "Teknisi sudah dijadwalkan cek hari ini pukul 13.00.", at(-2, 8, 30)),
             ]),
        dict(subject="Permintaan fitur ekspor laporan ke Excel", status="review", prio="medium", user=3, agent=10,
             group="tech", type="feature", channel="email", tags=["aplikasi"], created=at(-6, 10, 0), replies=[
                 (3, "Mohon ditambahkan tombol ekspor laporan proyek ke format Excel.", at(-6, 10, 0)),
                 (10, "Sedang direview tim produk, estimasi rilis bulan depan.", at(-5, 9, 0)),
                 (3, "Baik, terima kasih.", at(-5, 9, 20)),
             ]),
        dict(subject="Tagihan maintenance bulan lalu belum diterima", status="pending", prio="medium", user=9,
             agent=3, group="fin", type="question", channel="email", tags=["tagihan"], created=at(-4, 13, 0),
             replies=[
                 (9, "Invoice maintenance bulan lalu belum masuk ke email kami.", at(-4, 13, 0)),
                 (3, "Sudah kami cek, invoice dikirim ulang ke email Anda.", at(-3, 9, 15)),
             ]),
        dict(subject="Klaim garansi pintu lift Graha Sentosa", status="approved", prio="high", user=2, agent=7,
             group="cs", type="problem", channel="wa", tags=["garansi", "lift"], created=at(-9, 11, 0), replies=[
                 (2, "Pintu lift unit C tidak menutup sempurna, mohon klaim garansi.", at(-9, 11, 0)),
                 (7, "Klaim disetujui, penggantian dijadwalkan minggu depan.", at(-8, 14, 0)),
             ]),
        dict(subject="Pengajuan akses VPN untuk tim lapangan", status="rejected", prio="low", user=8, agent=6,
             group="tech", type="feature", channel="web", tags=[], created=at(-12, 9, 0), replies=[
                 (8, "Tim lapangan butuh akses VPN dari HP pribadi.", at(-12, 9, 0)),
                 (6, "Mohon maaf, akses VPN hanya untuk perangkat kantor.", at(-11, 10, 0)),
             ]),
        dict(subject="Notifikasi approval tidak muncul", status="resolved", prio="medium", user=1, agent=10,
             group="tech", type="problem", channel="web", tags=["aplikasi"], created=at(-15, 8, 30),
             close=-13, replies=[
                 (1, "Notifikasi approval baru tidak muncul di HP.", at(-15, 8, 30)),
                 (10, "Sudah diperbaiki di versi 1.0.1.", at(-13, 16, 0)),
                 (1, "Sudah normal, terima kasih!", at(-13, 16, 30)),
             ]),
        dict(subject="Jadwal ulang inspeksi tahunan", status="closed", prio="low", user=12, agent=11, group="cs",
             type="question", channel="phone", tags=["lift"], created=at(-30, 10, 0), close=-25, replies=[
                 (12, "Klien minta inspeksi tahunan dijadwalkan ulang.", at(-30, 10, 0)),
                 (11, "Jadwal baru sudah dikonfirmasi ke klien.", at(-28, 9, 0)),
             ]),
        dict(subject="Printer lantai 2 tidak terdeteksi", status="open", prio="low", user=7, agent=None, group="tech",
             type="problem", channel="web", tags=[], created=ago(40), replies=[
                 (7, "Printer di lantai 2 tidak muncul di daftar perangkat sejak pagi.", ago(40)),
             ]),
        dict(subject="Instalasi lift barang butuh jalur listrik tambahan", status="pending", prio="high", user=8,
             agent=12, group="field", type="incident", channel="wa", tags=["instalasi", "lift"],
             mobile="0815-3333-4040", created=at(-3, 15, 0), replies=[
                 (8, "Daya listrik gedung tidak cukup untuk mesin lift barang.", at(-3, 15, 0)),
                 (12, "Menunggu persetujuan PLN untuk tambah daya.", at(-2, 11, 0)),
             ]),
        dict(subject="Revisi faktur pajak proyek Website", status="on progress", prio="medium", user=5, agent=9,
             group="fin", type="question", channel="email", tags=["tagihan"], created=at(-5, 10, 30), replies=[
                 (5, "NPWP di faktur pajak proyek Website salah satu digit.", at(-5, 10, 30)),
                 (9, "Faktur revisi sedang diproses.", at(-4, 9, 0)),
             ]),
        dict(subject="Akun email karyawan baru belum aktif", status="open", prio="urgent", user=9, agent=6,
             group="tech", type="problem", channel="email", tags=["login"], created=ago(180), replies=[
                 (9, "Akun email untuk 3 karyawan baru belum bisa dipakai login.", ago(180)),
             ]),
    ]
    for spec in ticket_specs:
        add_ticket(co, spec, groups, types, channels, tags)

    approval_specs = [
        ("finance", "pending", "Reimbursement transport survei lokasi",
         "Biaya transport survei Graha Sentosa sebesar Rp 450.000.", 2, ago(5), {"amount": 450000, "currency": "IDR"}),
        ("task", "pending", "Perpanjangan tenggat: Backup database harian otomatis",
         "Mohon perpanjangan 3 hari karena menunggu storage tambahan.", 6, ago(120), {"task_id": tasks["backup"]}),
        ("project", "pending", "Penambahan anggaran Migrasi Server & Backup",
         "Tambahan Rp 15.000.000 untuk lisensi backup cloud.", 4, at(-1, 15, 30),
         {"project_id": projects["migr"], "amount": 15000000}),
        ("ticket", "pending", "Eskalasi tiket #1002 ke vendor lift",
         "Butuh teknisi pabrikan untuk pengecekan mesin unit B.", 8, at(-1, 8, 20), None),
        ("leave", "pending", "Cuti tahunan 3 hari",
         "Tanggal %s sampai %s untuk acara keluarga." % (day(13).strftime("%d/%m/%Y"), day(15).strftime("%d/%m/%Y")),
         9, at(-2, 10, 0), {"days": 3}),
        ("finance", "pending", "Pembelian lisensi Figma tim desain", "2 seat Figma Professional selama 1 tahun.",
         5, at(-3, 13, 0), {"amount": 7200000, "currency": "IDR"}),
        ("task", "approved", "Penutupan task: Setup CI/CD pipeline", None, 10, at(-4, 16, 30), None),
        ("project", "approved", "Perubahan jadwal milestone Uji Coba & Rilis",
         "Milestone dimundurkan 10 hari mengikuti jadwal UAT.", 4, at(-8, 9, 0), None),
        ("finance", "rejected", "Pembelian kursi kantor ergonomis", "5 unit kursi untuk ruang developer.", 4,
         at(-10, 11, 0), {"amount": 12500000, "currency": "IDR"}),
        ("timelog", "rejected", "Koreksi timesheet tanggal %s" % day(-6).strftime("%d/%m/%Y"),
         "Lupa mencatat lembur 3 jam di proyek Graha Sentosa.", 12, at(-6, 18, 0), {"hours": 3}),
    ]
    for module, status, title, desc, uid, requested, data in approval_specs:
        add_approval(co, module, status, title, desc, uid, requested, data)
    seed_settlements(co)
    seed_finance(co, roles={"me": 1, "sub1": 4, "sub2": 10, "sub3": 6},
                 hod={1: 2, 2: 1, 3: 2, 4: 1, 5: 2, 6: 1, 7: 2, 8: 2, 9: 2, 10: 1, 11: 2, 12: 2},
                 approvers={"hr": 9, "finance": 3, "tax": 3, "acc": 3, "cfo": 2},
                 currencies=["IDR", "USD", "SGD"],
                 clients=["PT Graha Sentosa Properti", "PT Mitra Karya Gedung", "RS Harapan Sehat",
                          "Apartemen Taman Kenari", "PT Aglift Indonesia"],
                 projects=["PSL", "MRQ", "MSB", "KDA"],
                 headers=[("Kekaryawanan", 1), ("Non-Kekaryawanan", 0), ("Operasional Proyek", 1)])
    seed_main_notifications(co, tasks, projects)


def seed_settlements(co):
    cats = {}
    for name in ("Transportasi", "Akomodasi", "Konsumsi", "Perlengkapan", "Lain-lain"):
        cid = STATE.ids.next("expense_detail_category")
        co.expense_detail_categories[cid] = {"id": cid, "company_id": co.id, "type": name, "category_name": name}
        cats[name] = cid

    def expense(code, uid, item, price, offset, desc, status="paid"):
        eid = STATE.ids.next("expense")
        co.expenses[eid] = {"id": eid, "code": code, "user_id": uid, "item_name": item, "price": price,
                            "purchase_date": day(offset), "purchase_from": None, "description": desc,
                            "payment_type": "transfer", "urgency": "normal", "status": status,
                            "created_at": at(offset, 9, 0), "updated_at": at(offset, 9, 0)}
        return eid

    def settlement(eid, status, created, approver=None, details=(), copied=False, copy_reff=None):
        sid = STATE.ids.next("settlement")
        co.settlement_seq += 1
        co.settlements[sid] = {"id": sid, "code": "SET-%d-%04d" % (STATE.today.year, co.settlement_seq),
                               "expense_id": eid, "user_id": co.expenses[eid]["user_id"], "price": 0,
                               "status": status, "state_id": None, "copy_reff": copy_reff, "is_copied": copied,
                               "approval_id": None, "approval_generated": status != "draft", "approver": approver,
                               "created_at": created, "updated_at": created}
        for j, (cat, remarks, amount, offset) in enumerate(details):
            bill = None if remarks == "Transport lokal" else seed_bill(
                "settlement", "%d-%d-%d" % (co.id, sid, j), "nota.pdf" if j % 2 == 0 else "struk.jpg", remarks)
            add_settlement_detail(co, sid, cats[cat], remarks, amount, day(offset), bill)
        recalc_settlement(co, sid)
        return sid

    me = co.me
    other = next((u for u in sorted(co.users) if u != me), me)
    e1 = expense("ADV-%d-0012" % STATE.today.year, me, "Perjalanan dinas Surabaya - survei lokasi lift", 7500000, -12,
                 "Tiket, hotel, dan transport lokal untuk survei 2 hari.")
    expense("ADV-%d-0015" % STATE.today.year, me, "Pembelian sparepart panel kontrol", 3200000, -6,
            "Relay dan kontaktor pengganti untuk unit B.")
    expense("ADV-%d-0017" % STATE.today.year, me, "Konsumsi rapat koordinasi proyek", 1250000, -3,
            "Rapat koordinasi dengan kontraktor utama.")
    e4 = expense("ADV-%d-0009" % STATE.today.year, me, "Sewa alat uji beban", 5000000, -25, None)
    e5 = expense("ADV-%d-0007" % STATE.today.year, me, "Akomodasi teknisi Batam", 4000000, -30, None)
    e6 = expense("ADV-%d-0004" % STATE.today.year, me, "Transport tim instalasi", 2000000, -40, None)
    e7 = expense("ADV-%d-0014" % STATE.today.year, other, "Biaya pengurusan izin operasional lift", 2750000, -9, None)
    settlement(e6, "done", at(-36, 10, 0), other, [("Transportasi", "Sewa mobil 3 hari", 1500000, -39),
                                                    ("Konsumsi", "Makan tim instalasi", 420000, -38)])
    settlement(e5, "rejected", at(-26, 14, 0), other, [("Akomodasi", "Hotel 4 malam", 3600000, -29),
                                                       ("Transportasi", "Taksi bandara", 750000, -29)])
    settlement(e4, "approved", at(-20, 11, 0), other, [("Perlengkapan", "Sewa load tester 5 hari", 5000000, -24)])
    settlement(e1, "draft", at(-2, 16, 0), None, [("Transportasi", "Tiket pesawat PP Jakarta-Surabaya", 3100000, -11),
                                                 ("Akomodasi", "Hotel 2 malam", 1800000, -11),
                                                 ("Transportasi", "Transport lokal", 450000, -10),
                                                 ("Konsumsi", "Makan selama survei", 600000, -10)])
    settlement(e7, "active", at(-1, 9, 30), me, [("Lain-lain", "Biaya administrasi izin", 2250000, -8),
                                                ("Transportasi", "Transport ke dinas terkait", 300000, -8)])


def add_settlement_detail(co, sid, category_id, remarks, amount, estdate, bill=None):
    did = STATE.ids.next("settlement_detail")
    ts = now()
    co.settlement_details[did] = {"id": did, "header_id": sid, "category_id": category_id, "remarks": remarks,
                                  "amount": amount, "expense_amount": None, "estdate": estdate, "reff_id": None,
                                  "bill": bill, "created_at": ts, "updated_at": ts}
    return did


def recalc_settlement(co, sid):
    s = co.settlements[sid]
    s["price"] = sum(d["amount"] for d in co.settlement_details.values() if d["header_id"] == sid)


def seed_second_company():
    co = Company(2, "PT Lift Nusantara Jaya", "LNJ Workspace", "admin@liftnusantara.co.id", 101, "LNJ")
    STATE.companies[co.id] = co
    add_user(co, 101, "Eki Pratama", "eki@aglift.app", "Proyek", "Project Manager", (106, 90, 205), False, "admin")
    add_user(co, 102, "Rina Marlina", "rina.marlina@liftnusantara.co.id", "Administrasi", "Admin Proyek",
             (216, 27, 96), False, gender="female")
    add_user(co, 103, "Yusuf Hidayat", "yusuf.hidayat@liftnusantara.co.id", "Teknik", "Supervisor Teknik",
             (0, 137, 123), True)
    add_user(co, 104, "Lina Kartika", "lina.kartika@liftnusantara.co.id", "Keuangan", "Staf Keuangan",
             (255, 143, 0), False, gender="female")
    add_user(co, 105, "Bayu Saputra", "bayu.saputra@liftnusantara.co.id", "Teknik", "Teknisi", (84, 110, 122))

    cols = {
        "incomplete": add_column(co, "Antrian", "incomplete", "#d21010"),
        "doing": add_column(co, "Dikerjakan", "doing", "#ffc107"),
        "completed": add_column(co, "Selesai", "completed", "#679c0d"),
    }
    cats = {}
    for key, name in [("install", "Instalasi"), ("maint", "Perawatan")]:
        cid = STATE.ids.next("task_category")
        co.categories[cid] = {"id": cid, "category_name": name}
        cats[key] = cid
    labels = {}
    for key, name, color in [("prio", "Prioritas", "#dc2626"), ("survey", "Survei", "#0891b2")]:
        lid = STATE.ids.next("label")
        co.labels[lid] = {"id": lid, "label_name": name, "color": color, "description": None}
        labels[key] = lid
    pcat = STATE.ids.next("project_category")
    co.project_categories[pcat] = {"id": pcat, "category_name": "Modernisasi"}

    projects = {}
    milestones = {}
    for key, name, code, status, start, deadline, pct, budget, members, ms in [
        ("hotel", "Modernisasi Lift Hotel Melati", "MLH", "in progress", -20, 20, 55, 780000000, [101, 103, 105],
         [("hotel_dismantle", "Pembongkaran Unit Lama", "complete", -20, -5),
          ("hotel_install", "Pemasangan Unit Baru", "incomplete", -4, 20)]),
        ("kenanga", "Perawatan Berkala Apartemen Kenanga", "PBK", "not started", 3, 60, 0, 120000000, [101, 105],
         []),
    ]:
        pid = STATE.ids.next("project")
        co.projects[pid] = {
            "id": pid, "name": name, "short_code": code, "summary": None, "status": status, "start": day(start),
            "start_time": "08:00:00", "deadline": day(deadline), "completed_on": None, "notes": None, "pct": pct,
            "budget": budget, "hours": None, "category_id": pcat, "currency": "IDR", "admin_id": 101,
            "created_at": at(start - 2, 9, 0), "updated_at": at(-1, 9, 0),
        }
        projects[key] = pid
        for uid in members:
            mid = STATE.ids.next("project_member")
            co.project_members[mid] = {"id": mid, "project_id": pid, "user_id": uid, "hourly_rate": None}
        for mkey, title, mstatus, ms_start, ms_end in ms:
            msid = STATE.ids.next("milestone")
            co.milestones[msid] = {"id": msid, "project_id": pid, "title": title, "summary": None, "cost": None,
                                   "status": mstatus, "start": day(ms_start), "end": day(ms_end),
                                   "add_to_budget": False, "created_at": at(start - 2, 9, 30)}
            milestones[mkey] = msid

    for heading, col, prio, start, due, project, ms, cat, lab, users, created, completed in [
        ("Pengukuran ulang hoistway", "doing", "high", -1, 0, "hotel", "hotel_install", "install", ["survey"],
         [101, 103], (-3, 9, 0), None),
        ("Pesan panel kontrol baru", "incomplete", "medium", 0, 3, "hotel", "hotel_install", "install", ["prio"],
         [101, 102], (-2, 10, 0), None),
        ("Laporan inspeksi bulanan", "completed", "medium", -5, -2, None, None, "maint", [], [105, 101],
         (-6, 8, 0), (-2, 15, 0)),
        ("Koordinasi jadwal dengan manajemen hotel", "incomplete", "low", -3, -1, "hotel", None, None, [],
         [101], (-4, 11, 0), None),
        ("Update daftar harga sparepart", "incomplete", "low", None, None, None, None, None, [], [104, 101],
         (-8, 13, 0), None),
    ]:
        add_task(co, heading=heading, description=None, priority=prio, column_id=cols[col],
                 start=day(start) if start is not None else None, due=day(due) if due is not None else None,
                 project_id=projects.get(project), milestone_id=milestones.get(ms), category_id=cats.get(cat),
                 label_ids=[labels[k] for k in lab], user_ids=users, created_by=101, created_at=at(*created),
                 completed_on=at(*completed) if completed else None)

    did = STATE.ids.next("discussion_category")
    co.discussion_categories[did] = {"id": did, "name": "Umum", "color": "#6A5ACD"}
    disc = STATE.ids.next("discussion")
    co.discussions[disc] = {"id": disc, "project_id": projects["hotel"], "category_id": did,
                            "title": "Jam kerja di area lobi hotel", "user_id": 103, "created_at": at(-3, 8, 0),
                            "updated_at": at(-3, 8, 5)}
    rid = STATE.ids.next("discussion_reply")
    co.replies[rid] = {"id": rid, "discussion_id": disc, "user_id": 103,
                       "body": "Pekerjaan bising hanya boleh pukul 10.00 sampai 16.00.", "created_at": at(-3, 8, 5),
                       "updated_at": at(-3, 8, 5)}

    gid = STATE.ids.next("ticket_group")
    co.ticket_groups[gid] = {"id": gid, "group_name": "Teknisi", "agents": [103, 105]}
    types = {}
    for key, name in [("problem", "Masalah"), ("question", "Pertanyaan")]:
        tid = STATE.ids.next("ticket_type")
        co.ticket_types[tid] = {"id": tid, "type": name}
        types[key] = tid
    channels = {}
    for key, name in [("phone", "Telepon"), ("email", "Email")]:
        chid = STATE.ids.next("ticket_channel")
        co.ticket_channels[chid] = {"id": chid, "channel_name": name}
        channels[key] = chid
    tags = {}
    for name in ["hotel", "darurat"]:
        tgid = STATE.ids.next("ticket_tag_list")
        co.tag_catalog[tgid] = {"id": tgid, "tag_name": name}
        tags[name] = tgid
    groups = {"tech": gid}
    add_ticket(co, dict(subject="Lift hotel berhenti mendadak di lantai 3", status="open", prio="urgent", user=102,
                        agent=103, group="tech", type="problem", channel="phone", tags=["hotel", "darurat"],
                        created=ago(75), replies=[(102, "Tamu sempat terjebak 5 menit, mohon segera dicek.", ago(75))]),
               groups, types, channels, tags)
    add_ticket(co, dict(subject="Permintaan penawaran harga perawatan", status="closed", prio="low", user=104,
                        agent=105, group="tech", type="question", channel="email", tags=[], created=at(-9, 10, 0),
                        close=-7, replies=[(104, "Mohon penawaran perawatan 6 unit lift.", at(-9, 10, 0)),
                                           (105, "Penawaran sudah dikirim via email.", at(-7, 14, 0))]),
               groups, types, channels, tags)
    add_approval(co, "finance", "pending", "Uang muka pembelian panel kontrol", "DP 30% ke vendor panel kontrol.",
                 102, ago(45), {"amount": 54000000, "currency": "IDR"})
    add_approval(co, "leave", "approved", "Izin sakit 1 hari", None, 105, at(-5, 7, 30), None)
    seed_finance(co, roles={"me": 101, "sub1": 105, "sub2": 102, "sub3": 103},
                 hod={101: 103, 102: 101, 103: 101, 104: 103, 105: 101},
                 approvers={"hr": 102, "finance": 104, "tax": 104, "acc": 104, "cfo": 103},
                 currencies=["IDR", "USD"],
                 clients=["Hotel Melati", "Apartemen Kenanga", "PT Lift Nusantara Jaya"],
                 projects=["MLH", "PBK"],
                 headers=[("Kekaryawanan", 1), ("Non-Kekaryawanan", 0)])
    seed_second_notifications(co)


def add_task(co, heading, description, priority, column_id, start=None, due=None, start_time=None, due_time=None,
             project_id=None, milestone_id=None, category_id=None, label_ids=None, user_ids=None, created_by=None,
             created_at=None, completed_on=None, is_private=False, billable=False, est=None):
    tid = STATE.ids.next("task")
    co.task_seq += 1
    created_at = created_at or now()
    co.tasks[tid] = {
        "id": tid, "short_code": "%s-%d" % (co.short, co.task_seq), "heading": heading, "description": description,
        "priority": priority, "column_id": column_id, "start": start, "start_time": start_time, "due": due,
        "due_time": due_time, "project_id": project_id, "milestone_id": milestone_id, "category_id": category_id,
        "label_ids": list(label_ids or []), "user_ids": list(user_ids or []), "created_by": created_by or co.me,
        "created_at": created_at, "updated_at": completed_on or created_at, "completed_on": completed_on,
        "is_private": is_private, "billable": billable, "est_h": est[0] if est else 0, "est_m": est[1] if est else 0,
    }
    return tid


def add_subtask(co, task_id, title, users, created, parent=None, status="incomplete", completed=None, start=None,
                due=None, desc=None, added_by=1):
    sid = STATE.ids.next("subtask")
    siblings = [s for s in co.subtasks.values() if s["task_id"] == task_id and s["reff_id"] == parent]
    nodes = co.subtasks[parent]["nodes"] + 1 if parent else 0
    co.subtasks[sid] = {
        "id": sid, "task_id": task_id, "title": title, "description": desc, "status": status, "reff_id": parent,
        "nodes": nodes, "position": len(siblings), "start": day(start) if isinstance(start, int) else start,
        "due": day(due) if isinstance(due, int) else due, "completed_on": completed, "assigned": list(users),
        "added_by": added_by if added_by in co.users else co.me, "created_at": created,
        "updated_at": completed or created,
    }
    return sid


def add_ticket(co, spec, groups, types, channels, tags):
    tid = STATE.ids.next("ticket")
    co.ticket_seq += 1
    created = spec["created"]
    last = spec["replies"][-1][2] if spec["replies"] else created
    co.tickets[tid] = {
        "id": tid, "number": co.ticket_seq, "subject": spec["subject"], "status": spec["status"],
        "priority": spec["prio"], "user_id": spec["user"], "agent_id": spec["agent"],
        "group_id": groups.get(spec["group"]), "type_id": types.get(spec["type"]),
        "channel_id": channels.get(spec["channel"]), "project_id": None, "task_id": None,
        "mobile": spec.get("mobile"), "close_date": day(spec["close"]) if spec.get("close") is not None else None,
        "created_at": created, "updated_at": last,
    }
    for name in spec["tags"]:
        aid = STATE.ids.next("ticket_tag")
        co.ticket_tags[aid] = {"id": aid, "ticket_id": tid, "tag_id": tags[name]}
    for ruid, message, rcreated, *rest in spec["replies"]:
        rid = STATE.ids.next("ticket_reply")
        co.ticket_replies[rid] = {"id": rid, "ticket_id": tid, "user_id": ruid, "message": message,
                                  "created_at": rcreated, "updated_at": rest[0] if rest else rcreated}
    return tid


def add_approval(co, module, status, title, desc, uid, requested, data):
    aid = STATE.ids.next("approval")
    co.approvals[aid] = {"id": aid, "module": module, "status": status, "title": title, "description": desc,
                         "requested_by": uid, "requested_at": requested, "data": data, "reason":
                             "Anggaran kuartal ini sudah terpakai." if status == "rejected" else None,
                         "acted_at": requested + timedelta(hours=5) if status != "pending" else None,
                         "acted_by": co.me if status != "pending" else None}
    return aid


def staging():
    return BACKEND == "staging"


def column_slug(co, t):
    col = co.columns.get(t["column_id"])
    return col["slug"] if col else None


def task_is_open(co, t):
    return column_slug(co, t) not in CLOSED_SLUGS


def assert_not_completed(co, t):
    if staging() and column_slug(co, t) == "completed":
        raise Fail(422, LOCKED_MESSAGE)


def completion_blockers(co, t):
    dependent = co.tasks.get(t.get("dependent_task_id"))
    if dependent is not None and column_slug(co, dependent) != "completed":
        return ["The dependent task must be completed first."]
    blockers = []
    if not any(f["task_id"] == t["id"] and f["sub_task_id"] is None for f in co.files.values()):
        blockers.append("Please attach at least one file before completing this task.")
    if any(s["task_id"] == t["id"] and s["status"] != "complete" for s in co.subtasks.values()):
        blockers.append("There are still incomplete sub-tasks in this task.")
    return blockers


def assert_can_move(co, t, column_id):
    if not staging():
        return
    if co.columns[column_id]["slug"] == "completed" and column_slug(co, t) != "completed":
        blockers = completion_blockers(co, t)
        if blockers:
            raise Fail(422, blockers[0], {"board_column_id": blockers})


def task_capabilities(t):
    return {"edit": "edit_tasks" not in DENIED, "delete": "delete_tasks" not in DENIED,
            "change_status": "change_status" not in DENIED}


def apply_personal_filters(co, me, items, scope, due, due_days=None):
    if scope == "assigned":
        items = [t for t in items if me in t["user_ids"]]
    elif scope == "created":
        items = [t for t in items if t["created_by"] == me]
    if not due:
        return items
    today = now().date()
    if due == "today":
        return [t for t in items if t["due"] == today]
    if due == "overdue":
        return [t for t in items if t["due"] and t["due"] < today and task_is_open(co, t)]
    until = today + timedelta(days=UPCOMING_DAYS if due_days is None else due_days)
    return [t for t in items if t["due"] and today < t["due"] <= until and task_is_open(co, t)]


def column_json(col):
    return {"id": col["id"], "column_name": col["column_name"], "slug": col["slug"],
            "label_color": col["label_color"], "priority": col["priority"]}


def label_json(lab):
    return {"id": lab["id"], "label_name": lab["label_name"], "color": lab["color"],
            "description": lab["description"]}


def task_json(co, t):
    col = co.columns.get(t["column_id"]) or next(iter(co.columns.values()))
    project = co.projects.get(t["project_id"])
    milestone = co.milestones.get(t["milestone_id"])
    category = co.categories.get(t["category_id"])
    data = {
        "id": t["id"],
        "task_short_code": t["short_code"],
        "heading": t["heading"],
        "description": t["description"],
        "priority": t["priority"],
        "status": col["slug"],
        "board_column_id": col["id"],
        "board_column": column_json(col),
        "start_date": ymd(t["start"]),
        "start_time": t["start_time"],
        "due_date": ymd(t["due"]),
        "due_time": t["due_time"],
        "project_id": project["id"] if project else None,
        "project": {"id": project["id"], "project_name": project["name"],
                    "project_short_code": project["short_code"]} if project else None,
        "milestone_id": milestone["id"] if milestone else None,
        "milestone": {"id": milestone["id"], "milestone_title": milestone["title"],
                      "start_date": ymd(milestone["start"]), "end_date": ymd(milestone["end"])} if milestone else None,
        "task_category_id": category["id"] if category else None,
        "category": category if category else None,
        "is_private": t["is_private"],
        "billable": t["billable"],
        "estimate_hours": t["est_h"],
        "estimate_minutes": t["est_m"],
        "users": [user_ref(uid) for uid in t["user_ids"] if find_user(uid)],
        "labels": [label_json(co.labels[lid]) for lid in t["label_ids"] if lid in co.labels],
        "created_by": user_ref(t["created_by"]),
        "sub_tasks_count": sum(1 for s in co.subtasks.values() if s["task_id"] == t["id"]),
        "comments_count": sum(1 for c in co.comments.values() if c["task_id"] == t["id"]),
        "files_count": sum(1 for f in co.files.values() if f["task_id"] == t["id"] and f["sub_task_id"] is None),
        "dependent_task_id": t.get("dependent_task_id"),
        "completed_on": utc_iso(t["completed_on"]),
        "created_at": utc_iso(t["created_at"]),
        "updated_at": utc_iso(t["updated_at"]),
    }
    if staging():
        data["can"] = task_capabilities(t)
    return data


def subtask_json(co, s):
    return {
        "id": s["id"],
        "task_id": s["task_id"],
        "title": s["title"],
        "description": s["description"],
        "status": s["status"],
        "reff_id": s["reff_id"],
        "nodes": s["nodes"],
        "position": s["position"],
        "start_date": ymd(s["start"]),
        "due_date": ymd(s["due"]),
        "completed_on": utc_iso(s["completed_on"]),
        "assigned_to": [user_brief(uid) for uid in s["assigned"] if find_user(uid)],
        "added_by": user_brief(s["added_by"]),
        "files_count": sum(1 for f in co.files.values() if f["sub_task_id"] == s["id"]),
        "created_at": utc_iso(s["created_at"]),
        "updated_at": utc_iso(s["updated_at"]),
    }


def comment_json(c, me):
    likes = sum(1 for v in c["reactions"].values() if v == "thumbs-up")
    dislikes = sum(1 for v in c["reactions"].values() if v == "thumbs-down")
    return {
        "id": c["id"], "task_id": c["task_id"], "comment": c["comment"], "user_id": c["user_id"],
        "user": user_ref(c["user_id"]), "like_count": likes, "dislike_count": dislikes,
        "user_reaction": c["reactions"].get(me), "created_at": utc_iso(c["created_at"]),
        "updated_at": utc_iso(c["updated_at"]),
    }


def note_json(n):
    return {"id": n["id"], "task_id": n["task_id"], "note": n["note"], "user_id": n["user_id"],
            "user": user_ref(n["user_id"]), "created_at": utc_iso(n["created_at"]),
            "updated_at": utc_iso(n["updated_at"])}


def file_url_for(f):
    return "%s/storage/files/%d/%s" % (BASE_URL, f["id"], quote(f["filename"])) if f["has_url"] else None


def file_json(f):
    uploader = find_user(f["uploaded_by"])
    return {
        "id": f["id"], "task_id": f["task_id"], "sub_task_id": f["sub_task_id"], "filename": f["filename"],
        "hashname": f["hashname"], "size": f["size"], "description": f["description"], "status": f["status"],
        "file_url": file_url_for(f), "external_link": f["external_link"],
        "external_link_name": f["external_link_name"],
        "uploaded_by": {"id": uploader["id"], "name": uploader["name"]} if uploader else None,
        "created_at": utc_iso(f["created_at"]), "updated_at": utc_iso(f["updated_at"]),
    }


def currency_json(code):
    return dict(CURRENCIES.get(code) or {"id": 99, "currency_code": code, "currency_symbol": code,
                                         "currency_name": code})


def project_member_json(m):
    return {"id": m["id"], "project_id": m["project_id"], "user_id": m["user_id"], "hourly_rate": m["hourly_rate"],
            "user": user_ref(m["user_id"])}


def project_json(co, p):
    category = co.project_categories.get(p["category_id"])
    members = [m for m in co.project_members.values() if m["project_id"] == p["id"]]
    return {
        "id": p["id"],
        "project_name": p["name"],
        "project_short_code": p["short_code"],
        "project_summary": p["summary"],
        "status": p["status"],
        "start_date": fmt_date(p["start"]),
        "start_time": p["start_time"],
        "deadline": fmt_date(p["deadline"]),
        "completed_on": utc_iso(p["completed_on"]),
        "notes": p["notes"],
        "completion_percent": p["pct"],
        "project_budget": num(p["budget"]),
        "hours_allocated": num(p["hours"]),
        "category_id": category["id"] if category else None,
        "category": category if category else None,
        "currency_id": currency_json(p["currency"])["id"] if p["currency"] else None,
        "currency": currency_json(p["currency"]) if p["currency"] else None,
        "project_admin": user_ref(p["admin_id"]),
        "member": [project_member_json(m) for m in members],
        "tasks_count": sum(1 for t in co.tasks.values() if t["project_id"] == p["id"]),
        "milestones_count": sum(1 for m in co.milestones.values() if m["project_id"] == p["id"]),
        "created_at": utc_iso(p["created_at"]),
        "updated_at": utc_iso(p["updated_at"]),
    }


def milestone_json(co, m):
    project = co.projects.get(m["project_id"])
    code = project["currency"] if project else "IDR"
    return {
        "id": m["id"], "project_id": m["project_id"], "milestone_title": m["title"], "summary": m["summary"],
        "cost": num(m["cost"]), "status": m["status"], "invoice_created": False,
        "add_to_budget": m["add_to_budget"], "currency": currency_json(code) if code else None,
        "start_date": ymd(m["start"]), "end_date": ymd(m["end"]), "created_at": utc_iso(m["created_at"]),
    }


def discussion_json(co, d):
    cat = co.discussion_categories.get(d["category_id"])
    replies = [r for r in co.replies.values() if r["discussion_id"] == d["id"]]
    return {
        "id": d["id"], "project_id": d["project_id"], "discussion_category_id": cat["id"] if cat else None,
        "category": {"id": cat["id"], "name": cat["name"], "color": cat["color"]} if cat else None,
        "title": d["title"], "user": user_ref(d["user_id"]), "replies_count": len(replies),
        "created_at": utc_iso(d["created_at"]), "updated_at": utc_iso(d["updated_at"]),
    }


def reply_json(r):
    return {"id": r["id"], "discussion_id": r["discussion_id"], "user": user_ref(r["user_id"]), "body": r["body"],
            "created_at": utc_iso(r["created_at"]), "updated_at": utc_iso(r["updated_at"])}


def ticket_tag_json(co, a):
    tag = co.tag_catalog.get(a["tag_id"])
    return {"id": a["id"], "ticket_id": a["ticket_id"], "tag_id": a["tag_id"],
            "tag": {"id": tag["id"], "tag_name": tag["tag_name"]} if tag else None}


def ticket_json(co, t):
    group = co.ticket_groups.get(t["group_id"])
    ttype = co.ticket_types.get(t["type_id"])
    channel = co.ticket_channels.get(t["channel_id"])
    return {
        "id": t["id"],
        "ticket_number": t["number"],
        "subject": t["subject"],
        "status": t["status"],
        "priority": t["priority"],
        "user_id": t["user_id"],
        "agent_id": t["agent_id"],
        "group_id": t["group_id"],
        "type_id": t["type_id"],
        "channel_id": t["channel_id"],
        "project_id": t["project_id"],
        "task_id": t["task_id"],
        "mobile": t["mobile"],
        "user": user_ref(t["user_id"]),
        "agent": user_ref(t["agent_id"]),
        "group": {"id": group["id"], "group_name": group["group_name"]} if group else None,
        "type": dict(ttype) if ttype else None,
        "channel": dict(channel) if channel else None,
        "tags": [ticket_tag_json(co, a) for a in co.ticket_tags.values() if a["ticket_id"] == t["id"]],
        "replies_count": sum(1 for r in co.ticket_replies.values() if r["ticket_id"] == t["id"]),
        "close_date": fmt_date(t["close_date"]),
        "created_at": utc_iso(t["created_at"]),
        "updated_at": utc_iso(t["updated_at"]),
    }


def ticket_reply_json(r):
    return {"id": r["id"], "ticket_id": r["ticket_id"], "user": user_ref(r["user_id"]), "message": r["message"],
            "created_at": utc_iso(r["created_at"]), "updated_at": utc_iso(r["updated_at"])}


def approval_json(a):
    u = find_user(a["requested_by"])
    avatar = avatar_url(u) if u else None
    return {
        "id": a["id"], "title": a["title"], "description": a["description"], "module": a["module"],
        "status": a["status"],
        "requested_by": {"id": u["id"], "name": u["name"], "email": u["email"], "avatar": avatar} if u else None,
        "avatar": avatar, "requested_at": utc_iso(a["requested_at"]), "data": a["data"],
        "reason": a["reason"], "approved_by": user_ref(a["acted_by"]), "acted_at": utc_iso(a["acted_at"]),
        "created_at": utc_iso(a["requested_at"]),
    }


def paginate(c, items, default_per_page=15):
    per_page = max(1, min(to_int(c.q("per_page")) or default_per_page, 500))
    page = max(1, to_int(c.q("page")) or 1)
    total = len(items)
    last_page = max(1, -(-total // per_page))
    start = (page - 1) * per_page
    chunk = items[start:start + per_page]
    url = BASE_URL + c.path

    def link(p):
        return "%s?page=%d" % (url, p) if 1 <= p <= last_page else None

    return {
        "data": chunk,
        "links": {"first": link(1), "last": link(last_page), "prev": link(page - 1), "next": link(page + 1)},
        "meta": {"current_page": page, "from": start + 1 if chunk else None, "last_page": last_page,
                 "path": url, "per_page": per_page, "to": start + len(chunk) if chunk else None, "total": total},
    }


def sort_items(items, key, order, keyfns, default):
    fn = keyfns.get(key) or keyfns[default]
    items.sort(key=lambda x: (fn(x), x["id"]), reverse=(str(order).lower() == "desc"))
    return items


def date_key(d):
    return d or date.min


def dt_key(dt):
    return dt.timestamp() if dt else float("-inf")


def need(container, key):
    item = container.get(key)
    if item is None:
        raise NotFound()
    return item


def message(text, data=None, status=200):
    payload = {"message": text}
    if data is not None:
        payload["data"] = data
    return Resp(status, payload)


ROUTES = []


def route(method, pattern, public=False, staging_only=False):
    rx = re.compile("^" + pattern + "$")

    def deco(fn):
        ROUTES.append((method, rx, fn, public, staging_only))
        return fn

    return deco


class Ctx:
    def __init__(self, method, path, query, headers, body, form, files):
        self.method = method
        self.path = path
        self.query = query
        self.headers = headers
        self.body = body if isinstance(body, dict) else {}
        self.raw_body = body
        self.form = form
        self.files = files
        self.args = ()
        self.co = None
        self.me = None

    def q(self, key):
        value = self.query.get(key)
        return value if value not in (None, "") else None

    def has(self, key):
        return key in self.body


def resolve_company(c):
    cid = to_int(c.headers.get("x-company-id"))
    uid = to_int(c.headers.get("x-user-id"))
    co = STATE.companies.get(cid) if cid is not None else None
    if co is None and uid is not None:
        co = next((x for x in STATE.company_list() if uid in x.users), None)
    if co is None:
        co = STATE.company_list()[0]
    c.co = co
    c.me = uid if uid in co.users else co.me


@route("POST", r"/api/login", public=True)
def login(c):
    email = str(c.body.get("email") or "").strip().lower()
    password = str(c.body.get("password") or "")
    errors = {}
    if not email:
        errors["email"] = ["Email wajib diisi."]
    elif not re.match(r"^[^@\s]+@[^@\s]+\.[^@\s]+$", email):
        errors["email"] = ["Format email tidak valid."]
    if not password:
        errors["password"] = ["Password wajib diisi."]
    elif len(password) < 8:
        errors["password"] = ["Password minimal 8 karakter."]
    if errors:
        raise Invalid(errors)
    if email == "wrong@aglift.app":
        return Resp(401, {"message": "Email atau password salah."})
    if email == "2fa-503@aglift.app":
        return Resp(503, {"message": "Verifikasi dua langkah belum dikonfigurasi di server."})
    methods = TWO_FACTOR_ACCOUNTS.get(email)
    if methods:
        challenge = uuid.uuid4().hex + uuid.uuid4().hex
        email_sent = methods == ["email"]
        TWO_FACTOR[challenge] = {"methods": methods, "expires": _time.time() + TWO_FACTOR_TTL, "wrong": 0,
                                 "email_code": email_sent, "resends": []}
        if email_sent:
            print("2FA: kode email %s dikirim (login)" % TWO_FACTOR_EMAIL_CODE, flush=True)
        return envelope_next("Verifikasi dua langkah diperlukan.", {
            "challenge_token": challenge, "methods": methods, "email_sent": email_sent,
            "expires_in": TWO_FACTOR_TTL,
        }, "two_factor")
    co = STATE.company_list()[0]
    u = co.users[co.me]
    token = "%d|%s" % (STATE.ids.next("token"), uuid.uuid4().hex + uuid.uuid4().hex[:8])
    return Resp(200, {
        "status": "success", "message": "Login berhasil.", "token": token, "token_type": "Bearer",
        "data": {"id": u["id"], "name": u["name"], "email": u["email"], "role": u["role"], "image": avatar_url(u)},
    })


def two_factor_challenge(c):
    token = str(c.body.get("challenge_token") or "")
    state = TWO_FACTOR.get(token)
    if state is None or state["expires"] <= _time.time():
        TWO_FACTOR.pop(token, None)
        return None, None
    return token, state


def two_factor_expired():
    return Resp(401, {"message": "Sesi verifikasi sudah tidak berlaku. Silakan login ulang."})


@route("POST", r"/api/login/two-factor", public=True)
def login_two_factor(c):
    token, state = two_factor_challenge(c)
    if state is None:
        return two_factor_expired()
    method = str(c.body.get("method") or "")
    code = str(c.body.get("code") or "")
    if method not in state["methods"]:
        raise Invalid({"method": ["Metode verifikasi ini tidak tersedia untuk akun Anda."]})
    if code in TWO_FACTOR_MAGIC:
        status, text = TWO_FACTOR_MAGIC[code]
        if status == 401:
            TWO_FACTOR.pop(token, None)
        return Resp(status, {"message": text})
    if method == "totp":
        valid = code == TWO_FACTOR_TOTP
    elif method == "email":
        valid = state["email_code"] and code == TWO_FACTOR_EMAIL_CODE
        state["email_code"] = False
    else:
        valid = code in TWO_FACTOR_RECOVERY
        if valid:
            TWO_FACTOR_RECOVERY.discard(code)
    if not valid:
        state["wrong"] += 1
        if state["wrong"] >= 5:
            TWO_FACTOR.pop(token, None)
            return two_factor_expired()
        raise Invalid({"code": ["Kode verifikasi salah."]})
    TWO_FACTOR.pop(token, None)
    co = STATE.company_list()[0]
    u = co.users[co.me]
    bearer = "%d|%s" % (STATE.ids.next("token"), uuid.uuid4().hex + uuid.uuid4().hex[:8])
    return envelope("Login berhasil.", {
        "token": bearer, "token_type": "Bearer",
        "user": {"id": u["id"], "name": u["name"], "email": u["email"], "role": u["role"], "image": avatar_url(u)},
    })


@route("POST", r"/api/login/two-factor/resend", public=True)
def login_two_factor_resend(c):
    token, state = two_factor_challenge(c)
    if state is None:
        return two_factor_expired()
    if "email" not in state["methods"]:
        return Resp(400, {"message": "Verifikasi lewat email tidak tersedia untuk akun ini."})
    started = _time.time()
    state["resends"] = [t for t in state["resends"] if started - t < 60]
    if len(state["resends"]) >= 3:
        return Resp(429, {"message": "Too Many Attempts."})
    state["resends"].append(started)
    state["email_code"] = True
    state["expires"] = started + TWO_FACTOR_TTL
    print("2FA: kode email %s dikirim (kirim ulang)" % TWO_FACTOR_EMAIL_CODE, flush=True)
    return envelope("Kode verifikasi dikirim.", {"expires_in": TWO_FACTOR_TTL})


@route("POST", r"/api/logout")
def logout(c):
    return message("Logout berhasil.")


@route("GET", r"/api/workspace")
def workspace(c):
    data = []
    for co in STATE.company_list()[:1] if SINGLE_WORKSPACE else STATE.company_list():
        u = co.users[co.me]
        data.append({
            "id": u["id"], "company_id": co.id, "name": u["name"], "email": u["email"], "image": avatar_url(u),
            "status": "active",
            "company": {"id": co.id, "company_name": co.name, "app_name": co.app_name,
                        "company_email": co.email, "logo_url": None},
        })
    return {"data": data}


@route("GET", r"/api/users/(\d+)/details")
def user_details(c, uid):
    u = find_user(int(uid))
    if not u:
        raise NotFound()
    co = STATE.companies[u["company_id"]]
    dept_id = next((k for k, v in co.departments.items() if v == u["dept"]), None)
    desig_id = next((k for k, v in co.designations.items() if v == u["designation"]), None)
    return {"data": {
        "id": u["id"], "name": u["name"], "email": u["email"], "image": avatar_url(u), "mobile": u["mobile"],
        "gender": u["gender"], "status": "active", "company_id": co.id, "role": u["role"],
        "department": {"id": dept_id, "team_name": u["dept"]},
        "designation": {"id": desig_id, "name": u["designation"]},
        "employee_detail": {"employee_id": "%s-%03d" % (co.short, u["id"]), "joining_date": ymd(day(-400 - u["id"] * 13))},
    }}


@route("GET", r"/api/users/(\d+)")
def user_show(c, uid):
    u = find_user(int(uid))
    if not u:
        raise NotFound()
    return {"data": {"id": u["id"], "name": u["name"], "email": u["email"], "image": avatar_url(u),
                     "company_id": u["company_id"], "status": "active", "dark_theme": 0, "rtl": 0, "locale": "id"}}


@route("GET", r"/api/users/(\d+)/permissions")
def user_permissions(c, uid):
    if not find_user(int(uid)):
        raise NotFound()
    items = []
    for i, (name, module) in enumerate(PERMISSIONS, 1):
        items.append({"id": i, "name": name, "display_name": name.replace("_", " ").title(), "module": module,
                      "permission_type_id": 5 if name in DENIED else 4})
    return paginate(c, items, 100)


@route("GET", r"/api/dashboard")
def dashboard(c):
    co = c.co
    if not staging():
        return {"status": "success", "message": "Active workspace retrieved",
                "data": {"user_id": c.me, "company_id": co.id}}
    return {"status_code": 200, "status": "success", "message": "Dashboard retrieved successfully", "data": {
        "user_id": c.me,
        "company_id": co.id,
        "tasks": dashboard_tasks(co, c.me),
        "approvals": approvals_summary(co, c.me),
    }}


def dashboard_tasks(co, me):
    if "view_tasks" in DENIED:
        return None
    today = now().date()
    mine = [t for t in co.tasks.values() if me in t["user_ids"]]
    today_open = [t for t in mine if t["due"] == today and task_is_open(co, t)]
    today_done = [t for t in mine if t["due"] == today and column_slug(co, t) == "completed"]
    overdue = apply_personal_filters(co, me, mine, None, "overdue")
    upcoming = apply_personal_filters(co, me, mine, None, "upcoming")
    today_open.sort(key=lambda t: (normalize_time(t["due_time"]) or "23:59:59", t["id"]))
    upcoming.sort(key=lambda t: (t["due"], normalize_time(t["due_time"]) or "23:59:59", t["id"]))
    return {
        "scope": "assigned",
        "date": today.isoformat(),
        "today": {"open": len(today_open), "completed": len(today_done),
                  "items": [task_json(co, t) for t in today_open[:3]]},
        "overdue": {"open": len(overdue)},
        "upcoming": {"open": len(upcoming), "days": UPCOMING_DAYS,
                     "items": [task_json(co, t) for t in upcoming[:3]]},
    }


def approvals_summary(co, me):
    return inbox_summary(co, me)


def is_task_completed(co, t):
    col = co.columns.get(t["column_id"])
    return t["completed_on"] is not None or (col is not None and "completed" in col["slug"])


def task_due_dt(t):
    hh, mm = 23, 59
    if t["due_time"]:
        parts = t["due_time"].split(":")
        hh, mm = int(parts[0]), int(parts[1])
    return datetime.combine(t["due"], time(hh, mm), LOCAL_TZ)


def normalize_time(value):
    if value in (None, ""):
        return None
    m = re.match(r"^(\d{1,2}):(\d{2})(?::(\d{2}))?", str(value).strip())
    if not m:
        return None
    return "%02d:%02d:%02d" % (int(m.group(1)), int(m.group(2)), int(m.group(3) or 0))


@route("GET", r"/api/tasks/board-columns")
def board_columns(c):
    return {"data": [column_json(col) for col in sorted(c.co.columns.values(), key=lambda x: x["priority"])]}


@route("GET", r"/api/tasks/categories")
def task_categories(c):
    return {"data": [dict(v) for v in c.co.categories.values()]}


@route("GET", r"/api/labels")
def label_catalog(c):
    return {"data": [label_json(v) for v in c.co.labels.values()]}


@route("GET", r"/api/tasks")
def list_tasks(c):
    co = c.co
    if staging() and "view_tasks" in DENIED:
        raise Fail(403, "You do not have permission")
    items = list(co.tasks.values())
    status = c.q("status")
    if status and staging():
        items = [t for t in items if column_slug(co, t) == status]
    elif status:
        items = [t for t in items if co.columns.get(t["column_id"], {}).get("slug") == status
                 or str(t["column_id"]) == status]
    priority = c.q("priority")
    if priority:
        items = [t for t in items if t["priority"] == priority.lower()]
    search = c.q("search")
    if search:
        s = search.lower()
        items = [t for t in items if s in t["heading"].lower() or s in t["short_code"].lower()]
    category = to_int(c.q("category_id"))
    if category:
        items = [t for t in items if t["category_id"] == category]
    project = to_int(c.q("project_id"))
    if project:
        items = [t for t in items if t["project_id"] == project]
    frm, to = parse_date(c.q("from")), parse_date(c.q("to"))
    if frm or to:
        items = [t for t in items if t["due"] and (not frm or t["due"] >= frm) and (not to or t["due"] <= to)]
    if staging():
        scope, due = c.q("scope"), c.q("due")
        errors = {}
        if scope is not None and scope not in ("assigned", "created"):
            errors["scope"] = ["The selected scope is invalid."]
        if due is not None and due not in ("today", "overdue", "upcoming"):
            errors["due"] = ["The selected due is invalid."]
        due_days = c.q("due_days")
        if due_days is not None:
            days = lv_int(due_days)
            if days is None:
                errors["due_days"] = ["The due days field must be an integer."]
            elif days < 1:
                errors["due_days"] = ["The due days field must be at least 1."]
            elif days > 30:
                errors["due_days"] = ["The due days field must not be greater than 30."]
        if errors:
            raise Invalid(errors)
        items = apply_personal_filters(co, c.me, items, scope, due, to_int(due_days))
    sort_items(items, c.q("sort") or "created_at", c.q("order") or "desc", {
        "created_at": lambda t: dt_key(t["created_at"]),
        "due_date": lambda t: date_key(t["due"]),
        "start_date": lambda t: date_key(t["start"]),
        "heading": lambda t: t["heading"].casefold(),
        "priority": lambda t: TASK_PRIORITIES.index(t["priority"]) if t["priority"] in TASK_PRIORITIES else 0,
    }, "created_at")
    return paginate(c, [task_json(co, t) for t in items], 15)


@route("POST", r"/api/tasks")
def create_task(c):
    co = c.co
    b = c.body
    errors = {}
    heading = str(b.get("heading") or "").strip()
    if not heading:
        errors["heading"] = ["Judul task wajib diisi."]
    start = parse_carbon_date(b.get("start_date"))
    due = parse_carbon_date(b.get("due_date"))
    if start and due and due < start:
        errors["due_date"] = ["Tanggal tenggat harus sama dengan atau setelah tanggal mulai."]
    priority = str(b.get("priority") or "medium").lower()
    if priority not in TASK_PRIORITIES:
        errors["priority"] = ["Prioritas tidak valid."]
    category = to_int(b.get("task_category_id"))
    if category is not None and category not in co.categories:
        errors["task_category_id"] = ["Kategori tidak ditemukan."]
    project = to_int(b.get("project_id"))
    if project is not None and project not in co.projects:
        errors["project_id"] = ["Proyek tidak ditemukan."]
    if errors:
        raise Invalid(errors)
    column = to_int(b.get("board_column_id"))
    if column not in co.columns:
        column = min(co.columns.values(), key=lambda x: x["priority"])["id"]
    users = []
    if staging():
        users = [u for u in id_list(b.get("user_ids")) if u in co.users]
        required = to_bool(b.get("is_private")) or (c.has("user_ids") and "create_unassigned_tasks" in DENIED)
        if not users and required:
            raise Invalid({"user_ids": ["The Assigned To field is required."]})
    description = b.get("description")
    tid = add_task(co, heading=heading, description=str(description) if description else None, priority=priority,
                   column_id=column, start=start, due=due, start_time=normalize_time(b.get("start_time")),
                   due_time=normalize_time(b.get("due_time")), project_id=project,
                   milestone_id=to_int(b.get("milestone_id")) if to_int(b.get("milestone_id")) in co.milestones else None,
                   category_id=category, label_ids=[x for x in id_list(b.get("label_ids")) if x in co.labels],
                   user_ids=users, created_by=c.me, created_at=now(), is_private=to_bool(b.get("is_private")),
                   billable=to_bool(b.get("billable")))
    return message("Task berhasil dibuat.", task_json(co, co.tasks[tid]), 201)


@route("GET", r"/api/tasks/(\d+)")
def show_task(c, tid):
    co = c.co
    return {"data": task_json(co, need(co.tasks, int(tid)))}


@route("PUT", r"/api/tasks/(\d+)")
def update_task(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    b = c.body
    errors = {}
    if c.has("heading"):
        heading = str(b.get("heading") or "").strip()
        if not heading:
            errors["heading"] = ["Judul task wajib diisi."]
    if c.has("priority") and str(b.get("priority") or "").lower() not in TASK_PRIORITIES:
        errors["priority"] = ["Prioritas tidak valid."]
    start = parse_carbon_date(b.get("start_date")) if c.has("start_date") else t["start"]
    due = parse_carbon_date(b.get("due_date")) if c.has("due_date") else t["due"]
    if start and due and due < start:
        errors["due_date"] = ["Tanggal tenggat harus sama dengan atau setelah tanggal mulai."]
    if c.has("project_id") and b.get("project_id") is not None and to_int(b.get("project_id")) not in co.projects:
        errors["project_id"] = ["Proyek tidak ditemukan."]
    if c.has("milestone_id") and b.get("milestone_id") is not None and to_int(b.get("milestone_id")) not in co.milestones:
        errors["milestone_id"] = ["Milestone tidak ditemukan."]
    if c.has("task_category_id") and b.get("task_category_id") is not None \
            and to_int(b.get("task_category_id")) not in co.categories:
        errors["task_category_id"] = ["Kategori tidak ditemukan."]
    if errors:
        raise Invalid(errors)
    if c.has("heading"):
        t["heading"] = str(b["heading"]).strip()
    if c.has("description"):
        t["description"] = str(b["description"]) if b["description"] not in (None, "") else None
    if c.has("priority"):
        t["priority"] = str(b["priority"]).lower()
    t["start"], t["due"] = start, due
    if c.has("start_time"):
        t["start_time"] = normalize_time(b.get("start_time"))
    if c.has("due_time"):
        t["due_time"] = normalize_time(b.get("due_time"))
    if c.has("task_category_id"):
        t["category_id"] = to_int(b.get("task_category_id"))
    if c.has("project_id"):
        t["project_id"] = to_int(b.get("project_id"))
        if not c.has("milestone_id"):
            ms = co.milestones.get(t["milestone_id"])
            if ms is None or ms["project_id"] != t["project_id"]:
                t["milestone_id"] = None
    if c.has("milestone_id"):
        t["milestone_id"] = to_int(b.get("milestone_id"))
    if c.has("is_private"):
        t["is_private"] = to_bool(b.get("is_private"))
    if c.has("billable"):
        t["billable"] = to_bool(b.get("billable"))
    if c.has("estimate_hours"):
        t["est_h"] = to_int(b.get("estimate_hours")) or 0
    if c.has("estimate_minutes"):
        t["est_m"] = to_int(b.get("estimate_minutes")) or 0
    if c.has("label_ids"):
        t["label_ids"] = [x for x in id_list(b.get("label_ids")) if x in co.labels]
    if c.has("user_ids"):
        t["user_ids"] = [x for x in id_list(b.get("user_ids")) if x in co.users]
    if c.has("board_column_id") and to_int(b.get("board_column_id")) in co.columns:
        assert_can_move(co, t, to_int(b.get("board_column_id")))
        set_task_column(co, t, to_int(b.get("board_column_id")))
    t["updated_at"] = now()
    return message("Task berhasil diperbarui.", task_json(co, t))


def set_task_column(co, t, column_id):
    t["column_id"] = column_id
    if "completed" in co.columns[column_id]["slug"]:
        if t["completed_on"] is None:
            t["completed_on"] = now()
    else:
        t["completed_on"] = None


@route("DELETE", r"/api/tasks/(\d+)")
def delete_task(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    delete_task_cascade(co, t["id"])
    return message("Task berhasil dihapus.")


def delete_task_cascade(co, tid):
    co.tasks.pop(tid, None)
    for store in (co.subtasks, co.comments, co.notes, co.files):
        for key in [k for k, v in store.items() if v["task_id"] == tid]:
            store.pop(key)
            if store is co.files:
                STATE.blobs.pop(key, None)


@route("POST", r"/api/tasks/(\d+)/change-status")
def change_task_status(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    column = to_int(c.body.get("board_column_id"))
    if column not in co.columns:
        raise Invalid({"board_column_id": ["Kolom status tidak ditemukan."]})
    assert_can_move(co, t, column)
    set_task_column(co, t, column)
    t["updated_at"] = now()
    return message("Status task berhasil diubah.", task_json(co, t))


@route("POST", r"/api/tasks/(\d+)/duplicate")
def duplicate_task(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    default_col = min(co.columns.values(), key=lambda x: x["priority"])["id"]
    new_id = add_task(co, heading=t["heading"], description=t["description"], priority=t["priority"],
                      column_id=default_col, start=t["start"], due=t["due"], start_time=t["start_time"],
                      due_time=t["due_time"], project_id=t["project_id"], milestone_id=t["milestone_id"],
                      category_id=t["category_id"], created_by=c.me, created_at=now(), is_private=t["is_private"],
                      billable=t["billable"], est=(t["est_h"], t["est_m"]))
    return message("Task berhasil diduplikasi.", task_json(co, co.tasks[new_id]), 201)


@route("PUT", r"/api/tasks/(\d+)/labels")
def sync_task_labels(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    t["label_ids"] = [x for x in id_list(c.body.get("label_ids")) if x in co.labels]
    t["updated_at"] = now()
    return message("Label task berhasil diperbarui.", [label_json(co.labels[x]) for x in t["label_ids"]])


@route("POST", r"/api/tasks/(\d+)/members")
def add_task_members(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    ids = id_list(c.body.get("user_ids", c.body.get("user_id")))
    if not ids:
        raise Invalid({"user_ids": ["Pilih minimal satu anggota."]})
    if staging() and all(uid in t["user_ids"] for uid in ids):
        raise Fail(422, "All selected users are already task members")
    for uid in ids:
        if uid in co.users and uid not in t["user_ids"]:
            t["user_ids"].append(uid)
    t["updated_at"] = now()
    return message("Anggota task berhasil ditambahkan.", [user_ref(u) for u in t["user_ids"]])


@route("DELETE", r"/api/tasks/(\d+)/members/(\d+)")
def remove_task_member(c, tid, uid):
    co = c.co
    t = need(co.tasks, int(tid))
    if int(uid) not in t["user_ids"]:
        raise NotFound()
    t["user_ids"].remove(int(uid))
    t["updated_at"] = now()
    return message("Anggota task berhasil dihapus.")


def project_user_ids(co, pid):
    return [m["user_id"] for m in co.project_members.values() if m["project_id"] == pid]


@route("GET", r"/api/tasks/(\d+)/available-users")
def task_available_users(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    pool = project_user_ids(co, t["project_id"]) if t["project_id"] else list(co.users)
    return {"data": [user_ref(uid) for uid in pool if uid not in t["user_ids"]]}


@route("GET", r"/api/tasks/(\d+)/comments")
def list_comments(c, tid):
    co = c.co
    need(co.tasks, int(tid))
    items = sorted((x for x in co.comments.values() if x["task_id"] == int(tid)),
                   key=lambda x: (x["created_at"], x["id"]), reverse=True)
    return {"data": [comment_json(x, c.me) for x in items]}


@route("POST", r"/api/tasks/(\d+)/comments")
def add_comment(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    text = str(c.body.get("comment") or "").strip()
    if not text:
        raise Invalid({"comment": ["Komentar wajib diisi."]})
    assert_not_completed(co, t)
    cid = STATE.ids.next("comment")
    ts = now()
    co.comments[cid] = {"id": cid, "task_id": int(tid), "user_id": c.me, "comment": text, "created_at": ts,
                        "updated_at": ts, "reactions": {}}
    return message("Komentar berhasil ditambahkan.", comment_json(co.comments[cid], c.me), 201)


def task_child(co, store, tid, cid):
    need(co.tasks, int(tid))
    item = need(store, int(cid))
    if item["task_id"] != int(tid):
        raise NotFound()
    return item


@route("PUT", r"/api/tasks/(\d+)/comments/(\d+)")
def update_comment(c, tid, cid):
    co = c.co
    item = task_child(co, co.comments, tid, cid)
    text = str(c.body.get("comment") or "").strip()
    if not text:
        raise Invalid({"comment": ["Komentar wajib diisi."]})
    assert_not_completed(co, co.tasks[int(tid)])
    item["comment"] = text
    item["updated_at"] = now()
    return message("Komentar berhasil diperbarui.", comment_json(item, c.me))


@route("DELETE", r"/api/tasks/(\d+)/comments/(\d+)")
def delete_comment(c, tid, cid):
    co = c.co
    item = task_child(co, co.comments, tid, cid)
    assert_not_completed(co, co.tasks[int(tid)])
    co.comments.pop(item["id"])
    return message("Komentar berhasil dihapus.")


@route("POST", r"/api/tasks/(\d+)/comments/(\d+)/react")
def react_comment(c, tid, cid):
    co = c.co
    item = task_child(co, co.comments, tid, cid)
    emoji = str(c.body.get("emoji_name") or "")
    if emoji not in ("thumbs-up", "thumbs-down"):
        raise Invalid({"emoji_name": ["Reaksi tidak valid."]})
    if item["reactions"].get(c.me) == emoji:
        item["reactions"].pop(c.me)
    else:
        item["reactions"][c.me] = emoji
    return message("Reaksi berhasil disimpan.", comment_json(item, c.me))


@route("GET", r"/api/tasks/(\d+)/comments/(\d+)/reactions")
def comment_reactions(c, tid, cid):
    co = c.co
    item = task_child(co, co.comments, tid, cid)

    def users(kind):
        return [{"id": uid, "name": find_user(uid)["name"]} for uid, v in item["reactions"].items()
                if v == kind and find_user(uid)]

    return {"data": {"like_users": users("thumbs-up"), "dislike_users": users("thumbs-down")}}


@route("GET", r"/api/tasks/(\d+)/notes")
def list_notes(c, tid):
    co = c.co
    need(co.tasks, int(tid))
    items = sorted((x for x in co.notes.values() if x["task_id"] == int(tid)),
                   key=lambda x: (x["created_at"], x["id"]), reverse=True)
    return {"data": [note_json(x) for x in items]}


@route("POST", r"/api/tasks/(\d+)/notes")
def add_note(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    text = str(c.body.get("note") or "").strip()
    if not text:
        raise Invalid({"note": ["Catatan wajib diisi."]})
    assert_not_completed(co, t)
    nid = STATE.ids.next("note")
    ts = now()
    co.notes[nid] = {"id": nid, "task_id": int(tid), "user_id": c.me, "note": text, "created_at": ts,
                     "updated_at": ts}
    return message("Catatan berhasil ditambahkan.", note_json(co.notes[nid]), 201)


@route("PUT", r"/api/tasks/(\d+)/notes/(\d+)")
def update_note(c, tid, nid):
    co = c.co
    item = task_child(co, co.notes, tid, nid)
    text = str(c.body.get("note") or "").strip()
    if not text:
        raise Invalid({"note": ["Catatan wajib diisi."]})
    assert_not_completed(co, co.tasks[int(tid)])
    item["note"] = text
    item["updated_at"] = now()
    return message("Catatan berhasil diperbarui.", note_json(item))


@route("DELETE", r"/api/tasks/(\d+)/notes/(\d+)")
def delete_note(c, tid, nid):
    co = c.co
    item = task_child(co, co.notes, tid, nid)
    assert_not_completed(co, co.tasks[int(tid)])
    co.notes.pop(item["id"])
    return message("Catatan berhasil dihapus.")


def ordered_subtasks(co, tid):
    items = [s for s in co.subtasks.values() if s["task_id"] == tid]
    return sorted(items, key=lambda s: (s["nodes"], s["position"], s["id"]))


@route("GET", r"/api/tasks/(\d+)/sub-tasks")
def list_subtasks(c, tid):
    co = c.co
    need(co.tasks, int(tid))
    return {"data": [subtask_json(co, s) for s in ordered_subtasks(co, int(tid))]}


@route("GET", r"/api/tasks/(\d+)/sub-tasks/available-users")
def subtask_available_users(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    pool = t["user_ids"] or list(co.users)
    return {"data": [user_ref(uid) for uid in pool if uid in co.users]}


@route("POST", r"/api/tasks/(\d+)/sub-tasks")
def create_subtask(c, tid):
    co = c.co
    t = need(co.tasks, int(tid))
    b = c.body
    title = str(b.get("title") or "").strip()
    errors = {}
    if not title:
        errors["title"] = ["Judul subtask wajib diisi."]
    parent = to_int(b.get("reff_id"))
    if parent is not None and (parent not in co.subtasks or co.subtasks[parent]["task_id"] != t["id"]):
        errors["reff_id"] = ["Subtask induk tidak ditemukan."]
    start, due = parse_carbon_date(b.get("start_date")), parse_carbon_date(b.get("due_date"))
    if start and due and due < start:
        errors["due_date"] = ["Tanggal tenggat harus sama dengan atau setelah tanggal mulai."]
    if errors:
        raise Invalid(errors)
    assert_not_completed(co, t)
    desc = b.get("description")
    sid = add_subtask(co, t["id"], title, [u for u in id_list(b.get("assigned_to")) if u in co.users], now(),
                      parent=parent, start=start, due=due, desc=str(desc) if desc else None, added_by=c.me)
    t["updated_at"] = now()
    return message("Subtask berhasil dibuat.", subtask_json(co, co.subtasks[sid]), 201)


def task_subtask(co, tid, sid):
    need(co.tasks, int(tid))
    s = need(co.subtasks, int(sid))
    if s["task_id"] != int(tid):
        raise NotFound()
    return s


@route("PUT", r"/api/tasks/(\d+)/sub-tasks/(\d+)")
def update_subtask(c, tid, sid):
    co = c.co
    s = task_subtask(co, tid, sid)
    b = c.body
    errors = {}
    if c.has("title") and not str(b.get("title") or "").strip():
        errors["title"] = ["Judul subtask wajib diisi."]
    if c.has("status") and b.get("status") not in ("complete", "incomplete"):
        errors["status"] = ["Status tidak valid."]
    start = parse_carbon_date(b.get("start_date")) if c.has("start_date") else s["start"]
    due = parse_carbon_date(b.get("due_date")) if c.has("due_date") else s["due"]
    if start and due and due < start:
        errors["due_date"] = ["Tanggal tenggat harus sama dengan atau setelah tanggal mulai."]
    if errors:
        raise Invalid(errors)
    assert_not_completed(co, co.tasks[s["task_id"]])
    if c.has("title"):
        s["title"] = str(b["title"]).strip()
    if c.has("description"):
        s["description"] = str(b["description"]) if b["description"] not in (None, "") else None
    s["start"], s["due"] = start, due
    if c.has("assigned_to"):
        s["assigned"] = [u for u in id_list(b.get("assigned_to")) if u in co.users]
    if c.has("status"):
        if b["status"] == "complete" and s["status"] != "complete":
            s["completed_on"] = now()
        s["status"] = b["status"]
    s["updated_at"] = now()
    return message("Subtask berhasil diperbarui.", subtask_json(co, s))


@route("DELETE", r"/api/tasks/(\d+)/sub-tasks/(\d+)")
def delete_subtask(c, tid, sid):
    co = c.co
    s = task_subtask(co, tid, sid)
    assert_not_completed(co, co.tasks[s["task_id"]])
    doomed = {s["id"]}
    changed = True
    while changed:
        changed = False
        for x in co.subtasks.values():
            if x["reff_id"] in doomed and x["id"] not in doomed:
                doomed.add(x["id"])
                changed = True
    for key in doomed:
        co.subtasks.pop(key, None)
    for key in [k for k, f in co.files.items() if f["sub_task_id"] in doomed]:
        co.files.pop(key)
        STATE.blobs.pop(key, None)
    siblings = sorted((x for x in co.subtasks.values() if x["task_id"] == s["task_id"] and x["reff_id"] == s["reff_id"]),
                      key=lambda x: x["position"])
    for i, x in enumerate(siblings):
        x["position"] = i
    return message("Subtask berhasil dihapus.")


@route("POST", r"/api/tasks/(\d+)/sub-tasks/reorder")
def reorder_subtasks(c, tid):
    co = c.co
    need(co.tasks, int(tid))
    items = c.body.get("items")
    if not isinstance(items, list):
        raise Invalid({"items": ["Daftar urutan wajib diisi."]})
    for item in items:
        if not isinstance(item, dict):
            continue
        s = co.subtasks.get(to_int(item.get("id")))
        if not s or s["task_id"] != int(tid):
            continue
        if "position" in item and to_int(item.get("position")) is not None:
            s["position"] = to_int(item["position"])
        if "reff_id" in item:
            parent = to_int(item.get("reff_id"))
            s["reff_id"] = parent if parent in co.subtasks else None
        if "nodes" in item and to_int(item.get("nodes")) is not None:
            s["nodes"] = to_int(item["nodes"])
        s["updated_at"] = now()
    return message("Urutan subtask berhasil disimpan.",
                   [subtask_json(co, s) for s in ordered_subtasks(co, int(tid))])


def files_of(co, tid, sid=None):
    items = [f for f in co.files.values() if f["task_id"] == tid and f["sub_task_id"] == sid]
    return sorted(items, key=lambda f: (f["created_at"], f["id"]), reverse=True)


def store_uploads(c, tid, sid):
    co = c.co
    uploads = [f for f in c.files if f[0] in ("files[]", "files", "file", "file[]")]
    if not uploads:
        raise Invalid({"files": ["Pilih minimal satu file."]})
    description = c.form.get("description") or None
    results = []
    for _, filename, ctype, data in uploads:
        filename = filename or "berkas"
        image = is_image_name(filename)
        external = None if sid is None or image else "https://gofile.io/d/" + uuid.uuid4().hex[:6]
        fid = add_file(co, tid, filename, c.me, now(), sub_task_id=sid, data=data,
                       url=(sid is None or image), external_link=external,
                       external_link_name=filename if external else None, description=description)
        STATE.blobs[fid] = (data, ctype if ctype and ctype != "application/octet-stream" else content_type_for(filename))
        results.append({"filename": filename, "status": "success", "file": file_json(co.files[fid])})
    return message("%d file berhasil diunggah." % len(results), results, 201)


@route("GET", r"/api/tasks/(\d+)/files")
def list_task_files(c, tid):
    co = c.co
    need(co.tasks, int(tid))
    return {"data": [file_json(f) for f in files_of(co, int(tid))]}


@route("POST", r"/api/tasks/(\d+)/files")
def upload_task_files(c, tid):
    co = c.co
    assert_not_completed(co, need(co.tasks, int(tid)))
    if c.files:
        return store_uploads(c, int(tid), None)
    b = c.body
    link = str(b.get("external_link") or "").strip()
    errors = {}
    if not link:
        errors["external_link"] = ["Link wajib diisi."]
    elif not re.match(r"^https?://", link, re.I):
        errors["external_link"] = ["Format link tidak valid."]
    name = str(b.get("external_link_name") or b.get("filename") or "").strip()
    if not name:
        errors["external_link_name"] = ["Nama link wajib diisi."]
    if errors:
        raise Invalid(errors)
    fid = add_file(co, int(tid), str(b.get("filename") or name), c.me, now(), url=False, hashname=False,
                   external_link=link, external_link_name=name, description=b.get("description") or None)
    return message("Link berhasil ditambahkan.", file_json(co.files[fid]), 201)


def task_file(co, tid, fid, sid=None):
    need(co.tasks, int(tid))
    f = need(co.files, int(fid))
    if f["task_id"] != int(tid) or f["sub_task_id"] != (int(sid) if sid is not None else None):
        raise NotFound()
    return f


@route("DELETE", r"/api/tasks/(\d+)/files/(\d+)")
def delete_task_file(c, tid, fid):
    co = c.co
    f = task_file(co, tid, fid)
    assert_not_completed(co, co.tasks[int(tid)])
    co.files.pop(f["id"])
    STATE.blobs.pop(f["id"], None)
    return message("File berhasil dihapus.")


def blob_response(f, download):
    blob = STATE.blobs.get(f["id"])
    if blob is None:
        return Resp(404, {"message": "File belum tersedia."})
    data, ctype = blob
    disposition = "%s; filename*=UTF-8''%s" % ("attachment" if download else "inline", quote(f["filename"]))
    return Resp(200, raw=data, ctype=ctype, headers={"Content-Disposition": disposition})


@route("GET", r"/api/tasks/(\d+)/files/(\d+)/(view|download)")
def task_file_blob(c, tid, fid, mode):
    return blob_response(task_file(c.co, tid, fid), mode == "download")


@route("GET", r"/api/tasks/(\d+)/sub-tasks/(\d+)/files")
def list_subtask_files(c, tid, sid):
    co = c.co
    s = task_subtask(co, tid, sid)
    return {"data": [file_json(f) for f in files_of(co, s["task_id"], s["id"])]}


@route("POST", r"/api/tasks/(\d+)/sub-tasks/(\d+)/files")
def upload_subtask_files(c, tid, sid):
    co = c.co
    s = task_subtask(co, tid, sid)
    return store_uploads(c, s["task_id"], s["id"])


@route("DELETE", r"/api/tasks/(\d+)/sub-tasks/(\d+)/files/(\d+)")
def delete_subtask_file(c, tid, sid, fid):
    co = c.co
    task_subtask(co, tid, sid)
    f = task_file(co, tid, fid, sid)
    co.files.pop(f["id"])
    STATE.blobs.pop(f["id"], None)
    return message("File berhasil dihapus.")


@route("GET", r"/api/tasks/(\d+)/sub-tasks/(\d+)/files/(\d+)/(view|download)")
def subtask_file_blob(c, tid, sid, fid, mode):
    co = c.co
    task_subtask(co, tid, sid)
    return blob_response(task_file(co, tid, fid, sid), mode == "download")


@route("GET", r"/api/projects")
def list_projects(c):
    co = c.co
    items = list(co.projects.values())
    status = c.q("status")
    if status:
        items = [p for p in items if p["status"].lower() == status.lower()]
    search = c.q("search")
    if search:
        s = search.lower()
        items = [p for p in items if s in p["name"].lower() or s in (p["short_code"] or "").lower()]
    frm, to = parse_date(c.q("from")), parse_date(c.q("to"))
    if frm:
        items = [p for p in items if p["created_at"].date() >= frm]
    if to:
        items = [p for p in items if p["created_at"].date() <= to]
    sort_items(items, c.q("sort") or "created_at", c.q("order") or "desc", {
        "created_at": lambda p: dt_key(p["created_at"]),
        "project_name": lambda p: p["name"].casefold(),
        "status": lambda p: p["status"],
        "deadline": lambda p: date_key(p["deadline"]),
        "start_date": lambda p: date_key(p["start"]),
    }, "created_at")
    return paginate(c, [project_json(co, p) for p in items], 15)


def project_payload(co, b, existing=None):
    errors = {}
    name = str(b.get("project_name") or "").strip() if "project_name" in b or existing is None else existing["name"]
    if not name:
        errors["project_name"] = ["Nama proyek wajib diisi."]
    start = parse_project_date(b.get("start_date")) if "start_date" in b or existing is None else existing["start"]
    if not start:
        errors["start_date"] = ["Tanggal mulai wajib diisi."] if not b.get("start_date") else [
            "The start date does not match the format Y-m-d."]
    without = to_bool(b.get("without_deadline")) if "without_deadline" in b else (
        existing is not None and existing["deadline"] is None and "deadline" not in b)
    deadline = None
    if not without:
        deadline = parse_project_date(b.get("deadline")) if "deadline" in b or existing is None else existing["deadline"]
        if not deadline:
            errors["deadline"] = ["Deadline wajib diisi jika proyek memiliki deadline."] if not b.get("deadline") else [
                "The deadline does not match the format Y-m-d."]
        elif start and deadline < start:
            errors["deadline"] = ["Deadline harus sama dengan atau setelah tanggal mulai."]
    budget = to_float(b.get("project_budget")) if "project_budget" in b else (existing or {}).get("budget")
    if "project_budget" in b and b.get("project_budget") not in (None, "") and budget is None:
        errors["project_budget"] = ["Anggaran harus berupa angka."]
    hours = to_float(b.get("hours_allocated")) if "hours_allocated" in b else (existing or {}).get("hours")
    if "hours_allocated" in b and b.get("hours_allocated") not in (None, "") and hours is None:
        errors["hours_allocated"] = ["Jam harus berupa angka."]
    code = str(b.get("project_short_code") or "").strip().upper() if "project_short_code" in b else (
        (existing or {}).get("short_code"))
    if code and any(p["short_code"] == code and (existing is None or p["id"] != existing["id"])
                    for p in co.projects.values()):
        errors["project_short_code"] = ["Kode proyek sudah digunakan."]
    status = str(b.get("status")).lower() if b.get("status") else (existing or {}).get("status", "not started")
    if status not in PROJECT_STATUSES:
        errors["status"] = ["Status proyek tidak valid."]
    if errors:
        raise Invalid(errors)
    out = {"name": name, "start": start, "deadline": deadline, "budget": budget, "hours": hours,
           "short_code": code or None, "status": status}
    if "start_time" in b or existing is None:
        out["start_time"] = normalize_time(b.get("start_time"))
    for key, field in (("project_summary", "summary"), ("notes", "notes")):
        if key in b:
            out[field] = str(b[key]).strip() or None if b[key] is not None else None
    if "currency_code" in b and b.get("currency_code"):
        out["currency"] = str(b["currency_code"]).upper()
    if "category_id" in b:
        out["category_id"] = to_int(b.get("category_id")) if to_int(b.get("category_id")) in co.project_categories else None
    if "completion_percent" in b and to_int(b.get("completion_percent")) is not None:
        out["pct"] = max(0, min(100, to_int(b["completion_percent"])))
    return out


@route("POST", r"/api/projects")
def create_project(c):
    co = c.co
    data = project_payload(co, c.body)
    pid = STATE.ids.next("project")
    ts = now()
    project = {"id": pid, "summary": None, "notes": None, "completed_on": None, "pct": 0, "category_id": None,
               "currency": "IDR", "admin_id": c.me, "created_at": ts, "updated_at": ts, "start_time": None}
    project.update(data)
    if project["status"] == "completed":
        project["completed_on"] = ts
        project["pct"] = 100
    co.projects[pid] = project
    for uid in id_list(c.body.get("user_id", c.body.get("members"))):
        if uid in co.users:
            mid = STATE.ids.next("project_member")
            co.project_members[mid] = {"id": mid, "project_id": pid, "user_id": uid, "hourly_rate": None}
    return message("Proyek berhasil dibuat.", project_json(co, project), 201)


@route("GET", r"/api/projects/(\d+)")
def show_project(c, pid):
    co = c.co
    return {"data": project_json(co, need(co.projects, int(pid)))}


@route("PUT", r"/api/projects/(\d+)")
def update_project(c, pid):
    co = c.co
    p = need(co.projects, int(pid))
    data = project_payload(co, c.body, p)
    p.update(data)
    if p["status"] == "completed":
        p["completed_on"] = p["completed_on"] or now()
        p["pct"] = 100
    else:
        p["completed_on"] = None
    p["updated_at"] = now()
    return message("Proyek berhasil diperbarui.", project_json(co, p))


@route("DELETE", r"/api/projects/(\d+)")
def delete_project(c, pid):
    co = c.co
    p = need(co.projects, int(pid))
    co.projects.pop(p["id"])
    for store in (co.project_members, co.milestones, co.discussions):
        for key in [k for k, v in store.items() if v["project_id"] == p["id"]]:
            store.pop(key)
    for key in [k for k, r in co.replies.items() if r["discussion_id"] not in co.discussions]:
        co.replies.pop(key)
    for tid in [t["id"] for t in co.tasks.values() if t["project_id"] == p["id"]]:
        delete_task_cascade(co, tid)
    return message("Proyek berhasil dihapus.")


@route("POST", r"/api/projects/(\d+)/duplicate")
def duplicate_project(c, pid):
    co = c.co
    src = need(co.projects, int(pid))
    b = c.body
    new_id = STATE.ids.next("project")
    ts = now()
    project = dict(src)
    project.update({"id": new_id, "name": src["name"] + " (Salinan)", "short_code": None, "created_at": ts,
                    "updated_at": ts})
    co.projects[new_id] = project
    if to_bool(b.get("copy_members")):
        for m in [m for m in co.project_members.values() if m["project_id"] == src["id"]]:
            mid = STATE.ids.next("project_member")
            co.project_members[mid] = dict(m, id=mid, project_id=new_id)
    ms_map = {}
    if to_bool(b.get("copy_milestones")):
        for m in [m for m in co.milestones.values() if m["project_id"] == src["id"]]:
            msid = STATE.ids.next("milestone")
            co.milestones[msid] = dict(m, id=msid, project_id=new_id, created_at=ts)
            ms_map[m["id"]] = msid
    if to_bool(b.get("copy_tasks")):
        for t in [t for t in co.tasks.values() if t["project_id"] == src["id"]]:
            new_tid = add_task(co, heading=t["heading"], description=t["description"], priority=t["priority"],
                               column_id=t["column_id"], start=t["start"], due=t["due"], start_time=t["start_time"],
                               due_time=t["due_time"], project_id=new_id, milestone_id=ms_map.get(t["milestone_id"]),
                               category_id=t["category_id"], label_ids=t["label_ids"],
                               user_ids=t["user_ids"] if to_bool(b.get("copy_tasks_members")) else [],
                               created_by=c.me, created_at=ts, completed_on=t["completed_on"],
                               is_private=t["is_private"], billable=t["billable"], est=(t["est_h"], t["est_m"]))
            if to_bool(b.get("copy_subtasks")):
                sub_map = {}
                for s in ordered_subtasks(co, t["id"]):
                    sid = STATE.ids.next("subtask")
                    co.subtasks[sid] = dict(s, id=sid, task_id=new_tid, reff_id=sub_map.get(s["reff_id"]),
                                            assigned=list(s["assigned"]), created_at=ts, updated_at=ts)
                    sub_map[s["id"]] = sid
            for flag, store, kind in (("copy_tasks_notes", co.notes, "note"),
                                      ("copy_tasks_comments", co.comments, "comment")):
                if to_bool(b.get(flag)):
                    for x in [x for x in store.values() if x["task_id"] == t["id"]]:
                        xid = STATE.ids.next(kind)
                        copy = dict(x, id=xid, task_id=new_tid)
                        if "reactions" in copy:
                            copy["reactions"] = dict(x["reactions"])
                        store[xid] = copy
    return message("Proyek berhasil diduplikasi.", project_json(co, project), 201)


@route("GET", r"/api/projects/(\d+)/members")
def list_project_members(c, pid):
    co = c.co
    need(co.projects, int(pid))
    return {"data": [project_member_json(m) for m in co.project_members.values() if m["project_id"] == int(pid)]}


@route("POST", r"/api/projects/(\d+)/members")
def add_project_members(c, pid):
    co = c.co
    p = need(co.projects, int(pid))
    ids = id_list(c.body.get("members", c.body.get("user_id", c.body.get("user_ids"))))
    if not ids:
        raise Invalid({"members": ["Pilih minimal satu anggota."]})
    existing = project_user_ids(co, p["id"])
    for uid in ids:
        if uid in co.users and uid not in existing:
            mid = STATE.ids.next("project_member")
            co.project_members[mid] = {"id": mid, "project_id": p["id"], "user_id": uid, "hourly_rate": None}
            existing.append(uid)
    p["updated_at"] = now()
    return message("Anggota proyek berhasil ditambahkan.",
                   [project_member_json(m) for m in co.project_members.values() if m["project_id"] == p["id"]], 201)


@route("DELETE", r"/api/projects/(\d+)/members/(\d+)")
def remove_project_member(c, pid, mid):
    co = c.co
    need(co.projects, int(pid))
    m = co.project_members.get(int(mid))
    if m is None or m["project_id"] != int(pid):
        m = next((x for x in co.project_members.values()
                  if x["project_id"] == int(pid) and x["user_id"] == int(mid)), None)
    if m is None:
        raise NotFound()
    co.project_members.pop(m["id"])
    return message("Anggota proyek berhasil dihapus.")


@route("GET", r"/api/projects/(\d+)/available-users")
def project_available_users(c, pid):
    co = c.co
    p = need(co.projects, int(pid))
    existing = project_user_ids(co, p["id"])
    return {"data": [user_ref(uid) for uid in co.users if uid not in existing]}


@route("GET", r"/api/projects/(\d+)/milestones")
def list_milestones(c, pid):
    co = c.co
    need(co.projects, int(pid))
    items = sorted((m for m in co.milestones.values() if m["project_id"] == int(pid)),
                   key=lambda m: (m["start"] or date.min, m["id"]))
    return {"data": [milestone_json(co, m) for m in items]}


@route("GET", r"/api/projects/discussion-categories")
def discussion_categories(c):
    return {"data": [dict(v) for v in c.co.discussion_categories.values()]}


@route("GET", r"/api/projects/(\d+)/discussions")
def list_discussions(c, pid):
    co = c.co
    need(co.projects, int(pid))
    items = sorted((d for d in co.discussions.values() if d["project_id"] == int(pid)),
                   key=lambda d: (d["created_at"], d["id"]), reverse=True)
    return {"data": [discussion_json(co, d) for d in items]}


@route("POST", r"/api/projects/(\d+)/discussions")
def create_discussion(c, pid):
    co = c.co
    need(co.projects, int(pid))
    b = c.body
    errors = {}
    title = str(b.get("title") or "").strip()
    if not title:
        errors["title"] = ["Judul diskusi wajib diisi."]
    cat = to_int(b.get("discussion_category_id"))
    if cat not in co.discussion_categories:
        errors["discussion_category_id"] = ["Kategori diskusi wajib dipilih."]
    if errors:
        raise Invalid(errors)
    did = STATE.ids.next("discussion")
    ts = now()
    co.discussions[did] = {"id": did, "project_id": int(pid), "category_id": cat, "title": title, "user_id": c.me,
                           "created_at": ts, "updated_at": ts}
    return message("Diskusi berhasil dibuat.", discussion_json(co, co.discussions[did]), 201)


def project_discussion(co, pid, did):
    need(co.projects, int(pid))
    d = need(co.discussions, int(did))
    if d["project_id"] != int(pid):
        raise NotFound()
    return d


@route("PUT", r"/api/projects/(\d+)/discussions/(\d+)")
def update_discussion(c, pid, did):
    co = c.co
    d = project_discussion(co, pid, did)
    b = c.body
    errors = {}
    if c.has("title") and not str(b.get("title") or "").strip():
        errors["title"] = ["Judul diskusi wajib diisi."]
    if c.has("discussion_category_id") and to_int(b.get("discussion_category_id")) not in co.discussion_categories:
        errors["discussion_category_id"] = ["Kategori diskusi tidak ditemukan."]
    if errors:
        raise Invalid(errors)
    if c.has("title"):
        d["title"] = str(b["title"]).strip()
    if c.has("discussion_category_id"):
        d["category_id"] = to_int(b["discussion_category_id"])
    d["updated_at"] = now()
    return message("Diskusi berhasil diperbarui.", discussion_json(co, d))


@route("DELETE", r"/api/projects/(\d+)/discussions/(\d+)")
def delete_discussion(c, pid, did):
    co = c.co
    d = project_discussion(co, pid, did)
    co.discussions.pop(d["id"])
    for key in [k for k, r in co.replies.items() if r["discussion_id"] == d["id"]]:
        co.replies.pop(key)
    return message("Diskusi berhasil dihapus.")


@route("GET", r"/api/projects/(\d+)/discussions/(\d+)/replies")
def list_replies(c, pid, did):
    co = c.co
    d = project_discussion(co, pid, did)
    items = sorted((r for r in co.replies.values() if r["discussion_id"] == d["id"]),
                   key=lambda r: (r["created_at"], r["id"]))
    return {"data": [reply_json(r) for r in items]}


@route("POST", r"/api/projects/(\d+)/discussions/(\d+)/replies")
def create_reply(c, pid, did):
    co = c.co
    d = project_discussion(co, pid, did)
    body = str(c.body.get("body") or "").strip()
    if not body:
        raise Invalid({"body": ["Balasan wajib diisi."]})
    rid = STATE.ids.next("discussion_reply")
    ts = now()
    co.replies[rid] = {"id": rid, "discussion_id": d["id"], "user_id": c.me, "body": body, "created_at": ts,
                       "updated_at": ts}
    d["updated_at"] = ts
    return message("Balasan berhasil dikirim.", reply_json(co.replies[rid]), 201)


def discussion_reply(co, pid, did, rid):
    d = project_discussion(co, pid, did)
    r = need(co.replies, int(rid))
    if r["discussion_id"] != d["id"]:
        raise NotFound()
    return r


@route("PUT", r"/api/projects/(\d+)/discussions/(\d+)/replies/(\d+)")
def update_reply(c, pid, did, rid):
    co = c.co
    r = discussion_reply(co, pid, did, rid)
    body = str(c.body.get("body") or "").strip()
    if not body:
        raise Invalid({"body": ["Balasan wajib diisi."]})
    r["body"] = body
    r["updated_at"] = now()
    return message("Balasan berhasil diperbarui.", reply_json(r))


@route("DELETE", r"/api/projects/(\d+)/discussions/(\d+)/replies/(\d+)")
def delete_reply(c, pid, did, rid):
    co = c.co
    r = discussion_reply(co, pid, did, rid)
    co.replies.pop(r["id"])
    return message("Balasan berhasil dihapus.")


@route("GET", r"/api/tickets")
def list_tickets(c):
    co = c.co
    items = list(co.tickets.values())
    status = c.q("status")
    if status:
        items = [t for t in items if t["status"].lower() == status.lower()]
    priority = c.q("priority")
    if priority:
        items = [t for t in items if t["priority"] == priority.lower()]
    search = c.q("search")
    if search:
        s = search.lower().lstrip("#")
        items = [t for t in items if s in t["subject"].lower() or s in str(t["number"])]
    frm, to = parse_date(c.q("from")), parse_date(c.q("to"))
    if frm:
        items = [t for t in items if t["created_at"].date() >= frm]
    if to:
        items = [t for t in items if t["created_at"].date() <= to]
    sort_items(items, c.q("sort") or "created_at", c.q("order") or "desc", {
        "created_at": lambda t: dt_key(t["created_at"]),
        "updated_at": lambda t: dt_key(t["updated_at"]),
        "subject": lambda t: t["subject"].casefold(),
        "status": lambda t: t["status"],
        "priority": lambda t: TICKET_PRIORITIES.index(t["priority"]) if t["priority"] in TICKET_PRIORITIES else 0,
    }, "created_at")
    return paginate(c, [ticket_json(co, t) for t in items], 15)


@route("GET", r"/api/tickets/form-options")
def ticket_form_options(c):
    co = c.co
    return {"data": {
        "priorities": list(TICKET_PRIORITIES),
        "statuses": list(TICKET_STATUSES),
        "groups": [{"id": g["id"], "group_name": g["group_name"],
                    "agents": [user_ref(a) for a in g["agents"] if a in co.users]} for g in co.ticket_groups.values()],
        "types": [dict(t) for t in co.ticket_types.values()],
        "channels": [dict(ch) for ch in co.ticket_channels.values()],
    }}


@route("GET", r"/api/tickets/tags")
def ticket_tag_catalog(c):
    items = list(c.co.tag_catalog.values())
    search = c.q("search")
    if search:
        items = [t for t in items if search.lower() in t["tag_name"].lower()]
    return paginate(c, [dict(t) for t in items], 100)


def ticket_payload(co, b, existing=None):
    errors = {}
    out = {}
    if "subject" in b or existing is None:
        subject = str(b.get("subject") or "").strip()
        if not subject:
            errors["subject"] = ["Subjek tiket wajib diisi."]
        out["subject"] = subject
    if "priority" in b or existing is None:
        priority = str(b.get("priority") or "medium").lower()
        if priority not in TICKET_PRIORITIES:
            errors["priority"] = ["Prioritas tidak valid."]
        out["priority"] = priority
    if "status" in b:
        status = str(b.get("status") or "").lower()
        if status not in TICKET_STATUSES:
            errors["status"] = ["Status tiket tidak valid."]
        out["status"] = status
    group = to_int(b.get("group_id")) if "group_id" in b else (existing or {}).get("group_id")
    if ("group_id" in b or existing is None) and group not in co.ticket_groups:
        errors["group_id"] = ["Grup wajib dipilih."]
    out["group_id"] = group
    if "agent_id" in b or existing is None:
        agent = to_int(b.get("agent_id"))
        if agent is None and existing is None:
            errors["agent_id"] = ["Agen wajib dipilih."]
        elif agent is not None and group in co.ticket_groups and agent not in co.ticket_groups[group]["agents"]:
            errors["agent_id"] = ["Agen tidak terdaftar di grup yang dipilih."]
        out["agent_id"] = agent
    for key, store, label in (("type_id", co.ticket_types, "Tipe"), ("channel_id", co.ticket_channels, "Kanal")):
        if key in b:
            value = to_int(b.get(key))
            if value is not None and value not in store:
                errors[key] = ["%s tidak ditemukan." % label]
            out[key] = value
    for key in ("project_id", "task_id"):
        if key in b:
            out[key] = to_int(b.get(key))
    if "mobile" in b:
        out["mobile"] = str(b["mobile"]).strip() or None if b["mobile"] is not None else None
    if errors:
        raise Invalid(errors)
    return out


@route("POST", r"/api/tickets")
def create_ticket(c):
    co = c.co
    data = ticket_payload(co, c.body)
    tid = STATE.ids.next("ticket")
    co.ticket_seq += 1
    ts = now()
    ticket = {"id": tid, "number": co.ticket_seq, "status": "open", "user_id": c.me, "type_id": None,
              "channel_id": None, "project_id": None, "task_id": None, "mobile": None, "close_date": None,
              "created_at": ts, "updated_at": ts}
    ticket.update(data)
    apply_ticket_status(ticket)
    co.tickets[tid] = ticket
    for tag_id in id_list(c.body.get("tag_ids")):
        if tag_id in co.tag_catalog:
            aid = STATE.ids.next("ticket_tag")
            co.ticket_tags[aid] = {"id": aid, "ticket_id": tid, "tag_id": tag_id}
    return message("Tiket berhasil dibuat.", ticket_json(co, ticket), 201)


def apply_ticket_status(ticket):
    if ticket["status"] in ("resolved", "closed"):
        ticket["close_date"] = ticket.get("close_date") or now().date()
    else:
        ticket["close_date"] = None


@route("GET", r"/api/tickets/(\d+)")
def show_ticket(c, tid):
    co = c.co
    return {"data": ticket_json(co, need(co.tickets, int(tid)))}


@route("PUT", r"/api/tickets/(\d+)")
def update_ticket(c, tid):
    co = c.co
    t = need(co.tickets, int(tid))
    t.update(ticket_payload(co, c.body, t))
    apply_ticket_status(t)
    t["updated_at"] = now()
    return message("Tiket berhasil diperbarui.", ticket_json(co, t))


@route("DELETE", r"/api/tickets/(\d+)")
def delete_ticket(c, tid):
    co = c.co
    t = need(co.tickets, int(tid))
    co.tickets.pop(t["id"])
    for store in (co.ticket_replies, co.ticket_tags):
        for key in [k for k, v in store.items() if v["ticket_id"] == t["id"]]:
            store.pop(key)
    return message("Tiket berhasil dihapus.")


@route("GET", r"/api/tickets/(\d+)/tags")
def list_ticket_tags(c, tid):
    co = c.co
    t = need(co.tickets, int(tid))
    return {"data": [ticket_tag_json(co, a) for a in co.ticket_tags.values() if a["ticket_id"] == t["id"]]}


@route("POST", r"/api/tickets/(\d+)/tags?")
def assign_ticket_tags(c, tid):
    co = c.co
    t = need(co.tickets, int(tid))
    ids = id_list(c.body.get("tag_ids", c.body.get("tag_id")))
    if not ids:
        raise Invalid({"tag_ids": ["Pilih minimal satu tag."]})
    unknown = [x for x in ids if x not in co.tag_catalog]
    if unknown:
        raise Invalid({"tag_ids": ["Tag tidak ditemukan."]})
    current = {a["tag_id"] for a in co.ticket_tags.values() if a["ticket_id"] == t["id"]}
    for tag_id in ids:
        if tag_id not in current:
            aid = STATE.ids.next("ticket_tag")
            co.ticket_tags[aid] = {"id": aid, "ticket_id": t["id"], "tag_id": tag_id}
    t["updated_at"] = now()
    return message("Tag berhasil ditambahkan.",
                   [ticket_tag_json(co, a) for a in co.ticket_tags.values() if a["ticket_id"] == t["id"]])


@route("DELETE", r"/api/tickets/(\d+)/tags/(\d+)")
def remove_ticket_tag(c, tid, aid):
    co = c.co
    t = need(co.tickets, int(tid))
    a = co.ticket_tags.get(int(aid))
    if a is None or a["ticket_id"] != t["id"]:
        raise NotFound()
    co.ticket_tags.pop(a["id"])
    return message("Tag berhasil dihapus.")


@route("GET", r"/api/tickets/(\d+)/replies")
def list_ticket_replies(c, tid):
    co = c.co
    t = need(co.tickets, int(tid))
    items = sorted((r for r in co.ticket_replies.values() if r["ticket_id"] == t["id"]),
                   key=lambda r: (r["created_at"], r["id"]))
    return paginate(c, [ticket_reply_json(r) for r in items], 15)


@route("POST", r"/api/tickets/(\d+)/replies")
def create_ticket_reply(c, tid):
    co = c.co
    t = need(co.tickets, int(tid))
    text = str(c.body.get("message") or "").strip()
    if not text:
        raise Invalid({"message": ["Pesan balasan wajib diisi."]})
    rid = STATE.ids.next("ticket_reply")
    ts = now()
    co.ticket_replies[rid] = {"id": rid, "ticket_id": t["id"], "user_id": c.me, "message": text, "created_at": ts,
                              "updated_at": ts}
    t["updated_at"] = ts
    return message("Balasan berhasil dikirim.", ticket_reply_json(co.ticket_replies[rid]), 201)


def ticket_reply(co, tid, rid):
    t = need(co.tickets, int(tid))
    r = need(co.ticket_replies, int(rid))
    if r["ticket_id"] != t["id"]:
        raise NotFound()
    return r


@route("PUT", r"/api/tickets/(\d+)/replies/(\d+)")
def update_ticket_reply(c, tid, rid):
    co = c.co
    r = ticket_reply(co, tid, rid)
    text = str(c.body.get("message") or "").strip()
    if not text:
        raise Invalid({"message": ["Pesan balasan wajib diisi."]})
    r["message"] = text
    r["updated_at"] = now()
    return message("Balasan berhasil diperbarui.", ticket_reply_json(r))


@route("DELETE", r"/api/tickets/(\d+)/replies/(\d+)")
def delete_ticket_reply(c, tid, rid):
    co = c.co
    r = ticket_reply(co, tid, rid)
    co.ticket_replies.pop(r["id"])
    return message("Balasan berhasil dihapus.")


@route("GET", r"/api/approvals")
def list_approvals(c):
    if staging():
        return inbox_index(c)
    co = c.co
    items = list(co.approvals.values())
    status = c.q("status")
    if status:
        items = [a for a in items if a["status"] == status.lower()]
    module = c.q("module")
    if module:
        items = [a for a in items if a["module"] == module.lower()]
    items.sort(key=lambda a: (a["requested_at"], a["id"]), reverse=True)
    return {"data": [approval_json(a) for a in items]}


def act_on_approval(c, aid, status, reason=None):
    co = c.co
    a = need(co.approvals, int(aid))
    if a["status"] != "pending":
        raise Invalid({"status": ["Permintaan ini sudah diproses."]})
    a["status"] = status
    a["reason"] = reason
    a["acted_at"] = now()
    a["acted_by"] = c.me
    return a


@route("POST", r"/api/approvals/(\d+)/approve")
def approve(c, aid):
    if staging():
        return inbox_decide(c, aid, "approve")
    a = act_on_approval(c, aid, "approved")
    return message("Permintaan berhasil disetujui.", approval_json(a))


@route("POST", r"/api/approvals/(\d+)/reject")
def reject(c, aid):
    if staging():
        return inbox_decide(c, aid, "reject")
    reason = c.body.get("reason")
    a = act_on_approval(c, aid, "rejected", str(reason).strip() if reason else None)
    return message("Permintaan berhasil ditolak.", approval_json(a))


@route("GET", r"/storage/avatars/(\d+)\.png", public=True)
def avatar_file(c, uid):
    u = find_user(int(uid))
    if not u or not u.get("avatar"):
        raise NotFound()
    key = "avatar-%d" % u["id"]
    if key not in STATE.blobs:
        STATE.blobs[key] = (avatar_png(u["rgb"]), "image/png")
    data, ctype = STATE.blobs[key]
    return Resp(200, raw=data, ctype=ctype, headers={"Cache-Control": "public, max-age=3600"})


@route("GET", r"/storage/files/(\d+)/(.+)", public=True)
def storage_file(c, fid, name):
    for co in STATE.company_list():
        f = co.files.get(int(fid))
        if f:
            return blob_response(f, False)
    raise NotFound()


SETTLEMENT_STATUSES = ("draft", "active", "on progress", "approved", "rejected", "paid", "done")


def ok_payload(message_text, data=None, meta=None, status=200):
    payload = {"status_code": status, "status": "success", "message": message_text, "data": data}
    if meta is not None:
        payload["meta"] = meta
    return Resp(status, payload)


def failed(status, message_text):
    return Resp(status, {"status_code": status, "status": "failed", "message": message_text})


def expense_json(co, e):
    return {"id": e["id"], "code": e["code"], "company_id": co.id, "item_name": e["item_name"],
            "purchase_date": ymd(e["purchase_date"]), "purchase_from": e["purchase_from"],
            "price": num(e["price"]), "currency_id": 1, "default_currency_id": 1, "exchange_rate": 1,
            "user_id": e["user_id"], "urgency": e["urgency"], "payment_type": e["payment_type"],
            "status": e["status"], "description": e["description"], "is_settlement": any(
                st["expense_id"] == e["id"] and not st["is_copied"] for st in co.settlements.values()),
            "created_at": utc_iso(e["created_at"]), "updated_at": utc_iso(e["updated_at"])}


def settlement_json(co, st):
    return {"id": st["id"], "code": st["code"], "expense_id": st["expense_id"], "user_id": st["user_id"],
            "price": num(st["price"]), "status": st["status"], "state_id": st["state_id"],
            "copy_reff": st["copy_reff"], "is_copied": st["is_copied"], "approval_id": st["approval_id"],
            "is_fin_exe": st["status"] in ("paid", "done"), "fin_date": None, "fin_file": None, "acc_no": None,
            "acc_file": None, "is_tax1": False, "is_tax2": False, "is_tax3": False,
            "created_at": utc_iso(st["created_at"]), "updated_at": utc_iso(st["updated_at"])}


BILL_FOLDERS = {"expense": "expense-invoice", "reimbursement": "reimbursement-invoice",
                "pettycash": "pettycash-invoice", "settlement": "settlement-invoice"}
BILL_ALLOWED_EXTENSIONS = (
    "jpg", "jpeg", "png", "gif", "webp", "bmp", "heic", "heif",
    "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "csv", "txt", "rtf", "odt", "ods",
    "zip", "rar", "7z",
    "mp3", "mp4", "avi", "webm", "3gp", "flv", "wmv", "mov",
    "psd", "ai", "eps", "indd", "ttf", "otf", "woff", "woff2",
    "json", "geojson", "kmz", "kml",
)
BILL_BLOCKED_MIME_TYPES = ("text/x-php", "application/x-php", "text/x-shellscript")
BILL_MAX_MB = 10


def bill_key(folder, name):
    return ("bill", folder, name)


def bill_url(folder, name):
    if not name or not SISTEM_URL:
        return None
    return "%s/user-uploads/%s/%s" % (SISTEM_URL, folder, quote(os.path.basename(name), safe=""))


def bill_put(folder, filename, data, ctype=None, name=None):
    ext = filename.rsplit(".", 1)[-1].lower() if "." in filename else ""
    name = name or "%s.%s" % (uuid.uuid4().hex, ext)
    STATE.blobs[bill_key(folder, name)] = (
        data, ctype if ctype and ctype != "application/octet-stream" else content_type_for(name))
    return name


def seed_bill(module, seed, filename, title):
    folder = BILL_FOLDERS[module]
    name = "%s.%s" % (uuid.uuid5(uuid.NAMESPACE_URL, "aglift-bill-%s-%s" % (folder, seed)).hex,
                      filename.rsplit(".", 1)[-1].lower())
    return bill_put(folder, filename, sample_bytes(filename, title, (0, 137, 123)), None, name)


def bill_file(c):
    return next((f for f in c.files if f[0] == "bill"), None)


def bill_store(c, folder):
    part = bill_file(c)
    if part is None:
        return None
    if not BILL_STORAGE:
        raise Fail(503, "File storage is not configured")
    _, filename, ctype, data = part
    filename = filename or ""
    ext = filename.rsplit(".", 1)[-1].lower() if "." in filename else ""
    text = None
    if not ext or ext not in BILL_ALLOWED_EXTENSIONS or (ctype or "").lower() in BILL_BLOCKED_MIME_TYPES:
        text = "File type is not allowed"
    elif len(data) <= 10:
        text = "You are not allowed to upload a file with filesize less than 10 bytes"
    elif len(data) > BILL_MAX_MB * 1024 * 1024:
        text = "File size may not be greater than %d MB" % BILL_MAX_MB
    if text:
        raise Fail(422, text, {"bill": [text]})
    return bill_put(folder, filename, data, ctype)


def bill_require(c):
    if bill_file(c) is None:
        lv_fail({"bill": ["The bill field is required."]})


def bill_referenced(folder, name):
    for co in STATE.company_list():
        if folder == BILL_FOLDERS["settlement"]:
            rows = co.settlement_details.values()
        else:
            rows = co.fin_docs[next(k for k, f in BILL_FOLDERS.items() if f == folder)].values()
        if any(r.get("bill") == name for r in rows):
            return True
    return False


def bill_release(folder, name):
    if name and not bill_referenced(folder, name):
        STATE.blobs.pop(bill_key(folder, name), None)


@route("GET", r"/user-uploads/([a-z0-9-]+)/([^/]+)", public=True)
def sistem_upload_file(c, folder, name):
    blob = STATE.blobs.get(bill_key(folder, unquote(name)))
    if blob is None:
        raise NotFound()
    data, ctype = blob
    return Resp(200, raw=data, ctype=ctype, headers={"Cache-Control": "public, max-age=3600"})


def settlement_detail_json(d):
    out = {"id": d["id"], "header_id": d["header_id"], "category_id": d["category_id"], "remarks": d["remarks"],
           "amount": num(d["amount"]), "expense_amount": num(d["expense_amount"]), "estdate": ymd(d["estdate"]),
           "reff_id": d["reff_id"]}
    if staging():
        out["bill"] = d.get("bill")
        out["bill_url"] = bill_url(BILL_FOLDERS["settlement"], d.get("bill"))
    out.update({"created_at": utc_iso(d["created_at"]), "updated_at": utc_iso(d["updated_at"])})
    return out


def settled_expense_ids(co):
    return {st["expense_id"] for st in co.settlements.values() if not st["is_copied"]}


def own_settlement(c, sid):
    st = need(c.co.settlements, int(sid))
    return st


@route("GET", r"/api/expenses/category-details")
def list_expense_detail_categories(c):
    if staging():
        return fin_category_details("expense", c)
    return {"status": "success", "message": "Expense category details retrieved successfully",
            "data": [dict(x) for x in c.co.expense_detail_categories.values() if x["id"] in c.co.legacy_detail_ids]}


@route("GET", r"/api/expenses/(\d+)")
def show_expense(c, eid):
    if staging():
        return fin_show("expense", c, eid)
    co = c.co
    return {"status": "success", "message": "Expense retrieved successfully",
            "data": expense_json(co, need(co.expenses, int(eid)))}


@route("GET", r"/api/settlements/available-expenses")
def available_expenses(c):
    co = c.co
    taken = settled_expense_ids(co)
    items = [e for e in co.expenses.values()
             if e["status"] == "paid" and e["user_id"] == c.me and e["id"] not in taken]
    items.sort(key=lambda e: (e["purchase_date"], e["id"]), reverse=True)
    page = paginate(c, [expense_json(co, e) for e in items], 15)
    page.update({"status_code": 200, "status": "success", "message": "Available expenses retrieved successfully"})
    return page


@route("GET", r"/api/settlements")
def list_settlements(c):
    co = c.co
    items = list(co.settlements.values())
    status = c.q("status")
    if status:
        items = [x for x in items if x["status"] == status.lower()]
    search = c.q("search")
    if search:
        q = search.lower()
        items = [x for x in items if q in x["code"].lower()
                 or q in co.expenses[x["expense_id"]]["code"].lower()
                 or q in co.expenses[x["expense_id"]]["item_name"].lower()]
    frm, to = parse_date(c.q("from")), parse_date(c.q("to"))
    if frm:
        items = [x for x in items if x["created_at"].date() >= frm]
    if to:
        items = [x for x in items if x["created_at"].date() <= to]
    sort_items(items, c.q("sort") or "created_at", c.q("order") or "desc", {
        "created_at": lambda x: dt_key(x["created_at"]),
        "code": lambda x: x["code"],
        "price": lambda x: x["price"],
        "status": lambda x: x["status"],
    }, "created_at")
    page = paginate(c, [settlement_json(co, x) for x in items], 15)
    page.update({"status_code": 200, "status": "success", "message": "Settlements retrieved successfully"})
    return page


@route("POST", r"/api/settlements")
def create_settlement(c):
    co = c.co
    eid = to_int(c.body.get("expense_id"))
    if eid is None:
        raise Invalid({"expense_id": ["The expense id field is required."]})
    e = co.expenses.get(eid)
    if e is None or e["user_id"] != c.me:
        raise Invalid({"expense_id": ["The selected expense id is invalid."]})
    if e["status"] != "paid" or eid in settled_expense_ids(co):
        raise Invalid({"expense_id": ["Expense is not available for settlement."]})
    sid = STATE.ids.next("settlement")
    co.settlement_seq += 1
    ts = now()
    st = {"id": sid, "code": "SET-%d-%04d" % (STATE.today.year, co.settlement_seq), "expense_id": eid,
          "user_id": c.me, "price": 0, "status": "draft", "state_id": None, "copy_reff": None, "is_copied": False,
          "approval_id": None, "approval_generated": False, "approver": None, "created_at": ts, "updated_at": ts}
    co.settlements[sid] = st
    return ok_payload("Settlement created successfully", settlement_json(co, st), {"next_action": "create_detail"}, 201)


@route("GET", r"/api/settlements/(\d+)")
def show_settlement(c, sid):
    co = c.co
    return ok_payload("Settlement retrieved successfully", settlement_json(co, own_settlement(c, sid)))


@route("PUT", r"/api/settlements/(\d+)")
def update_settlement(c, sid):
    co = c.co
    st = own_settlement(c, sid)
    if st["status"] != "draft":
        return failed(422, "Only draft settlement can be updated")
    eid = to_int(c.body.get("expense_id"))
    if eid is None or eid not in co.expenses:
        raise Invalid({"expense_id": ["The selected expense id is invalid."]})
    st["expense_id"] = eid
    st["updated_at"] = now()
    return ok_payload("Settlement updated successfully", settlement_json(co, st), {"next_action": "generate_approval"})


@route("DELETE", r"/api/settlements/(\d+)")
def delete_settlement(c, sid):
    co = c.co
    st = own_settlement(c, sid)
    if st["status"] != "draft":
        return failed(422, "Only draft settlement can be deleted")
    bills = []
    for did in [d for d, v in co.settlement_details.items() if v["header_id"] == st["id"]]:
        bills.append(co.settlement_details.pop(did).get("bill"))
    del co.settlements[st["id"]]
    for bill in set(bills):
        bill_release(BILL_FOLDERS["settlement"], bill)
    return ok_payload("Settlement deleted successfully", None)


@route("POST", r"/api/settlements/(\d+)/generate-approval")
def generate_settlement_approval(c, sid):
    co = c.co
    st = own_settlement(c, sid)
    if st["status"] != "draft":
        return failed(422, "Settlement is not in draft status")
    if not any(d["header_id"] == st["id"] for d in co.settlement_details.values()):
        return failed(422, "Settlement must have at least one detail")
    st["approval_generated"] = True
    st["approval_id"] = st["approval_id"] or STATE.ids.next("settlement_approval")
    return ok_payload("Approval generated successfully", None, {"next_action": "submit_settlement"})


@route("POST", r"/api/settlements/(\d+)/submit")
def submit_settlement(c, sid):
    co = c.co
    st = own_settlement(c, sid)
    if st["status"] != "draft":
        return failed(422, "Settlement is not in draft status")
    if not st["approval_generated"]:
        return failed(422, "Approval workflow has not been generated")
    st["status"] = "active"
    st["state_id"] = 1
    st["approver"] = next((u for u in sorted(co.users) if u != st["user_id"]), st["user_id"])
    st["updated_at"] = now()
    return ok_payload("Settlement successfully submitted", None, {"next_action": "awaiting_approval"})


@route("GET", r"/api/settlements/(\d+)/available-action")
def settlement_available_actions(c, sid):
    st = own_settlement(c, sid)
    if not st["approval_generated"]:
        return failed(404, "No Approval process found for this settlement")
    if st["status"] not in ("active", "on progress"):
        return failed(422, "Approval already processed")
    if st["approver"] != c.me:
        return {"status": "success", "message": "Available actions retrieved successfully", "data": []}
    return {"status": "success", "message": "Available actions retrieved successfully", "data": [
        {"action_id": 1, "name": "Approve", "next_state": 2, "apv_status": "approved", "status": "active"},
        {"action_id": 2, "name": "Reject", "next_state": 0, "apv_status": "rejected", "status": "active"},
    ]}


@route("POST", r"/api/settlements/(\d+)/approval-action")
def settlement_approval_action(c, sid):
    st = own_settlement(c, sid)
    action = to_int(c.body.get("action_id"))
    if action is None:
        raise Invalid({"action_id": ["The action id field is required."]})
    if st["status"] not in ("active", "on progress") or st["approver"] != c.me:
        return failed(422, "Approval already processed")
    if action not in (1, 2):
        return failed(422, "Invalid approval action")
    st["status"] = "approved" if action == 1 else "rejected"
    st["updated_at"] = now()
    st["acted_by"] = c.me
    st["acted_at"] = st["updated_at"]
    st["act_remarks"] = c.body.get("remarks")
    return ok_payload("Approval action processed successfully", {"approval": {
        "id": STATE.ids.next("settlement_act"), "header_id": st["id"], "user_id": c.me, "state_id": 2,
        "status": st["status"], "remarks": c.body.get("remarks"), "approval_date": db_dt(now())}})


@route("POST", r"/api/settlements/(\d+)/copy")
def copy_settlement(c, sid):
    co = c.co
    st = own_settlement(c, sid)
    if st["status"] != "rejected":
        return failed(422, "Only rejected settlement can be copied")
    st["is_copied"] = True
    nid = STATE.ids.next("settlement")
    co.settlement_seq += 1
    ts = now()
    new = dict(st, id=nid, code="SET-%d-%04d" % (STATE.today.year, co.settlement_seq), status="draft",
               state_id=None, copy_reff=st["id"], is_copied=False, approval_id=None, approval_generated=False,
               approver=None, created_at=ts, updated_at=ts)
    co.settlements[nid] = new
    for d in [v for v in co.settlement_details.values() if v["header_id"] == st["id"]]:
        add_settlement_detail(co, nid, d["category_id"], d["remarks"], d["amount"], d["estdate"])
    recalc_settlement(co, nid)
    return ok_payload("Settlement copied successfully", settlement_json(co, new), {"next_action": "create_detail"}, 201)


def settlement_detail_payload(co, body, current=None):
    errors = {}
    data = {}
    for key in ("category_id", "remarks", "amount", "estdate"):
        if current is None and body.get(key) in (None, ""):
            errors[key] = ["The %s field is required." % key.replace("_", " ")]
    if body.get("category_id") not in (None, ""):
        cid = to_int(body.get("category_id"))
        if cid not in co.expense_detail_categories:
            errors["category_id"] = ["The selected category id is invalid."]
        else:
            data["category_id"] = cid
    if body.get("remarks") not in (None, ""):
        data["remarks"] = str(body.get("remarks")).strip()
    if body.get("amount") not in (None, ""):
        amount = to_float(body.get("amount"))
        if amount is None or amount <= 0:
            errors["amount"] = ["The amount must be greater than 0."]
        else:
            data["amount"] = amount
    if body.get("estdate") not in (None, ""):
        d = parse_date(body.get("estdate"))
        if d is None:
            errors["estdate"] = ["The estdate is not a valid date."]
        else:
            data["estdate"] = d
    if errors:
        raise Invalid(errors)
    return data


@route("GET", r"/api/settlements/(\d+)/details")
def list_settlement_details(c, sid):
    co = c.co
    st = own_settlement(c, sid)
    items = [settlement_detail_json(d) for d in co.settlement_details.values() if d["header_id"] == st["id"]]
    page = paginate(c, items, 15)
    page.update({"status_code": 200, "status": "success", "message": "Settlement details retrieved successfully"})
    return page


@route("POST", r"/api/settlements/(\d+)/details")
def create_settlement_detail(c, sid):
    co = c.co
    st = own_settlement(c, sid)
    if st["status"] != "draft":
        return failed(422, "Only draft settlement can be modified")
    data = settlement_detail_payload(co, c.body)
    bill = bill_store(c, BILL_FOLDERS["settlement"]) if staging() else None
    did = add_settlement_detail(co, st["id"], data["category_id"], data["remarks"], data["amount"], data["estdate"],
                                bill)
    recalc_settlement(co, st["id"])
    st["updated_at"] = now()
    return ok_payload("Settlement detail created successfully", settlement_detail_json(co.settlement_details[did]), None, 201)


@route("GET", r"/api/settlements/details/(\d+)")
def show_settlement_detail(c, did):
    co = c.co
    return ok_payload("Settlement detail retrieved successfully", settlement_detail_json(need(co.settlement_details, int(did))))


@route("PUT", r"/api/settlements/details/(\d+)")
def update_settlement_detail(c, did):
    co = c.co
    d = need(co.settlement_details, int(did))
    if co.settlements[d["header_id"]]["status"] != "draft":
        return failed(422, "Only draft settlement can be modified")
    d.update(settlement_detail_payload(co, c.body, d))
    d["updated_at"] = now()
    recalc_settlement(co, d["header_id"])
    return ok_payload("Settlement detail updated successfully", settlement_detail_json(d))


@route("DELETE", r"/api/settlements/details/(\d+)")
def delete_settlement_detail(c, did):
    co = c.co
    d = need(co.settlement_details, int(did))
    if co.settlements[d["header_id"]]["status"] != "draft":
        return failed(422, "Only draft settlement can be modified")
    del co.settlement_details[d["id"]]
    recalc_settlement(co, d["header_id"])
    bill_release(BILL_FOLDERS["settlement"], d.get("bill"))
    return ok_payload("Settlement detail deleted successfully", None)


def settlement_bill_detail(c, did):
    co = c.co
    d = need(co.settlement_details, int(did))
    st = co.settlements[d["header_id"]]
    if st["status"] != "draft":
        raise Fail(422, "Only draft settlement can be updated", {"status": ["Current status is '%s'" % st["status"]]})
    return d


@route("POST", r"/api/settlements/details/(\d+)/bill", staging_only=True)
def upload_settlement_detail_bill(c, did):
    bill_require(c)
    d = settlement_bill_detail(c, did)
    old = d.get("bill")
    d["bill"] = bill_store(c, BILL_FOLDERS["settlement"])
    d["updated_at"] = now()
    bill_release(BILL_FOLDERS["settlement"], old)
    return ok_payload("Bill uploaded successfully", settlement_detail_json(d))


@route("DELETE", r"/api/settlements/details/(\d+)/bill", staging_only=True)
def delete_settlement_detail_bill(c, did):
    d = settlement_bill_detail(c, did)
    old = d.get("bill")
    if old is not None:
        d["bill"] = None
        d["updated_at"] = now()
        bill_release(BILL_FOLDERS["settlement"], old)
    return no_content()


FIN_KINDS = {
    "expense": {"path": "expenses", "label": "Expense", "plural": "Expenses", "prefix": "PA", "perm": "expenses",
                "code": 1, "urgency": True, "recurring": "expenses_recurring_id"},
    "reimbursement": {"path": "reimbursements", "label": "Reimbursement", "plural": "Reimbursements", "prefix": "PP",
                      "perm": "reimbursements", "code": 3, "urgency": True,
                      "recurring": "reimbursements_recurring_id"},
    "pettycash": {"path": "pettycashes", "label": "Petty cash", "plural": "Petty cashes", "prefix": "PC",
                  "perm": "pettycashes", "code": 4, "urgency": False, "recurring": "pettycashes_recurring_id"},
}
INBOX_MODULES = {1: ("expense", "Advance"), 2: ("settlement", "Settlement"), 3: ("reimbursement", "Reimbursement"),
                 4: ("pettycash", "Petty Cash")}
FIN_STATUSES = ("draft", "active", "on progress", "approved", "rejected", "paid", "done")
FIN_LIMITS = {"pettycash": 1000000}
FIN_EXCHANGE = {"IDR": 1.0, "USD": 16250.0, "SGD": 12600.0, "EUR": 17800.0}
FIN_EDITABLE = ("item_name", "purchase_date", "purchase_from", "exchange_rate", "payment_type", "description", "payee",
                "bank_account", "bank_name")
FIN_COPYABLE = ("item_name", "purchase_date", "purchase_from", "price", "currency", "default_currency", "exchange_rate",
                "client_id", "project_id", "user_id", "urgency", "payment_type", "can_claim", "category_id",
                "description", "payee", "bank_account", "bank_name", "is_detail")
FIN_EXPENSE_K = ("Transportasi", "Akomodasi", "Konsumsi", "Perlengkapan", "Lain-lain")
FIN_EXPENSE_NK = ("Bensin", "Tol & Parkir", "Sewa Kendaraan", "Peralatan Kantor", "Cancel / Refund")
FIN_REIMBURSE_CATS = ("Akomodasi", "Bensin", "Taxi", "Parkir", "Tol", "Makan", "Tiket Pesawat/Kereta", "Lain-lain")
FIN_PETTY_CATS = ("ATK", "Konsumsi Rapat", "Kebersihan Kantor", "Ongkos Kirim", "Transport Lokal", "Lain-lain")


def fin_tax_keys():
    keys = []
    for n, pre in enumerate(("tax", "tax2", "tax3")):
        sfx = "" if n == 0 else str(n + 1)
        keys += ["is_tax%d" % (n + 1), "procurement" + sfx, "subject" + sfx, pre + "_no", "type_%s_mount" % pre,
                 pre + "_amount_basic", pre + "_amount", "type_%s_income1" % pre, pre + "_income1_basic",
                 pre + "_income1", "type_%s_income2" % pre, pre + "_income2_basic", pre + "_income2",
                 "type_%s_vat" % pre, pre + "_vat_basic", pre + "_vat", pre + "_total_basic", pre + "_total"]
    return keys


FIN_TAX_KEYS = fin_tax_keys()

HOD = ("HOD", "hod", True)
HR = ("HR", "hr", True)
FINANCE = ("Finance", "finance", True)
TAX = ("Tax", "tax", True)
ACC = ("Acc", "acc", False)
CFO = ("CFO", "cfo", True)
FIN_FLOW_SPECS = {
    ("expense", 0, 0): (31, [HOD, FINANCE, TAX, CFO]),
    ("expense", 0, 1): (33, [HOD, HR, FINANCE, CFO]),
    ("expense", 1, 0): (35, [HOD, CFO]),
    ("expense", 1, 1): (37, [HOD, CFO]),
    ("reimbursement", 0, 0): (47, [HOD, FINANCE, TAX, ACC, CFO]),
    ("reimbursement", 0, 1): (49, [HOD, HR, FINANCE, TAX, ACC, CFO]),
    ("reimbursement", 1, 0): (51, [HOD, CFO]),
    ("reimbursement", 1, 1): (53, [HOD, CFO]),
    ("pettycash", 0, 0): (55, [HOD, FINANCE]),
    ("pettycash", 0, 1): (56, [HOD, HR, FINANCE]),
}


def fin_build_flow(approvers):
    n = len(approvers)
    approved_state, rejected_state = n + 2, n + 3
    states = [{"state_id": 1, "name": "Document Created", "role": "author",
               "acts": [("Author Submit", 2, "on progress", "approve")]}]
    for i, (label, role, can_reject) in enumerate(approvers):
        sid = i + 2
        last = i == n - 1
        acts = [("%s Approve" % label, approved_state if last else sid + 1, "approved" if last else "on progress",
                 "approve")]
        if can_reject:
            acts.append(("%s Reject" % label, rejected_state, "rejected", "decline"))
        states.append({"state_id": sid, "name": "%s Approval" % label, "role": role, "acts": acts})
    states.append({"state_id": approved_state, "name": "Document Approved", "role": "author", "acts": []})
    states.append({"state_id": rejected_state, "name": "Document Rejected", "role": "author",
                   "acts": [("Copy Document", 0, "rejected", None)]})
    return states


FIN_FLOWS = {aid: fin_build_flow(approvers) for aid, approvers in FIN_FLOW_SPECS.values()}

FIN_SEED = {
    "expense": [
        dict(by="me", item="Perjalanan dinas Medan - instalasi lift", cat="K", offset=0, urgency="normal",
             pay="transfer", client=0, project=0, desc="Tiket, hotel, dan uang makan tim instalasi unit baru di Medan.",
             details=[("Transportasi", "Tiket pesawat PP Jakarta-Medan", 2850000, 5),
                      ("Akomodasi", "Hotel 3 malam dekat lokasi", 2100000, 5),
                      ("Konsumsi", "Uang makan 4 hari", 800000, 6)], outcome="draft"),
        dict(by="me", item="Pembelian toolkit teknisi lapangan", cat="NK", price=2400000, offset=-4, urgency="urgent",
             pay="cash", client=4, project=1, purchase_from="Toko Teknik Jaya",
             desc="Kunci torsi dan multimeter pengganti yang rusak.", outcome="active"),
        dict(by="sub1", item="Kebutuhan migrasi server tahap 2", cat="OP", offset=-2, urgency="normal", pay="transfer",
             client=4, project=2, desc="Lisensi monitoring dan kartu data cadangan selama migrasi.",
             details=[("Perlengkapan", "Lisensi monitoring server 1 bulan", 1750000, -1),
                      ("Lain-lain", "Kartu SIM data cadangan", 250000, -1)],
             submit="Mohon persetujuannya untuk kebutuhan migrasi minggu ini.", outcome=("progress", 0)),
        dict(by="me", item="Uang muka pembelian kabel traksi", cat="NK", price=4500000, offset=-6, urgency="normal",
             pay="transfer", client=0, project=0, purchase_from="PT Kabel Baja Utama",
             desc="DP 50% kabel traksi untuk unit Graha Sentosa.", outcome=("progress", 1)),
        dict(by="sub2", item="Uang muka sewa genset uji coba", cat="NK", price=1800000, offset=-12, urgency="normal",
             pay="cash", client=1, project=1, desc=None, outcome="approved",
             remarks="Disetujui, lampirkan nota setelah selesai."),
        dict(by="me", item="Biaya entertain calon klien", cat="NK", price=3750000, offset=-9, urgency="normal",
             pay="transfer", client=2, project=None, desc="Makan malam presentasi penawaran perawatan lift.",
             outcome=("rejected", 0, "Mohon dilengkapi rincian biaya per item.")),
        dict(by="sub3", item="Konsumsi lembur rilis aplikasi", cat="K", offset=-14, urgency="normal", pay="cash",
             client=4, project=3, desc=None,
             details=[("Konsumsi", "Makan malam tim lembur", 650000, -15),
                      ("Transportasi", "Taksi pulang lembur", 400000, -15)],
             outcome=("rejected", 0, "Lembur sudah dibayar lewat payroll.")),
        dict(by="me", item="Uang muka transport tim survei", cat="NK", price=2000000, offset=-20, urgency="normal",
             pay="cash", client=0, project=1, desc=None, outcome="paid", only_without_paid=True),
    ],
    "reimbursement": [
        dict(by="me", item="Kunjungan teknis ke kantor klien", cat="K", offset=0, urgency="normal", pay="transfer",
             client=0, project=0, desc=None,
             details=[("Taxi", "Taksi ke kantor klien", 185000, 0),
                      ("Makan", "Makan siang dengan klien", 420000, 0)], outcome="draft"),
        dict(by="me", item="Penggantian parkir & tol bulan ini", cat="NK", price=650000, offset=-3, urgency="normal",
             pay="cash", client=4, project=None, desc="Parkir gedung klien dan tol dalam kota.", outcome="active"),
        dict(by="sub1", item="Perjalanan dukungan teknis Bandung", cat="K", offset=-2, urgency="urgent",
             pay="transfer", client=1, project=0, desc="Perbaikan darurat unit lift penumpang.",
             details=[("Tiket Pesawat/Kereta", "Tiket kereta Jakarta-Bandung PP", 460000, -4),
                      ("Akomodasi", "Hotel 1 malam", 550000, -4),
                      ("Taxi", "Taksi stasiun ke lokasi", 120000, -3)],
             submit="Perjalanan mendadak untuk perbaikan unit.", outcome=("progress", 0)),
        dict(by="me", item="Bensin & tol survei lokasi Cikarang", cat="K", offset=-8, urgency="normal", pay="cash",
             client=0, project=0, desc=None,
             details=[("Bensin", "Bensin kendaraan operasional", 300000, -10),
                      ("Tol", "Tol Jakarta-Cikampek PP", 95000, -10)], outcome="approved"),
        dict(by="me", item="Pembelian modem cadangan", cat="NK", price=1250000, offset=-11, urgency="normal",
             pay="transfer", client=4, project=2, purchase_from="Toko Komputer Mangga Dua", desc=None,
             outcome=("rejected", 1, "Nota asli belum diterima bagian keuangan.")),
        dict(by="me", item="Ongkos kirim dokumen tender", cat="NK", price=275000, offset=-18, urgency="normal",
             pay="cash", client=2, project=None, desc=None, outcome="paid"),
        dict(by="sub2", item="Cetak brosur pameran", cat="NK", price=890000, offset=-5, urgency="normal", pay="cash",
             client=4, project=3, purchase_from="Percetakan Sinar Grafika", desc=None, outcome=("progress", 1),
             remarks="Oke, sesuai anggaran pameran."),
    ],
    "pettycash": [
        dict(by="me", item="Kebutuhan kantor minggu ini", cat="K", offset=0, pay="cash", client=4, project=None,
             desc=None,
             details=[("ATK", "Kertas A4 & tinta printer", 235000, 0),
                      ("Konsumsi Rapat", "Snack rapat mingguan", 180000, 0)], outcome="draft"),
        dict(by="me", item="Ongkos kirim sparepart ke lokasi", cat="NK", price=150000, offset=-2, pay="cash", client=0,
             project=0, desc=None, outcome="active"),
        dict(by="sub1", item="Keperluan harian tim lapangan", cat="K", offset=-1, pay="cash", client=4, project=None,
             desc=None,
             details=[("Transport Lokal", "Ojek online ke vendor", 65000, -1),
                      ("Konsumsi Rapat", "Air minum galon", 90000, -1)], outcome=("progress", 0)),
        dict(by="me", item="Perlengkapan kotak P3K", cat="NK", price=320000, offset=-7, pay="cash", client=4,
             project=None, purchase_from="Apotek Sehat", desc=None, outcome="approved"),
        dict(by="me", item="Perlengkapan kebersihan pantry", cat="K", offset=-5, pay="cash", client=4, project=None,
             desc=None,
             details=[("Kebersihan Kantor", "Sabun & tisu", 145000, -6),
                      ("Lain-lain", "Pengharum ruangan", 60000, -6)],
             outcome=("rejected", 0, "Sudah masuk pengadaan bulanan GA.")),
        dict(by="me", item="Iuran kebersihan lingkungan kantor", cat="NK", price=200000, offset=-16, pay="cash",
             client=4, project=None, desc=None, outcome="done"),
        dict(by="sub2", item="Kipas angin ruang server", cat="NK", price=480000, offset=-9, pay="cash", client=4,
             project=2, desc=None, outcome=("rejected", 0, "Gunakan pengadaan aset, bukan petty cash.")),
    ],
}

LEGACY_ADVANCE_DETAILS = {
    "Perjalanan dinas Surabaya - survei lokasi lift": [
        ("Transportasi", "Tiket pesawat PP Jakarta-Surabaya", 3100000, -12),
        ("Akomodasi", "Hotel 2 malam", 1800000, -12),
        ("Transportasi", "Transport lokal", 1000000, -11),
        ("Konsumsi", "Uang makan selama survei", 1600000, -11)],
    "Konsumsi rapat koordinasi proyek": [
        ("Konsumsi", "Snack rapat koordinasi", 450000, -3),
        ("Konsumsi", "Makan siang 15 orang", 800000, -3)],
    "Sewa alat uji beban": [("Perlengkapan", "Sewa load tester 5 hari", 5000000, -25)],
    "Akomodasi teknisi Batam": [
        ("Akomodasi", "Hotel 4 malam", 3200000, -30),
        ("Transportasi", "Taksi bandara", 800000, -30)],
    "Transport tim instalasi": [
        ("Transportasi", "Sewa mobil 3 hari", 1500000, -40),
        ("Transportasi", "Bensin", 500000, -40)],
    "Biaya pengurusan izin operasional lift": [
        ("Lain-lain", "Biaya administrasi izin", 2250000, -9),
        ("Transportasi", "Transport ke dinas terkait", 500000, -9)],
}


def db_dt(dt):
    return dt.astimezone(LOCAL_TZ).strftime("%Y-%m-%d %H:%M:%S") if dt else None


def php_str(value):
    return str(num(round(float(value), 2)))


def envelope(message_text, data=None, status=200, meta=None):
    payload = {"status_code": status, "status": "success", "message": message_text}
    if data is not None:
        payload["data"] = data
    if meta:
        payload["meta"] = meta
    return Resp(status, payload)


def envelope_list(message_text, items, status=200):
    return envelope(message_text, items, status, {"count": len(items)})


def envelope_page(c, message_text, items, per_page):
    page = max(1, to_int(c.q("page")) or 1)
    total = len(items)
    last_page = max(1, -(-total // per_page))
    start = (page - 1) * per_page
    chunk = items[start:start + per_page]
    url = BASE_URL + c.path

    def link(p):
        return "%s?page=%d" % (url, p) if 1 <= p <= last_page else None

    return envelope(message_text, chunk, 200, {
        "count": len(chunk),
        "pagination": {"current_page": page, "last_page": last_page, "per_page": per_page, "total": total,
                       "from": start + 1 if chunk else None, "to": start + len(chunk) if chunk else None},
        "links": {"first": link(1), "last": link(last_page), "prev": link(page - 1), "next": link(page + 1)},
    })


def envelope_next(message_text, data, next_action, status=200):
    return envelope(message_text, data, status, {"next_action": next_action})


def no_content():
    return Resp(204, raw=b"", ctype="application/json")


def lv_fail(errors):
    messages = [m for v in errors.values() for m in v]
    extra = len(messages) - 1
    text = messages[0] if not extra else "%s (and %d more error%s)" % (messages[0], extra, "" if extra == 1 else "s")
    raise Fail(422, text, errors)


def lv_int(value):
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        return value
    if isinstance(value, float):
        return int(value) if value.is_integer() else None
    if isinstance(value, str) and re.match(r"^[+-]?\d+$", value.strip()):
        return int(value.strip())
    return None


def lv_num(value):
    if isinstance(value, bool):
        return None
    if isinstance(value, (int, float)):
        return float(value)
    if isinstance(value, str) and re.match(r"^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$", value.strip()):
        return float(value.strip())
    return None


def lv_validate(body, rules, partial=False):
    errors, data = {}, {}
    for key, rule in rules:
        present = key in body
        if partial and not present:
            continue
        attr = key.replace("_", " ")
        value = body.get(key)
        if isinstance(value, str):
            value = value.strip()
            if value == "":
                value = None
        required = rule.get("required") or (partial and rule.get("required_update"))
        if required and value is None:
            errors[key] = ["The %s field is required." % attr]
            continue
        cond = rule.get("required_if")
        if cond and not partial and value is None and str(body.get(cond[0]) or "") == cond[1]:
            errors[key] = ["The %s field is required when %s is %s." % (attr, cond[0].replace("_", " "), cond[1])]
            continue
        if not present:
            continue
        if value is None:
            data[key] = None
            continue
        kind = rule.get("type")
        if kind == "string":
            if not isinstance(value, str):
                errors[key] = ["The %s field must be a string." % attr]
                continue
            if rule.get("max") is not None and len(value) > rule["max"]:
                errors[key] = ["The %s field must not be greater than %d characters." % (attr, rule["max"])]
                continue
        elif kind == "integer":
            value = lv_int(value)
            if value is None:
                errors[key] = ["The %s field must be an integer." % attr]
                continue
            if rule.get("min") is not None and value < rule["min"]:
                errors[key] = ["The %s field must be at least %d." % (attr, rule["min"])]
                continue
            if rule.get("max") is not None and value > rule["max"]:
                errors[key] = ["The %s field must not be greater than %d." % (attr, rule["max"])]
                continue
        elif kind == "numeric":
            value = lv_num(value)
            if value is None:
                errors[key] = ["The %s field must be a number." % attr]
                continue
            if rule.get("gt") is not None and not value > rule["gt"]:
                errors[key] = ["The %s field must be greater than %d." % (attr, rule["gt"])]
                continue
            if rule.get("min") is not None and value < rule["min"]:
                errors[key] = ["The %s field must be at least %d." % (attr, rule["min"])]
                continue
            if rule.get("max") is not None and value > rule["max"]:
                errors[key] = ["The %s field must not be greater than %d." % (attr, rule["max"])]
                continue
        elif kind == "date":
            value = parse_date(value) if isinstance(value, str) else None
            if value is None:
                errors[key] = ["The %s field must be a valid date." % attr]
                continue
        elif kind == "in":
            if str(value) not in rule["in"]:
                errors[key] = ["The selected %s is invalid." % attr]
                continue
            value = str(value)
        data[key] = value
    if errors:
        lv_fail(errors)
    return data


def fin_header_rules(kind, partial):
    rules = [
        ("item_name", {"required": True, "type": "string", "max": 191}),
        ("category_id", {"required": True, "type": "integer"}),
        ("purchase_date", {"required": True, "type": "date"}),
        ("purchase_from", {"type": "string", "max": 191}),
        ("price", {"type": "numeric", "min": 0, "max": 99999999999999}),
        ("currency_id", {"required": True, "type": "integer"}),
        ("exchange_rate", {"type": "numeric", "gt": 0, "required_update": True}),
        ("client_id", {"required": True, "type": "integer"}),
        ("project_id", {"type": "integer"}),
    ]
    if FIN_KINDS[kind]["urgency"]:
        rules.append(("urgency", {"required": True, "type": "in", "in": ("normal", "urgent")}))
    rules += [
        ("payment_type", {"required": True, "type": "in", "in": ("cash", "transfer")}),
        ("description", {"type": "string"}),
        ("payee", {"required_if": ("payment_type", "transfer"), "type": "string", "max": 255}),
        ("bank_account", {"required_if": ("payment_type", "transfer"), "type": "string", "max": 30}),
        ("bank_name", {"required_if": ("payment_type", "transfer"), "type": "string", "max": 255}),
    ]
    return rules


FIN_DETAIL_RULES = [
    ("category_id", {"required": True, "type": "integer"}),
    ("remarks", {"required": True, "type": "string", "max": 255}),
    ("amount", {"required": True, "type": "numeric", "gt": 0, "max": 99999999999999}),
    ("estdate", {"required": True, "type": "date"}),
]


def fin_label(kind):
    return FIN_KINDS[kind]["label"]


def fin_authorize(kind, action):
    if "%s_%s" % (action, FIN_KINDS[kind]["perm"]) in DENIED:
        raise Fail(403, "Permission denied")


def fin_doc(co, kind, did):
    doc = co.fin_docs[kind].get(int(did))
    if doc is None:
        raise Fail(404, "%s not found" % fin_label(kind))
    return doc


def fin_rows_of(co, kind, doc):
    return sorted((r for r in co.fin_rows[kind].values() if r["header_id"] == doc["id"]), key=lambda r: r["id"])


def fin_row(co, kind, doc, user):
    for r in fin_rows_of(co, kind, doc):
        if r["state_id"] == doc["state_id"] and r["user_id"] == user:
            return r
    return None


def fin_acts_of(co, kind, row):
    return sorted((a for a in co.fin_acts[kind].values() if a["approval_id"] == row["id"]), key=lambda a: a["id"])


def fin_details_of(co, kind, doc):
    return sorted((d for d in co.fin_details[kind].values() if d["header_id"] == doc["id"]), key=lambda d: d["id"])


def fin_is_approver(co, kind, doc, user):
    return doc["status"] != "draft" and any(r["user_id"] == user for r in fin_rows_of(co, kind, doc))


def fin_show_check(c, kind, doc):
    if not fin_is_approver(c.co, kind, doc, c.me):
        fin_authorize(kind, "view")


def fin_state_name(approval_id, state_id):
    for st in FIN_FLOWS.get(approval_id, []):
        if st["state_id"] == state_id:
            return st["name"]
    return None


def fin_currency_json(code):
    cur = CURRENCIES[code]
    return {"id": cur["id"], "currency_name": cur["currency_name"], "currency_symbol": cur["currency_symbol"],
            "currency_code": cur["currency_code"]}


def fin_header_category_json(co, cid):
    cat = co.fin_header_categories.get(cid)
    if not cat:
        return None
    return {"id": cat["id"], "company_id": cat["company_id"], "category_name": cat["category_name"],
            "is_detail": cat["is_detail"], "added_by": None, "last_updated_by": None,
            "created_at": utc_iso(cat["created_at"]), "updated_at": utc_iso(cat["created_at"])}


def fin_detail_category_json(co, kind, cid):
    cat = co.fin_detail_categories[kind].get(cid)
    if not cat:
        return None
    return {"id": cat["id"], "company_id": cat["company_id"],
            "type": co.fin_detail_type.get(cat["id"]) if kind == "expense" else None,
            "category_name": cat["category_name"]}


def fin_detail_json(co, kind, d):
    return {"id": d["id"], "header_id": d["header_id"], "category_id": fin_detail_category_json(co, kind, d["category_id"]),
            "remarks": d["remarks"], "amount": php_str(d["amount"]), "estdate": ymd(d["estdate"]),
            "created_at": utc_iso(d["created_at"]), "updated_at": utc_iso(d["updated_at"])}


def fin_state_role(approval_id, state_id):
    for st in FIN_FLOWS.get(approval_id, []):
        if st["state_id"] == state_id:
            return st["role"]
    return None


def fin_row_json(r, approval_id):
    return {"id": r["id"], "header_id": r["header_id"], "state_id": r["state_id"],
            "state_name": fin_state_name(approval_id, r["state_id"]),
            "is_final": fin_state_role(approval_id, r["state_id"]) == "author" and r["state_id"] > 1,
            "user_id": r["user_id"], "status": r["status"], "remarks": r["remarks"], "approval_date": db_dt(r["approval_date"]),
            "user": user_brief(r["user_id"])}


def fin_act_json(a):
    return {"action_id": a["id"], "name": a["name"], "next_state": a["next_state"], "apv_status": a["apv_status"],
            "status": a["status"]}


def fin_json(co, kind, doc):
    spec = FIN_KINDS[kind]
    client = co.clients.get(doc["client_id"])
    project = co.projects.get(doc["project_id"]) if doc["project_id"] else None
    out = {
        "id": doc["id"], "code": doc["code"], "company_id": co.id, "item_name": doc["item_name"],
        "purchase_date": ymd(doc["purchase_date"]), "purchase_from": doc["purchase_from"],
        "price": float(doc["price"]), "currency_id": fin_currency_json(doc["currency"]),
        "default_currency_id": CURRENCIES[doc["default_currency"]]["id"], "exchange_rate": float(doc["exchange_rate"]),
        "client_id": doc["client_id"], "project_id": doc["project_id"],
    }
    if kind == "reimbursement":
        out["purchase_order_id"] = None
    out.update({
        "bill": doc.get("bill"), "bill_url": bill_url(BILL_FOLDERS[kind], doc.get("bill")),
        "user_id": doc["user_id"], "urgency": doc["urgency"], "payment_type": doc["payment_type"],
        "status": doc["status"], "state_id": doc["state_id"], "can_claim": doc["can_claim"],
        "category_id": fin_header_category_json(co, doc["category_id"]), spec["recurring"]: None,
        "created_by": doc["created_by"], "description": doc["description"], "added_by": doc["added_by"],
        "last_updated_by": doc["last_updated_by"], "approver_id": doc["approver_id"],
        "created_at": utc_iso(doc["created_at"]), "updated_at": utc_iso(doc["updated_at"]), "payee": doc["payee"],
        "bank_account": doc["bank_account"], "bank_name": doc["bank_name"], "is_detail": doc["is_detail"],
        "is_copied": doc["is_copied"],
    })
    if kind == "expense":
        out["is_settlement"] = 1 if any(st["expense_id"] == doc["id"] and not st["is_copied"]
                                        for st in co.settlements.values()) else 0
    out.update({"copy_reff": doc["copy_reff"], "approval_id": doc["approval_id"], "is_fin_exe": doc["is_fin_exe"],
                "fin_date": ymd(doc["fin_date"]), "fin_file": None})
    if kind != "pettycash":
        out.update({"acc_no": None, "acc_file": None})
        for key in FIN_TAX_KEYS:
            out[key] = 0 if key.startswith("is_tax") else None
    out["client"] = ({"id": client["id"], "company_name": client["company_name"], "contact_name": client.get("contact_name")}
                     if client else None)
    out["project"] = {"id": project["id"], "project_name": project["name"],
                      "project_short_code": project["short_code"]} if project else None
    out["user"] = user_brief(doc["user_id"])
    out[kind + "_detail"] = [fin_detail_json(co, kind, d) for d in fin_details_of(co, kind, doc)]
    out[kind + "_approval"] = [fin_row_json(r, doc["approval_id"]) for r in fin_rows_of(co, kind, doc)]
    return out


def fin_code(co, kind, urgency, is_detail, when):
    co.fin_seq[kind] += 1
    return "%s%s%s%02d%s%04d" % (FIN_KINDS[kind]["prefix"], "N" if urgency == "normal" else "U",
                                 "K" if is_detail else "N", co.id, when.astimezone(LOCAL_TZ).strftime("%y%m%d"),
                                 co.fin_seq[kind])


def fin_refs(co, data):
    refs = {}
    if "category_id" in data:
        refs["category"] = co.fin_header_categories.get(data["category_id"])
        if refs["category"] is None:
            raise Fail(422, "Invalid category for this company",
                       {"category_id": ["The selected category does not exist in this company."]})
    if "currency_id" in data:
        refs["currency"] = next((code for code in co.fin_currencies
                                 if CURRENCIES[code]["id"] == data["currency_id"]), None)
        if refs["currency"] is None:
            raise Fail(422, "Invalid currency for this company",
                       {"currency_id": ["The selected currency does not exist in this company."]})
    if "client_id" in data:
        refs["client"] = co.clients.get(data["client_id"])
        if refs["client"] is None:
            raise Fail(422, "Invalid client for this company",
                       {"client_id": ["The selected client does not exist in this company."]})
    if data.get("project_id"):
        refs["project"] = co.projects.get(data["project_id"])
        if refs["project"] is None:
            raise Fail(422, "Invalid project for this company",
                       {"project_id": ["The selected project does not exist in this company."]})
    return refs


def fin_new_doc(co, kind, user, data, refs, when):
    is_detail = 1 if refs["category"]["is_detail"] else 0
    urgency = (data.get("urgency") or "normal") if FIN_KINDS[kind]["urgency"] else "normal"
    currency = refs["currency"]
    did = STATE.ids.next(kind)
    doc = {
        "id": did, "code": fin_code(co, kind, urgency, is_detail, when), "company_id": co.id,
        "item_name": data["item_name"], "purchase_date": data["purchase_date"],
        "purchase_from": data.get("purchase_from"),
        "price": 0.0 if is_detail else round(float(data.get("price") or 0), 2), "currency": currency,
        "default_currency": co.default_currency,
        "exchange_rate": data.get("exchange_rate") or FIN_EXCHANGE.get(currency) or 1.0,
        "client_id": refs["client"]["id"], "project_id": refs["project"]["id"] if refs.get("project") else None,
        "user_id": user, "urgency": urgency, "payment_type": data["payment_type"], "status": "draft", "state_id": 1,
        "can_claim": 1, "category_id": refs["category"]["id"], "created_by": user,
        "description": data.get("description"), "added_by": user, "last_updated_by": user,
        "payee": data.get("payee"), "bank_account": data.get("bank_account"), "bank_name": data.get("bank_name"),
        "is_detail": is_detail, "approval_id": 0, "is_copied": 0, "copy_reff": None, "approver_id": None,
        "is_fin_exe": 0, "fin_date": None, "bill": None, "created_at": when, "updated_at": when,
    }
    co.fin_docs[kind][did] = doc
    return doc


def fin_add_detail(co, kind, doc, category_id, remarks, amount, estdate, when):
    did = STATE.ids.next("fin_%s_detail" % kind)
    co.fin_details[kind][did] = {"id": did, "header_id": doc["id"], "category_id": category_id, "remarks": remarks,
                                 "amount": round(float(amount), 2), "estdate": estdate, "created_at": when,
                                 "updated_at": when}
    return co.fin_details[kind][did]


def fin_purge(co, kind, doc):
    for r in fin_rows_of(co, kind, doc):
        for a in fin_acts_of(co, kind, r):
            del co.fin_acts[kind][a["id"]]
        del co.fin_rows[kind][r["id"]]


def fin_reset_approval(co, kind, doc):
    fin_purge(co, kind, doc)
    doc["approval_id"] = 0


def fin_sync(co, kind, doc, user):
    doc["price"] = round(sum(d["amount"] for d in fin_details_of(co, kind, doc)), 2)
    doc["last_updated_by"] = user
    doc["updated_at"] = now()
    fin_reset_approval(co, kind, doc)


def fin_amount(co, kind, doc):
    if doc["is_detail"]:
        details = fin_details_of(co, kind, doc)
        if not details:
            raise Fail(422, "At least one detail item is required",
                       {"details": ["Add at least one detail item before generating approval."]})
        amount = sum(d["amount"] for d in details)
    else:
        amount = float(doc["price"])
    if amount <= 0:
        raise Fail(422, "Total amount must be greater than 0", {"price": ["Current total is %s" % php_str(amount)]})
    return round(amount, 2)


def fin_resolve_approver(co, doc, state):
    if state["role"] == "author":
        return doc["added_by"]
    if state["role"] == "hod":
        uid = co.fin_hod.get(doc["added_by"])
        if not uid:
            raise Fail(422, "Your employee profile has no direct supervisor (Reporting To). Ask HR to set it before "
                            "submitting.",
                       {"approval": ["Unresolved approver rule 'hod' at state %d" % state["state_id"]]})
        return uid
    return co.fin_roles[state["role"]]


def fin_build_approval(co, kind, doc):
    amount = fin_amount(co, kind, doc)
    limit = FIN_LIMITS.get(kind)
    if limit is not None and amount > limit:
        raise Fail(422, "Total amount exceeds the %s approval limit of %s" % (
            fin_label(kind).lower(), "{:,}".format(limit).replace(",", ".")),
                   {"price": ["Current total is %s" % php_str(amount)]})
    urgent = 1 if FIN_KINDS[kind]["urgency"] and doc["urgency"] != "normal" else 0
    approval_id, _ = FIN_FLOW_SPECS[(kind, urgent, 1 if doc["is_detail"] else 0)]
    states = FIN_FLOWS[approval_id]
    users = [fin_resolve_approver(co, doc, st) for st in states]
    fin_purge(co, kind, doc)
    doc["approval_id"] = approval_id
    doc["price"] = amount
    for st, uid in zip(states, users):
        rid = STATE.ids.next("fin_%s_approval" % kind)
        co.fin_rows[kind][rid] = {"id": rid, "header_id": doc["id"], "state_id": st["state_id"], "user_id": uid,
                                  "status": None, "remarks": None, "approval_date": None}
        for name, next_state, status, apv_status in st["acts"]:
            aid = STATE.ids.next("fin_%s_act" % kind)
            co.fin_acts[kind][aid] = {"id": aid, "approval_id": rid, "name": name, "next_state": next_state,
                                      "status": status, "apv_status": apv_status}


def fin_submit_doc(co, kind, doc, user, remarks, when):
    fin_build_approval(co, kind, doc)
    row = next((r for r in fin_rows_of(co, kind, doc) if r["state_id"] == 1 and r["user_id"] == user), None)
    acts = fin_acts_of(co, kind, row) if row else []
    if not acts:
        raise Fail(422, "Approval workflow has no submit action for the document author")
    act = acts[0]
    row.update({"status": act["apv_status"], "remarks": remarks, "approval_date": when})
    doc["status"] = act["status"]
    doc["state_id"] = act["next_state"]
    doc["approver_id"] = next((r["user_id"] for r in fin_rows_of(co, kind, doc)
                               if r["state_id"] == act["next_state"]), None)
    doc["last_updated_by"] = user
    doc["updated_at"] = when


def fin_apply_act(doc, row, act, remarks, when):
    doc["state_id"] = act["next_state"]
    doc["status"] = act["status"]
    doc["updated_at"] = when
    row.update({"status": act["apv_status"], "remarks": remarks, "approval_date": when})


def fin_available_list(co, kind, doc, user):
    if doc["status"] == "draft":
        raise Fail(422, "Draft has no approval action yet, submit it first")
    row = fin_row(co, kind, doc, user)
    if row is None:
        raise Fail(404, "Approval process not found")
    if row["status"] is not None:
        raise Fail(422, "Approval already processed")
    return [fin_act_json(a) for a in fin_acts_of(co, kind, row)]


def fin_copy_doc(c, kind, doc):
    co = c.co
    fin_authorize(kind, "add")
    label = fin_label(kind).lower()
    if doc["added_by"] != c.me:
        raise Fail(404, "%s not found" % fin_label(kind))
    if doc["status"] != "rejected":
        raise Fail(422, "Only rejected %s can be copied" % label,
                   {"status": ["Current status is '%s', expected 'rejected'" % doc["status"]]})
    if doc["is_copied"]:
        raise Fail(422, "This %s has already been copied" % label)
    ts = now()
    did = STATE.ids.next(kind)
    new = {k: doc[k] for k in FIN_COPYABLE}
    new.update({"id": did, "code": fin_code(co, kind, doc["urgency"], doc["is_detail"], ts), "company_id": co.id,
                "status": "draft", "state_id": 1, "created_by": c.me, "added_by": c.me, "last_updated_by": c.me,
                "copy_reff": doc["id"], "approval_id": 0, "is_copied": 0, "approver_id": None, "is_fin_exe": 0,
                "fin_date": None, "created_at": ts, "updated_at": ts})
    co.fin_docs[kind][did] = new
    for d in fin_details_of(co, kind, doc):
        fin_add_detail(co, kind, new, d["category_id"], d["remarks"], d["amount"], d["estdate"], ts)
    doc["is_copied"] = 1
    return new


def fin_process(c, kind, did, action_id, remarks):
    co = c.co
    doc = fin_doc(co, kind, did)
    if doc["status"] == "draft":
        raise Fail(422, "Draft cannot be processed through approval action, use the submit endpoint")
    row = fin_row(co, kind, doc, c.me)
    act = next((a for a in fin_acts_of(co, kind, row) if a["id"] == action_id), None) if row else None
    if act is not None and act["name"].lower() == "copy document":
        return True, fin_copy_doc(c, kind, doc)
    if row is None:
        raise Fail(404, "Approval process for %s not found" % kind)
    if row["status"] is not None:
        raise Fail(422, "Approval already processed")
    if act is None:
        raise Fail(422, "Invalid approval action")
    fin_apply_act(doc, row, act, remarks, now())
    return False, doc


def fin_writable(c, kind, did, action, verb):
    fin_authorize(kind, action)
    doc = fin_doc(c.co, kind, did)
    if doc["added_by"] != c.me:
        raise Fail(404, "%s not found" % fin_label(kind))
    if doc["status"] != "draft":
        raise Fail(422, "Only draft %s can be %s" % (fin_label(kind).lower(), verb),
                   {"status": ["Current status is '%s'" % doc["status"]]})
    return doc


def fin_next_after_save(co, kind, doc):
    return "create_detail" if doc["is_detail"] and not fin_details_of(co, kind, doc) else "generate_approval"


def fin_query_filters(c, enums, ints=None):
    errors = {}
    for key, allowed in enums.items():
        value = c.q(key)
        if value is not None and value not in allowed:
            errors[key] = ["The selected %s is invalid." % key.replace("_", " ")]
    for key, (lo, hi) in (ints or {}).items():
        value = c.q(key)
        if value is None:
            continue
        number = lv_int(value)
        attr = key.replace("_", " ")
        if number is None:
            errors[key] = ["The %s field must be an integer." % attr]
        elif number < lo:
            errors[key] = ["The %s field must be at least %d." % (attr, lo)]
        elif number > hi:
            errors[key] = ["The %s field must not be greater than %d." % (attr, hi)]
    search = c.q("search")
    if search is not None and len(search) > 100:
        errors["search"] = ["The search field must not be greater than 100 characters."]
    if errors:
        lv_fail(errors)


def fin_index(kind, c):
    co = c.co
    fin_query_filters(c, {"scope": ("mine", "to_approve"), "status": FIN_STATUSES,
                          "sort": ("code", "created_at", "purchase_date", "price", "status"),
                          "order": ("asc", "desc")}, {"per_page": (1, 100)})
    errors = {}
    frm, to = c.q("from"), c.q("to")
    frm_d, to_d = parse_date(frm) if frm else None, parse_date(to) if to else None
    if frm and frm_d is None:
        errors["from"] = ["The from field must be a valid date."]
    if to and to_d is None:
        errors["to"] = ["The to field must be a valid date."]
    elif frm_d and to_d and to_d < frm_d:
        errors["to"] = ["The to field must be a date after or equal to from."]
    if errors:
        lv_fail(errors)
    fin_authorize(kind, "view")
    items = list(co.fin_docs[kind].values())
    scope = c.q("scope")
    if scope == "mine":
        items = [d for d in items if d["added_by"] == c.me]
    elif scope == "to_approve":
        items = [d for d in items if d["status"] == "on progress"
                 and (fin_row(co, kind, d, c.me) or {"status": 1})["status"] is None]
    status = c.q("status")
    if status:
        items = [d for d in items if d["status"] == status]
    if frm_d:
        items = [d for d in items if d["created_at"].astimezone(LOCAL_TZ).date() >= frm_d]
    if to_d:
        items = [d for d in items if d["created_at"].astimezone(LOCAL_TZ).date() <= to_d]
    search = c.q("search")
    if search:
        q = search.lower()
        items = [d for d in items if q in d["code"].lower() or q in d["item_name"].lower()]
    keyfns = {"created_at": lambda d: dt_key(d["created_at"]), "code": lambda d: d["code"],
              "purchase_date": lambda d: date_key(d["purchase_date"]), "price": lambda d: float(d["price"]),
              "status": lambda d: d["status"]}
    items.sort(key=lambda d: d["id"], reverse=True)
    items.sort(key=keyfns[c.q("sort") or "created_at"], reverse=(c.q("order") or "desc") == "desc")
    per_page = to_int(c.q("per_page")) or 15
    return envelope_page(c, "%s retrieved successfully" % FIN_KINDS[kind]["plural"],
                         [fin_json(co, kind, d) for d in items], per_page)


def fin_form_options(kind, c):
    co = c.co
    fin_authorize(kind, "add")
    projects = sorted(co.projects.values(), key=lambda p: p["name"])
    return envelope("Form options retrieved successfully", {
        "categories": [{"id": cat["id"], "category_name": cat["category_name"], "is_detail": cat["is_detail"]}
                       for cat in sorted(co.fin_header_categories.values(), key=lambda x: x["id"])],
        "currencies": [{"id": CURRENCIES[code]["id"], "currency_name": CURRENCIES[code]["currency_name"],
                        "currency_code": code, "currency_symbol": CURRENCIES[code]["currency_symbol"],
                        "exchange_rate": FIN_EXCHANGE.get(code, 1.0)}
                       for code in sorted(co.fin_currencies, key=lambda x: CURRENCIES[x]["id"])],
        "default_currency_id": CURRENCIES[co.default_currency]["id"],
        "clients": [{"id": x["id"], "company_name": x["company_name"], "contact_name": x.get("contact_name"),
                     "contact_email": x.get("contact_email")}
                    for x in sorted(co.clients.values(),
                                    key=lambda x: (not x["company_name"], x["company_name"] or "", x.get("contact_name") or ""))],
        "projects": [{"id": p["id"], "project_name": p["name"], "project_short_code": p["short_code"]}
                     for p in projects],
        "payment_types": ["cash", "transfer"],
        "urgencies": ["normal", "urgent"] if FIN_KINDS[kind]["urgency"] else [],
    })


def fin_categories(kind, c):
    co = c.co
    label = {"expense": "Expense", "reimbursement": "Reimbursement", "pettycash": "Petty cash"}[kind]
    return envelope_list("%s categories retrieved successfully" % label,
                         [fin_header_category_json(co, cid) for cid in sorted(co.fin_header_categories)])


def fin_category_details(kind, c):
    co = c.co
    items = sorted(co.fin_detail_categories[kind].values(), key=lambda x: x["id"])
    if kind == "expense":
        fin_query_filters(c, {"type": ("K", "NK")})
        kind_type = c.q("type")
        if kind_type:
            items = [x for x in items if co.fin_detail_type.get(x["id"]) == kind_type]
    label = {"expense": "Expense", "reimbursement": "Reimbursement", "pettycash": "Petty cash"}[kind]
    return envelope_list("%s detail categories retrieved successfully" % label,
                         [fin_detail_category_json(co, kind, x["id"]) for x in items])


def fin_store(kind, c):
    co = c.co
    data = lv_validate(c.body, fin_header_rules(kind, False))
    fin_authorize(kind, "add")
    refs = fin_refs(co, data)
    if not refs["category"]["is_detail"] and not data.get("price"):
        raise Fail(422, "Price is required for a category without detail items",
                   {"price": ["The price field is required when the category has no detail items."]})
    bill = bill_store(c, BILL_FOLDERS[kind])
    doc = fin_new_doc(co, kind, c.me, data, refs, now())
    doc["bill"] = bill
    return envelope_next("%s created successfully" % fin_label(kind), fin_json(co, kind, doc),
                         "create_detail" if doc["is_detail"] else "generate_approval", 201)


def fin_show(kind, c, did):
    co = c.co
    doc = fin_doc(co, kind, did)
    fin_show_check(c, kind, doc)
    return envelope("%s retrieved successfully" % fin_label(kind), fin_json(co, kind, doc))


def fin_update(kind, c, did):
    co = c.co
    data = lv_validate(c.body, fin_header_rules(kind, True), True)
    doc = fin_writable(c, kind, did, "edit", "updated")
    refs = fin_refs(co, data)
    new = dict(doc)
    for key in FIN_EDITABLE:
        if key in data:
            new[key] = data[key]
    if "category" in refs:
        is_detail = 1 if refs["category"]["is_detail"] else 0
        if doc["is_detail"] == 1 and is_detail == 0 and fin_details_of(co, kind, doc):
            raise Fail(422, "Remove all detail items before switching to a category without detail items",
                       {"category_id": ["The selected category does not support detail items."]})
        new["category_id"] = refs["category"]["id"]
        new["is_detail"] = is_detail
    if "currency" in refs:
        new["currency"] = refs["currency"]
    if "client" in refs:
        new["client_id"] = refs["client"]["id"]
    if "project_id" in data:
        new["project_id"] = refs["project"]["id"] if refs.get("project") else None
    new["urgency"] = (data.get("urgency") or doc["urgency"] or "normal") if FIN_KINDS[kind]["urgency"] else "normal"
    if new["is_detail"] == 1:
        new["price"] = round(sum(d["amount"] for d in fin_details_of(co, kind, doc)), 2)
    elif "price" in data:
        new["price"] = round(float(data["price"] or 0), 2)
    if new["is_detail"] == 0 and float(new["price"]) <= 0:
        raise Fail(422, "Price is required for a category without detail items",
                   {"price": ["The price must be greater than 0."]})
    if new["payment_type"] == "transfer" and not all(new.get(k) for k in ("payee", "bank_account", "bank_name")):
        raise Fail(422, "Payee and bank details are required for transfer payment",
                   {"payment_type": ["The payee, bank_account and bank_name fields are required for transfer "
                                     "payment."]})
    stale = any(float(new[k]) != float(doc[k]) if k == "price" else new[k] != doc[k]
                for k in ("price", "category_id", "is_detail", "urgency"))
    new["last_updated_by"] = c.me
    new["updated_at"] = now()
    doc.update(new)
    if stale:
        fin_reset_approval(co, kind, doc)
    return envelope_next("%s updated successfully" % fin_label(kind), fin_json(co, kind, doc),
                         fin_next_after_save(co, kind, doc))


def fin_destroy(kind, c, did):
    co = c.co
    doc = fin_writable(c, kind, did, "delete", "deleted")
    fin_purge(co, kind, doc)
    for d in fin_details_of(co, kind, doc):
        del co.fin_details[kind][d["id"]]
    del co.fin_docs[kind][doc["id"]]
    bill_release(BILL_FOLDERS[kind], doc.get("bill"))
    return no_content()


def fin_upload_bill(kind, c, did):
    bill_require(c)
    doc = fin_writable(c, kind, did, "edit", "updated")
    old = doc.get("bill")
    doc["bill"] = bill_store(c, BILL_FOLDERS[kind])
    doc["last_updated_by"] = c.me
    doc["updated_at"] = now()
    bill_release(BILL_FOLDERS[kind], old)
    return envelope("Bill uploaded successfully", fin_json(c.co, kind, doc))


def fin_delete_bill(kind, c, did):
    doc = fin_writable(c, kind, did, "edit", "updated")
    old = doc.get("bill")
    if old is not None:
        doc["bill"] = None
        doc["last_updated_by"] = c.me
        doc["updated_at"] = now()
        bill_release(BILL_FOLDERS[kind], old)
    return no_content()


def fin_generate(kind, c, did):
    co = c.co
    doc = fin_writable(c, kind, did, "add", "submitted")
    fin_build_approval(co, kind, doc)
    return envelope_next("Approval generated successfully", fin_json(co, kind, doc), "submit_%s" % kind)


def fin_submit(kind, c, did):
    co = c.co
    data = lv_validate(c.body, [("remarks", {"type": "string", "max": 1000})])
    doc = fin_writable(c, kind, did, "add", "submitted")
    fin_submit_doc(co, kind, doc, c.me, data.get("remarks"), now())
    return envelope_next("%s successfully submitted" % fin_label(kind), fin_json(co, kind, doc), "awaiting_approval")


def fin_available(kind, c, did):
    co = c.co
    doc = fin_doc(co, kind, did)
    return envelope_list("Available actions retrieved successfully", fin_available_list(co, kind, doc, c.me))


def fin_approval_action(kind, c, did):
    co = c.co
    data = lv_validate(c.body, [("action_id", {"required": True, "type": "integer"}),
                                ("remarks", {"type": "string", "max": 1000})])
    copied, doc = fin_process(c, kind, did, data["action_id"], data.get("remarks"))
    if copied:
        return envelope_next("%s copied successfully" % fin_label(kind), fin_json(co, kind, doc),
                             fin_next_after_save(co, kind, doc), 201)
    return envelope("Approval action processed successfully", fin_json(co, kind, doc))


def fin_copy(kind, c, did):
    co = c.co
    fin_authorize(kind, "add")
    doc = fin_copy_doc(c, kind, fin_doc(co, kind, did))
    return envelope_next("%s copied successfully" % fin_label(kind), fin_json(co, kind, doc),
                         fin_next_after_save(co, kind, doc), 201)


def fin_find_detail(co, kind, detail_id):
    d = co.fin_details[kind].get(int(detail_id))
    if d is None:
        raise Fail(404, "%s detail not found" % fin_label(kind))
    return d


def fin_ensure_detail_category(co, kind, category_id):
    if category_id not in co.fin_detail_categories[kind]:
        raise Fail(422, "Invalid detail category for this company",
                   {"category_id": ["The selected detail category does not exist in this company."]})


def fin_details_index(kind, c, did):
    co = c.co
    doc = fin_doc(co, kind, did)
    fin_show_check(c, kind, doc)
    return envelope_list("%s details retrieved successfully" % fin_label(kind),
                         [fin_detail_json(co, kind, d) for d in fin_details_of(co, kind, doc)])


def fin_detail_store(kind, c, did):
    co = c.co
    data = lv_validate(c.body, FIN_DETAIL_RULES)
    doc = fin_writable(c, kind, did, "add", "updated")
    if not doc["is_detail"]:
        raise Fail(422, "This %s does not support detail items" % fin_label(kind).lower(),
                   {"category_id": ["The header category has no detail items, set the price on the header instead."]})
    fin_ensure_detail_category(co, kind, data["category_id"])
    d = fin_add_detail(co, kind, doc, data["category_id"], data["remarks"], data["amount"], data["estdate"], now())
    fin_sync(co, kind, doc, c.me)
    return envelope_next("%s detail created successfully" % fin_label(kind), fin_detail_json(co, kind, d),
                         "generate_approval", 201)


def fin_detail_show(kind, c, detail_id):
    co = c.co
    d = fin_find_detail(co, kind, detail_id)
    fin_show_check(c, kind, fin_doc(co, kind, d["header_id"]))
    return envelope("%s detail retrieved successfully" % fin_label(kind), fin_detail_json(co, kind, d))


def fin_detail_update(kind, c, detail_id):
    co = c.co
    data = lv_validate(c.body, FIN_DETAIL_RULES, True)
    if not data:
        raise Fail(400, "No data provided for update")
    d = fin_find_detail(co, kind, detail_id)
    doc = fin_writable(c, kind, d["header_id"], "add", "updated")
    if "category_id" in data:
        fin_ensure_detail_category(co, kind, data["category_id"])
    if "amount" in data:
        data["amount"] = round(float(data["amount"]), 2)
    d.update(data)
    d["updated_at"] = now()
    fin_sync(co, kind, doc, c.me)
    return envelope_next("%s detail updated successfully" % fin_label(kind), fin_detail_json(co, kind, d),
                         "generate_approval")


def fin_detail_destroy(kind, c, detail_id):
    co = c.co
    d = fin_find_detail(co, kind, detail_id)
    doc = fin_writable(c, kind, d["header_id"], "add", "updated")
    del co.fin_details[kind][d["id"]]
    fin_sync(co, kind, doc, c.me)
    return no_content()


for _kind, _spec in FIN_KINDS.items():
    _base = r"/api/" + _spec["path"]
    route("GET", _base, staging_only=True)(lambda c, k=_kind: fin_index(k, c))
    route("POST", _base, staging_only=True)(lambda c, k=_kind: fin_store(k, c))
    route("GET", _base + r"/form-options", staging_only=True)(lambda c, k=_kind: fin_form_options(k, c))
    route("GET", _base + r"/categories", staging_only=True)(lambda c, k=_kind: fin_categories(k, c))
    if _kind != "expense":
        route("GET", _base + r"/category-details", staging_only=True)(
            lambda c, k=_kind: fin_category_details(k, c))
        route("GET", _base + r"/(\d+)", staging_only=True)(lambda c, i, k=_kind: fin_show(k, c, i))
    route("PUT", _base + r"/(\d+)", staging_only=True)(lambda c, i, k=_kind: fin_update(k, c, i))
    route("DELETE", _base + r"/(\d+)", staging_only=True)(lambda c, i, k=_kind: fin_destroy(k, c, i))
    route("POST", _base + r"/(\d+)/generate-approval", staging_only=True)(lambda c, i, k=_kind: fin_generate(k, c, i))
    route("POST", _base + r"/(\d+)/submit", staging_only=True)(lambda c, i, k=_kind: fin_submit(k, c, i))
    route("GET", _base + r"/(\d+)/available-action", staging_only=True)(lambda c, i, k=_kind: fin_available(k, c, i))
    route("POST", _base + r"/(\d+)/approval-action", staging_only=True)(
        lambda c, i, k=_kind: fin_approval_action(k, c, i))
    route("POST", _base + r"/(\d+)/copy", staging_only=True)(lambda c, i, k=_kind: fin_copy(k, c, i))
    route("POST", _base + r"/(\d+)/bill", staging_only=True)(lambda c, i, k=_kind: fin_upload_bill(k, c, i))
    route("DELETE", _base + r"/(\d+)/bill", staging_only=True)(lambda c, i, k=_kind: fin_delete_bill(k, c, i))
    route("GET", _base + r"/(\d+)/details", staging_only=True)(lambda c, i, k=_kind: fin_details_index(k, c, i))
    route("POST", _base + r"/(\d+)/details", staging_only=True)(lambda c, i, k=_kind: fin_detail_store(k, c, i))
    route("GET", _base + r"/details/(\d+)", staging_only=True)(lambda c, i, k=_kind: fin_detail_show(k, c, i))
    route("PUT", _base + r"/details/(\d+)", staging_only=True)(lambda c, i, k=_kind: fin_detail_update(k, c, i))
    route("DELETE", _base + r"/details/(\d+)", staging_only=True)(lambda c, i, k=_kind: fin_detail_destroy(k, c, i))


@route("GET", r"/api/settlements/category-details", staging_only=True)
def settlement_category_details(c):
    co = c.co
    fin_query_filters(c, {"type": ("K", "NK")})
    raw = c.q("settlement_id")
    if raw is not None and lv_int(raw) is None:
        lv_fail({"settlement_id": ["The settlement id field must be an integer."]})
    kind_type = c.q("type")
    if raw is not None:
        st = co.settlements.get(lv_int(raw))
        e = co.expenses.get(st["expense_id"]) if st else None
        if e is None:
            raise Fail(404, "Settlement not found")
        kind_type = "K" if e.get("is_detail") else "NK"
    items = sorted(co.expense_detail_categories.values(), key=lambda x: x["id"])
    if kind_type:
        items = [x for x in items if co.fin_detail_type.get(x["id"]) == kind_type]
    return envelope_list("Settlement detail categories retrieved successfully",
                         [fin_detail_category_json(co, "expense", x["id"]) for x in items])


def inbox_encode(code, document_id):
    return document_id * 10 + code


def inbox_decode(key):
    key = int(key)
    code = key % 10
    if key <= 0 or code not in INBOX_MODULES:
        raise Fail(404, "Approval not found")
    return code, key // 10


def inbox_item(code, document_id, title, description, requester, requested_at, doc_code, amount, currency, urgency,
               doc_status, state_id, state_name, decision, decided_at, remarks):
    module, label = INBOX_MODULES[code]
    u = find_user(requester)
    cur = CURRENCIES.get(currency) if currency else None
    data = {
        "document_id": document_id, "code": doc_code, "amount": float(amount),
        "currency": {"id": cur["id"], "code": cur["currency_code"], "symbol": cur["currency_symbol"]} if cur else None,
        "urgency": urgency, "document_status": doc_status, "state_id": int(state_id or 0), "state_name": state_name,
        "decided_at": db_dt(decided_at), "remarks": remarks,
    }
    item = {
        "id": inbox_encode(code, document_id), "module": module, "module_label": label, "title": title,
        "description": re.sub(r"<[^>]+>", "", description).strip() if description is not None else None,
        "status": {"approve": "approved", "decline": "rejected"}.get(decision, "pending"),
        "requested_by": {"id": u["id"], "name": u["name"], "avatar": avatar_url(u)} if u else None,
        "requested_at": db_dt(requested_at),
    }
    item.update(data)
    item["data"] = dict(data)
    item["_sort"] = (dt_key(decided_at if decision else requested_at), document_id)
    return item


def inbox_settlement_pending(st, me):
    return st["status"] in ("active", "on progress") and st.get("approver") == me


def inbox_settlement_item(co, st, decided):
    e = co.expenses.get(st["expense_id"]) or {}
    decision = None
    if decided:
        decision = "approve" if st["status"] in ("approved", "paid", "done") else "decline"
    return inbox_item(2, st["id"], e.get("item_name"), e.get("description"), st["user_id"], st["created_at"],
                      st["code"], st["price"], e.get("currency") or "IDR", e.get("urgency"), st["status"],
                      st["state_id"], None, decision, st.get("acted_at") if decided else None,
                      st.get("act_remarks") if decided else None)


def inbox_fin_item(co, code, kind, doc, row):
    return inbox_item(code, doc["id"], doc["item_name"], doc["description"], doc["user_id"], doc["created_at"],
                      doc["code"], doc["price"], doc["currency"], doc["urgency"], doc["status"], doc["state_id"],
                      fin_state_name(doc["approval_id"], doc["state_id"]), row["status"] if row else None,
                      row["approval_date"] if row else None, row["remarks"] if row else None)


def inbox_pending_for(co, code, target, me):
    module = INBOX_MODULES[code][0]
    if module == "settlement":
        return inbox_settlement_pending(target, me)
    if target["status"] != "on progress":
        return False
    row = fin_row(co, module, target, me)
    return row is not None and row["status"] is None


def inbox_history_row(co, kind, doc, me):
    mine = [r for r in fin_rows_of(co, kind, doc) if r["user_id"] == me and r["state_id"] > 1
            and r["status"] in ("approve", "decline")]
    return mine[-1] if mine else None


def inbox_collect(co, me):
    pending, history = [], []
    for code, (module, _) in INBOX_MODULES.items():
        if module == "settlement":
            for st in co.settlements.values():
                if st["status"] == "draft":
                    continue
                if inbox_settlement_pending(st, me):
                    pending.append(inbox_settlement_item(co, st, False))
                if st.get("acted_by") == me:
                    history.append(inbox_settlement_item(co, st, True))
            continue
        for doc in co.fin_docs[module].values():
            if doc["status"] == "draft":
                continue
            if doc["status"] == "on progress" and float(doc["price"]) > 0 and inbox_pending_for(co, code, doc, me):
                pending.append(inbox_fin_item(co, code, module, doc, None))
            row = inbox_history_row(co, module, doc, me)
            if row:
                history.append(inbox_fin_item(co, code, module, doc, row))
    pending.sort(key=lambda x: x["_sort"], reverse=True)
    history.sort(key=lambda x: x["_sort"], reverse=True)
    return pending, history


def inbox_public(items):
    return [{k: v for k, v in item.items() if k != "_sort"} for item in items]


def inbox_summary(co, me):
    pending, _ = inbox_collect(co, me)
    modules = {"expense": 0, "settlement": 0, "reimbursement": 0, "pettycash": 0}
    for item in pending:
        modules[item["module"]] += 1
    return {"total": sum(modules.values()), "modules": modules}


def inbox_index(c):
    co = c.co
    fin_query_filters(c, {"status": ("pending", "history"),
                          "module": ("expense", "settlement", "reimbursement", "pettycash")},
                      {"history_limit": (1, 200), "per_page": (1, 100)})
    pending, history = inbox_collect(co, c.me)
    module, search = c.q("module"), c.q("search")

    def keep(item):
        if module and item["module"] != module:
            return False
        if search:
            q = search.lower()
            return q in (item["code"] or "").lower() or q in (item["title"] or "").lower()
        return True

    pending = [x for x in pending if keep(x)]
    history = [x for x in history if keep(x)]
    status = c.q("status")
    if status:
        return envelope_page(c, "Approvals retrieved successfully",
                             inbox_public(pending if status == "pending" else history),
                             to_int(c.q("per_page")) or 15)
    limit = to_int(c.q("history_limit")) or 30
    return envelope_list("Approvals retrieved successfully", inbox_public(pending + history[:limit]))


def inbox_target(c, code, document_id):
    co = c.co
    module = INBOX_MODULES[code][0]
    if module == "settlement":
        st = co.settlements.get(document_id)
        if not st or st["status"] == "draft" or c.me not in (st.get("approver"), st.get("acted_by")):
            raise Fail(404, "Approval not found")
        return st
    doc = co.fin_docs[module].get(document_id)
    if not doc or doc["status"] == "draft" or not any(r["user_id"] == c.me for r in fin_rows_of(co, module, doc)):
        raise Fail(404, "Approval not found")
    return doc


def inbox_settlement_actions(st, me):
    if not st.get("approval_generated"):
        raise Fail(404, "No Approval process found for this settlement")
    if st["status"] not in ("active", "on progress"):
        raise Fail(422, "Approval already processed")
    if st.get("approver") != me:
        return []
    return [{"action_id": 1, "name": "Approve", "next_state": 2, "apv_status": "approved", "status": "active"},
            {"action_id": 2, "name": "Reject", "next_state": 0, "apv_status": "rejected", "status": "active"}]


def inbox_settlement_act(c, st, action_id, remarks):
    if st["status"] not in ("active", "on progress") or st.get("approver") != c.me:
        raise Fail(422, "Approval already processed")
    if action_id not in (1, 2):
        raise Fail(422, "Invalid approval action")
    st["status"] = "approved" if action_id == 1 else "rejected"
    st["updated_at"] = now()
    st["acted_by"] = c.me
    st["acted_at"] = st["updated_at"]
    st["act_remarks"] = remarks


def inbox_act(c, key, action_id, remarks):
    code, document_id = inbox_decode(key)
    module = INBOX_MODULES[code][0]
    target = inbox_target(c, code, document_id)
    if module == "settlement":
        inbox_settlement_act(c, target, action_id, remarks)
        copied, doc = False, target
    else:
        copied, doc = fin_process(c, module, document_id, action_id, remarks)
    return envelope("Approval processed successfully", {
        "id": inbox_encode(code, doc["id"]), "module": module, "document_id": doc["id"], "copied": copied,
        "document_status": doc["status"], "state_id": int(doc["state_id"] or 0),
    })


def inbox_decide(c, key, decision):
    if decision == "approve":
        data = lv_validate(c.body, [("remarks", {"type": "string", "max": 1000})])
        remarks = data.get("remarks")
    else:
        data = lv_validate(c.body, [("reason", {"type": "string", "max": 1000}),
                                    ("remarks", {"type": "string", "max": 1000})])
        remarks = data.get("reason") or data.get("remarks")
    code, document_id = inbox_decode(key)
    module = INBOX_MODULES[code][0]
    target = inbox_target(c, code, document_id)
    if module == "settlement":
        actions = inbox_settlement_actions(target, c.me)
        wanted = "approved" if decision == "approve" else "rejected"
    else:
        actions = fin_available_list(c.co, module, target, c.me)
        wanted = "approve" if decision == "approve" else "decline"
    candidates = [a for a in actions if a["apv_status"] == wanted]
    if not candidates:
        raise Fail(422, "No %s action is available to you for this document" % decision)
    if len(candidates) > 1:
        raise Fail(422, "Several actions match, choose one through the action endpoint",
                   {"action_id": ["%d: %s" % (a["action_id"], a["name"]) for a in candidates]})
    return inbox_act(c, key, candidates[0]["action_id"], remarks)


@route("GET", r"/api/approvals/summary", staging_only=True)
def approvals_inbox_summary(c):
    return envelope("Approval summary retrieved successfully", inbox_summary(c.co, c.me))


@route("GET", r"/api/approvals/(\d+)", staging_only=True)
def approvals_inbox_show(c, key):
    co = c.co
    code, document_id = inbox_decode(key)
    module = INBOX_MODULES[code][0]
    target = inbox_target(c, code, document_id)
    pending = inbox_pending_for(co, code, target, c.me)
    if module == "settlement":
        item = inbox_settlement_item(co, target, not pending) if pending or target.get("acted_by") == c.me else None
        actions = inbox_settlement_actions(target, c.me) if pending else []
        timeline = []
        details = [settlement_detail_json(d) for d in co.settlement_details.values() if d["header_id"] == target["id"]]
        document = dict(settlement_json(co, target), settlement_detail={"count": len(details), "data": details})
    else:
        row = None if pending else inbox_history_row(co, module, target, c.me)
        item = inbox_fin_item(co, code, module, target, row) if pending or row else None
        actions = fin_available_list(co, module, target, c.me) if pending else []
        timeline = [{"state_id": r["state_id"], "state_name": fin_state_name(target["approval_id"], r["state_id"]),
                     "approver": {"id": r["user_id"], "name": (find_user(r["user_id"]) or {}).get("name")},
                     "status": r["status"], "remarks": r["remarks"], "approval_date": db_dt(r["approval_date"]),
                     "is_current": r["state_id"] == target["state_id"] and target["status"] == "on progress"}
                    for r in sorted(fin_rows_of(co, module, target), key=lambda r: (r["state_id"], r["id"]))]
        document = fin_json(co, module, target)
    return envelope("Approval retrieved successfully", {
        "item": inbox_public([item])[0] if item else None, "actions": actions, "timeline": timeline,
        "document": document,
    })


@route("POST", r"/api/approvals/(\d+)/action", staging_only=True)
def approvals_inbox_action(c, key):
    data = lv_validate(c.body, [("action_id", {"required": True, "type": "integer"}),
                                ("remarks", {"type": "string", "max": 1000})])
    return inbox_act(c, key, data["action_id"], data.get("remarks"))


def seed_finance(co, roles, hod, approvers, currencies, clients, projects, headers):
    co.fin_hod = dict(hod)
    co.fin_roles = dict(approvers)
    co.fin_currencies = list(currencies)
    co.default_currency = currencies[0]
    for name in clients:
        cid = STATE.ids.next("client")
        initials = "".join(w[0] for w in name.replace("PT ", "").replace("CV ", "").split() if w[:1].isalpha()).upper()
        co.clients[cid] = {"id": cid, "company_name": name, "contact_name": initials, "contact_email": None}
    client_ids = list(co.clients)
    for contact, email in (("Selly Handayani", "selly.handayani@contoh.co.id"), ("Yayat Supriatman", "yayat.s@contoh.co.id")):
        cid = STATE.ids.next("client")
        co.clients[cid] = {"id": cid, "company_name": None, "contact_name": contact, "contact_email": email}
    project_ids = [pid for code in projects for pid, p in co.projects.items() if p["short_code"] == code]
    project_ids = project_ids or list(co.projects)
    header_ids = {}
    for name, is_detail in headers:
        hid = STATE.ids.next("expense_category")
        co.fin_header_categories[hid] = {"id": hid, "company_id": co.id, "category_name": name,
                                         "is_detail": is_detail, "created_at": at(-200, 9, 0)}
        header_ids[name] = hid
    hk = {"K": header_ids["Kekaryawanan"], "NK": header_ids["Non-Kekaryawanan"]}
    hk["OP"] = header_ids.get("Operasional Proyek", hk["K"])

    co.legacy_detail_ids = set(co.expense_detail_categories)
    for cid in co.legacy_detail_ids:
        co.fin_detail_type[cid] = "K"
    existing = {x["category_name"] for x in co.expense_detail_categories.values()}
    for kind_type, names in (("K", FIN_EXPENSE_K), ("NK", FIN_EXPENSE_NK)):
        for name in names:
            if kind_type == "K" and name in existing:
                continue
            cid = STATE.ids.next("expense_detail_category")
            co.expense_detail_categories[cid] = {"id": cid, "company_id": co.id, "type": kind_type,
                                                 "category_name": name}
            co.fin_detail_type[cid] = kind_type
    for kind, names in (("reimbursement", FIN_REIMBURSE_CATS), ("pettycash", FIN_PETTY_CATS)):
        for name in names:
            cid = STATE.ids.next("fin_%s_category_detail" % kind)
            co.fin_detail_categories[kind][cid] = {"id": cid, "company_id": co.id, "category_name": name}

    def detail_category(kind, name):
        wanted = "K" if kind == "expense" else None
        for cat in sorted(co.fin_detail_categories[kind].values(), key=lambda x: x["id"]):
            if cat["category_name"] == name and (wanted is None or co.fin_detail_type.get(cat["id"]) == wanted):
                return cat["id"]
        return min(co.fin_detail_categories[kind])

    def bank(uid):
        return {"payee": co.users[uid]["name"], "bank_name": "BCA" if uid % 2 else "Mandiri",
                "bank_account": "%010d" % (uid * 7310119 % 10 ** 10)}

    def run_outcome(kind, doc, author, outcome, submit_remarks, remarks, start):
        t = start + timedelta(minutes=10)
        fin_submit_doc(co, kind, doc, author, submit_remarks, t)
        if outcome == "active":
            doc["status"] = "active"
            return t
        approve_n = None
        decline = None
        if isinstance(outcome, tuple) and outcome[0] == "progress":
            approve_n = outcome[1]
        elif isinstance(outcome, tuple) and outcome[0] == "rejected":
            approve_n, decline = outcome[1], outcome[2]
        done = 0
        while doc["status"] == "on progress" and (approve_n is None or done < approve_n):
            t += timedelta(hours=2)
            row = next(r for r in fin_rows_of(co, kind, doc) if r["state_id"] == doc["state_id"])
            act = next(a for a in fin_acts_of(co, kind, row) if a["apv_status"] == "approve")
            fin_apply_act(doc, row, act, remarks if done == 0 else None, t)
            done += 1
        if decline:
            t += timedelta(hours=2)
            row = next(r for r in fin_rows_of(co, kind, doc) if r["state_id"] == doc["state_id"])
            act = next(a for a in fin_acts_of(co, kind, row) if a["apv_status"] == "decline")
            fin_apply_act(doc, row, act, decline, t)
        if outcome in ("paid", "done"):
            doc["status"] = outcome
            doc["is_fin_exe"] = 1
            doc["fin_date"] = min((t + timedelta(days=1)).astimezone(LOCAL_TZ).date(), STATE.today)
        return t

    for i, e in enumerate(sorted(co.expenses.values(), key=lambda x: x["created_at"])):
        created, updated, status = e["created_at"], e["updated_at"], e["status"]
        details = LEGACY_ADVANCE_DETAILS.get(e["item_name"])
        e.update({"company_id": co.id, "price": float(e["price"]), "currency": co.default_currency,
                  "default_currency": co.default_currency, "exchange_rate": 1.0, "client_id": client_ids[0],
                  "project_id": project_ids[i % len(project_ids)], "added_by": e["user_id"],
                  "created_by": e["user_id"], "last_updated_by": e["user_id"], "state_id": 1, "can_claim": 1,
                  "category_id": hk["K"] if details else hk["NK"], "is_detail": 1 if details else 0,
                  "approval_id": 0, "is_copied": 0, "copy_reff": None, "approver_id": None, "is_fin_exe": 0,
                  "fin_date": None})
        e.update(bank(e["user_id"]) if e["payment_type"] == "transfer" else
                 {"payee": None, "bank_name": None, "bank_account": None})
        for cat, remarks, amount, offset in details or ():
            fin_add_detail(co, "expense", e, detail_category("expense", cat), remarks, amount, day(offset), created)
        run_outcome("expense", e, e["user_id"], "approved", None, None, created)
        e["status"] = status
        if status in ("paid", "done"):
            e["is_fin_exe"] = 1
            e["fin_date"] = min(created.astimezone(LOCAL_TZ).date() + timedelta(days=2), STATE.today)
        e["created_at"], e["updated_at"] = created, updated

    has_paid = any(e["status"] == "paid" for e in co.expenses.values())
    for kind in ("expense", "reimbursement", "pettycash"):
        for i, spec in enumerate(sorted(FIN_SEED[kind], key=lambda s: s["offset"])):
            if spec.get("only_without_paid") and has_paid:
                continue
            author = roles[spec["by"]]
            created = ago(90) if spec["offset"] == 0 else at(spec["offset"], 9, 0)
            data = {"item_name": spec["item"], "purchase_date": day(spec["offset"]),
                    "purchase_from": spec.get("purchase_from"), "price": spec.get("price"),
                    "urgency": spec.get("urgency", "normal"), "payment_type": spec["pay"],
                    "description": spec.get("desc")}
            if spec["pay"] == "transfer":
                data.update(bank(author))
            refs = {"category": co.fin_header_categories[hk[spec["cat"]]], "currency": co.default_currency,
                    "client": co.clients[client_ids[spec["client"] % len(client_ids)]],
                    "project": co.projects[project_ids[spec["project"] % len(project_ids)]]
                    if spec.get("project") is not None else None}
            doc = fin_new_doc(co, kind, author, data, refs, created)
            if kind != "expense" or i % 2 == 0 or spec["outcome"] == "draft":
                doc["bill"] = seed_bill(kind, "%d-%d" % (co.id, doc["id"]), "nota.pdf" if i % 2 == 0 else "struk.jpg",
                                        spec["item"])
            for cat, remarks, amount, offset in spec.get("details", ()):
                fin_add_detail(co, kind, doc, detail_category(kind, cat), remarks, amount, day(offset), created)
            if doc["is_detail"]:
                doc["price"] = round(sum(d["amount"] for d in fin_details_of(co, kind, doc)), 2)
            if spec["outcome"] != "draft":
                doc["updated_at"] = run_outcome(kind, doc, author, spec["outcome"], spec.get("submit"),
                                                spec.get("remarks"), created)


NOTIF_NS = "App\\Notifications\\"
NOTIF_TYPE_KEYS = {
    "Modules\\Zoom\\Notifications\\Invite": "zoom_invite",
    "Modules\\Zoom\\Notifications\\InviteHost": "zoom_invite_host",
}
NOTIF_TICKET_EXTRA = {"ticket_number": "ticket_number", "status": "status"}
NOTIF_TYPES = {
    "task_completed": {"kind": "task", "subject": "heading", "text": "Task marked as complete",
                       "extra": {"completed_on": "completed_on"}},
    "new_task": {"kind": "task", "subject": "heading", "text": "Task Assignment: A New Task has been Assigned to You"},
    "sub_task_created": {"kind": "task", "view": "sub_tasks", "subject": "heading",
                         "text": "Sub task created. - Task#:id"},
    "task_updated": {"kind": "task", "subject": "heading", "text": "Task updated"},
    "sub_task_assignee_added": {"kind": "task", "view": "sub_tasks", "subject": "heading",
                                "text": "Sub Task assigned to you. - Task#:id"},
    "sub_task_completed": {"kind": "task", "view": "sub_tasks", "subject": "heading",
                           "text": "Sub Task marked as complete", "extra": {"completed_on": "completed_on"}},
    "task_note": {"kind": "task", "view": "notes", "subject": "heading", "text": "New note added for task"},
    "task_comment": {"kind": "task", "view": "comments", "subject": "heading", "text": "New comment on task #:id",
                     "actor": "user_id"},
    "task_comment_mention": {"kind": "task", "view": "comments", "subject": "heading",
                             "text": "You have been mentioned in a task comment #:id", "actor": "user_id"},
    "task_note_mention": {"kind": "task", "view": "notes", "subject": "heading",
                          "text": "You have been mention in task note #:id"},
    "new_project_note": {"kind": "project", "view": "notes", "subject": "heading",
                         "text": "New note added for Project"},
    "project_note_mention": {"kind": "project", "view": "notes", "subject": "heading",
                             "text": "You have Been Mention On New Project Note #:id"},
    "new_project_member": {"kind": "project", "id": "project_id", "subject": "project",
                           "text": "Project Update: You Have Been Assigned a New Project"},
    "new_project": {"kind": "project", "subject": "project_name", "text": "New Project Added"},
    "new_discussion": {"kind": "project", "id": "project_id", "view": "discussion", "subject": "title",
                       "text": "New discussion started", "extra": {"discussion_id": "id"}},
    "new_ticket": {"kind": "ticket", "subject": "subject", "text": "New Support Ticket Requested #:ticket_number",
                   "actor": "user_id", "extra": NOTIF_TICKET_EXTRA},
    "new_ticket_requester": {"kind": "ticket", "subject": "subject",
                             "text": "New Ticket Has Been Generated For You. #:ticket_number", "actor": "user_id",
                             "extra": NOTIF_TICKET_EXTRA},
    "new_ticket_reply": {"kind": "ticket", "subject": "subject", "text": "New ticket reply received #:ticket_number",
                         "actor": "user_id", "extra": NOTIF_TICKET_EXTRA},
    "ticket_agent": {"kind": "ticket", "subject": "subject", "text": "You have been assigned a ticket #:id",
                     "extra": {"ticket_number": "id"}},
    "new_expense_admin": {"kind": "expense", "subject": "item_name",
                          "text": "New Advance Request Submitted for Approval"},
    "new_expense_status": {"kind": "expense", "subject": "item_name", "text": "Advance Request status updated"},
    "birthday_reminder": {"kind": "none", "subject": "birthday_name.0.name", "actor": "birthday_name.0.id"},
    "lead_agent_assigned": {"kind": "none", "subject": "name", "text": "New Deal Notification", "actor": "added_by"},
    "new_lead_created": {"kind": "none", "subject": "name", "text": "New lead received.", "actor": "added_by"},
    "new_chat": {"kind": "none", "subject": "from_name", "text": "New message received", "actor": "user_one"},
    "new_notice": {"kind": "none", "subject": "heading", "text": "Important Notice: New Update Published",
                   "extra": {"notice_id": "id"}},
    "new_user": {"kind": "none"},
    "new_user_via_link": {"kind": "none", "subject": "name", "text": "New Team Member: Welcome to the Team!",
                          "actor": "user_id"},
    "new_company_register": {"kind": "none", "subject": "company_name", "text": "New company registered"},
    "zoom_invite_host": {"kind": "none", "subject": "meeting_name", "text": "New Meeting Created",
                         "extra": {"start_date_time": "start_date_time"}},
    "zoom_invite": {"kind": "none", "subject": "meeting_name", "text": "New Meeting Created",
                    "extra": {"start_date_time": "start_date_time"}},
}
NOTIF_SUBJECT_KEYS = ("heading", "subject", "title", "item_name", "project_name", "project", "meeting_name", "name")
NOTIF_MONTHS = ("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec")
NOTIF_UUID = r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"


def notif_add(co, notifiable, php_type, data, created, read=False):
    created = min(created, STATE.started - timedelta(seconds=30)).replace(microsecond=0)
    nid = str(uuid.uuid5(uuid.NAMESPACE_URL, "aglift-notification-%d-%d" % (co.id, len(co.notifications) + 1)))
    gap = min(timedelta(minutes=45), (STATE.started - created) / 2)
    read_at = (created + gap).replace(microsecond=0) if read else None
    co.notifications[nid] = {"id": nid, "notifiable_id": notifiable,
                             "type": php_type if "\\" in php_type else NOTIF_NS + php_type, "data": data,
                             "read_at": read_at, "created_at": created}
    return nid


def notif_today(minutes):
    floor = at(0, 0, 0)
    when = ago(minutes)
    if when >= floor:
        return when
    return STATE.started - (STATE.started - floor) * (min(minutes, 1439) / 1440.0)


def notif_task_data(t, **extra):
    data = {"id": t["id"], "created_at": db_dt(t["created_at"]), "heading": t["heading"]}
    data.update(extra)
    return data


def notif_subtask_data(s, **extra):
    data = {"id": s["task_id"], "created_at": db_dt(s["created_at"]), "heading": s["title"]}
    data.update(extra)
    return data


def notif_comment_data(co, cm):
    t = co.tasks[cm["task_id"]]
    return {"id": t["id"], "created_at": db_dt(cm["created_at"]), "user_id": cm["user_id"], "heading": t["heading"]}


def notif_ticket_data(t, user_id, stamp):
    return {"id": t["id"], "created_at": db_dt(stamp), "subject": t["subject"], "user_id": user_id,
            "status": t["status"], "agent_id": t["agent_id"], "ticket_number": t["number"]}


def notif_discussion_data(co, d):
    return {"id": d["id"], "title": d["title"], "project_id": d["project_id"], "user": co.users[d["user_id"]]["name"]}


def notif_expense_data(e, recipient):
    return {"id": e["id"], "user_id": recipient, "item_name": e["item_name"]}


def notif_birthday_data(co, uids):
    return {"birthday_name": [
        {"id": uid, "name": co.users[uid]["name"], "email": co.users[uid]["email"],
         "date_of_birth": "%d-%sT00:00:00+07:00" % (1992 + 4 * (uid % 2), STATE.today.strftime("%m-%d"))}
        for uid in uids]}


def seed_main_notifications(co, tasks, projects):
    me = co.me

    def task(key):
        return co.tasks[tasks[key]]

    def subtask(title):
        return next(s for s in co.subtasks.values() if s["title"] == title)

    def ticket(subject):
        return next(t for t in co.tickets.values() if t["subject"] == subject)

    def comment(key, uid):
        return max((x for x in co.comments.values() if x["task_id"] == tasks[key] and x["user_id"] == uid),
                   key=lambda x: x["created_at"])

    def advance(item):
        return next(e for e in co.expenses.values() if e["item_name"] == item)

    training = task("training")
    notif_add(co, me, "TaskCompleted", notif_task_data(training, completed_on=db_dt(training["completed_on"])),
              notif_today(20), read=True)
    notif_add(co, me, "TaskComment", notif_comment_data(co, comment("survey", 2)), notif_today(30))
    printer = ticket("Printer lantai 2 tidak terdeteksi")
    notif_add(co, me, "NewTicket", notif_ticket_data(printer, printer["user_id"], printer["created_at"]),
              notif_today(40))
    login = ticket("Tidak bisa login ke aplikasi mobile")
    login_reply = max((r for r in co.ticket_replies.values() if r["ticket_id"] == login["id"] and r["user_id"] == 4),
                      key=lambda r: r["created_at"])
    notif_add(co, me, "NewTicketReply", notif_ticket_data(login, 4, login_reply["created_at"]), notif_today(60))
    notif_add(co, me, "SubTaskAssigneeAdded",
              notif_subtask_data(subtask("Deploy hotfix ke Play Store (internal track)")), notif_today(140))
    notif_add(co, me, "BirthdayReminder", notif_birthday_data(co, [5, 11]), min(at(0, 7, 0), notif_today(165)))
    mailbox = ticket("Akun email karyawan baru belum aktif")
    notif_add(co, me, "NewTicket", notif_ticket_data(mailbox, mailbox["user_id"], mailbox["created_at"]),
              notif_today(180), read=True)

    mention = comment("weekly", 4)
    notif_add(co, me, "TaskCommentMention", notif_comment_data(co, mention), mention["created_at"])
    dash = task("dash")
    notif_add(co, me, "TaskUpdated", {"id": dash["id"], "updated_at": db_dt(at(-1, 16, 5)), "heading": dash["heading"]},
              at(-1, 16, 5))
    push_comment = comment("push", 10)
    notif_add(co, me, "TaskComment", notif_comment_data(co, push_comment), push_comment["created_at"], read=True)

    rail = next(d for d in co.discussions.values() if d["title"] == "Kendala pengiriman rel lift")
    notif_add(co, me, "NewDiscussion", notif_discussion_data(co, rail), rail["created_at"])
    migration = advance("Kebutuhan migrasi server tahap 2")
    notif_add(co, me, "NewExpenseAdmin", notif_expense_data(migration, me),
              migration["created_at"] + timedelta(minutes=10))
    license_task = task("license")
    notif_add(co, me, "NewTask", notif_task_data(license_task), license_task["created_at"], read=True)
    contract = task("contract")
    notif_add(co, me, "NewTask", notif_task_data(contract), contract["created_at"], read=True)
    repro = subtask("Reproduksi bug di perangkat uji")
    notif_add(co, me, "SubTaskCompleted", notif_subtask_data(repro, completed_on=db_dt(repro["completed_on"])),
              repro["completed_on"], read=True)
    duplicate = subtask("Validasi token duplikat")
    notif_add(co, me, "SubTaskCreated", notif_subtask_data(duplicate), duplicate["created_at"], read=True)
    cicd = task("cicd")
    notif_add(co, me, "TaskCompleted", notif_task_data(cicd, completed_on=db_dt(cicd["completed_on"])),
              cicd["completed_on"], read=True)
    invoice_note = next(n for n in co.notes.values() if n["task_id"] == tasks["invoice"] and n["user_id"] == 3)
    notif_add(co, me, "TaskNote", {"id": tasks["invoice"], "created_at": db_dt(invoice_note["created_at"]),
                                   "heading": task("invoice")["heading"]}, invoice_note["created_at"], read=True)
    load = task("load")
    notif_add(co, me, "NewTask", notif_task_data(load), load["created_at"], read=True)
    notif_add(co, me, "NewAppreciation", {"id": 3, "created_at": db_dt(at(-6, 10, 0)), "award_at": db_dt(at(-6, 0, 0)),
                                          "heading": "Karyawan Teladan Bulan Ini", "icon": "trophy",
                                          "color_code": "#F59E0B"}, at(-6, 10, 0), read=True)
    notif_add(co, me, "EventInvite", {"id": 7, "start_date_time": db_dt(at(2, 9, 0)),
                                      "event_name": "Town hall bulanan"}, at(-7, 15, 0))
    entertain = advance("Biaya entertain calon klien")
    notif_add(co, me, "NewExpenseStatus", notif_expense_data(entertain, me), entertain["updated_at"], read=True)
    graha = projects["graha"]
    first_member = min(m["id"] for m in co.project_members.values() if m["project_id"] == graha)
    notif_add(co, me, "NewProjectMember", {"member_id": first_member, "project_id": graha,
                                           "project": co.projects[graha]["name"]}, at(-9, 8, 30), read=True)

    notif_add(co, 4, "TaskComment", notif_comment_data(co, comment("crash", 1)), notif_today(95))
    notif_add(co, 4, "TicketAgent", {"id": login["number"], "created_at": db_dt(login["created_at"]),
                                     "subject": login["subject"]}, login["created_at"] + timedelta(minutes=5))
    notif_add(co, 4, "SubTaskAssigneeAdded", notif_subtask_data(repro), repro["created_at"], read=True)


def seed_second_notifications(co):
    me = co.me

    def task(heading):
        return next(t for t in co.tasks.values() if t["heading"] == heading)

    hotel = next(t for t in co.tickets.values() if t["subject"] == "Lift hotel berhenti mendadak di lantai 3")
    notif_add(co, me, "NewTicket", notif_ticket_data(hotel, hotel["user_id"], hotel["created_at"]), notif_today(75))
    panel = task("Pesan panel kontrol baru")
    notif_add(co, me, "NewTask", notif_task_data(panel), panel["created_at"])
    migration = next(e for e in co.expenses.values() if e["item_name"] == "Kebutuhan migrasi server tahap 2")
    notif_add(co, me, "NewExpenseAdmin", notif_expense_data(migration, me),
              migration["created_at"] + timedelta(minutes=10))
    report = task("Laporan inspeksi bulanan")
    notif_add(co, me, "TaskCompleted", notif_task_data(report, completed_on=db_dt(report["completed_on"])),
              report["completed_on"], read=True)
    lobby = next(iter(co.discussions.values()))
    notif_add(co, me, "NewDiscussion", notif_discussion_data(co, lobby), lobby["created_at"], read=True)


def notif_type_key(php_type):
    if php_type in NOTIF_TYPE_KEYS:
        return NOTIF_TYPE_KEYS[php_type]
    base = re.sub(r"\s+", "", php_type.rsplit("\\", 1)[-1])
    return base if base.islower() else re.sub(r"(.)(?=[A-Z])", r"\1_", base).lower()


def notif_field(data, path):
    if path is None:
        return None
    value = data
    for part in path.split("."):
        if isinstance(value, dict):
            value = value.get(part)
        elif isinstance(value, list) and part.isdigit() and int(part) < len(value):
            value = value[int(part)]
        else:
            return None
    return value


def notif_str(value):
    if value is None or isinstance(value, (bool, dict, list)):
        return None
    text = str(int(value)) if isinstance(value, float) and value.is_integer() else str(value)
    return text if text != "" else None


def notif_numeric(value):
    if value is None or isinstance(value, bool):
        return False
    if isinstance(value, (int, float)):
        return True
    return isinstance(value, str) and lv_num(value) is not None


def notif_target(kind, target_id, view=None):
    if kind == "none" or not notif_numeric(target_id):
        return {"kind": "none", "id": None, "view": None}
    return {"kind": kind, "id": int(float(target_id)), "view": view}


def notif_ticket_at(co, number, created):
    if not notif_numeric(number):
        return None
    number = int(float(number))
    matches = sorted((t for t in co.tickets.values() if t["number"] == number and t["created_at"] <= created),
                     key=lambda t: (t["created_at"], t["id"]))
    return matches[-1]["id"] if matches else None


def notif_actor(co, actor_id):
    if not notif_numeric(actor_id):
        return None
    u = co.users.get(int(float(actor_id))) or find_user(int(float(actor_id)))
    return {"id": u["id"], "name": u["name"], "avatar": avatar_url(u)} if u else None


def notif_birthday(data, name):
    people = data.get("birthday_name")
    others = max((len(people) if isinstance(people, (list, dict)) else (0 if people is None else 1)) - 1, 0)
    raw = (notif_str(notif_field(data, "birthday_name.0.date_of_birth")) or "")[:10]
    try:
        when = datetime.strptime(raw, "%Y-%m-%d").date() if re.match(r"^\d{4}-\d{2}-\d{2}$", raw) else None
    except ValueError:
        when = None
    suffix = " %d %s" % (when.day, NOTIF_MONTHS[when.month - 1]) if when else ""
    name = name or ""
    text = ("%s and %d others have a birthday on%s" % (name, others, suffix) if others > 0
            else "%s have birthday%s" % (name, suffix))
    return text, {"others_count": others, "birthday": when.strftime("%m-%d") if when else None}


def notif_shape(n, key, target, subject, text, actor, extra):
    return {"id": n["id"], "type": key, "target": target, "subject": subject, "text": text, "actor": actor,
            "extra": extra, "read_at": utc_iso(n["read_at"]), "created_at": utc_iso(n["created_at"])}


def notif_json(co, n):
    key = notif_type_key(n["type"])
    data = n["data"] if isinstance(n["data"], dict) else {}
    spec = NOTIF_TYPES.get(key)
    if spec is None:
        subject = next((s for s in (notif_str(data.get(k)) for k in NOTIF_SUBJECT_KEYS) if s), None)
        return notif_shape(n, key, notif_target("none", None), subject, "New notification", None, {})
    if key == "ticket_agent":
        target_id = notif_ticket_at(co, data.get("id"), n["created_at"])
    else:
        target_id = notif_field(data, spec.get("id", "id"))
    extra = {}
    for field, source in spec.get("extra", {}).items():
        value = notif_field(data, source)
        extra[field] = value if isinstance(value, (str, int, float)) else None
    subject = notif_str(notif_field(data, spec.get("subject")))
    text = spec.get("text", "").replace(":ticket_number", notif_str(data.get("ticket_number")) or "").replace(
        ":id", notif_str(data.get("id")) or "")
    if key == "birthday_reminder":
        text, extra = notif_birthday(data, subject)
    if key == "new_user":
        subject = co.name
        text = "Welcome to %s !" % co.name
    actor = notif_actor(co, notif_field(data, spec.get("actor")))
    if key == "new_discussion" and notif_str(data.get("user")):
        actor = {"id": None, "name": notif_str(data.get("user")), "avatar": None}
    return notif_shape(n, key, notif_target(spec["kind"], target_id, spec.get("view")), subject, text, actor, extra)


def notif_mine(c):
    return [n for n in c.co.notifications.values() if n["notifiable_id"] == c.me]


def notif_failed(status, text, errors=None):
    payload = {"status_code": status, "status": "failed", "message": text}
    if errors:
        payload["errors"] = errors
    return Resp(status, payload)


def notif_int_param(c, key, lo, hi, errors):
    value = c.q(key)
    if value is None:
        return None
    number = lv_int(value)
    attr = key.replace("_", " ")
    if number is None:
        errors[key] = ["The %s field must be an integer." % attr]
    elif number < lo:
        errors[key] = ["The %s field must be at least %d." % (attr, lo)]
    elif hi is not None and number > hi:
        errors[key] = ["The %s field must not be greater than %d." % (attr, hi)]
    else:
        return number
    return None


@route("GET", r"/api/notifications")
def list_notifications(c):
    errors = {}
    per_page = notif_int_param(c, "per_page", 1, 100, errors) or 15
    unread = c.q("unread")
    if unread is not None:
        flag = {"true": "1", "false": "0"}.get(unread.lower(), unread)
        if flag not in ("0", "1"):
            errors["unread"] = ["The unread field must be true or false."]
        unread = flag == "1"
    page = notif_int_param(c, "page", 1, None, errors) or 1
    if errors:
        try:
            lv_fail(errors)
        except Fail as e:
            return notif_failed(e.status, e.text, e.errors)
    items = [n for n in notif_mine(c) if not unread or n["read_at"] is None]
    items.sort(key=lambda n: (n["created_at"], n["id"]), reverse=True)
    total = len(items)
    last_page = max(1, -(-total // per_page))
    start = (page - 1) * per_page
    chunk = items[start:start + per_page]
    keep = [(k, v) for k, v in c.query.items() if k != "page"]

    def link(p):
        return "%s%s?%s" % (BASE_URL, c.path, urlencode(keep + [("page", p)]))

    return envelope("Notifications retrieved", [notif_json(c.co, n) for n in chunk], 200, {
        "count": len(chunk),
        "pagination": {"current_page": page, "last_page": last_page, "per_page": per_page, "total": total,
                       "from": start + 1 if chunk else None, "to": start + len(chunk) if chunk else None},
        "links": {"first": link(1), "last": link(last_page), "prev": link(page - 1) if page > 1 else None,
                  "next": link(page + 1) if page < last_page else None},
    })


@route("GET", r"/api/notifications/unread-count")
def notifications_unread_count(c):
    return envelope("Unread notifications counted",
                    {"unread": sum(1 for n in notif_mine(c) if n["read_at"] is None)})


@route("POST", r"/api/notifications/read-all")
def notifications_read_all(c):
    stamp = now().replace(microsecond=0)
    for n in notif_mine(c):
        if n["read_at"] is None:
            n["read_at"] = stamp
    return envelope("All notifications marked as read")


@route("POST", r"/api/notifications/(%s)/read" % NOTIF_UUID)
def notification_read(c, nid):
    n = next((x for x in notif_mine(c) if x["id"].lower() == nid.lower()), None)
    if n is None:
        return notif_failed(404, "Notification not found")
    if n["read_at"] is None:
        n["read_at"] = now().replace(microsecond=0)
    return envelope("Notification marked as read", notif_json(c.co, n))


def app_version_setting(key, fallback=""):
    value = str(APP_VERSION.get(key) or "").strip()
    return value or fallback


def force_app_version(cfg):
    for key, value in APP_VERSION_FORCE.items():
        if not str(cfg.get(key) or "").strip():
            cfg[key] = value


@route("GET", r"/api/app-version", public=True)
def app_version(c):
    return envelope("App version retrieved", {
        "latest_version_android": app_version_setting("latest_android", "1.0.0"),
        "latest_version_ios": app_version_setting("latest_ios", "1.0.0"),
        "android_url": app_version_setting("android_url"),
        "ios_url": app_version_setting("ios_url"),
        "notes": app_version_setting("notes"),
    })


@route("GET", r"/__mock/app-version", public=True)
def mock_app_version(c):
    return {"config": dict(APP_VERSION), "startup": dict(APP_VERSION_START)}


@route("POST", r"/__mock/app-version", public=True)
def mock_app_version_set(c):
    if to_bool(c.body.get("reset")):
        APP_VERSION.clear()
        APP_VERSION.update(APP_VERSION_START)
    for key, _, _ in APP_VERSION_ARGS:
        if key in c.body:
            APP_VERSION[key] = "" if c.body[key] is None else str(c.body[key])
    if to_bool(c.body.get("force")):
        force_app_version(APP_VERSION)
    return message("Versi app mock diperbarui.", dict(APP_VERSION))


@route("POST", r"/__mock/reset", public=True)
def mock_reset(c):
    build_state()
    TWO_FACTOR.clear()
    TWO_FACTOR_RECOVERY.clear()
    TWO_FACTOR_RECOVERY.update(TWO_FACTOR_RECOVERY_START)
    APP_VERSION.clear()
    APP_VERSION.update(APP_VERSION_START)
    return message("State mock di-reset.", summary())


@route("GET", r"/__mock/health", public=True)
def mock_health(c):
    return {"status": "ok", "started_at": utc_iso(STATE.started), "summary": summary()}


def summary():
    out = {}
    for co in STATE.company_list():
        out[co.name] = {
            "users": len(co.users), "tasks": len(co.tasks), "subtasks": len(co.subtasks),
            "comments": len(co.comments), "notes": len(co.notes), "files": len(co.files),
            "projects": len(co.projects), "milestones": len(co.milestones), "discussions": len(co.discussions),
            "tickets": len(co.tickets), "ticket_replies": len(co.ticket_replies), "approvals": len(co.approvals),
            "notifications": len(co.notifications),
            "notifications_unread": sum(1 for n in co.notifications.values()
                                        if n["notifiable_id"] == co.me and n["read_at"] is None),
        }
        if staging():
            out[co.name].update({
                "advances": len(co.expenses), "reimbursements": len(co.fin_docs["reimbursement"]),
                "pettycashes": len(co.fin_docs["pettycash"]), "settlements": len(co.settlements),
                "inbox_pending": inbox_summary(co, co.me)["total"],
            })
    return out


def disposition_param(header, key):
    m = re.search(r"(?:^|;)\s*%s\*=([^;]+)" % re.escape(key), header, re.I)
    if m:
        value = m.group(1).strip().strip('"')
        if "''" in value:
            value = value.split("''", 1)[1]
        return unquote(value)
    m = re.search(r'(?:^|;)\s*%s="((?:[^"\\]|\\.)*)"' % re.escape(key), header, re.I)
    if m:
        return m.group(1).replace('\\"', '"')
    m = re.search(r"(?:^|;)\s*%s=([^;]+)" % re.escape(key), header, re.I)
    return m.group(1).strip() if m else None


def parse_multipart(body, content_type):
    m = re.search(r'boundary=(?:"([^"]+)"|([^;]+))', content_type, re.I)
    if not m:
        return {}, []
    boundary = (m.group(1) or m.group(2)).strip().encode("latin-1")
    fields, files = {}, []
    for part in body.split(b"--" + boundary):
        if not part.startswith(b"\r\n"):
            continue
        part = part[2:]
        if part.endswith(b"\r\n"):
            part = part[:-2]
        head, sep, data = part.partition(b"\r\n\r\n")
        if not sep:
            continue
        headers = {}
        for line in head.decode("utf-8", "replace").split("\r\n"):
            k, _, v = line.partition(":")
            headers[k.strip().lower()] = v.strip()
        disposition = headers.get("content-disposition", "")
        name = disposition_param(disposition, "name")
        filename = disposition_param(disposition, "filename")
        if filename is not None:
            files.append((name, filename, headers.get("content-type"), data))
        elif name is not None:
            fields[name] = data.decode("utf-8", "replace")
    return fields, files


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "AgliftMock/1.0"

    def log_message(self, fmt, *args):
        pass

    def do_GET(self):
        self.dispatch("GET")

    def do_POST(self):
        self.dispatch("POST")

    def do_PUT(self):
        self.dispatch("PUT")

    def do_PATCH(self):
        self.dispatch("PATCH")

    def do_DELETE(self):
        self.dispatch("DELETE")

    def do_HEAD(self):
        self.dispatch("HEAD")

    def read_body(self):
        if "chunked" in (self.headers.get("Transfer-Encoding") or "").lower():
            data = bytearray()
            while True:
                line = self.rfile.readline()
                size = int(line.split(b";")[0].strip() or b"0", 16)
                if size == 0:
                    while self.rfile.readline() not in (b"\r\n", b"\n", b""):
                        pass
                    return bytes(data)
                data += self.rfile.read(size)
                self.rfile.readline()
        length = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(length) if length > 0 else b""

    def dispatch(self, method):
        started = _time.time()
        parts = urlsplit(self.path)
        path = parts.path.rstrip("/") or "/"
        query = {k: v[-1] for k, v in parse_qs(parts.query, keep_blank_values=True).items()}
        raw = self.read_body()
        ctype = self.headers.get("Content-Type") or ""
        body, form, files = {}, {}, []
        try:
            if "multipart/form-data" in ctype:
                form, files = parse_multipart(raw, ctype)
                body = dict(form)
            elif "application/x-www-form-urlencoded" in ctype:
                body = {k: v[-1] for k, v in parse_qs(raw.decode("utf-8", "replace")).items()}
            elif raw.strip():
                body = json.loads(raw.decode("utf-8"))
        except (ValueError, UnicodeDecodeError):
            self.finish_response(method, parts, Resp(400, {"message": "Body JSON tidak valid."}), started)
            return
        headers = {k.lower(): v for k, v in self.headers.items()}
        c = Ctx(method, path, query, headers, body, form, files)
        lookup = "GET" if method == "HEAD" else method
        matched_path = False
        resp = None
        missing = False
        for prefix, seconds in DELAYS:
            if path == prefix or path.startswith(prefix + "/"):
                _time.sleep(seconds)
                break
        for m, rx, fn, public, staged in ([] if any(path == p or path.startswith(p + "/") for p in MISSING) else ROUTES):
            if staged and not staging():
                continue
            mm = rx.match(path)
            if not mm:
                continue
            matched_path = True
            if m != lookup:
                continue
            resp = self.run(c, fn, mm.groups(), public)
            break
        if resp is None:
            missing = True
            if matched_path:
                resp = Resp(405, {"message": "Metode %s tidak didukung untuk rute ini." % method})
            else:
                resp = Resp(404, {"message": "Not found"})
        self.finish_response(method, parts, resp, started, missing)

    def run(self, c, fn, args, public):
        if not public:
            auth = c.headers.get("authorization") or ""
            if not auth.lower().startswith("bearer ") or not auth[7:].strip():
                return Resp(401, {"message": "Unauthenticated."})
        try:
            with LOCK:
                if not public or c.path.startswith("/api/"):
                    resolve_company(c)
                result = fn(c, *args)
        except NotFound:
            return Resp(404, {"message": "Data tidak ditemukan."})
        except Invalid as e:
            first = next(iter(e.errors.values()))[0]
            return Resp(422, {"message": first, "errors": e.errors})
        except Fail as e:
            payload = {"status_code": e.status, "status": "failed", "message": e.text} if staging() \
                else {"message": e.text}
            if e.errors:
                payload["errors"] = e.errors
            return Resp(e.status, payload)
        except Exception as e:
            import traceback
            traceback.print_exc()
            return Resp(500, {"message": "Server Error", "exception": type(e).__name__, "detail": str(e)})
        resp = result if isinstance(result, Resp) else Resp(200, result)
        if staging() and c.method == "DELETE" and resp.status == 200 and resp.raw is None:
            return Resp(204, raw=b"", ctype="application/json")
        return resp

    def finish_response(self, method, parts, resp, started, missing=False):
        if resp.raw is not None:
            data = resp.raw
            ctype = resp.ctype or "application/octet-stream"
        else:
            data = json.dumps(resp.payload, ensure_ascii=False).encode("utf-8")
            ctype = "application/json"
        try:
            self.send_response(resp.status)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(data)))
            if resp.raw is None:
                self.send_header("Cache-Control", "no-cache, private")
            for k, v in resp.headers.items():
                self.send_header(k, v)
            self.end_headers()
            if method != "HEAD":
                self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass
        target = parts.path + ("?" + parts.query if parts.query else "")
        elapsed = (_time.time() - started) * 1000
        line = "%s %-6s %s -> %d (%.0f ms)" % (now().strftime("%H:%M:%S"), method, unquote(target), resp.status,
                                               elapsed)
        if missing:
            line = "MISSING " + line
        elif resp.status >= 400:
            line += "  " + json.dumps(resp.payload, ensure_ascii=False)[:200] if resp.payload else ""
        print(line, flush=True)


def main():
    global HOST, PORT, BASE_URL, DATE_STYLE, DENIED, MISSING, DELAYS, BACKEND, SISTEM_URL, BILL_STORAGE
    global SINGLE_WORKSPACE, TWO_FACTOR_TTL
    parser = argparse.ArgumentParser(description="Mock Aglift API")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--public-host", default=None,
                        help="host used inside file/avatar URLs (default: --host, or 127.0.0.1 for 0.0.0.0)")
    parser.add_argument("--date-style", choices=["iso", "laravel", "plain"], default="laravel",
                        help="date-only columns the real API casts as datetime (project start_date/deadline, "
                             "ticket close_date). laravel (default, as api-main): local midnight in UTC, "
                             "iso: 2026-10-07T00:00:00.000000Z, plain: 2026-10-07")
    parser.add_argument("--deny", default="", help="comma separated permission names returned with type 5 (none)")
    parser.add_argument("--backend", choices=["production", "staging"], default="production",
                        help="production (default): api-main main as deployed, /api/dashboard = {user_id, company_id}, "
                             "DELETE -> 200, no task 'can' flags, scope/due ignored. staging: dashboard task summary, "
                             "DELETE -> 204, 'can' flags, scope/due/due_days, status = board slug, completed tasks "
                             "locked (422) and completion rules on change-status")
    parser.add_argument("--delay", default="", help="comma separated prefix=seconds pairs answered late, e.g. /api/tasks=35 (server slower than the 30 s client timeout)")
    parser.add_argument("--missing", default="", help="comma separated path prefixes answered with 404, e.g. /api/approvals (mimics routes absent on production)")
    parser.add_argument("--sistem-url", default=None,
                        help="base of bill_url ({SISTEM_URL}/user-uploads/{folder}/{bill}); default: this mock, which "
                             "serves the files. Empty string = SISTEM_URL unset on api-main (bill_url null)")
    parser.add_argument("--single-workspace", action="store_true",
                        help="GET /api/workspace returns only the first workspace (the app skips the entity screen)")
    parser.add_argument("--two-factor-ttl", type=int, default=600,
                        help="lifetime in seconds of a two-factor login challenge (expires_in); default 600")
    parser.add_argument("--no-bill-storage", action="store_true",
                        help="bill uploads answer 503 'File storage is not configured' (sistem uploads not reachable)")
    for key, flag, env in APP_VERSION_ARGS:
        fallback = "1.0.0" if key.startswith("latest_") else "none"
        extra = ", the app only shows the update gate when its platform's URL is set" if key.endswith("_url") else ""
        parser.add_argument(flag, dest="app_" + key, default=os.environ.get(env, ""),
                            help="GET /api/app-version %s, like api-main table app_versions (empty: %s%s)" % (
                                key, fallback, extra))
    parser.add_argument("--app-force-update", action="store_true",
                        help="show the update gate: latest versions and store URLs left empty become %s and "
                             "placeholder URLs" % APP_VERSION_FORCE["latest_android"])
    args = parser.parse_args()
    HOST, PORT, DATE_STYLE, BACKEND = args.host, args.port, args.date_style, args.backend
    DENIED = {x.strip() for x in args.deny.split(",") if x.strip()}
    MISSING = [x.strip().rstrip("/") for x in args.missing.split(",") if x.strip()]
    DELAYS = [(k.strip().rstrip("/"), float(v)) for k, _, v in (x.partition("=") for x in args.delay.split(",") if x.strip())]
    APP_VERSION_START.update({key: getattr(args, "app_" + key) for key, _, _ in APP_VERSION_ARGS})
    if args.app_force_update:
        force_app_version(APP_VERSION_START)
    APP_VERSION.update(APP_VERSION_START)
    public = args.public_host or ("127.0.0.1" if HOST in ("0.0.0.0", "") else HOST)
    BASE_URL = "http://%s:%d" % (public, PORT)
    SISTEM_URL = BASE_URL if args.sistem_url is None else args.sistem_url.rstrip("/")
    BILL_STORAGE = not args.no_bill_storage
    SINGLE_WORKSPACE = args.single_workspace
    TWO_FACTOR_TTL = max(1, args.two_factor_ttl)
    build_state()
    try:
        server = ThreadingHTTPServer((HOST, PORT), Handler)
    except OSError as e:
        print("Tidak bisa membuka %s:%d (%s)" % (HOST, PORT, e), file=sys.stderr)
        sys.exit(1)
    server.daemon_threads = True
    print("Aglift mock API  %s/api  (backend=%s, date-style=%s, tz=%s, hari ini=%s)" % (
        BASE_URL, BACKEND, DATE_STYLE, STATE.started.strftime("%z"), STATE.today.isoformat()), flush=True)
    print("Login: eki@aglift.app / password123  (email apa pun, password >= 8 karakter; wrong@aglift.app -> 401)",
          flush=True)
    print("2FA: 2fa@ / 2fa-totp@ / 2fa-email@ / 2fa-email-pulih@aglift.app  (totp %s, email %s, pemulihan %s; challenge %d detik)" % (
        TWO_FACTOR_TOTP, TWO_FACTOR_EMAIL_CODE, ", ".join(sorted(TWO_FACTOR_RECOVERY)), TWO_FACTOR_TTL), flush=True)
    gate = app_version_setting("android_url") or app_version_setting("ios_url")
    print("App version: min %s, latest %s, android_url %s, ios_url %s%s" % (
        app_version_setting("min", "1.0.0"), app_version_setting("latest", "1.0.0"),
        app_version_setting("android_url") or "-", app_version_setting("ios_url") or "-",
        "" if gate else "  (URL toko kosong: gerbang update nonaktif)"), flush=True)
    for name, counts in summary().items():
        print("  %s: %s" % (name, ", ".join("%s=%d" % kv for kv in counts.items())), flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
