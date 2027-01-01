import Foundation

enum L10n {
    static var appName: String { t("AGLIFT SISTEM", "AGLIFT SISTEM") }
    static var retry: String { t("Retry", "Coba Lagi") }
    static var cancel: String { t("Cancel", "Batal") }
    static var back: String { t("Back", "Kembali") }
    static var skip: String { t("Skip", "Lewati") }
    static var close: String { t("Close", "Tutup") }
    static var save: String { t("Save", "Simpan") }
    static var delete: String { t("Delete", "Hapus") }
    static var yes: String { t("Yes", "Ya") }
    static var no: String { t("No", "Tidak") }
    static var confirm: String { t("Confirm", "Konfirmasi") }
    static var ok: String { t("OK", "OK") }
    static var loading: String { t("Loading...", "Memuat...") }
    static var search: String { t("Search", "Cari") }
    static var all: String { t("All", "Semua") }
    static var optional: String { t("Optional", "Opsional") }
    static var required: String { t("Required", "Wajib") }
    static var next: String { t("Next", "Lanjut") }
    static var done: String { t("Done", "Selesai") }
    static var processing: String { t("Processing...", "Memproses...") }
    static var createAndContinue: String { t("Create & Continue", "Buat & Lanjut") }
    static var updateAndContinue: String { t("Update & Continue", "Perbarui & Lanjut") }
    static var viewProfile: String { t("View Profile", "Lihat Profil") }
    static var logout: String { t("Logout", "Keluar") }
    static var noInternetConnection: String { t("No internet connection. Please check your network.", "Tidak ada koneksi internet. Silakan periksa jaringan Anda.") }
    static var sessionExpired: String { t("Your session has expired. Please log in again.", "Sesi Anda telah berakhir. Silakan masuk kembali.") }
    static var accessDenied: String { t("Access denied. You don't have permission.", "Akses ditolak. Anda tidak memiliki izin.") }
    static var dataNotFound: String { t("Data not found.", "Data tidak ditemukan.") }
    static var serverError: String { t("Server is experiencing issues.", "Server sedang mengalami gangguan.") }
    static var generalError: String { t("Something went wrong. Please try again.", "Terjadi kesalahan. Silakan coba lagi.") }
    static var serverTimeout: String { t("The server is taking too long to respond. Please try again.", "Server terlalu lama merespons. Silakan coba lagi.") }
    static func serverErrorCode(_ code: String) -> String {
        t("Server error (\(code)).", "Kesalahan server (\(code)).")
    }
    static var noInternetSnackbar: String { t("No internet connection", "Tidak ada koneksi internet") }
    static var internetRestored: String { t("Internet connection restored", "Koneksi internet tersambung kembali") }
    static var splashSystemLabel: String { t("Management System", "Sistem Manajemen") }
    static var appVersionUpdateRequiredTitle: String { t("Update Required", "Pembaruan Diperlukan") }
    static var appVersionOutdatedMessage: String { t("This version of the app is no longer supported. Please update to the latest version to continue.", "Versi aplikasi ini sudah tidak didukung. Silakan perbarui ke versi terbaru untuk melanjutkan.") }
    static func appVersionVersionInfo(_ current: String, _ latest: String) -> String {
        t("Your version: \(current) • Latest version: \(latest)", "Versi Anda: \(current) • Versi terbaru: \(latest)")
    }
    static var appVersionUpdateNowButton: String { t("Update Now", "Perbarui Sekarang") }
    static var appVersionExitButton: String { t("Exit App", "Keluar dari Aplikasi") }
    static var appVersionOpenStoreFailed: String { t("Could not open the app store. Please try again.", "Tidak dapat membuka toko aplikasi. Silakan coba lagi.") }
    static var welcome: String { t("Welcome", "Selamat Datang") }
    static var loginSubtitle: String { t("Login to continue", "Masuk untuk melanjutkan") }
    static var email: String { t("Email", "Email") }
    static var emailHint: String { t("your@email.com", "nama@aglift.com") }
    static var password: String { t("Password", "Password") }
    static var login: String { t("Login", "Masuk") }
    static var loginFailed: String { t("Login failed", "Gagal masuk") }
    static var loginEmailRequired: String { t("Email is required", "Email wajib diisi") }
    static var loginEmailInvalid: String { t("Enter a valid email address", "Format email tidak valid") }
    static var loginPasswordRequired: String { t("Password is required", "Password wajib diisi") }
    static var loginShowPassword: String { t("Show password", "Tampilkan password") }
    static var loginHidePassword: String { t("Hide password", "Sembunyikan password") }
    static var loginPasswordHint: String { t("Enter your password", "Masukkan password") }
    static var loginForgotPassword: String { t("Forgot password?", "Lupa password?") }
    static var loginContactAdmin: String { t("Contact admin", "Hubungi admin") }
    static func loginVersion(_ version: String) -> String {
        t("Version \(version)", "Versi \(version)")
    }
    static var twoFactorTitle: String { t("Two-step verification", "Verifikasi Dua Langkah") }
    static var twoFactorTotpDesc: String { t("Enter the 6-digit code from your authenticator app (e.g. Google Authenticator).", "Masukkan 6 digit kode dari aplikasi authenticator Anda (misalnya Google Authenticator).") }
    static func twoFactorEmailDesc(_ email: String) -> String {
        t("We sent a 6-digit code to \(email). The code is valid for 10 minutes.", "Kami mengirim 6 digit kode ke \(email). Kode berlaku 10 menit.")
    }
    static func twoFactorEmailSending(_ email: String) -> String {
        t("Sending a code to \(email)…", "Mengirim kode ke \(email)…")
    }
    static var twoFactorRecoveryDesc: String { t("Enter one of the recovery codes you saved when you turned on two-step verification. Each code works only once.", "Masukkan salah satu kode pemulihan yang Anda simpan saat mengaktifkan verifikasi dua langkah. Setiap kode hanya bisa dipakai sekali.") }
    static var twoFactorCodeLabel: String { t("Verification code", "Kode verifikasi") }
    static var twoFactorRecoveryLabel: String { t("Recovery code", "Kode pemulihan") }
    static var twoFactorRecoveryHint: String { t("Enter a recovery code", "Masukkan kode pemulihan") }
    static var twoFactorVerify: String { t("Verify", "Verifikasi") }
    static var twoFactorUseTotp: String { t("Use authenticator app", "Gunakan aplikasi authenticator") }
    static var twoFactorUseEmail: String { t("Send a code by email", "Kirim kode lewat email") }
    static var twoFactorUseRecoveryCode: String { t("Use a recovery code", "Gunakan kode pemulihan") }
    static var twoFactorNoCode: String { t("Didn't get the code?", "Tidak menerima kode?") }
    static var twoFactorResend: String { t("Resend", "Kirim ulang") }
    static func twoFactorResendIn(_ time: String) -> String {
        t("Resend in \(time)", "Kirim ulang dalam \(time)")
    }
    static var twoFactorCodeSent: String { t("A new code has been sent to your email.", "Kode baru sudah dikirim ke email Anda.") }
    static var twoFactorBackToLogin: String { t("Back to sign in", "Kembali ke login") }
    static var twoFactorCodeRequired: String { t("Enter the verification code.", "Masukkan kode verifikasi.") }
    static var twoFactorWrongCode: String { t("Incorrect code. Check the latest code in your authenticator app and try again.", "Kode salah. Periksa kode terbaru di aplikasi authenticator lalu coba lagi.") }
    static var twoFactorWrongEmailCode: String { t("Incorrect code. An email code can only be tried once, so request a new one.", "Kode salah. Kode email hanya bisa dicoba sekali, minta kode baru.") }
    static var twoFactorWrongRecoveryCode: String { t("This recovery code is invalid or has already been used.", "Kode pemulihan tidak valid atau sudah pernah dipakai.") }
    static var twoFactorMethodUnavailable: String { t("This verification method isn't available for your account.", "Metode verifikasi ini tidak tersedia untuk akun Anda.") }
    static var twoFactorExpired: String { t("Verification timed out. Please sign in again.", "Waktu verifikasi habis. Silakan masuk lagi.") }
    static var twoFactorTooManyAttempts: String { t("Too many attempts. Wait a moment and try again.", "Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.") }
    static var twoFactorEmailUnavailable: String { t("Email verification isn't available for this account.", "Verifikasi lewat email tidak tersedia untuk akun ini.") }
    static var twoFactorServerNotReady: String { t("Two-step verification isn't set up on the server yet. Contact your admin.", "Verifikasi dua langkah belum bisa dipakai di server. Hubungi admin.") }
    static var twoFactorFailed: String { t("Verification failed. Please try again.", "Verifikasi gagal. Silakan coba lagi.") }
    static var myTask: String { t("My Tasks", "Tugas Saya") }
    static func tasksFound(_ count: Int) -> String {
        t("\(count == 1 ? "1 task found" : "\(count) tasks found")", "\(count) tugas ditemukan")
    }
    static var searchTask: String { t("Search tasks...", "Cari tugas...") }
    static var clearFilter: String { t("Clear Filter", "Hapus Filter") }
    static var createNewTask: String { t("Create New Task", "Buat Tugas Baru") }
    static var noTasksYet: String { t("No Tasks Yet", "Belum Ada Tugas") }
    static var noTasksYetSubtitle: String { t("No tasks assigned to you.", "Belum ada tugas yang ditugaskan kepada Anda.") }
    static var noResultsFound: String { t("No Results", "Tidak Ada Hasil") }
    static var noResultsFilterSubtitle: String { t("No tasks match the active filters.", "Tidak ada tugas yang cocok dengan filter aktif.") }
    static func tasksDisplayed(_ count: Int) -> String {
        t("\(count == 1 ? "1 task displayed" : "\(count) tasks displayed")", "\(count) tugas ditampilkan")
    }
    static var sectionOverdue: String { t("Overdue", "Terlambat") }
    static var sectionToday: String { t("Today", "Hari Ini") }
    static var sectionThisWeek: String { t("This Week", "Minggu Ini") }
    static var sectionUpcoming: String { t("Upcoming", "Mendatang") }
    static var sectionNoDeadline: String { t("No Deadline", "Tanpa Deadline") }
    static var sectionCompleted: String { t("Completed", "Selesai") }
    static var dueToday: String { t("Today", "Hari ini") }
    static var dueTomorrow: String { t("Tomorrow", "Besok") }
    static func daysLate(_ count: Int) -> String {
        t("\(count == 1 ? "1 day late" : "\(count) days late")", "\(count) hari terlambat")
    }
    static func daysLeft(_ count: Int) -> String {
        t("\(count == 1 ? "1 day left" : "\(count) days left")", "\(count) hari lagi")
    }
    static func completedOn(_ date: String) -> String {
        t("Done \(date)", "Selesai \(date)")
    }
    static var priorityLow: String { t("Low", "Rendah") }
    static var priorityMedium: String { t("Medium", "Sedang") }
    static var priorityHigh: String { t("High", "Tinggi") }
    static var priorityUrgent: String { t("Urgent", "Mendesak") }
    static var taskColumnCreated: String { t("Created", "Dibuat") }
    static var taskColumnIncomplete: String { t("Incomplete", "Belum Selesai") }
    static var taskColumnToDo: String { t("To Do", "Akan Dikerjakan") }
    static var taskColumnDoing: String { t("Doing", "Dikerjakan") }
    static var taskColumnReview: String { t("Review", "Ditinjau") }
    static var taskColumnCompleted: String { t("Completed", "Selesai") }
    static var taskColumnOnHold: String { t("On Hold", "Ditahan") }
    static var taskColumnCancelled: String { t("Cancelled", "Dibatalkan") }
    static var filterPriority: String { t("Priority", "Prioritas") }
    static var filterDateRange: String { t("Due Date Range", "Rentang Tanggal Deadline") }
    static var filterFrom: String { t("From", "Dari") }
    static var filterTo: String { t("To", "Sampai") }
    static var filterSort: String { t("Sort By", "Urutkan Berdasarkan") }
    static var filterSortNewest: String { t("Newest first", "Terbaru dulu") }
    static var filterSortOldest: String { t("Oldest first", "Terlama dulu") }
    static var filterCategory: String { t("Category", "Kategori") }
    static var taskNotFound: String { t("Task not found.", "Tugas tidak ditemukan.") }
    static var taskIsPrivate: String { t("Private", "Privat") }
    static var taskIsBillable: String { t("Billable", "Dapat Ditagih") }
    static var taskStart: String { t("Start", "Mulai") }
    static var taskDeadline: String { t("Deadline", "Deadline") }
    static var taskEstimate: String { t("Estimate", "Estimasi") }
    static var taskMilestone: String { t("Milestone", "Milestone") }
    static var taskCreatedAt: String { t("Created", "Dibuat") }
    static var taskCompletedAt: String { t("Completed On", "Selesai pada") }
    static var taskCompletedOnTime: String { t("On Time", "Tepat Waktu") }
    static var taskCompletedLate: String { t("Late", "Terlambat") }
    static var taskDescription: String { t("Description", "Deskripsi") }
    static var taskActivity: String { t("Activity", "Aktivitas") }
    static var taskComments: String { t("Comments", "Komentar") }
    static var taskNotes: String { t("Notes", "Catatan") }
    static var taskNoActivity: String { t("No activity yet.", "Belum ada aktivitas.") }
    static var taskChangeStatus: String { t("Change Status", "Ubah Status") }
    static var taskStatusChangeFailed: String { t("Failed to change status. Please try again.", "Gagal mengubah status. Coba lagi.") }
    static var taskCommentAdded: String { t("Comment added successfully.", "Komentar berhasil ditambahkan.") }
    static var taskCommentFailed: String { t("Failed to send comment. Please try again.", "Gagal mengirim komentar. Coba lagi.") }
    static var taskNoteAdded: String { t("Note added successfully.", "Catatan berhasil ditambahkan.") }
    static var taskNoteFailed: String { t("Failed to add note. Please try again.", "Gagal menambahkan catatan. Coba lagi.") }
    static var taskCommentDeleteFailed: String { t("Failed to delete comment.", "Gagal menghapus komentar.") }
    static var taskNoteDeleteFailed: String { t("Failed to delete note.", "Gagal menghapus catatan.") }
    static var taskCommentUpdated: String { t("Comment updated successfully.", "Komentar berhasil diperbarui.") }
    static var taskCommentUpdateFailed: String { t("Failed to update comment.", "Gagal memperbarui komentar.") }
    static var taskNoteUpdated: String { t("Note updated successfully.", "Catatan berhasil diperbarui.") }
    static var taskNoteUpdateFailed: String { t("Failed to update note.", "Gagal memperbarui catatan.") }
    static var taskEditComment: String { t("Edit Comment", "Edit Komentar") }
    static var taskEditNote: String { t("Edit Note", "Edit Catatan") }
    static var taskCommentDeleteConfirm: String { t("Are you sure you want to delete this comment?", "Yakin ingin menghapus komentar ini?") }
    static var taskNoteDeleteConfirm: String { t("Are you sure you want to delete this note?", "Yakin ingin menghapus catatan ini?") }
    static var taskWriteNote: String { t("Write a note...", "Tulis catatan...") }
    static var taskWriteComment: String { t("Write a comment...", "Tulis komentar...") }
    static var createTask: String { t("Create Task", "Buat Tugas") }
    static var editTask: String { t("Edit Task", "Edit Tugas") }
    static var taskBasicInfo: String { t("Basic Information", "Informasi Dasar") }
    static var taskLabel: String { t("Label", "Label") }
    static var taskTitleRequired: String { t("Task title is required.", "Judul tugas wajib diisi.") }
    static var taskStartRequired: String { t("Please select a start date.", "Pilih tanggal mulai.") }
    static var taskDeadlineRequired: String { t("Please select a deadline.", "Pilih tanggal deadline.") }
    static var taskStartTimeLabel: String { t("Start time", "Jam mulai") }
    static var taskDueTimeLabel: String { t("Deadline time", "Jam deadline") }
    static var taskDueTimeAfterStart: String { t("Deadline time must be after the start time.", "Jam deadline harus setelah jam mulai.") }
    static var taskCreatedNote: String { t("Task will be created when you proceed to the next step.", "Tugas akan langsung dibuat saat Anda melanjutkan ke langkah berikutnya.") }
    static var taskTitleLabel: String { t("Task Title *", "Judul Tugas *") }
    static var taskTitleHint: String { t("Enter task title...", "Masukkan judul tugas...") }
    static var taskDescriptionHint: String { t("Add task description (optional)...", "Tambahkan deskripsi tugas (opsional)...") }
    static var taskPriorityLabel: String { t("Priority *", "Prioritas *") }
    static var taskScheduleLabel: String { t("Schedule *", "Jadwal *") }
    static var taskCancelTitle: String { t("Cancel Task Creation?", "Batalkan Pembuatan Tugas?") }
    static var taskDeleteConfirm: String { t("Yes, Delete", "Ya, Hapus") }
    static var taskCreatedSuccess: String { t("Task created successfully!", "Tugas berhasil dibuat!") }
    static var taskCategoryLabel: String { t("Task Category", "Kategori Tugas") }
    static var taskLoadingCategories: String { t("Loading categories...", "Memuat kategori...") }
    static var taskSearchCategory: String { t("Search category...", "Cari kategori...") }
    static var taskNoCategory: String { t("No category", "Tanpa kategori") }
    static var taskNoCategoryFound: String { t("No category found.", "Tidak ada kategori ditemukan.") }
    static var taskMembers: String { t("Members", "Anggota") }
    static var taskAddMember: String { t("Add Member", "Tambah Anggota") }
    static var taskMemberRequired: String { t("Select at least one team member for this task.", "Pilih minimal satu anggota tim untuk tugas ini.") }
    static func taskSelectedMembers(_ count: Int) -> String {
        t("\(count) selected", "Dipilih (\(count))")
    }
    static var taskSearchMember: String { t("Search Member *", "Cari Anggota *") }
    static var taskSearchMemberHint: String { t("Filter by name or email...", "Filter nama atau email...") }
    static var taskInitialComment: String { t("Initial Comment", "Komentar Awal") }
    static var taskInitialCommentSubtitle: String { t("Add an opening comment for this task (optional).", "Tambahkan komentar pembuka untuk tugas ini (opsional).") }
    static var taskInitialCommentHint: String { t("Write initial comment...", "Tulis komentar awal...") }
    static var taskInternalNote: String { t("Internal Note", "Catatan Internal") }
    static var taskInternalNoteSubtitle: String { t("Add an internal note for this task (optional).", "Tambahkan catatan internal untuk tugas ini (opsional).") }
    static var taskInternalNoteHint: String { t("Write internal note...", "Tulis catatan internal...") }
    static var project: String { t("Project", "Proyek") }
    static var projects: String { t("Projects", "Proyek") }
    static func projectCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 project" : "\(count) projects")", "\(count) proyek")
    }
    static var projectStatusNotStarted: String { t("Not Started", "Belum Mulai") }
    static var projectStatusInProgress: String { t("In Progress", "Berjalan") }
    static var projectStatusOnHold: String { t("On Hold", "Ditahan") }
    static var projectStatusCompleted: String { t("Completed", "Selesai") }
    static var projectStatusCancelled: String { t("Cancelled", "Dibatalkan") }
    static var projectOverdue: String { t("Overdue", "Terlambat") }
    static var projectEmpty: String { t("No Projects Yet", "Belum Ada Proyek") }
    static var projectEmptySubtitle: String { t("Create your first project and start collaborating with your team.", "Buat proyek pertama Anda dan mulai kolaborasi dengan tim.") }
    static var projectCreate: String { t("Create Project", "Buat Proyek") }
    static var searchProject: String { t("Search projects...", "Cari proyek...") }
    static var filterStatus: String { t("Status", "Status") }
    static var filterCreatedRange: String { t("Created Date Range", "Rentang Tanggal Dibuat") }
    static var filterSortProjectName: String { t("Project Name", "Nama Proyek") }
    static var filterSortStatus: String { t("Status", "Status") }
    static var filterSortSubject: String { t("Subject", "Subjek") }
    static var projectBasicInfo: String { t("Project Information", "Informasi Proyek") }
    static var projectBasicInfoSubtitle: String { t("Fill in the basic details of the project.", "Isi detail dasar proyek yang akan dibuat.") }
    static var projectNameLabel: String { t("Project Name *", "Nama Proyek *") }
    static var projectNameHint: String { t("Enter project name...", "Masukkan nama proyek...") }
    static var projectCodeLabel: String { t("Project Code", "Kode Proyek") }
    static var projectCodeHint: String { t("e.g. WRD, CRM (optional)", "Contoh: WRD, CRM (opsional)") }
    static var projectStartLabel: String { t("Start Date *", "Tanggal Mulai *") }
    static var projectDeadlineLabel: String { t("Deadline", "Deadline") }
    static var projectPickDate: String { t("Pick a date", "Pilih tanggal") }
    static var projectSummaryHint: String { t("Brief description (optional)...", "Deskripsi singkat (opsional)...") }
    static var projectNoteHint: String { t("Additional notes (optional)...", "Catatan tambahan (opsional)...") }
    static var projectBudgetSection: String { t("Budget & Allocation", "Anggaran & Alokasi") }
    static var projectBudgetSubtitle: String { t("Optional — can be skipped and filled later.", "Opsional — bisa dilewati dan diisi nanti.") }
    static var projectBudgetLabel: String { t("Project Budget", "Anggaran Proyek") }
    static var projectCurrencyLabel: String { t("Currency", "Mata Uang") }
    static var projectHoursLabel: String { t("Allocated Hours", "Jam Dialokasikan") }
    static var projectHoursHint: String { t("e.g. 40", "Contoh: 40") }
    static var projectAddMember: String { t("Add Member", "Tambah Anggota") }
    static var projectSearchMember: String { t("Search member...", "Cari anggota...") }
    static var projectCreatedSuccess: String { t("Project created successfully!", "Proyek berhasil dibuat!") }
    static var projectNameRequired: String { t("Project name is required.", "Nama proyek wajib diisi.") }
    static var projectStartRequired: String { t("Start date is required.", "Tanggal mulai wajib diisi.") }
    static var projectDeadlineRequired: String { t("Pick a deadline or turn on \"No Deadline\".", "Pilih deadline atau aktifkan \"Tanpa Deadline\".") }
    static var projectBudgetInvalid: String { t("Invalid budget format.", "Format anggaran tidak valid.") }
    static var projectHoursInvalid: String { t("Invalid hours format.", "Format jam tidak valid.") }
    static var projectUpdateFailed: String { t("Failed to update the project.", "Gagal memperbarui proyek.") }
    static var projectCreateFailed: String { t("Failed to create the project.", "Gagal membuat proyek.") }
    static var projectCloseCreatedBody: String { t("The project has been created. Close without adding members?", "Proyek sudah dibuat. Tutup tanpa menambahkan anggota?") }
    static var projectUpdatedSuccess: String { t("Project updated!", "Proyek berhasil diperbarui!") }
    static var projectCloseTitle: String { t("Close?", "Tutup?") }
    static var projectCloseConfirm: String { t("Yes, Close", "Ya, Tutup") }
    static var projectCodeShort: String { t("Code", "Kode") }
    static var projectStartDate: String { t("Start Date", "Tanggal Mulai") }
    static var projectCompletedOn: String { t("Completed On", "Selesai pada") }
    static var projectAdmin: String { t("Admin", "Admin") }
    static var projectCategory: String { t("Category", "Kategori") }
    static var projectAllocatedHours: String { t("Allocated Hours", "Jam Dialokasikan") }
    static var projectBudget: String { t("Budget", "Anggaran") }
    static var projectNoMembers: String { t("No Members Yet", "Belum Ada Anggota") }
    static var projectNoMilestones: String { t("No Milestones Yet", "Belum Ada Milestone") }
    static func projectMemberCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 Member" : "\(count) Members")", "\(count) Anggota")
    }
    static func projectMilestoneCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 Milestone" : "\(count) Milestones")", "\(count) Milestone")
    }
    static var approvalTitle: String { t("Approvals", "Persetujuan") }
    static var approvalSubtitle: String { t("Requests waiting for your approval", "Permintaan yang menunggu persetujuan Anda") }
    static var approvalPending: String { t("Pending", "Menunggu") }
    static var approvalHistory: String { t("History", "Riwayat") }
    static var approvalNoPending: String { t("No pending requests.", "Tidak ada permintaan yang menunggu.") }
    static var approvalNoHistory: String { t("No approval history yet.", "Belum ada riwayat persetujuan.") }
    static var approvalApprovedLabel: String { t("Approved", "Disetujui") }
    static var approvalRejectedLabel: String { t("Rejected", "Ditolak") }
    static var approvalApprove: String { t("Approve", "Setujui") }
    static var approvalReject: String { t("Reject", "Tolak") }
    static var approvalApproved: String { t("Request approved successfully.", "Permintaan berhasil disetujui.") }
    static var approvalApproveFailed: String { t("Failed to approve. Please try again.", "Gagal menyetujui. Coba lagi.") }
    static var approvalRejected: String { t("Request rejected successfully.", "Permintaan berhasil ditolak.") }
    static var approvalRejectFailed: String { t("Failed to reject. Please try again.", "Gagal menolak. Coba lagi.") }
    static var approvalRejectTitle: String { t("Reject Request", "Tolak Permintaan") }
    static var approvalRejectReasonLabel: String { t("Rejection reason (optional):", "Alasan penolakan (opsional):") }
    static var approvalRejectReasonHint: String { t("Enter reason...", "Masukkan alasan...") }
    static var approvalUnavailable: String { t("Approvals aren't available on the server yet. Please contact your admin.", "Fitur persetujuan belum tersedia di server. Hubungi admin.") }
    static var approvalLoadFailed: String { t("Couldn't load approvals. Check your connection and try again.", "Gagal memuat daftar persetujuan. Periksa koneksi lalu coba lagi.") }
    static var dashboard: String { t("Dashboard", "Dashboard") }
    static var dashboardNeedsApproval: String { t("Needs Approval", "Perlu Persetujuan") }
    static var dashboardNotifications: String { t("Notifications", "Notifikasi") }
    static var dashboardTask: String { t("Task", "Tugas") }
    static var dashboardTicket: String { t("Ticket", "Tiket") }
    static var dashboardSummary: String { t("Summary", "Ringkasan") }
    static var dashboardQuickAccess: String { t("Quick Access", "Akses Cepat") }
    static var dashboardRingDone: String { t("Tasks\ndone", "Tugas\nselesai") }
    static var dashboardRingToday: String { t("Tasks\ntoday", "Tugas\nhari ini") }
    static var dashboardTodayTasks: String { t("Today's Tasks", "Tugas Hari Ini") }
    static var dashboardSeeAll: String { t("See All", "Lihat Semua") }
    static var dashboardNoTodayTasks: String { t("No tasks due today", "Tidak ada tugas hari ini") }
    static var dashboardNoTodayTasksHint: String { t("Check My Tasks for other tasks.", "Cek Tugas Saya untuk tugas lainnya.") }
    static var dashboardTodayAllDone: String { t("All of today's tasks are done", "Semua tugas hari ini selesai") }
    static func dashboardTodayAllDoneHint(_ count: Int) -> String {
        t("\(count) completed. Nice work!", "\(count) tugas selesai. Kerja bagus!")
    }
    static var dashboardTasksLoadFailed: String { t("Couldn't load tasks", "Gagal memuat tugas") }
    static var dashboardPullToRetry: String { t("Pull down to try again.", "Tarik layar ke bawah untuk mencoba lagi.") }
    static func dashboardMoreItems(_ count: Int) -> String {
        t("+ \(count) more...", "+ \(count) lagi...")
    }
    static var dashboardDeadlineSoon: String { t("Upcoming Deadlines", "Deadline Dekat") }
    static var greetingMorning: String { t("Good Morning", "Selamat Pagi") }
    static var greetingAfternoon: String { t("Good Afternoon", "Selamat Siang") }
    static var greetingEvening: String { t("Good Evening", "Selamat Sore") }
    static var greetingNight: String { t("Good Night", "Selamat Malam") }
    static var defaultUserName: String { t("User", "Pengguna") }
    static var switchWorkspace: String { t("Switch Workspace", "Ganti Workspace") }
    static var noEntitiesAvailable: String { t("No workspaces available.", "Tidak ada workspace tersedia.") }
    static func featureComingSoon(_ feature: String) -> String {
        t("\(feature) — Coming soon", "\(feature) — Fitur segera hadir")
    }
    static var profile: String { t("My Profile", "Profil Saya") }
    static var profileDepartment: String { t("Department", "Departemen") }
    static var profileCompany: String { t("Company", "Perusahaan") }
    static var profileEmail: String { t("Email", "Email") }
    static var profileRole: String { t("Role", "Role") }
    static var profileLogoutNote: String { t("Logout from current active session", "Keluar dari sesi aktif saat ini") }
    static var profileAccountInfo: String { t("Account Info", "Informasi Akun") }
    static var changePassword: String { t("Change Password", "Ubah Password") }
    static var changePasswordIntro: String { t("Enter your current password, then choose a new one with at least 8 characters.", "Masukkan password saat ini, lalu buat password baru minimal 8 karakter.") }
    static var changePasswordCurrent: String { t("Current password", "Password saat ini") }
    static var changePasswordCurrentHint: String { t("Enter your current password", "Masukkan password saat ini") }
    static var changePasswordNew: String { t("New password", "Password baru") }
    static var changePasswordNewHint: String { t("At least 8 characters", "Minimal 8 karakter") }
    static var changePasswordConfirm: String { t("Confirm new password", "Ulangi password baru") }
    static var changePasswordConfirmHint: String { t("Re-enter the new password", "Ketik ulang password baru") }
    static var changePasswordCurrentRequired: String { t("Current password is required", "Password saat ini wajib diisi") }
    static var changePasswordNewRequired: String { t("New password is required", "Password baru wajib diisi") }
    static var changePasswordMinLength: String { t("New password must be at least 8 characters", "Password baru minimal 8 karakter") }
    static var changePasswordSameAsCurrent: String { t("New password must be different from the current one", "Password baru harus berbeda dari password saat ini") }
    static var changePasswordMismatch: String { t("Passwords do not match", "Konfirmasi password tidak cocok") }
    static var changePasswordSave: String { t("Save Password", "Simpan Password") }
    static var changePasswordSuccess: String { t("Password changed successfully", "Password berhasil diubah") }
    static var changePasswordFailed: String { t("Failed to change password. Please try again.", "Gagal mengubah password. Coba lagi.") }
    static var changePasswordUnavailable: String { t("Changing passwords isn't available on the server yet. Please contact your admin.", "Fitur ubah password belum tersedia di server. Hubungi admin.") }
    static var ticket: String { t("Ticket", "Tiket") }
    static var ticketOpen: String { t("Open", "Terbuka") }
    static var ticketInProgress: String { t("In Progress", "Diproses") }
    static var ticketDone: String { t("Done", "Selesai") }
    static var ticketNoTickets: String { t("No Tickets Yet", "Belum Ada Tiket") }
    static var ticketNoTicketsSubtitle: String { t("Created tickets will appear here.", "Tiket yang dibuat akan muncul di sini.") }
    static func ticketNoStatusTickets(_ status: String) -> String {
        t("No tickets with status \"\(status)\".", "Tidak ada tiket dengan status \"\(status)\".")
    }
    static var ticketCreate: String { t("Create New Ticket", "Buat Tiket Baru") }
    static func ticketCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 ticket" : "\(count) tickets")", "\(count) tiket")
    }
    static var ticketStatusOpen: String { t("Open", "Terbuka") }
    static var ticketStatusPending: String { t("Pending", "Menunggu") }
    static var ticketStatusOnProgress: String { t("In Progress", "Diproses") }
    static var ticketStatusReview: String { t("Review", "Ditinjau") }
    static var ticketStatusApproved: String { t("Approved", "Disetujui") }
    static var ticketStatusRejected: String { t("Rejected", "Ditolak") }
    static var ticketStatusResolved: String { t("Resolved", "Terselesaikan") }
    static var ticketStatusClosed: String { t("Closed", "Ditutup") }
    static var ticketPriorityLow: String { t("Low", "Rendah") }
    static var ticketPriorityMedium: String { t("Medium", "Sedang") }
    static var ticketPriorityHigh: String { t("High", "Tinggi") }
    static var ticketPriorityUrgent: String { t("Urgent", "Mendesak") }
    static var ticketDetailTitle: String { t("Ticket Detail", "Detail Tiket") }
    static var ticketInfoSection: String { t("Ticket Info", "Info Tiket") }
    static var ticketPriorityField: String { t("Priority", "Prioritas") }
    static var ticketGroup: String { t("Group", "Grup") }
    static var ticketAgent: String { t("Agent", "Agen") }
    static var ticketType: String { t("Type", "Tipe") }
    static var ticketChannel: String { t("Channel", "Kanal") }
    static var ticketRequester: String { t("Requester", "Pemohon") }
    static var ticketCreatedAt: String { t("Created", "Dibuat") }
    static var ticketNoAgent: String { t("Unassigned", "Belum ditugaskan") }
    static var ticketLoadFailed: String { t("Failed to load ticket.", "Gagal memuat tiket.") }
    static var ticketReplies: String { t("Replies", "Balasan") }
    static var ticketRepliesEmpty: String { t("No replies yet", "Belum ada balasan") }
    static var ticketRepliesEmptyDesc: String { t("Start the conversation by writing the first reply.", "Mulai percakapan dengan menulis balasan pertama.") }
    static var ticketReplyHint: String { t("Write a reply...", "Tulis balasan...") }
    static var ticketReplySend: String { t("Send", "Kirim") }
    static var ticketReplySent: String { t("Reply sent", "Balasan terkirim") }
    static var ticketReplyFailed: String { t("Failed to send reply", "Gagal mengirim balasan") }
    static var ticketReplyEmptyValidation: String { t("Reply cannot be empty", "Balasan tidak boleh kosong") }
    static var ticketReplyEdit: String { t("Edit Reply", "Edit Balasan") }
    static var ticketReplyDelete: String { t("Delete Reply", "Hapus Balasan") }
    static var ticketReplyDeleteConfirm: String { t("Delete this reply?", "Hapus balasan ini?") }
    static var ticketReplyUpdated: String { t("Reply updated", "Balasan diperbarui") }
    static var ticketReplyDeleted: String { t("Reply deleted", "Balasan dihapus") }
    static var ticketReplyEdited: String { t("edited", "diedit") }
    static var ticketChangeStatus: String { t("Change Status", "Ubah Status") }
    static var ticketStatusUpdated: String { t("Status updated", "Status diperbarui") }
    static var ticketStatusUpdateFailed: String { t("Failed to update status", "Gagal mengubah status") }
    static var ticketTags: String { t("Tags", "Tag") }
    static var ticketTagsEmpty: String { t("No tags", "Belum ada tag") }
    static var ticketAddTag: String { t("Add Tag", "Tambah Tag") }
    static var ticketSelectTags: String { t("Select Tags", "Pilih Tag") }
    static var ticketTagAdded: String { t("Tags added", "Tag ditambahkan") }
    static var ticketTagRemoved: String { t("Tag removed", "Tag dihapus") }
    static var ticketTagFailed: String { t("Failed to update tags", "Gagal memperbarui tag") }
    static var ticketNoTagCatalog: String { t("No tags available", "Tidak ada tag tersedia") }
    static var ticketSaveTags: String { t("Save", "Simpan") }
    static var ticketFormTitle: String { t("Create Ticket", "Buat Tiket") }
    static var ticketFormEditTitle: String { t("Edit Ticket", "Edit Tiket") }
    static var ticketUpdated: String { t("Ticket updated", "Tiket diperbarui") }
    static var ticketUpdateFailed: String { t("Failed to update ticket", "Gagal memperbarui tiket") }
    static var ticketFormSave: String { t("Save Changes", "Simpan Perubahan") }
    static var ticketSubject: String { t("Subject", "Subjek") }
    static var ticketSubjectHint: String { t("Briefly describe the issue...", "Jelaskan masalah secara singkat...") }
    static var ticketMessage: String { t("Message", "Pesan") }
    static var ticketMessageHint: String { t("Describe the issue / your first message...", "Jelaskan masalah / pesan pertama Anda...") }
    static var ticketMessageRequired: String { t("Message is required", "Pesan wajib diisi") }
    static var ticketReplyFirstFailed: String { t("Ticket created, but the first message failed to send. Please resend.", "Tiket dibuat, tapi pesan pertama gagal terkirim. Silakan kirim ulang.") }
    static var ticketSelectGroup: String { t("Select group", "Pilih grup") }
    static var ticketSelectAgent: String { t("Select agent", "Pilih agen") }
    static var ticketSelectType: String { t("Select type", "Pilih tipe") }
    static var ticketSelectChannel: String { t("Select channel", "Pilih kanal") }
    static var ticketAgentPickGroupFirst: String { t("Select a group first", "Pilih grup dulu") }
    static var ticketFormSubmit: String { t("Create Ticket", "Buat Tiket") }
    static var ticketCreated: String { t("Ticket created", "Tiket berhasil dibuat") }
    static var ticketCreateFailed: String { t("Failed to create ticket", "Gagal membuat tiket") }
    static var ticketSubjectRequired: String { t("Subject is required", "Subjek wajib diisi") }
    static var ticketGroupRequired: String { t("Please select a group", "Silakan pilih grup") }
    static var ticketAgentRequired: String { t("Please select an agent", "Silakan pilih agen") }
    static var ticketNoOptions: String { t("No options available", "Tidak ada pilihan") }
    static var ticketPickerNone: String { t("None", "Tidak ada") }
    static var ticketOptional: String { t("Optional", "Opsional") }
    static var finance: String { t("Finance", "Keuangan") }
    static var financeNoBills: String { t("No Bills Yet", "Belum Ada Tagihan") }
    static var financeNoBillsSubtitle: String { t("Project bills will appear here.", "Tagihan proyek akan tampil di sini.") }
    static var financeNoReports: String { t("No Reports Yet", "Belum Ada Laporan") }
    static var financeNoReportsSubtitle: String { t("Financial reports will appear here.", "Laporan keuangan akan tampil di sini.") }
    static var financeTotalBudget: String { t("Total Budget", "Total Anggaran") }
    static var financeUsed: String { t("Used", "Terpakai") }
    static var financeRemaining: String { t("Remaining", "Sisa") }
    static var financeProjectSummary: String { t("Project Summary", "Ringkasan Proyek") }
    static var financeNoData: String { t("No Data Yet", "Belum Ada Data") }
    static var financeNoDataSubtitle: String { t("Financial data per project will appear here.", "Data keuangan per proyek akan tampil di sini.") }
    static var financeSummary: String { t("Summary", "Ringkasan") }
    static var financeBills: String { t("Bills", "Tagihan") }
    static var financeReports: String { t("Reports", "Laporan") }
    static var financeAdvance: String { t("Advance", "Advance") }
    static var financeSettlement: String { t("Settlement", "Settlement") }
    static var financeReimbursement: String { t("Reimbursement", "Reimbursement") }
    static var financeReimburseShort: String { t("Reimburse", "Reimburse") }
    static var financePettyCash: String { t("Petty Cash", "Petty Cash") }
    static var financeModuleComingSoon: String { t("In Preparation", "Sedang Disiapkan") }
    static var financeModuleComingSoonSubtitle: String { t("This feature is not available in the mobile app yet. Please use Aglift on the web for now.", "Fitur ini belum tersedia di aplikasi mobile. Untuk sementara, gunakan Aglift versi web.") }
    static var settlementSearchHint: String { t("Search code or advance...", "Cari kode atau advance...") }
    static func settlementCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 settlement" : "\(count) settlements")", "\(count) settlement")
    }
    static var settlementEmpty: String { t("No settlements yet", "Belum ada settlement") }
    static var settlementEmptyHint: String { t("Settle a paid advance by tapping +.", "Selesaikan advance yang sudah dibayar dengan menekan +.") }
    static var settlementEmptyFiltered: String { t("No settlements match this filter", "Tidak ada settlement dengan filter ini") }
    static var settlementLoadFailed: String { t("Couldn't load settlements.", "Gagal memuat settlement.") }
    static var settlementDetailLoadFailed: String { t("Couldn't load this settlement.", "Gagal memuat settlement ini.") }
    static var settlementStatusDraft: String { t("Draft", "Draft") }
    static var settlementStatusActive: String { t("Submitted", "Diajukan") }
    static var settlementStatusOnProgress: String { t("In Progress", "Diproses") }
    static var settlementStatusApproved: String { t("Approved", "Disetujui") }
    static var settlementStatusRejected: String { t("Rejected", "Ditolak") }
    static var settlementStatusPaid: String { t("Paid", "Dibayar") }
    static var settlementStatusDone: String { t("Done", "Selesai") }
    static var settlementNew: String { t("New Settlement", "Settlement Baru") }
    static var settlementPickAdvance: String { t("Choose an advance", "Pilih advance") }
    static var settlementPickAdvanceHint: String { t("Paid advances that haven't been settled yet.", "Advance yang sudah dibayar dan belum diselesaikan.") }
    static var settlementNoAdvance: String { t("No advance to settle", "Tidak ada advance yang perlu diselesaikan") }
    static var settlementNoAdvanceHint: String { t("Advances appear here once they've been paid.", "Advance muncul di sini setelah dibayar.") }
    static var settlementCreateFailed: String { t("Couldn't create the settlement.", "Gagal membuat settlement.") }
    static var settlementAdvance: String { t("Advance", "Advance") }
    static var settlementAdvanceAmount: String { t("Advance amount", "Nilai advance") }
    static var settlementActualAmount: String { t("Actual spending", "Realisasi") }
    static var settlementRefund: String { t("To return", "Dikembalikan") }
    static var settlementShortfall: String { t("To be reimbursed", "Kekurangan dibayar") }
    static var settlementBalanced: String { t("Balanced", "Pas") }
    static var settlementDetails: String { t("Spending details", "Rincian pengeluaran") }
    static var settlementAddDetail: String { t("Add", "Tambah") }
    static var settlementNoDetails: String { t("No details yet", "Belum ada rincian") }
    static var settlementNoDetailsHint: String { t("Add every receipt or expense paid from this advance.", "Tambahkan setiap nota atau pengeluaran yang dibayar dari advance ini.") }
    static var settlementDetailFormAdd: String { t("Add detail", "Tambah rincian") }
    static var settlementDetailFormEdit: String { t("Edit Detail", "Edit Rincian") }
    static var settlementDetailCategory: String { t("Category", "Kategori") }
    static var settlementDetailRemarks: String { t("Description", "Keterangan") }
    static var settlementDetailRemarksHint: String { t("e.g. Hotel 2 nights", "mis. Hotel 2 malam") }
    static var settlementDetailAmount: String { t("Amount", "Jumlah") }
    static var settlementDetailDate: String { t("Date", "Tanggal") }
    static var settlementDetailCategoryRequired: String { t("Choose a category", "Pilih kategori") }
    static var settlementDetailRemarksRequired: String { t("Enter a description", "Isi keterangan") }
    static var settlementDetailAmountRequired: String { t("Enter an amount greater than 0", "Isi jumlah lebih dari 0") }
    static var settlementDetailDateRequired: String { t("Choose a date", "Pilih tanggal") }
    static var settlementDetailSaved: String { t("Detail saved.", "Rincian tersimpan.") }
    static var settlementDetailDeleted: String { t("Detail deleted.", "Rincian dihapus.") }
    static var settlementDetailDeleteConfirm: String { t("Delete this detail?", "Hapus rincian ini?") }
    static var settlementCategoriesFailed: String { t("Couldn't load categories.", "Gagal memuat kategori.") }
    static var settlementSubmit: String { t("Submit", "Ajukan") }
    static var settlementSubmitTitle: String { t("Submit settlement?", "Ajukan settlement?") }
    static var settlementSubmitMessage: String { t("It will be sent for approval and can no longer be edited.", "Settlement akan dikirim untuk persetujuan dan tidak bisa diubah lagi.") }
    static var settlementNote: String { t("Note (optional)", "Catatan (opsional)") }
    static var settlementSubmitted: String { t("Settlement submitted for approval.", "Settlement diajukan untuk persetujuan.") }
    static var settlementSubmitNeedsDetail: String { t("Add at least one detail before submitting.", "Tambahkan minimal satu rincian sebelum mengajukan.") }
    static var settlementDeleteConfirm: String { t("Delete this draft settlement?", "Hapus draft settlement ini?") }
    static var settlementDeleted: String { t("Settlement deleted.", "Settlement dihapus.") }
    static var settlementCopy: String { t("Copy as new draft", "Salin jadi draft baru") }
    static var settlementCopied: String { t("Copied into a new draft.", "Disalin menjadi draft baru.") }
    static var settlementActionDone: String { t("Approval processed.", "Persetujuan diproses.") }
    static var settlementActionFailed: String { t("Action failed. Please try again.", "Aksi gagal. Coba lagi.") }
    static var settlementAwaitingApproval: String { t("Waiting for approval", "Menunggu persetujuan") }
    static func settlementCreatedOn(_ date: String) -> String {
        t("Created \(date)", "Dibuat \(date)")
    }
    static var settlementCopiedFrom: String { t("Copy of a rejected settlement", "Salinan dari settlement yang ditolak") }
    static var more: String { t("More", "Lainnya") }
    static var moreProjectSubtitle: String { t("Manage projects, sprints, and team progress.", "Kelola proyek, sprint, dan progres tim Anda.") }
    static var moreTicketSubtitle: String { t("Create and track request or incident tickets.", "Buat dan pantau tiket permintaan atau insiden.") }
    static var moreFinanceSubtitle: String { t("Monitor budgets, bills, and financial reports.", "Pantau anggaran, tagihan, dan laporan keuangan.") }
    static var moreOther: String { t("Other", "Lainnya") }
    static var moreOtherSubtitle: String { t("Quick access to other features.", "Akses cepat ke fitur-fitur lainnya.") }
    static var moreSectionWork: String { t("Work", "Pekerjaan") }
    static var moreSectionFinance: String { t("Finance", "Keuangan") }
    static var moreSectionAccount: String { t("Account", "Akun") }
    static var emailDetail: String { t("Email Detail", "Detail Email") }
    static func entityHello(_ name: String) -> String {
        t("Hello, \(name)!", "Halo, \(name)!")
    }
    static var entityGreeting: String { t("Hello,", "Halo,") }
    static var dialogConfirm: String { t("Confirmation", "Konfirmasi") }
    static var dialogCancel: String { t("Cancel", "Batal") }
    static var settingsTitle: String { t("Settings", "Pengaturan") }
    static var infoSectionTitle: String { t("Help & Information", "Bantuan & Informasi") }
    static var faqTitle: String { t("FAQ", "FAQ") }
    static var privacyPolicy: String { t("Privacy Policy", "Kebijakan Privasi") }
    static var termsConditions: String { t("Terms & Conditions", "Syarat & Ketentuan") }
    static var infoComingSoonSubtitle: String { t("This content is being prepared and will be available soon.", "Konten ini sedang disiapkan dan akan segera tersedia.") }
    static var settingsLanguage: String { t("Language", "Bahasa") }
    static var settingsLanguageSystem: String { t("System Default", "Ikut Perangkat") }
    static var settingsLanguageIndonesian: String { t("Indonesian", "Indonesia") }
    static var settingsLanguageEnglish: String { t("English", "English") }
    static var settingsTheme: String { t("Dark Mode", "Mode Gelap") }
    static var settingsAppearance: String { t("Appearance", "Tampilan") }
    static var settingsThemeSystem: String { t("Follow system", "Ikuti sistem") }
    static var settingsThemeLight: String { t("Light", "Terang") }
    static var settingsThemeDark: String { t("Dark", "Gelap") }
    static var editProfile: String { t("Edit Profile", "Edit Profil") }
    static var subTasksTitle: String { t("Subtasks", "Subtugas") }
    static var subTaskAdd: String { t("Add", "Tambah") }
    static var subTaskAddTitle: String { t("Add Subtask", "Tambah Subtugas") }
    static var subTaskAddChild: String { t("Add sub-item", "Tambah sub-item") }
    static var subTaskAddChildHint: String { t("Add sub-item...", "Tambah sub-item...") }
    static var subTaskTitleHint: String { t("Subtask title...", "Judul subtugas...") }
    static var subTaskTitleFieldHint: String { t("Subtask title", "Judul subtugas") }
    static var subTaskEdit: String { t("Edit Subtask", "Edit Subtugas") }
    static var subTaskDelete: String { t("Delete Subtask", "Hapus Subtugas") }
    static func subTaskDeleteConfirm(_ title: String) -> String {
        t("Delete subtask \"\(title)\"?", "Hapus subtugas \"\(title)\"?")
    }
    static var subTaskEmpty: String { t("No subtasks yet", "Belum ada subtugas") }
    static var subTaskFilterActive: String { t("Active", "Aktif") }
    static var subTaskFilterCompleted: String { t("Done", "Selesai") }
    static var subTaskDescription: String { t("Description", "Deskripsi") }
    static var subTaskDescriptionHint: String { t("Add subtask description (optional)...", "Tambahkan deskripsi subtugas (opsional)...") }
    static var subTaskAddMembers: String { t("Members *", "Anggota *") }
    static var subTaskMemberRequired: String { t("Select at least 1 member for this subtask.", "Pilih minimal 1 anggota untuk subtugas ini.") }
    static var subTaskNoMembers: String { t("No members available", "Tidak ada anggota tersedia") }
    static var subTaskSelectAll: String { t("Select all", "Pilih semua") }
    static var subTaskActionEdit: String { t("Edit", "Edit") }
    static var subTaskSectionMembers: String { t("Members", "Anggota") }
    static var subTaskSectionDates: String { t("Dates", "Tanggal") }
    static var subTaskAddedBy: String { t("Added by", "Ditambahkan oleh") }
    static var subTaskDateDue: String { t("Deadline", "Deadline") }
    static var subTaskPickDate: String { t("Pick date", "Pilih tanggal") }
    static var subTaskFinishChildrenFirst: String { t("Finish all sub-items under it first.", "Selesaikan dulu semua sub-item di bawahnya.") }
    static var reactionLike: String { t("Like", "Suka") }
    static var reactionDislike: String { t("Dislike", "Tidak Suka") }
    static func reactionLikedByCount(_ count: Int) -> String {
        t("Liked by \(count)", "Disukai \(count) orang")
    }
    static func reactionDislikedByCount(_ count: Int) -> String {
        t("Disliked by \(count)", "Tidak disukai \(count) orang")
    }
    static var reactionNoReactions: String { t("No reactions yet.", "Belum ada reaksi.") }
    static var reactionLoadFailed: String { t("Failed to load. Tap to retry.", "Gagal memuat. Ketuk untuk coba lagi.") }
    static var taskProjectStepLabel: String { t("Project", "Proyek") }
    static var taskProjectStep: String { t("Project & Milestone", "Proyek & Milestone") }
    static var taskProjectStepSubtitle: String { t("Optional. Link this task to a project and milestone.", "Opsional. Tautkan tugas ini ke proyek dan milestone yang sesuai.") }
    static var taskProjectLabel: String { t("Project", "Proyek") }
    static var taskProjectPlaceholder: String { t("Select project...", "Pilih proyek...") }
    static var taskProjectSearch: String { t("Search project...", "Cari proyek...") }
    static var taskProjectNotFound: String { t("No projects found.", "Proyek tidak ditemukan.") }
    static var taskProjectLoading: String { t("Loading projects...", "Memuat proyek...") }
    static var taskMilestoneLabel: String { t("Milestone", "Milestone") }
    static var taskMilestoneRequired: String { t("Select a milestone for the selected project.", "Pilih milestone untuk proyek yang dipilih.") }
    static var taskMilestoneLoading: String { t("Loading milestones...", "Memuat milestone...") }
    static var taskMilestoneNone: String { t("No milestones for this project.", "Tidak ada milestone untuk proyek ini.") }
    static var reload: String { t("Reload", "Muat Ulang") }
    static var tabDetail: String { t("Detail", "Detail") }
    static var tabSubTasks: String { t("Subtasks", "Subtugas") }
    static var tabActivity: String { t("Activity", "Aktivitas") }
    static var tabFiles: String { t("Files", "File") }
    static var filesEmpty: String { t("No Files Yet", "Belum Ada File") }
    static var filesEmptyDesc: String { t("Attach files or external links to this task.", "Lampirkan file atau link eksternal ke tugas ini.") }
    static var filesAddLink: String { t("Add Link", "Tambah Link") }
    static var filesExternalLink: String { t("External Link", "Link Eksternal") }
    static var filesLinkUrl: String { t("URL", "URL") }
    static var filesLinkUrlHint: String { t("https://...", "https://...") }
    static var filesLinkName: String { t("Display Name", "Nama Tampilan") }
    static var filesLinkNameHint: String { t("File or link name...", "Nama file atau link...") }
    static var filesDescription: String { t("Description (optional)", "Deskripsi (opsional)") }
    static var filesDescriptionHint: String { t("Add a description...", "Tambahkan deskripsi...") }
    static var filesUploadedBy: String { t("Uploaded by", "Diunggah oleh") }
    static var filesDeleteConfirm: String { t("Delete this file?", "Hapus file ini?") }
    static var filesErrorDelete: String { t("Failed to delete file.", "Gagal menghapus file.") }
    static var filesErrorAddLink: String { t("Failed to add link.", "Gagal menambahkan link.") }
    static var filesValidationUrl: String { t("URL cannot be empty.", "URL tidak boleh kosong.") }
    static var filesValidationName: String { t("Name cannot be empty.", "Nama tidak boleh kosong.") }
    static var filesAddAttachment: String { t("Add Attachment", "Tambah Lampiran") }
    static var filesAddFile: String { t("Upload File", "Unggah File") }
    static var filesStatusQueued: String { t("Queued", "Mengantre") }
    static var filesStatusFailed: String { t("Failed", "Gagal") }
    static var filesOpening: String { t("Opening file...", "Membuka file...") }
    static var filesOpenError: String { t("Cannot open file.", "Tidak dapat membuka file.") }
    static var filesUploading: String { t("Uploading files...", "Mengunggah file...") }
    static func filesUploadSuccess(_ success: Int, _ total: Int) -> String {
        t("\(success) of \(total == 1 ? "1 file" : "\(total) files") uploaded", "\(success) dari \(total) file berhasil diunggah")
    }
    static var filesEmptySubTask: String { t("No attachments yet", "Belum ada lampiran") }
    static var filesEmptySubTaskDesc: String { t("Attach files to this subtask.", "Lampirkan file ke subtugas ini.") }
    static var filesPickGallery: String { t("Pick from Gallery", "Pilih dari Galeri") }
    static var filesPickGalleryDesc: String { t("Photos and images", "Foto dan gambar") }
    static var filesPickFiles: String { t("Pick from Files", "Pilih File") }
    static var filesPickFilesDesc: String { t("Documents, PDF, and more", "Dokumen, PDF, dan lainnya") }
    static var filesAddLinkExt: String { t("Add External Link", "Tambah Link Eksternal") }
    static var filesAddLinkExtDesc: String { t("URL / link", "URL / tautan") }
    static var taskStatusLabel: String { t("Status", "Status") }
    static var editTaskTitleSection: String { t("Task Title", "Judul Tugas") }
    static var editTaskTitleHint: String { t("Task title...", "Judul tugas...") }
    static var editTaskPriority: String { t("Priority", "Prioritas") }
    static var editTaskSchedule: String { t("Schedule", "Jadwal") }
    static var editTaskDescHint: String { t("Add description...", "Tambahkan deskripsi...") }
    static var editTaskCategory: String { t("Category", "Kategori") }
    static var editTaskCategoryHint: String { t("Select category...", "Pilih kategori...") }
    static var editTaskCategorySearch: String { t("Search category...", "Cari kategori...") }
    static var editTaskCategoryNone: String { t("No category", "Tidak ada kategori") }
    static var editTaskLabelHint: String { t("Select label...", "Pilih label...") }
    static var editTaskLabelAddMore: String { t("Add more labels...", "Tambah label lain...") }
    static var editTaskLabelSearch: String { t("Search label...", "Cari label...") }
    static var editTaskMembers: String { t("Members", "Anggota") }
    static var editTaskMembersSearch: String { t("Search members...", "Cari anggota...") }
    static var editTaskMembersAdd: String { t("Add", "Tambah") }
    static var editTaskMembersClose: String { t("Close", "Tutup") }
    static var editTaskMembersAllAdded: String { t("All users already added.", "Semua pengguna sudah ditambahkan.") }
    static var editTaskMembersUserNotFound: String { t("User not found.", "Pengguna tidak ditemukan.") }
    static var editTaskSaveSuccess: String { t("Task updated successfully.", "Tugas berhasil diperbarui.") }
    static var editTaskSaveFailed: String { t("Failed to save changes.", "Gagal menyimpan perubahan.") }
    static var editTaskTitleEmpty: String { t("Task title cannot be empty.", "Judul tugas tidak boleh kosong.") }
    static var editTaskNoLabel: String { t("No labels yet.", "Belum ada label.") }
    static var editTaskNoMember: String { t("No members yet.", "Belum ada anggota.") }
    static var editTaskCategoryNotFound: String { t("Category not found.", "Kategori tidak ditemukan.") }
    static var editTaskLabelTitle: String { t("Select Label", "Pilih Label") }
    static var editTaskLabelNotFound: String { t("Label not found.", "Label tidak ditemukan.") }
    static var taskFormDiscardConfirm: String { t("The task that was already created will be permanently deleted.", "Tugas yang sudah dibuat akan dihapus secara permanen.") }
    static var labelLoading: String { t("Loading labels...", "Memuat label...") }
    static var labelEmpty: String { t("No labels available.", "Belum ada label tersedia.") }
    static var labelNotFound: String { t("Label not found.", "Label tidak ditemukan.") }
    static var entitySelectTitle: String { t("Select Workspace", "Pilih Workspace") }
    static var entitySelectSubtitle: String { t("Select the company you want to access.", "Pilih perusahaan yang ingin Anda akses.") }
    static var entityLoadFailed: String { t("Failed to load workspaces", "Gagal memuat workspace") }
    static var entityEmpty: String { t("No workspaces", "Tidak ada workspace") }
    static var entityEmptyDesc: String { t("Your account is not linked to any workspace.", "Akun Anda belum terhubung ke workspace mana pun.") }
    static var inboxSynologyNotConfigured: String { t("Open in Synology Mail — not configured yet", "Buka di Synology Mail — belum dikonfigurasi") }
    static var inboxSynology: String { t("Synology", "Synology") }
    static func inboxAttachmentCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 Attachment" : "\(count) Attachments")", "\(count) Lampiran")
    }
    static var taskProjectSkipHint: String { t("If no project, tap \"Skip\". Members in the next step will be loaded from all available users.", "Jika tidak ada proyek, tekan \"Lewati\". Anggota di langkah berikutnya akan diambil dari semua pengguna yang tersedia.") }
    static var taskMemberAutoAdd: String { t("You will be automatically added as a member.", "Anda akan otomatis ditambahkan sebagai anggota.") }
    static func taskMemberFromProject(_ projectName: String) -> String {
        t("Showing members from project \"\(projectName)\".", "Menampilkan anggota dari proyek \"\(projectName)\".")
    }
    static func taskDateOutsideMilestone(_ range: String) -> String {
        t("Task dates outside milestone range (\(range)). Go back to Step 1 to adjust.", "Tanggal tugas di luar rentang milestone (\(range)). Kembali ke Langkah 1 untuk menyesuaikan.")
    }
    static func taskDoneOn(_ date: String) -> String {
        t("Done \(date)", "Selesai \(date)")
    }
    static func subTaskViewAll(_ count: Int) -> String {
        t("\(count == 1 ? "View 1 subtask" : "View all \(count) subtasks")", "Lihat semua \(count) subtugas")
    }
    static var editTaskSheetTitle: String { t("Edit Task", "Edit Tugas") }
    static var taskDetailFallbackTitle: String { t("Task Detail", "Detail Tugas") }
    static var taskMarkComplete: String { t("Mark as complete", "Tandai sebagai selesai") }
    static var taskRequirementsLabel: String { t("To complete:", "Untuk menyelesaikan:") }
    static var taskRequirementsFirst: String { t("Finish the listed requirements first", "Penuhi dulu syarat yang tercantum") }
    static func taskRequirementDependency(_ task: String) -> String {
        t("Waiting for “\(task)”", "Menunggu tugas “\(task)” selesai")
    }
    static var taskRequirementFile: String { t("Attach at least 1 file", "Lampirkan minimal 1 file") }
    static func taskRequirementSubTasks(_ done: Int, _ total: Int) -> String {
        t("\(done) of \(total) subtasks done", "\(done) dari \(total) subtugas selesai")
    }
    static func taskCompletedOn(_ date: String) -> String {
        t("Completed \(date)", "Diselesaikan \(date)")
    }
    static var taskCompletedTitle: String { t("This task is completed", "Tugas ini sudah selesai") }
    static var taskCompletedLockNote: String { t("Files, subtasks, comments and notes are locked until it is reopened.", "File, subtugas, komentar, dan catatan terkunci sampai tugas dibuka kembali.") }
    static var taskReopen: String { t("Reopen", "Buka kembali") }
    static var taskLockedHint: String { t("Locked — this task is completed.", "Terkunci — tugas ini sudah selesai.") }
    static var taskMenuDuplicate: String { t("Duplicate", "Duplikat") }
    static var taskMenuDelete: String { t("Delete Task", "Hapus Tugas") }
    static var taskDeleteDialogTitle: String { t("Delete Task?", "Hapus Tugas?") }
    static var taskDeleteDialogContent: String { t("This task will be permanently deleted. This action cannot be undone.", "Tugas ini akan dihapus secara permanen. Tindakan ini tidak dapat dibatalkan.") }
    static var taskDeleteSuccess: String { t("Task deleted successfully.", "Tugas berhasil dihapus.") }
    static var taskDeleteFailed: String { t("Failed to delete task. Please try again.", "Gagal menghapus tugas. Coba lagi.") }
    static var taskDuplicateSuccess: String { t("Task duplicated successfully.", "Tugas berhasil diduplikat.") }
    static var taskDuplicateFailed: String { t("Failed to duplicate task. Please try again.", "Gagal menduplikat tugas. Coba lagi.") }
    static var filterAll: String { t("All", "Semua") }
    static var filterApply: String { t("Apply Filter", "Terapkan Filter") }
    static var filterReset: String { t("Reset", "Reset") }
    static var filterDeadlineRange: String { t("Deadline Date Range", "Rentang Tanggal Deadline") }
    static var filterPickDate: String { t("Pick date", "Pilih tanggal") }
    static var filterTitle: String { t("Filter & Sort", "Filter & Urutkan") }
    static func filterActiveCount(_ count: Int) -> String {
        t("\(count) active", "\(count) aktif")
    }
    static var filterSortCreatedAt: String { t("Created Date", "Tanggal Dibuat") }
    static var filterSortDueDate: String { t("Deadline", "Deadline") }
    static var filterSortHeading: String { t("Title (A–Z)", "Judul (A–Z)") }
    static func filterPriorityActive(_ label: String) -> String {
        t("Priority: \(label)", "Prioritas: \(label)")
    }
    static func filterFromDate(_ date: String) -> String {
        t("From \(date)", "Dari \(date)")
    }
    static func filterToDate(_ date: String) -> String {
        t("To \(date)", "S/d \(date)")
    }
    static func filterCategoryId(_ id: Int) -> String {
        t("Category #\(id)", "Kategori #\(id)")
    }
    static var filterSortNewestShort: String { t("Newest", "Terbaru") }
    static var yesterday: String { t("Yesterday", "Kemarin") }
    static var timeJustNow: String { t("Just now", "Baru saja") }
    static func timeMinutesAgo(_ count: Int) -> String {
        t("\(count) min ago", "\(count) mnt lalu")
    }
    static func timeHoursAgo(_ count: Int) -> String {
        t("\(count) hr ago", "\(count) jam lalu")
    }
    static func timeDaysAgo(_ count: Int) -> String {
        t("\(count == 1 ? "1 day ago" : "\(count) days ago")", "\(count) hari lalu")
    }
    static var inboxTitle: String { t("Inbox", "Kotak Masuk") }
    static var inboxNoUnread: String { t("No unread emails", "Tidak ada email belum dibaca") }
    static func inboxUnreadCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 unread email" : "\(count) unread emails")", "\(count) email belum dibaca")
    }
    static var projectEdit: String { t("Edit Project", "Edit Proyek") }
    static var projectDelete: String { t("Delete Project", "Hapus Proyek") }
    static var projectDeleteConfirmTitle: String { t("Delete Project?", "Hapus Proyek?") }
    static var projectDeleteConfirmBody: String { t("This action cannot be undone. All project data, tasks, and milestones will be permanently deleted.", "Tindakan ini tidak dapat dibatalkan. Semua data proyek, tugas, dan milestone akan dihapus permanen.") }
    static var projectDeleteSuccess: String { t("Project deleted successfully.", "Proyek berhasil dihapus.") }
    static var projectDeleteFailure: String { t("Failed to delete project.", "Gagal menghapus proyek.") }
    static var projectDuplicate: String { t("Duplicate Project", "Duplikat Proyek") }
    static var projectDuplicateTitle: String { t("Duplicate Options", "Opsi Duplikat") }
    static var projectDuplicateSubtitle: String { t("Choose what to copy into the new project.", "Pilih data yang ingin disalin ke proyek baru.") }
    static var projectCopyMembers: String { t("Copy Members", "Salin Anggota") }
    static var projectCopyMilestones: String { t("Copy Milestones", "Salin Milestone") }
    static var projectCopyTasks: String { t("Copy Tasks", "Salin Tugas") }
    static var projectCopySubtasks: String { t("Copy Subtasks", "Salin Subtugas") }
    static var projectCopyTaskMembers: String { t("Copy Task Members", "Salin Anggota Tugas") }
    static var projectCopyTaskNotes: String { t("Copy Task Notes", "Salin Catatan Tugas") }
    static var projectCopyTaskComments: String { t("Copy Task Comments", "Salin Komentar Tugas") }
    static var projectDuplicateSuccess: String { t("Project duplicated successfully!", "Proyek berhasil diduplikat!") }
    static var projectDuplicateFailure: String { t("Failed to duplicate project.", "Gagal menduplikat proyek.") }
    static var projectDuplicating: String { t("Duplicating project...", "Menduplikat proyek...") }
    static var projectProgress: String { t("Progress", "Progres") }
    static var projectOverdueMessage: String { t("Project is past the deadline", "Proyek sudah melewati deadline") }
    static var projectSummaryLabel: String { t("Summary", "Ringkasan") }
    static var projectNotesLabel: String { t("Notes", "Catatan") }
    static var projectNoDeadline: String { t("No Deadline", "Tanpa Deadline") }
    static var projectCollabDesc: String { t("Add team members to start collaborating.", "Tambahkan anggota tim untuk mulai berkolaborasi.") }
    static var projectMilestoneDesc: String { t("Milestones help you track project progress periodically.", "Milestone membantu Anda memantau progres proyek secara berkala.") }
    static var projectMilestoneLate: String { t("Late", "Terlambat") }
    static var projectToday: String { t("Today", "Hari ini") }
    static func projectDaysLeft(_ count: Int) -> String {
        t("\(count == 1 ? "1 day left" : "\(count) days left")", "\(count) hari lagi")
    }
    static func projectDaysLate(_ count: Int) -> String {
        t("\(count == 1 ? "1 day late" : "\(count) days late")", "\(count) hari terlambat")
    }
    static func projectMilestoneMoreCount(_ count: Int) -> String {
        t("\(count == 1 ? "+1 more milestone" : "+\(count) more milestones")", "+\(count) milestone lainnya")
    }
    static func projectMilestoneCompleted(_ completed: Int, _ total: Int) -> String {
        t("\(completed)/\(total) done", "\(completed)/\(total) selesai")
    }
    static var projectDiscussion: String { t("Discussion", "Diskusi") }
    static var projectDiscussionEmpty: String { t("No Discussion Yet", "Belum Ada Diskusi") }
    static var projectDiscussionEmptyDesc: String { t("Start a discussion with your project team.", "Mulai diskusi dengan tim proyek Anda.") }
    static var projectOverview: String { t("Overview", "Ikhtisar") }
    static var hoursUnit: String { t("hrs", "jam") }
    static var discussionCreateTitle: String { t("Create Discussion", "Buat Diskusi") }
    static var discussionEditTitle: String { t("Edit Discussion", "Edit Diskusi") }
    static var discussionTitleLabel: String { t("Title", "Judul") }
    static var discussionTitleHint: String { t("Discussion title...", "Judul diskusi...") }
    static var discussionCategoryLabel: String { t("Category", "Kategori") }
    static var discussionCategoryHint: String { t("Select category", "Pilih kategori") }
    static var discussionDeleteConfirm: String { t("Delete this discussion?", "Hapus diskusi ini?") }
    static var discussionAllCategories: String { t("All", "Semua") }
    static var discussionNoReplies: String { t("No Replies Yet", "Belum Ada Balasan") }
    static var discussionNoRepliesDesc: String { t("Be the first to reply to this discussion.", "Jadilah yang pertama membalas diskusi ini.") }
    static var discussionReplyHint: String { t("Write a reply...", "Tulis balasan...") }
    static var discussionReplyEdit: String { t("Edit Reply", "Edit Balasan") }
    static var discussionReplyDelete: String { t("Delete Reply", "Hapus Balasan") }
    static var discussionReplyDeleteConfirm: String { t("Delete this reply?", "Hapus balasan ini?") }
    static var discussionErrorUpdateReply: String { t("Failed to update reply.", "Gagal memperbarui balasan.") }
    static var discussionErrorSendReply: String { t("Failed to send reply.", "Gagal mengirim balasan.") }
    static var discussionErrorDeleteReply: String { t("Failed to delete reply.", "Gagal menghapus balasan.") }
    static var discussionErrorDelete: String { t("Failed to delete discussion.", "Gagal menghapus diskusi.") }
    static var discussionUnknownUser: String { t("Unknown", "Tidak diketahui") }
    static var discussionValidationTitleRequired: String { t("Title cannot be empty.", "Judul tidak boleh kosong.") }
    static var discussionValidationCategoryRequired: String { t("Please select a category first.", "Pilih kategori terlebih dahulu.") }
    static func financeRequestNew(_ module: String) -> String {
        t("New \(module)", "\(module) Baru")
    }
    static func financeRequestEdit(_ module: String) -> String {
        t("Edit \(module)", "Edit \(module)")
    }
    static var financeRequestSearchHint: String { t("Search code or item...", "Cari kode atau nama item...") }
    static func financeRequestCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 document" : "\(count) documents")", "\(count) dokumen")
    }
    static func financeRequestEmpty(_ module: String) -> String {
        t("No \(module) yet", "Belum ada \(module)")
    }
    static var financeRequestEmptyHint: String { t("Create a new request by tapping +.", "Buat pengajuan baru dengan menekan +.") }
    static var financeRequestEmptyFiltered: String { t("No documents match this filter", "Tidak ada dokumen dengan filter ini") }
    static func financeRequestLoadFailed(_ module: String) -> String {
        t("Couldn't load \(module).", "Gagal memuat \(module).")
    }
    static var financeRequestDetailLoadFailed: String { t("Couldn't load this document.", "Gagal memuat dokumen ini.") }
    static var financeRequestUnavailable: String { t("This module is not available on the server yet.", "Modul ini belum tersedia di server.") }
    static var financeRequestOptionsFailed: String { t("Couldn't load the form choices.", "Gagal memuat pilihan formulir.") }
    static var financeRequestItemName: String { t("Item name", "Nama item") }
    static var financeRequestItemNameRequired: String { t("Enter the item name", "Isi nama item") }
    static var financeRequestPurchaseDate: String { t("Purchase date", "Tanggal pembelian") }
    static var financeRequestPurchaseFrom: String { t("Purchased from (optional)", "Dibeli dari (opsional)") }
    static var financeRequestPurchaseFromLabel: String { t("Purchased from", "Dibeli dari") }
    static var financeRequestAmountFromDetails: String { t("The amount is the total of the details below.", "Nominal dihitung dari total rincian.") }
    static var financeRequestCurrency: String { t("Currency", "Mata uang") }
    static var financeRequestClient: String { t("Client", "Klien") }
    static var financeRequestClientRequired: String { t("Choose a client", "Pilih klien") }
    static var financeRequestProject: String { t("Project (optional)", "Proyek (opsional)") }
    static var financeRequestNoProject: String { t("No project", "Tanpa proyek") }
    static var financeRequestUrgency: String { t("Urgency", "Urgensi") }
    static var financeRequestUrgencyNormal: String { t("Normal", "Normal") }
    static var financeRequestUrgencyUrgent: String { t("Urgent", "Mendesak") }
    static var financeRequestPaymentType: String { t("Payment", "Pembayaran") }
    static var financeRequestPaymentCash: String { t("Cash", "Tunai") }
    static var financeRequestPaymentTransfer: String { t("Transfer", "Transfer") }
    static var financeRequestPayee: String { t("Payee name", "Nama penerima") }
    static var financeRequestBankName: String { t("Bank", "Bank") }
    static var financeRequestBankAccount: String { t("Account number", "Nomor rekening") }
    static var financeRequestTransferRequired: String { t("Required for transfer", "Wajib diisi untuk transfer") }
    static var financeRequestDescription: String { t("Notes (optional)", "Catatan (opsional)") }
    static var financeRequestNotesLabel: String { t("Notes", "Catatan") }
    static var financeRequestSearch: String { t("Search...", "Cari...") }
    static var financeRequestNoMatch: String { t("Nothing found", "Tidak ditemukan") }
    static var financeRequestSaved: String { t("Saved.", "Tersimpan.") }
    static var financeRequestCreated: String { t("Draft created. Add details or submit it.", "Draft dibuat. Tambahkan rincian atau ajukan.") }
    static var financeRequestDeleteConfirm: String { t("Delete this draft?", "Hapus draft ini?") }
    static var financeRequestDeleted: String { t("Draft deleted.", "Draft dihapus.") }
    static func financeRequestSubmitTitle(_ module: String) -> String {
        t("Submit \(module)?", "Ajukan \(module)?")
    }
    static var financeRequestSubmitted: String { t("Submitted for approval.", "Diajukan untuk persetujuan.") }
    static var financeRequestCopiedFrom: String { t("Copy of a rejected document", "Salinan dari dokumen yang ditolak") }
    static var financeRequestInfo: String { t("Information", "Informasi") }
    static var financeRequestAmount: String { t("Amount", "Nominal") }
    static var financeRequestRequester: String { t("Requested by", "Diajukan oleh") }
    static var financeRequestApprovals: String { t("Approval", "Persetujuan") }
    static var financeRequestApprovalPending: String { t("Waiting", "Menunggu") }
    static var financeRequestEditDraft: String { t("Edit", "Edit") }
    static var financeBill: String { t("Bill / Proof", "Bill / Bukti") }
    static var financeBillOptional: String { t("Bill / Proof (optional)", "Bill / Bukti (opsional)") }
    static var financeBillAdd: String { t("Attach bill", "Lampirkan bukti") }
    static func financeBillHint(_ max: String) -> String {
        t("Photo, PDF, Word or Excel · max \(max)", "Foto, PDF, Word, atau Excel · maks. \(max)")
    }
    static var financeBillRequired: String { t("A bill is required", "Bukti wajib dilampirkan") }
    static var financeBillCurrent: String { t("Current bill", "Bukti saat ini") }
    static func financeBillTapToOpen(_ type: String) -> String {
        t("\(type) · tap to open", "\(type) · ketuk untuk membuka")
    }
    static func financeBillNewFile(_ size: String) -> String {
        t("New file · \(size)", "File baru · \(size)")
    }
    static var financeBillReplace: String { t("Replace", "Ganti") }
    static var financeBillRemove: String { t("Remove", "Hapus") }
    static var financeBillRemovedNotice: String { t("The current bill will be removed when you save.", "Bukti saat ini akan dihapus saat disimpan.") }
    static func financeBillTooLarge(_ max: String) -> String {
        t("The file is larger than \(max).", "Ukuran file melebihi \(max).")
    }
    static var financeBillUnsupported: String { t("Unsupported file type. Use a photo, PDF, Word or Excel file.", "Jenis file tidak didukung. Gunakan foto, PDF, Word, atau Excel.") }
    static var financeBillPickFilesDesc: String { t("PDF, Word or Excel", "PDF, Word, atau Excel") }
    static var financeBillUnavailable: String { t("Bill upload is not available on the server yet.", "Unggah bukti belum tersedia di server.") }
    static var financeBillStorageDown: String { t("File storage is not configured on the server.", "Penyimpanan file belum dikonfigurasi di server.") }
    static var financeBillUploadFailed: String { t("Couldn't upload the bill.", "Gagal mengunggah bukti.") }
    static func financeBillSavedWithWarning(_ reason: String) -> String {
        t("Saved, but the bill was not uploaded: \(reason)", "Tersimpan, tetapi bukti tidak terunggah: \(reason)")
    }
    static var financeBillOpen: String { t("Open bill", "Buka bukti") }
    static var financeBillView: String { t("View file", "Lihat file") }
    static func activityEditedAt(_ time: String) -> String {
        t("edited \(time)", "diedit \(time)")
    }
    static var dashboardQuickAddProjectDesc: String { t("Create a new project", "Buat proyek baru") }
    static var dashboardQuickAddTaskDesc: String { t("Add a new task", "Tambahkan tugas baru") }
    static var dashboardQuickAddTicketDesc: String { t("Create a new ticket or issue", "Buat tiket / isu baru") }
    static var dashboardStatDeadlines: String { t("Deadlines", "Deadline") }
    static var searchTicket: String { t("Search tickets...", "Cari tiket...") }
    static func ratePerHour(_ rate: String) -> String {
        t("\(rate)/hr", "\(rate)/jam")
    }
    static var approvalModuleGeneral: String { t("General", "Umum") }
    static var taskCreateFailed: String { t("Failed to create the task.", "Gagal membuat tugas.") }
    static var taskUpdateFailed: String { t("Failed to update the task.", "Gagal memperbarui tugas.") }
    static var taskLoadFailed: String { t("Failed to load tasks.", "Gagal memuat tugas.") }
    static var taskDetailLoadFailed: String { t("Failed to load task details.", "Gagal memuat detail tugas.") }
    static var labelLoadFailed: String { t("Failed to load labels.", "Gagal memuat label.") }
    static var filesUploadFailed: String { t("Upload failed.", "Gagal mengunggah file.") }
    static var projectLoadFailed: String { t("Failed to load projects.", "Gagal memuat proyek.") }
    static var projectDetailLoadFailed: String { t("Failed to load project details.", "Gagal memuat detail proyek.") }
    static var discussionErrorLoad: String { t("Failed to load discussions.", "Gagal memuat diskusi.") }
    static var discussionErrorCreate: String { t("Failed to create discussion.", "Gagal membuat diskusi.") }
    static var discussionErrorUpdate: String { t("Failed to update discussion.", "Gagal memperbarui diskusi.") }
    static var discussionErrorLoadReplies: String { t("Failed to load replies.", "Gagal memuat balasan.") }
    static var ticketListLoadFailed: String { t("Failed to load tickets.", "Gagal memuat tiket.") }
    static var ticketDeleteFailed: String { t("Failed to delete ticket.", "Gagal menghapus tiket.") }
    static func projectBudgetOptionalHint(_ skip: String) -> String {
        t("Every field in this step is optional. Tap \"\(skip)\" if you don't want to fill in the budget yet.", "Semua kolom di langkah ini opsional. Ketuk \"\(skip)\" jika belum ingin mengisi anggaran.")
    }
    static var projectAddMemberSubtitle: String { t("Choose the members who will join this project.", "Pilih anggota yang bergabung dalam proyek ini.") }
    static var editTaskDiscardConfirm: String { t("Discard changes?", "Buang perubahan?") }
    static var editTaskDiscardBody: String { t("Your edits to this task haven't been saved.", "Perubahan pada tugas ini belum disimpan.") }
    static var discardChanges: String { t("Discard", "Buang") }
    static var keepEditing: String { t("Keep Editing", "Lanjut Mengedit") }
    static var filesLoadFailed: String { t("Couldn't load files.", "Gagal memuat file.") }
    static func taskEstimateHours(_ h: Int) -> String {
        t("\(h)h", "\(h) jam")
    }
    static func taskEstimateMinutes(_ m: Int) -> String {
        t("\(m)m", "\(m) mnt")
    }
    static var activityNoComments: String { t("No comments yet.", "Belum ada komentar.") }
    static var activityNoNotes: String { t("No notes yet.", "Belum ada catatan.") }
    static var subTaskNoActive: String { t("No active subtasks", "Tidak ada subtugas aktif") }
    static var subTaskNoCompleted: String { t("No completed subtasks yet", "Belum ada subtugas selesai") }
    static var filterSortTitle: String { t("Title", "Judul") }
    static var filterOrderAZ: String { t("A–Z", "A–Z") }
    static var filterOrderZA: String { t("Z–A", "Z–A") }
    static var filterOrderSoonest: String { t("Soonest first", "Terdekat dulu") }
    static var filterOrderLatest: String { t("Latest first", "Terjauh dulu") }
    static func filterSortPill(_ field: String, _ order: String) -> String {
        t("\(field): \(order)", "\(field): \(order)")
    }
    static var taskCategoriesFailed: String { t("Couldn't load task categories.", "Gagal memuat kategori tugas.") }
    static var searchClear: String { t("Clear search", "Hapus pencarian") }
    static var projectEmptyFiltered: String { t("No Matching Projects", "Tidak Ada Proyek yang Cocok") }
    static var projectEmptyFilteredSubtitle: String { t("No projects match the active search or filters.", "Tidak ada proyek yang sesuai dengan pencarian atau filter aktif.") }
    static var projectAddMembersFailed: String { t("Couldn't add the selected members. Please try again.", "Gagal menambahkan anggota terpilih. Silakan coba lagi.") }
    static var notificationsTitle: String { t("Notifications", "Notifikasi") }
    static var notificationsMarkAllRead: String { t("Mark all as read", "Tandai semua dibaca") }
    static var notificationsMarkAllFailed: String { t("Couldn't mark notifications as read. Please try again.", "Gagal menandai notifikasi sebagai dibaca. Silakan coba lagi.") }
    static var notificationsFilterUnread: String { t("Unread", "Belum dibaca") }
    static var notificationsEmpty: String { t("No notifications yet", "Belum ada notifikasi") }
    static var notificationsEmptyHint: String { t("Updates on your tasks, projects, and tickets will show up here.", "Kabar terbaru tentang tugas, proyek, dan tiket Anda akan muncul di sini.") }
    static var notificationsEmptyUnread: String { t("You're all caught up", "Semua sudah dibaca") }
    static var notificationsEmptyUnreadHint: String { t("There are no unread notifications.", "Tidak ada notifikasi yang belum dibaca.") }
    static var notificationsLoadFailed: String { t("Couldn't load notifications", "Gagal memuat notifikasi") }
    static var notificationsUnavailable: String { t("Notifications aren't available on this server yet.", "Notifikasi belum tersedia di server ini.") }
    static var notificationChannelName: String { t("AGLIFT Notifications", "Notifikasi AGLIFT") }
    static var notificationChannelDescription: String { t("Tasks, projects, tickets, and approvals.", "Tugas, proyek, tiket, dan persetujuan.") }
    static var notificationOtherWorkspace: String { t("This notification belongs to another workspace. Switch workspace to open it.", "Notifikasi ini milik workspace lain. Ganti workspace untuk membukanya.") }
    static func notificationsCount(_ count: Int) -> String {
        t("\(count == 1 ? "1 notification" : "\(count) notifications")", "\(count) notifikasi")
    }
    static var notifTypeTaskCompleted: String { t("Task marked as complete", "Tugas ditandai selesai") }
    static var notifTypeNewTask: String { t("New task assigned to you", "Tugas baru ditugaskan kepada Anda") }
    static func notifTypeSubTaskCreated(_ id: String) -> String {
        t("Sub task created - Task #\(id)", "Subtugas dibuat - Tugas #\(id)")
    }
    static var notifTypeTaskUpdated: String { t("Task updated", "Tugas diperbarui") }
    static func notifTypeSubTaskAssigneeAdded(_ id: String) -> String {
        t("Sub task assigned to you - Task #\(id)", "Subtugas ditugaskan kepada Anda - Tugas #\(id)")
    }
    static var notifTypeSubTaskCompleted: String { t("Sub task marked as complete", "Subtugas ditandai selesai") }
    static var notifTypeTaskNote: String { t("New note added for task", "Catatan baru ditambahkan pada tugas") }
    static var notifTypeNewProjectNote: String { t("New note added for project", "Catatan baru ditambahkan pada proyek") }
    static func notifTypeBirthday(_ name: String, _ date: String) -> String {
        t("\(name) has a birthday on \(date)", "\(name) berulang tahun pada \(date)")
    }
    static func notifTypeBirthdayOthers(_ name: String, _ count: Int, _ date: String) -> String {
        t("\(name) and \(count == 1 ? "1 other" : "\(count) others") have a birthday on \(date)", "\(name) dan \(count) lainnya berulang tahun pada \(date)")
    }
    static var notifTypeNewProjectMember: String { t("You have been assigned a new project", "Anda ditugaskan ke proyek baru") }
    static var notifTypeLeadAgentAssigned: String { t("New deal notification", "Notifikasi deal baru") }
    static func notifTypeTaskComment(_ id: String) -> String {
        t("New comment on task #\(id)", "Komentar baru pada tugas #\(id)")
    }
    static var notifTypeNewLeadCreated: String { t("New lead received", "Lead baru diterima") }
    static var notifTypeNewExpenseAdmin: String { t("New advance request submitted for approval", "Pengajuan advance baru menunggu persetujuan") }
    static func notifTypeNewTicket(_ number: String) -> String {
        t("New support ticket requested #\(number)", "Permintaan tiket dukungan baru #\(number)")
    }
    static func notifTypeNewUser(_ company: String) -> String {
        t("Welcome to \(company)!", "Selamat datang di \(company)!")
    }
    static func notifTypeNewTicketRequester(_ number: String) -> String {
        t("A new ticket has been created for you #\(number)", "Tiket baru telah dibuat untuk Anda #\(number)")
    }
    static var notifTypeNewExpenseStatus: String { t("Advance request status updated", "Status pengajuan advance diperbarui") }
    static var notifTypeNewProject: String { t("New project added", "Proyek baru ditambahkan") }
    static func notifTypeNewTicketReply(_ number: String) -> String {
        t("New ticket reply received #\(number)", "Balasan tiket baru diterima #\(number)")
    }
    static var notifTypeNewDiscussion: String { t("New discussion started", "Diskusi baru dimulai") }
    static func notifTypeTaskCommentMention(_ id: String) -> String {
        t("You have been mentioned in a task comment #\(id)", "Anda disebut dalam komentar tugas #\(id)")
    }
    static func notifTypeTicketAgent(_ number: String) -> String {
        t("You have been assigned a ticket #\(number)", "Anda ditugaskan menangani tiket #\(number)")
    }
    static var notifTypeNewChat: String { t("New message received", "Pesan baru diterima") }
    static var notifTypeNewNotice: String { t("Important notice: new update published", "Pengumuman penting: pembaruan baru diterbitkan") }
    static func notifTypeTaskNoteMention(_ id: String) -> String {
        t("You have been mentioned in a task note #\(id)", "Anda disebut dalam catatan tugas #\(id)")
    }
    static func notifTypeProjectNoteMention(_ id: String) -> String {
        t("You have been mentioned in a project note #\(id)", "Anda disebut dalam catatan proyek #\(id)")
    }
    static var notifTypeNewCompanyRegister: String { t("New company registered", "Perusahaan baru terdaftar") }
    static var notifTypeZoomInviteHost: String { t("New meeting created", "Rapat baru dibuat") }
    static var notifTypeZoomInvite: String { t("New meeting created", "Rapat baru dibuat") }
    static var notifTypeNewUserViaLink: String { t("New team member: welcome to the team!", "Anggota tim baru: selamat bergabung!") }
    static var dashboardPendingApprovals: String { t("Awaiting Your Approval", "Menunggu Persetujuan Anda") }
    static var dashboardDeadlineWeek: String { t("Due in the Next 7 Days", "Tenggat 7 Hari ke Depan") }
    static var dashboardDeadlineWeekEmpty: String { t("Nothing due in the next 7 days.", "Tidak ada tenggat dalam 7 hari ke depan.") }
    static func dashboardOverdueTasks(_ count: Int) -> String {
        t("Overdue tasks: \(count)", "Tugas lewat tenggat: \(count)")
    }
    static var dashboardRecentNotifications: String { t("Latest Notifications", "Notifikasi Terbaru") }
    static var dashboardRecentNotificationsEmpty: String { t("No notifications yet.", "Belum ada notifikasi.") }
    static var faqSearchHint: String { t("Search questions...", "Cari pertanyaan...") }
    static var faqNoResults: String { t("No matching questions.", "Tidak ada pertanyaan yang cocok.") }
    static var faqQuestion1: String { t("How do I log in and choose a workspace?", "Bagaimana cara masuk (login) dan memilih workspace?") }
    static var faqAnswer1: String { t("Open the app, enter the <strong>email</strong> and <strong>password</strong> of the account provided by your company's administrator, then tap <strong>Login</strong>. If your account is registered with only one company, you go straight to the <strong>Home</strong> screen. If it is registered with more than one company, choose the company you want to open on the <strong>Select Workspace</strong> screen. To switch companies later, tap the company name on the greeting card on the Home screen and choose another workspace. The tasks, projects, tickets, financial documents, approvals, and notifications shown always follow the currently active workspace.", "Buka aplikasi, masukkan <strong>email</strong> dan <strong>password</strong> akun yang diberikan oleh administrator perusahaan Anda, lalu tekan <strong>Masuk</strong>. Jika akun Anda hanya terdaftar di satu perusahaan, Anda langsung diarahkan ke <strong>Beranda</strong>. Jika terdaftar di lebih dari satu perusahaan, pilih perusahaan yang ingin dibuka pada layar <strong>Pilih Workspace</strong>. Untuk berpindah perusahaan kemudian, ketuk nama perusahaan pada kartu sapaan di Beranda lalu pilih workspace lain. Tugas, proyek, tiket, dokumen keuangan, persetujuan, dan notifikasi yang tampil selalu mengikuti workspace yang sedang aktif.") }
    static var faqQuestion2: String { t("I forgot my password. What should I do?", "Saya lupa password, apa yang harus dilakukan?") }
    static var faqAnswer2: String { t("The app does not offer self-service password reset. As shown on the login screen (<strong>Forgot password? Contact admin</strong>), please contact the system administrator at your company to reset your password. Once you are logged in, change that password right away from the <strong>Change Password</strong> menu.", "Aplikasi tidak menyediakan reset password secara mandiri. Sesuai petunjuk di halaman login (<strong>Lupa password? Hubungi admin</strong>), silakan hubungi administrator sistem di perusahaan Anda untuk mengatur ulang password. Setelah berhasil masuk, segera ganti password tersebut melalui menu <strong>Ubah Password</strong>.") }
    static var faqQuestion3: String { t("How do I change my password?", "Bagaimana cara mengubah password?") }
    static var faqAnswer3: String { t("Open the <strong>Account</strong> tab (the rightmost icon in the bottom navigation bar), then choose <strong>Change Password</strong> in the Settings section. Enter your current password, your new password, and confirm the new password, then tap <strong>Save Password</strong>. The new password must be different from the old one, at least 12 characters long, and must not be a password known to have been leaked. After the password is changed, login sessions on other devices are ended automatically.", "Buka tab <strong>Akun</strong> (ikon paling kanan di bar navigasi bawah), lalu pilih <strong>Ubah Password</strong> pada bagian Pengaturan. Masukkan password saat ini, password baru, dan ulangi password baru, lalu tekan <strong>Simpan Password</strong>. Password baru harus berbeda dari password lama, minimal 12 karakter, dan tidak boleh termasuk password yang diketahui pernah bocor. Setelah password diganti, sesi login di perangkat lain akan otomatis diakhiri.") }
    static var faqQuestion4: String { t("How do I change the language or turn on dark mode?", "Bagaimana cara mengubah bahasa atau mengaktifkan mode gelap?") }
    static var faqAnswer4: String { t("Open the <strong>Account</strong> tab, then in the <strong>Settings</strong> section choose <strong>Language</strong> (ID for Indonesian or EN for English), or turn on the <strong>Dark Mode</strong> switch. Changes are applied immediately and saved on your device.", "Buka tab <strong>Akun</strong>, lalu pada bagian <strong>Pengaturan</strong> pilih <strong>Bahasa</strong> (ID untuk Indonesia atau EN untuk English), atau aktifkan sakelar <strong>Mode Gelap</strong>. Perubahan langsung diterapkan dan tersimpan di perangkat Anda.") }
    static var faqQuestion5: String { t("How do I create a new task?", "Bagaimana cara membuat tugas baru?") }
    static var faqAnswer5: String { t("Tap the <strong>+</strong> button in the middle of the bottom navigation bar and choose <strong>Task</strong> from the menu that appears, or open <strong>My Tasks</strong> and tap the <strong>+</strong> button. Fill in the title, priority (Low, Medium, High, or Urgent), and the start date and deadline schedule with their times (09:00 and 18:00 by default). Add a description, category, time estimate, and project if needed. The task is created as soon as you continue to the next step. This button is only available if you have permission to create tasks.", "Ketuk tombol <strong>+</strong> di tengah bar navigasi bawah lalu pilih <strong>Tugas</strong> pada menu yang muncul, atau buka <strong>Tugas Saya</strong> dan ketuk tombol <strong>+</strong>. Isi judul, prioritas (Rendah, Sedang, Tinggi, atau Mendesak), serta jadwal tanggal mulai dan deadline beserta jamnya (bawaan 09:00 dan 18:00). Lengkapi deskripsi, kategori, estimasi waktu, dan proyek bila perlu. Tugas langsung dibuat saat Anda melanjutkan ke langkah berikutnya. Tombol ini hanya tersedia jika Anda memiliki hak akses untuk membuat tugas.") }
    static var faqQuestion6: String { t("How do I update a task's status or change its details?", "Bagaimana cara memperbarui status atau mengubah detail tugas?") }
    static var faqAnswer6: String { t("Open the task from <strong>My Tasks</strong> or from the Home screen. Change the status using the <strong>Status</strong> option (matching the task board columns set by your company), tap the edit icon to change the title, priority, or schedule, and add members if needed. Comments and notes can be written in the <strong>Activity</strong> tab; a comment can only be deleted by its author.", "Buka tugas dari <strong>Tugas Saya</strong> atau dari Beranda. Ubah status melalui pilihan <strong>Status</strong> (sesuai kolom papan tugas yang diatur perusahaan), ketuk ikon edit untuk mengubah judul, prioritas, atau jadwal, dan tambahkan anggota bila diperlukan. Komentar dan catatan dapat ditulis di tab <strong>Aktivitas</strong>; komentar hanya dapat dihapus oleh penulisnya sendiri.") }
    static var faqQuestion7: String { t("How do I use subtasks?", "Bagaimana cara menggunakan sub-tugas?") }
    static var faqAnswer7: String { t("Open the task, choose the <strong>Subtasks</strong> tab, then tap <strong>Add</strong>. Tick the box next to a subtask to mark it as done. You can add sub-items under a subtask up to 5 levels deep, set dates and members, attach files, and reorder them by holding and dragging the handle icon on the right.", "Buka tugas, pilih tab <strong>Subtugas</strong>, lalu ketuk <strong>Tambah</strong>. Centang kotak di samping sub-tugas untuk menandainya selesai. Anda dapat menambahkan sub-item di bawah sub-tugas hingga 5 tingkat, mengatur tanggal dan anggota, melampirkan file, serta mengubah urutan dengan menahan lalu menggeser ikon pegangan di sisi kanan.") }
    static var faqQuestion8: String { t("When is a task considered overdue, and how do I keep track of deadlines?", "Kapan tugas dianggap terlambat, dan bagaimana memantau tenggatnya?") }
    static var faqAnswer8: String { t("A task is considered <strong>overdue</strong> when its deadline date and time have passed but the task is not yet complete; its deadline date is shown in red. A subtask is considered overdue starting the day after its deadline date. On the <strong>Home</strong> screen, the <strong>Overdue</strong> and <strong>Deadlines</strong> numbers on the greeting card and the <strong>Due in the Next 7 Days</strong> section help you keep track of the tasks assigned to you. Tap a number or <strong>See All</strong> to open the full list.", "Tugas dianggap <strong>terlambat</strong> jika tanggal dan jam deadline sudah lewat tetapi tugas belum selesai; tanggal deadline-nya akan tampil berwarna merah. Sub-tugas dianggap terlambat mulai sehari setelah tanggal deadline-nya. Di <strong>Beranda</strong>, angka <strong>Terlambat</strong> dan <strong>Deadline</strong> pada kartu sapaan serta bagian <strong>Tenggat 7 Hari ke Depan</strong> membantu Anda memantau tugas yang ditugaskan kepada Anda. Ketuk angka atau <strong>Lihat Semua</strong> untuk membuka daftar lengkapnya.") }
    static var faqQuestion9: String { t("How do I attach files to a task or subtask?", "Bagaimana cara melampirkan file ke tugas atau sub-tugas?") }
    static var faqAnswer9: String { t("Open the <strong>Files</strong> tab of the task (or the attachments section of a subtask), tap <strong>Add Attachment</strong>, then choose:<ul><li><strong>Pick from Gallery</strong> for photos and images;</li><li><strong>Pick from Files</strong> for documents, PDFs, and more;</li><li><strong>Add External Link</strong> for links.</li></ul>The maximum size of each file is 50 MB. Files are stored on the company's storage server. The <strong>Queued</strong> status means the file is still being processed, while <strong>Failed</strong> means the upload needs to be retried.", "Buka tab <strong>File</strong> pada tugas (atau bagian lampiran pada sub-tugas), ketuk <strong>Tambah Lampiran</strong>, lalu pilih:<ul><li><strong>Pilih dari Galeri</strong> untuk foto dan gambar;</li><li><strong>Pilih File</strong> untuk dokumen, PDF, dan lainnya;</li><li><strong>Tambah Link Eksternal</strong> untuk tautan.</li></ul>Ukuran maksimal setiap file adalah 50 MB. File disimpan di server penyimpanan perusahaan. Status <strong>Mengantre</strong> berarti file masih diproses, sedangkan <strong>Gagal</strong> berarti unggahan perlu diulang.") }
    static var faqQuestion10: String { t("How do I view projects and hold discussions in them?", "Bagaimana cara melihat proyek dan berdiskusi di dalamnya?") }
    static var faqAnswer10: String { t("Open <strong>Projects</strong> from Quick Access on the Home screen or from the <strong>More</strong> menu. Use search and the status filter to find a project. The project detail page shows progress, deadline, milestones, and members. In the <strong>Discussion</strong> tab, tap <strong>Create Discussion</strong>, fill in the title and category, then continue the conversation with project members through replies.", "Buka <strong>Proyek</strong> dari Akses Cepat di Beranda atau dari menu <strong>Lainnya</strong>. Gunakan pencarian dan filter status untuk menemukan proyek. Halaman detail proyek menampilkan progres, deadline, milestone, dan anggota. Pada tab <strong>Diskusi</strong>, ketuk <strong>Buat Diskusi</strong>, isi judul dan kategori, lalu lanjutkan percakapan dengan anggota proyek melalui balasan.") }
    static var faqQuestion11: String { t("How do I create a ticket, and which tickets appear in the list?", "Bagaimana cara membuat tiket, dan tiket apa saja yang tampil di daftar?") }
    static var faqAnswer11: String { t("Open <strong>Ticket</strong> from Quick Access or from the <strong>+</strong> button, then choose <strong>Create New Ticket</strong>. Fill in the subject, priority, group, and the agent who will handle it (type and channel are optional), then write your message. Once the ticket is created, the conversation continues through replies on the ticket detail page. The ticket list in the app only shows tickets you requested or created; tickets you handle as an agent can be opened from their notifications or through the web system.", "Buka <strong>Tiket</strong> dari Akses Cepat atau dari tombol <strong>+</strong>, lalu pilih <strong>Buat Tiket Baru</strong>. Isi subjek, prioritas, grup, dan agen yang akan menangani (jenis dan kanal bersifat opsional), lalu tulis pesan Anda. Setelah tiket dibuat, percakapan berlanjut melalui balasan di halaman detail tiket. Daftar tiket di aplikasi hanya menampilkan tiket yang Anda ajukan atau Anda buat; tiket yang Anda tangani sebagai agen dapat dibuka dari notifikasinya atau melalui sistem web.") }
    static var faqQuestion12: String { t("How do I submit an Advance, Reimbursement, or Petty Cash request?", "Bagaimana cara mengajukan Advance, Reimbursement, atau Petty Cash?") }
    static var faqAnswer12: String { t("Open <strong>Advance</strong>, <strong>Reimburse</strong>, or <strong>Petty Cash</strong> from Quick Access on the Home screen (or from the <strong>+</strong> button), then create a new request. Fill in the item name, category, purchase date, store, currency and amount, client, project (optional), urgency (Advance and Reimbursement only), and payment method; for transfers, complete the recipient name, bank, and account number. The request is saved as a <strong>Draft</strong> and can still be edited or deleted. If its category requires details, add the details, then tap <strong>Submit</strong> to send it into the approval workflow.", "Buka <strong>Advance</strong>, <strong>Reimburse</strong>, atau <strong>Petty Cash</strong> dari Akses Cepat di Beranda (atau dari tombol <strong>+</strong>), lalu buat pengajuan baru. Isi nama item, kategori, tanggal pembelian, toko, mata uang dan nominal, client, proyek (opsional), urgensi (khusus Advance dan Reimbursement), serta metode pembayaran; untuk transfer, lengkapi nama penerima, bank, dan nomor rekening. Pengajuan tersimpan sebagai <strong>Draft</strong> dan masih dapat diubah atau dihapus. Jika kategorinya memerlukan rincian, tambahkan rinciannya, lalu ketuk <strong>Ajukan</strong> untuk mengirimkannya ke alur persetujuan.") }
    static var faqQuestion13: String { t("How do I create a Settlement for an Advance?", "Bagaimana cara membuat Settlement atas Advance?") }
    static var faqAnswer13: String { t("Open <strong>Settlement</strong> from Quick Access, tap the <strong>+</strong> button, then choose an Advance that has been paid and not yet accounted for. Add the actual expense details (category, description, amount, and date), then tap <strong>Submit</strong>; there must be at least one detail. The Settlement summary shows the Advance amount, the total actual expenses, and the difference to be returned or the shortfall to be paid. A Settlement that has been submitted can no longer be changed.", "Buka <strong>Settlement</strong> dari Akses Cepat, ketuk tombol <strong>+</strong>, lalu pilih Advance yang sudah dibayar dan belum dipertanggungjawabkan. Tambahkan rincian realisasi pengeluaran (kategori, keterangan, jumlah, dan tanggal), lalu ketuk <strong>Ajukan</strong>; minimal harus ada satu rincian. Ringkasan Settlement menampilkan nilai Advance, total realisasi, serta selisih yang harus dikembalikan atau kekurangan yang akan dibayarkan. Settlement yang sudah diajukan tidak dapat diubah lagi.") }
    static var faqQuestion14: String { t("What do the financial document statuses mean, and what if my request is rejected?", "Apa arti status dokumen keuangan, dan bagaimana jika pengajuan saya ditolak?") }
    static var faqAnswer14: String { t("Financial document statuses are:<ul><li><strong>Draft</strong>: not yet submitted and can still be edited;</li><li><strong>Submitted</strong>: sent for approval;</li><li><strong>In Progress</strong>: going through the approval stages;</li><li><strong>Approved</strong> or <strong>Rejected</strong>: the approver's final decision;</li><li><strong>Paid</strong>: the funds have been paid out;</li><li><strong>Done</strong>: the document process is complete.</li></ul>If a request is rejected, open the document and tap <strong>Copy as new draft</strong> to create a new draft, correct its contents, then submit it again.", "Status dokumen keuangan terdiri dari:<ul><li><strong>Draft</strong>: belum diajukan dan masih dapat diubah;</li><li><strong>Diajukan</strong>: sudah dikirim untuk persetujuan;</li><li><strong>Diproses</strong>: sedang melewati tahapan persetujuan;</li><li><strong>Disetujui</strong> atau <strong>Ditolak</strong>: keputusan akhir approver;</li><li><strong>Dibayar</strong>: dana telah dibayarkan;</li><li><strong>Selesai</strong>: proses dokumen telah tuntas.</li></ul>Jika pengajuan ditolak, buka dokumennya dan ketuk <strong>Salin jadi draft baru</strong> untuk membuat draft baru, perbaiki isinya, lalu ajukan kembali.") }
    static var faqQuestion15: String { t("How do I approve or reject a request?", "Bagaimana cara menyetujui atau menolak pengajuan?") }
    static var faqAnswer15: String { t("Open the <strong>Approvals</strong> tab (the second icon in the bottom navigation bar; the red number shows how many requests are waiting). In the <strong>Pending</strong> tab, tap <strong>Approve</strong> or <strong>Reject</strong>; when rejecting, you can write a reason (optional). Tap a request card to see the details of the Advance, Reimbursement, Petty Cash, or Settlement document before deciding. Decisions you have made are recorded in the <strong>History</strong> tab. If the approval workflow has multiple levels, the request is forwarded to the next approver.", "Buka tab <strong>Persetujuan</strong> (ikon kedua di bar navigasi bawah; angka merah menunjukkan jumlah pengajuan yang menunggu). Pada tab <strong>Menunggu</strong>, ketuk <strong>Setujui</strong> atau <strong>Tolak</strong>; saat menolak, Anda dapat menuliskan alasan (opsional). Ketuk kartu pengajuan untuk melihat detail dokumen Advance, Reimbursement, Petty Cash, atau Settlement sebelum memutuskan. Keputusan yang sudah diambil tercatat di tab <strong>Riwayat</strong>. Jika alur persetujuannya bertingkat, pengajuan akan diteruskan ke approver berikutnya.") }
    static var faqQuestion16: String { t("How do I view notifications?", "Bagaimana cara melihat notifikasi?") }
    static var faqAnswer16: String { t("Tap the <strong>bell</strong> icon at the top of the Home screen; the red number shows how many notifications are unread. Use the <strong>All</strong> or <strong>Unread</strong> option, and tap the <strong>Mark all as read</strong> icon if needed. Tapping a notification opens the related task, project, ticket, or document. If notification permission is enabled on your device, you will also receive push notifications; you can change this permission at any time in your device settings.", "Ketuk ikon <strong>lonceng</strong> di bagian atas Beranda; angka merah menunjukkan jumlah notifikasi yang belum dibaca. Gunakan pilihan <strong>Semua</strong> atau <strong>Belum dibaca</strong>, dan ketuk ikon <strong>Tandai semua dibaca</strong> bila perlu. Mengetuk sebuah notifikasi akan membuka tugas, proyek, tiket, atau dokumen terkait. Jika izin notifikasi di perangkat diaktifkan, Anda juga akan menerima notifikasi push; izin ini dapat diubah kapan saja melalui pengaturan perangkat.") }
    static var faqQuestion17: String { t("Why does the \"Update Required\" screen appear?", "Mengapa muncul layar \"Pembaruan Diperlukan\"?") }
    static var faqAnswer17: String { t("Every new version of AGLIFT SISTEM must be installed. If a newer version is available when you open the app, the <strong>Update Required</strong> screen shows your version and the latest version. Tap <strong>Update Now</strong> to open the app store (Google Play or the App Store), install the update, then reopen the app. The app cannot be used until it is updated.", "Setiap versi baru AGLIFT SISTEM wajib dipasang. Jika saat aplikasi dibuka tersedia versi yang lebih baru, layar <strong>Pembaruan Diperlukan</strong> akan menampilkan versi Anda dan versi terbaru. Ketuk <strong>Perbarui Sekarang</strong> untuk membuka toko aplikasi (Google Play atau App Store), pasang pembaruannya, lalu buka kembali aplikasi. Aplikasi tidak dapat digunakan sebelum diperbarui.") }
    static var faqQuestion18: String { t("Why are some menus or buttons missing from my account?", "Mengapa ada menu atau tombol yang tidak muncul di akun saya?") }
    static var faqAnswer18: String { t("The menus and buttons in the app follow the access rights your company's administrator has set for your account in each module, for example the right to view or create tasks, projects, tickets, and financial documents. If you need additional access, contact your company's administrator. If a message says a feature is not yet available on the server, it means that feature has not been enabled on your company's server yet.", "Menu dan tombol di aplikasi menyesuaikan hak akses yang diatur administrator perusahaan untuk akun Anda pada setiap modul, misalnya hak melihat atau membuat tugas, proyek, tiket, dan dokumen keuangan. Jika Anda memerlukan akses tambahan, hubungi administrator perusahaan Anda. Jika muncul pesan bahwa suatu fitur belum tersedia di server, berarti fitur tersebut belum diaktifkan di server perusahaan Anda.") }
    static var faqQuestion19: String { t("Does this app track my location or use the camera?", "Apakah aplikasi ini melacak lokasi saya atau menggunakan kamera?") }
    static var faqAnswer19: String { t("No. AGLIFT SISTEM does not collect location data (GPS), does not request camera permission, and does not use biometric data. The app only requests notification permission, and photo or file access when you yourself choose to attach a file. A full explanation is available in the <strong>Privacy Policy</strong> in the Account tab.", "Tidak. AGLIFT SISTEM tidak mengumpulkan data lokasi (GPS), tidak meminta izin kamera, dan tidak menggunakan data biometrik. Aplikasi hanya meminta izin notifikasi, serta akses foto atau berkas ketika Anda sendiri memilih untuk melampirkan file. Penjelasan lengkap tersedia di <strong>Kebijakan Privasi</strong> pada tab Akun.") }
    static var faqQuestion20: String { t("Who can I contact if I run into a problem?", "Siapa yang dapat saya hubungi jika mengalami kendala?") }
    static var faqAnswer20: String { t("For account, password, or access rights issues, contact the system administrator at your company. For other issues, contact your supervisor or create a <strong>Ticket</strong> for the group that handles technical support at your company (if available). When reporting, mention the app version shown at the bottom of the login screen. Questions about personal data can be sent to <strong>privacy@aglift.com</strong>.", "Untuk kendala akun, password, atau hak akses, hubungi administrator sistem di perusahaan Anda. Untuk kendala lainnya, hubungi atasan Anda atau buat <strong>Tiket</strong> ke grup yang menangani dukungan teknis di perusahaan Anda (bila tersedia). Saat melapor, sebutkan versi aplikasi yang tertera di bagian bawah halaman login. Pertanyaan terkait data pribadi dapat dikirim ke <strong>privacy@aglift.com</strong>.") }
    static var legalLastUpdated: String { t("Last updated: 20 October 2026", "Terakhir diperbarui: 20 Oktober 2026") }
    static var privacyIntro: String { t("<p>PT Aglift Teknologi Indonesia (\"We\") is committed to protecting the privacy and security of the personal data of every user of the <strong>AGLIFT SISTEM</strong> application. This Privacy Policy explains how We collect, use, store, protect, and manage your personal data in accordance with <strong>Law Number 27 of 2022 on Personal Data Protection (PDP Law)</strong> and other applicable laws and regulations of the Republic of Indonesia.</p>\n\n<p>This Privacy Policy applies to the AGLIFT SISTEM mobile application (Android and iOS) and the server services (API) that provide data to the application (together, the \"Platform\"). AGLIFT SISTEM is a companion application to a company's internal work system for managing projects, tasks, tickets, and financial documents. \"Customer Company\" means a business entity that has a workspace on the Platform and provides you with an account.</p>", "<p>PT Aglift Teknologi Indonesia (\"Kami\") berkomitmen untuk melindungi privasi dan keamanan data pribadi seluruh pengguna aplikasi <strong>AGLIFT SISTEM</strong>. Kebijakan Privasi ini menjelaskan bagaimana Kami mengumpulkan, menggunakan, menyimpan, melindungi, dan mengelola data pribadi Anda sesuai dengan ketentuan <strong>Undang-Undang Nomor 27 Tahun 2022 tentang Pelindungan Data Pribadi (UU PDP)</strong> serta peraturan perundang-undangan terkait lainnya yang berlaku di Republik Indonesia.</p>\n\n<p>Kebijakan Privasi ini berlaku untuk aplikasi mobile AGLIFT SISTEM (Android dan iOS) beserta layanan server (API) yang menyediakan data bagi aplikasi tersebut (bersama-sama disebut \"Platform\"). AGLIFT SISTEM adalah aplikasi pendamping sistem kerja internal perusahaan untuk mengelola proyek, tugas, tiket, dan dokumen keuangan. \"Perusahaan Pengguna\" adalah badan usaha yang memiliki workspace di Platform dan memberikan akun kepada Anda.</p>") }
    static var privacySection1Title: String { t("1. Personal Data We Collect", "1. Data Pribadi yang Kami Kumpulkan") }
    static var privacySection1Body: String { t("<p>In order to provide the AGLIFT SISTEM service, We collect and process the following categories of personal data:</p>\n\n<h3>1.1. Account and User Identity Data</h3>\n<p>Full name, email address, password (stored as a hash, not as the original text), role, profile photo and phone number where recorded in the system, and the session token issued when you log in.</p>\n\n<h3>1.2. Organization and Workspace Data</h3>\n<p>The company or workspace you are registered in (one account may belong to more than one workspace), your user identification number in each workspace, your department, and your access rights to each module as set by the Customer Company's administrator.</p>\n\n<h3>1.3. Project and Task Data</h3>\n<p>Project data (name, code, summary, status, start date, deadline, budget and currency, allocated work hours, category, notes, project admin, and project members including hourly rates where configured), milestones (title, summary, cost, and dates), and tasks and subtasks (title, description, priority, category, status, start and due schedule, time estimate, assigned members, creator, and completion time).</p>\n\n<h3>1.4. Work Communication and Ticket Data</h3>\n<p>Comments and notes on tasks, project discussions and their replies, and internal helpdesk tickets (subject, priority, type, channel, handling group and agent, labels, status, messages and replies, as well as the identity of the requester, creator, and ticket agent).</p>\n\n<h3>1.5. Financial Document and Approval Data</h3>\n<p>Advance, Reimbursement, Petty Cash, and Settlement request data, including item name, category, purchase date, store or vendor name, currency, amount and exchange rate, related client and project, urgency level, payment method (cash or transfer), recipient name, bank name, and account number (for transfer payments), expense details and their realization, notes, and approval history (approver name, decision, notes or reason, and time).</p>\n\n<h3>1.6. Files and Attachments</h3>\n<p>Files you upload to tasks and subtasks, such as photos or images you select from your gallery, documents, and PDFs, together with the file name, description, external links you add, and the uploader's identity. File contents are determined entirely by the User who uploads them.</p>\n\n<h3>1.7. Notification and Device Data</h3>\n<p>In-app notifications (type, content, read status, and the name and profile photo of the colleague who triggered them; for birthday reminders, the colleague's name and birth date and month), the device push notification token, platform (Android or iOS), operating system version, app version, and language preference.</p>\n\n<h3>1.8. Technical Data and System Logs</h3>\n<p>IP address, device and app information sent when accessing the server (User-Agent), and activity logs and error logs on the server.</p>\n\n<h3>1.9. User Preferences</h3>\n<p>Language choice (Indonesian or English) and display mode (light or dark). These preferences are stored on your device; the dark mode preference may also be read from your account on the server.</p>", "<p>Dalam rangka menyediakan layanan AGLIFT SISTEM, Kami mengumpulkan dan memproses kategori data pribadi sebagai berikut:</p>\n\n<h3>1.1. Data Akun dan Identitas Pengguna</h3>\n<p>Nama lengkap, alamat email, kata sandi (disimpan dalam bentuk hash, bukan teks aslinya), peran (role), foto profil dan nomor telepon apabila tercatat di sistem, serta token sesi yang diterbitkan saat Anda masuk (login).</p>\n\n<h3>1.2. Data Organisasi dan Workspace</h3>\n<p>Perusahaan atau workspace tempat Anda terdaftar (satu akun dapat tergabung di lebih dari satu workspace), nomor identitas pengguna di setiap workspace, departemen, serta hak akses Anda pada setiap modul yang ditetapkan oleh administrator Perusahaan Pengguna.</p>\n\n<h3>1.3. Data Proyek dan Tugas</h3>\n<p>Data proyek (nama, kode, ringkasan, status, tanggal mulai, tenggat, anggaran dan mata uang, jam kerja yang dialokasikan, kategori, catatan, admin proyek, serta anggota proyek termasuk tarif per jam apabila diatur), milestone (judul, ringkasan, biaya, dan tanggal), serta tugas dan sub-tugas (judul, deskripsi, prioritas, kategori, status, jadwal mulai dan tenggat, estimasi waktu, anggota yang ditugaskan, pembuat, dan waktu penyelesaian).</p>\n\n<h3>1.4. Data Komunikasi Kerja dan Tiket</h3>\n<p>Komentar dan catatan pada tugas, diskusi proyek beserta balasannya, serta tiket helpdesk internal (subjek, prioritas, jenis, kanal, grup dan agen penanganan, label, status, pesan dan balasan, beserta identitas pemohon, pembuat, dan agen tiket).</p>\n\n<h3>1.5. Data Dokumen Keuangan dan Persetujuan</h3>\n<p>Data pengajuan Advance, Reimbursement, Petty Cash, dan Settlement, meliputi nama item, kategori, tanggal pembelian, nama toko atau penjual, mata uang, nominal dan kurs, client dan proyek terkait, tingkat urgensi, metode pembayaran (tunai atau transfer), nama penerima, nama bank, dan nomor rekening (untuk pembayaran transfer), rincian pengeluaran dan realisasinya, catatan, serta riwayat persetujuan (nama approver, keputusan, catatan atau alasan, dan waktunya).</p>\n\n<h3>1.6. Berkas dan Lampiran</h3>\n<p>Berkas yang Anda unggah ke tugas dan sub-tugas, seperti foto atau gambar yang Anda pilih dari galeri, dokumen, dan PDF, beserta nama berkas, deskripsi, tautan eksternal yang Anda tambahkan, dan identitas pengunggahnya. Isi berkas sepenuhnya ditentukan oleh Pengguna yang mengunggahnya.</p>\n\n<h3>1.7. Data Notifikasi dan Perangkat</h3>\n<p>Notifikasi dalam aplikasi (jenis, isi, status dibaca, serta nama dan foto profil rekan kerja yang memicunya; untuk pengingat ulang tahun, nama serta tanggal dan bulan ulang tahun rekan kerja), token notifikasi push perangkat, platform (Android atau iOS), versi sistem operasi, versi aplikasi, dan preferensi bahasa.</p>\n\n<h3>1.8. Data Teknis dan Log Sistem</h3>\n<p>Alamat IP, informasi perangkat dan aplikasi yang dikirim saat mengakses server (User-Agent), serta log aktivitas dan log kesalahan (error log) pada server.</p>\n\n<h3>1.9. Preferensi Pengguna</h3>\n<p>Pilihan bahasa (Indonesia atau English) dan mode tampilan (terang atau gelap). Preferensi ini disimpan pada perangkat Anda; preferensi mode gelap juga dapat dibaca dari akun Anda di server.</p>") }
    static var privacySection2Title: String { t("2. Legal Basis for Processing", "2. Dasar Hukum Pemrosesan Data") }
    static var privacySection2Body: String { t("<p>We process your personal data on the following legal bases under the PDP Law:</p>\n<ul>\n<li><strong>Consent</strong> &mdash; You give your consent when you start using the Platform, including when granting device permissions such as the notification permission;</li>\n<li><strong>Performance of an Agreement</strong> &mdash; Processing is necessary to perform the service agreement between the Customer Company and Us, as well as your employment or business relationship with the Customer Company;</li>\n<li><strong>Legal Obligation</strong> &mdash; Processing is necessary to comply with legal obligations, including tax regulations and the recording and archiving of financial documents;</li>\n<li><strong>Legitimate Interest</strong> &mdash; Processing is necessary for operational purposes, service improvement, and the security of the Platform.</li>\n</ul>", "<p>Kami memproses data pribadi Anda berdasarkan dasar hukum berikut sesuai UU PDP:</p>\n<ul>\n<li><strong>Persetujuan</strong> &mdash; Anda memberikan persetujuan pada saat mulai menggunakan Platform, termasuk saat memberikan izin perangkat seperti izin notifikasi;</li>\n<li><strong>Pelaksanaan Perjanjian</strong> &mdash; Pemrosesan diperlukan untuk pelaksanaan perjanjian layanan antara Perusahaan Pengguna dengan Kami serta hubungan kerja atau kerja sama Anda dengan Perusahaan Pengguna;</li>\n<li><strong>Kewajiban Hukum</strong> &mdash; Pemrosesan diperlukan untuk memenuhi kewajiban hukum, termasuk peraturan di bidang perpajakan serta pencatatan dan kearsipan dokumen keuangan;</li>\n<li><strong>Kepentingan Sah (Legitimate Interest)</strong> &mdash; Pemrosesan diperlukan untuk tujuan operasional, peningkatan layanan, dan keamanan Platform.</li>\n</ul>") }
    static var privacySection3Title: String { t("3. Purposes of Data Use", "3. Tujuan Penggunaan Data") }
    static var privacySection3Body: String { t("<p>The personal data collected is used for the following purposes:</p>\n<ul>\n<li>Providing, operating, and maintaining the Platform service;</li>\n<li>Verifying identity, managing access and workspace selection, and applying per-module access rights;</li>\n<li>Managing projects, milestones, discussions, tasks, subtasks, comments, notes, and files, including displaying schedules, deadlines, and delays;</li>\n<li>Processing internal helpdesk tickets and their replies;</li>\n<li>Processing financial document requests (Advance, Reimbursement, Petty Cash, and Settlement) and the multi-level approval workflow;</li>\n<li>Displaying a work summary on the Home screen, such as today's tasks, upcoming deadlines, and requests awaiting your approval;</li>\n<li>Sending in-app and push notifications about tasks, projects, tickets, approvals, and information from the Customer Company;</li>\n<li>Ensuring Users run a supported app version through a version check when the app is opened;</li>\n<li>Ensuring the security and integrity of the Platform, diagnosing system errors, and preventing misuse;</li>\n<li>Complying with applicable legal and regulatory obligations.</li>\n</ul>", "<p>Data pribadi yang dikumpulkan digunakan untuk tujuan-tujuan berikut:</p>\n<ul>\n<li>Menyediakan, mengoperasikan, dan memelihara layanan Platform;</li>\n<li>Memverifikasi identitas, mengelola akses dan pemilihan workspace, serta menerapkan hak akses per modul;</li>\n<li>Mengelola proyek, milestone, diskusi, tugas, sub-tugas, komentar, catatan, dan berkas, termasuk menampilkan jadwal, tenggat, dan keterlambatan;</li>\n<li>Memproses tiket helpdesk internal beserta balasannya;</li>\n<li>Memproses pengajuan dokumen keuangan (Advance, Reimbursement, Petty Cash, dan Settlement) dan alur persetujuan berjenjang (approval workflow);</li>\n<li>Menampilkan ringkasan pekerjaan di Beranda, seperti tugas hari ini, tenggat terdekat, dan pengajuan yang menunggu persetujuan Anda;</li>\n<li>Mengirimkan notifikasi dalam aplikasi dan notifikasi push terkait tugas, proyek, tiket, persetujuan, serta informasi dari Perusahaan Pengguna;</li>\n<li>Memastikan Pengguna memakai versi aplikasi yang didukung melalui pengecekan versi saat aplikasi dibuka;</li>\n<li>Memastikan keamanan dan integritas Platform, mendiagnosis kesalahan sistem, serta mencegah penyalahgunaan;</li>\n<li>Mematuhi kewajiban hukum dan regulasi yang berlaku.</li>\n</ul>") }
    static var privacySection4Title: String { t("4. Device Permissions, Location Data, and Biometrics", "4. Izin Perangkat, Data Lokasi, dan Biometrik") }
    static var privacySection4Body: String { t("<p><strong>4.1.</strong> The AGLIFT SISTEM application <strong>does not collect</strong> location data (GPS), does not request camera permission, does not take selfies, and does not process biometric data such as fingerprints or facial recognition.</p>\n<p><strong>4.2.</strong> The app only requests the following device permissions:</p>\n<ul>\n<li><strong>Internet</strong> &mdash; to connect to the Platform servers;</li>\n<li><strong>Notifications</strong> &mdash; to display push notifications. On Android 13 and later, this permission request appears after you log in and open the Home screen;</li>\n<li><strong>Photo and file access</strong> &mdash; only when you yourself choose to attach a file. The app reads only the files you select and does not scan the contents of your gallery or device storage.</li>\n</ul>\n<p><strong>4.3.</strong> You can revoke the notification or photo access permission at any time through your device settings. The app remains usable, but you will not receive push notifications or will not be able to attach files from your gallery.</p>", "<p><strong>4.1.</strong> Aplikasi AGLIFT SISTEM <strong>tidak mengumpulkan</strong> data lokasi (GPS), tidak meminta izin kamera, tidak mengambil foto selfie, dan tidak memproses data biometrik seperti sidik jari atau pengenalan wajah.</p>\n<p><strong>4.2.</strong> Aplikasi hanya meminta izin perangkat berikut:</p>\n<ul>\n<li><strong>Internet</strong> &mdash; untuk terhubung ke server Platform;</li>\n<li><strong>Notifikasi</strong> &mdash; untuk menampilkan notifikasi push. Pada Android 13 ke atas, permintaan izin ini muncul setelah Anda masuk dan membuka Beranda;</li>\n<li><strong>Akses foto dan berkas</strong> &mdash; hanya pada saat Anda sendiri memilih untuk melampirkan berkas. Aplikasi hanya membaca berkas yang Anda pilih dan tidak memindai isi galeri atau penyimpanan perangkat Anda.</li>\n</ul>\n<p><strong>4.3.</strong> Anda dapat mencabut izin notifikasi atau akses foto kapan saja melalui pengaturan perangkat. Aplikasi tetap dapat digunakan, namun Anda tidak akan menerima notifikasi push atau tidak dapat melampirkan berkas dari galeri.</p>") }
    static var privacySection5Title: String { t("5. Data Storage and Security", "5. Penyimpanan dan Keamanan Data") }
    static var privacySection5Body: String { t("<p><strong>5.1.</strong> Personal data is stored on the Platform servers, while file attachments are stored on a file storage server (Network Attached Storage/NAS) managed for the Platform. This infrastructure is located in the territory of the Republic of Indonesia and/or in data centers that meet international security standards.</p>\n<p><strong>5.2.</strong> We apply appropriate technical and organizational security measures, including:</p>\n<ul>\n<li>Encryption of data in transit (TLS/SSL) and at rest (encryption at rest);</li>\n<li>Role-based access control and per-module access rights following the principle of least privilege, as well as separation of data between workspaces so that one company's data cannot be accessed from another company's workspace;</li>\n<li>Token-based authentication and password hashing using the bcrypt algorithm; new passwords must meet a minimum length and are checked against a list of passwords known to have been leaked, without sending your password;</li>\n<li>Limits on the number of login and password change attempts; after a password is changed, sessions on other devices are ended automatically;</li>\n<li>Recording of activity logs and system error logs;</li>\n<li>Continuous security monitoring and threat detection;</li>\n<li>Regular data backups with disaster recovery procedures;</li>\n<li>Information security training for Our personnel who have access to the data.</li>\n</ul>\n<p><strong>5.3.</strong> On your device, the app stores the session token, account data, active workspace, and preferences in the app's internal storage. This data is deleted when you choose <strong>Logout</strong>. We recommend protecting your device with a screen lock and not lending a device that is logged in to your account.</p>\n<p><strong>5.4.</strong> Although We have implemented reasonable security measures, no system is completely immune to security risks. We will promptly notify the affected Users and/or Customer Companies in the event of a data breach in accordance with the PDP Law.</p>", "<p><strong>5.1.</strong> Data pribadi disimpan pada server Platform, sedangkan berkas lampiran disimpan pada server penyimpanan berkas (Network Attached Storage/NAS) yang dikelola untuk Platform. Infrastruktur tersebut terletak di wilayah Republik Indonesia dan/atau di pusat data yang memenuhi standar keamanan internasional.</p>\n<p><strong>5.2.</strong> Kami menerapkan langkah-langkah keamanan teknis dan organisasi yang sesuai, meliputi:</p>\n<ul>\n<li>Enkripsi data saat transmisi (TLS/SSL) dan penyimpanan (encryption at rest);</li>\n<li>Kontrol akses berbasis peran dan hak akses per modul dengan prinsip least privilege, serta pemisahan data antar-workspace sehingga data satu perusahaan tidak dapat diakses dari workspace perusahaan lain;</li>\n<li>Autentikasi berbasis token dan hashing kata sandi menggunakan algoritma bcrypt; kata sandi baru wajib memenuhi panjang minimum dan diperiksa terhadap daftar kata sandi yang diketahui pernah bocor tanpa mengirimkan kata sandi Anda;</li>\n<li>Pembatasan jumlah percobaan masuk (login) dan penggantian kata sandi; setelah kata sandi diganti, sesi di perangkat lain otomatis diakhiri;</li>\n<li>Pencatatan log aktivitas dan log kesalahan sistem;</li>\n<li>Pemantauan keamanan berkelanjutan dan deteksi ancaman;</li>\n<li>Pencadangan data berkala (regular backup) dengan prosedur pemulihan bencana;</li>\n<li>Pelatihan keamanan informasi bagi personel Kami yang memiliki akses terhadap data.</li>\n</ul>\n<p><strong>5.3.</strong> Pada perangkat Anda, aplikasi menyimpan token sesi, data akun, workspace aktif, dan preferensi di penyimpanan internal aplikasi. Data tersebut dihapus saat Anda memilih <strong>Keluar</strong> (logout). Kami menyarankan Anda melindungi perangkat dengan kunci layar dan tidak meminjamkan perangkat yang sedang masuk ke akun Anda.</p>\n<p><strong>5.4.</strong> Meskipun Kami telah menerapkan langkah-langkah keamanan yang wajar, tidak ada sistem yang sepenuhnya kebal terhadap risiko keamanan. Kami akan segera memberitahukan Pengguna dan/atau Perusahaan Pengguna yang terdampak apabila terjadi insiden kebocoran data sesuai dengan ketentuan UU PDP.</p>") }
    static var privacySection6Title: String { t("6. Data Retention Period", "6. Masa Retensi Data") }
    static var privacySection6Body: String { t("<p><strong>6.1.</strong> Personal data is retained for as long as your account is active, for as long as the Customer Company uses the Platform, and for as long as necessary to fulfill the purposes set out in this policy.</p>\n<p><strong>6.2.</strong> Work data and financial documents you create are part of the Customer Company's work records, so they may remain stored after your account is deactivated in accordance with the Customer Company's policy and the provisions of this section.</p>\n<p><strong>6.3.</strong> After a Customer Company stops using the Platform, its data will be retained for <strong>30 (thirty) calendar days</strong> for data download and migration purposes. After that period, the data will be permanently deleted and cannot be recovered.</p>\n<p><strong>6.4.</strong> Your device's push notification token registration is deleted from the server when you log out of the app while connected to the internet.</p>\n<p><strong>6.5.</strong> Certain data may be retained longer where required by applicable laws and regulations, including obligations to retain financial and tax documents.</p>", "<p><strong>6.1.</strong> Data pribadi disimpan selama akun Anda aktif, selama Perusahaan Pengguna menggunakan Platform, dan selama diperlukan untuk memenuhi tujuan yang telah ditetapkan dalam kebijakan ini.</p>\n<p><strong>6.2.</strong> Data pekerjaan dan dokumen keuangan yang Anda buat merupakan bagian dari catatan kerja Perusahaan Pengguna, sehingga dapat tetap disimpan setelah akun Anda dinonaktifkan sesuai kebijakan Perusahaan Pengguna dan ketentuan bagian ini.</p>\n<p><strong>6.3.</strong> Setelah Perusahaan Pengguna berhenti menggunakan Platform, datanya akan disimpan selama <strong>30 (tiga puluh) hari kalender</strong> untuk keperluan pengunduhan dan migrasi data. Setelah periode tersebut, data akan dihapus secara permanen dan tidak dapat dipulihkan.</p>\n<p><strong>6.4.</strong> Pendaftaran token notifikasi push perangkat Anda dihapus dari server saat Anda keluar (logout) dari aplikasi dalam keadaan terhubung ke internet.</p>\n<p><strong>6.5.</strong> Data tertentu dapat disimpan lebih lama apabila diwajibkan oleh peraturan perundang-undangan yang berlaku, termasuk kewajiban penyimpanan dokumen keuangan dan perpajakan.</p>") }
    static var privacySection7Title: String { t("7. Data Sharing and Disclosure", "7. Pembagian dan Pengungkapan Data") }
    static var privacySection7Body: String { t("<p><strong>7.1.</strong> We <strong>do not sell, rent, or trade</strong> Users' personal data to third parties for commercial purposes.</p>\n<p><strong>7.2.</strong> Personal data may be shared with or disclosed to the following parties in certain circumstances:</p>\n<ul>\n<li><strong>The Customer Company and Other Users in the Same Workspace</strong> &mdash; Administrators and other Users can access data according to the assigned roles and access rights; for example, project and task members can see the related tasks, comments, notes, discussions, and files; approvers can see financial documents awaiting their approval; and ticket agents and groups can see the tickets assigned to them;</li>\n<li><strong>Third-Party Service Providers</strong> &mdash; Server and storage infrastructure providers, email services, system error monitoring services, and push notification services, namely Firebase Cloud Messaging (Google) for Android and the Apple Push Notification service for iOS, including through a third-party push service provider (BuzzKit) where used. Push notification services receive the device token as well as the notification title and content; the push service provider for iOS may also receive your user ID, name, email address, company ID, and language preference. All such providers are bound by data processing agreements and confidentiality obligations;</li>\n<li><strong>Government Authorities</strong> &mdash; Where required by law, a court order, or an official request from an authorized government agency;</li>\n<li><strong>Professional Advisers</strong> &mdash; Legal advisers, auditors, or professional consultants who are bound by confidentiality obligations.</li>\n</ul>\n<p><strong>7.3.</strong> In the event of a merger, acquisition, or corporate restructuring, personal data may be transferred to a successor entity while maintaining an equivalent level of protection.</p>", "<p><strong>7.1.</strong> Kami <strong>tidak menjual, menyewakan, atau memperdagangkan</strong> data pribadi Pengguna kepada pihak ketiga untuk tujuan komersial.</p>\n<p><strong>7.2.</strong> Data pribadi dapat dibagikan atau diungkapkan kepada pihak-pihak berikut dalam keadaan tertentu:</p>\n<ul>\n<li><strong>Perusahaan Pengguna dan Pengguna Lain dalam Workspace yang Sama</strong> &mdash; Administrator dan Pengguna lain dapat mengakses data sesuai peran dan hak akses yang ditetapkan, misalnya anggota proyek dan tugas dapat melihat tugas, komentar, catatan, diskusi, dan berkas terkait; approver dapat melihat dokumen keuangan yang menunggu persetujuannya; serta agen dan grup tiket dapat melihat tiket yang ditugaskan kepadanya;</li>\n<li><strong>Penyedia Layanan Pihak Ketiga</strong> &mdash; Penyedia infrastruktur server dan penyimpanan, layanan email, layanan pemantauan kesalahan sistem, serta layanan notifikasi push, yaitu Firebase Cloud Messaging (Google) untuk Android dan Apple Push Notification service untuk iOS, termasuk melalui penyedia layanan push pihak ketiga (BuzzKit) apabila digunakan. Layanan notifikasi push menerima token perangkat serta judul dan isi notifikasi; penyedia layanan push untuk iOS juga dapat menerima ID pengguna, nama, alamat email, ID perusahaan, dan preferensi bahasa. Seluruh penyedia tersebut terikat oleh perjanjian pemrosesan data dan kewajiban kerahasiaan;</li>\n<li><strong>Otoritas Pemerintah</strong> &mdash; Apabila diwajibkan oleh hukum, perintah pengadilan, atau permintaan resmi dari instansi pemerintah yang berwenang;</li>\n<li><strong>Penasihat Profesional</strong> &mdash; Penasihat hukum, auditor, atau konsultan profesional yang terikat oleh kewajiban kerahasiaan.</li>\n</ul>\n<p><strong>7.3.</strong> Dalam hal terjadi penggabungan, akuisisi, atau restrukturisasi perusahaan, data pribadi dapat dialihkan kepada entitas penerus dengan tetap menjaga tingkat perlindungan yang setara.</p>") }
    static var privacySection8Title: String { t("8. Data Subject Rights", "8. Hak Subjek Data") }
    static var privacySection8Body: String { t("<p>In accordance with the PDP Law, you have the following rights regarding your personal data:</p>\n<ul>\n<li><strong>Right of Access</strong> &mdash; To obtain information about your personal data that We process;</li>\n<li><strong>Right to Rectification</strong> &mdash; To request correction or updating of inaccurate or incomplete personal data;</li>\n<li><strong>Right to Erasure</strong> &mdash; To request deletion of your personal data, taking into account applicable legal obligations and legitimate interests;</li>\n<li><strong>Right to Restriction</strong> &mdash; To request restriction of the processing of your personal data in certain circumstances;</li>\n<li><strong>Right to Portability</strong> &mdash; To obtain a copy of your personal data in a commonly used, machine-readable format;</li>\n<li><strong>Right to Object</strong> &mdash; To object to the processing of your personal data;</li>\n<li><strong>Right to Withdraw Consent</strong> &mdash; To withdraw consent previously given for certain data processing.</li>\n</ul>\n<p>Some data can be managed directly in the app, namely your password (Account tab, Change Password menu) and your language and dark mode preferences. Changes to other account data, such as your name, email address, or department, are made by the Customer Company's administrator.</p>\n<p>To exercise these rights, please contact Us using the contact details at the end of this policy. Requests will be processed within <strong>14 (fourteen) working days</strong> after the requester's identity has been verified.</p>\n<p><strong>Note:</strong> The exercise of certain rights (such as erasure and objection) may be affected by the policies of the Customer Company that provided your account and by applicable legal obligations, including the obligation to retain financial documents.</p>", "<p>Sesuai dengan UU PDP, Anda memiliki hak-hak berikut terkait data pribadi Anda:</p>\n<ul>\n<li><strong>Hak Akses</strong> &mdash; Memperoleh informasi mengenai data pribadi Anda yang Kami proses;</li>\n<li><strong>Hak Perbaikan</strong> &mdash; Meminta perbaikan atau pembaruan atas data pribadi yang tidak akurat atau tidak lengkap;</li>\n<li><strong>Hak Penghapusan</strong> &mdash; Meminta penghapusan data pribadi Anda, dengan mempertimbangkan kewajiban hukum dan kepentingan sah yang berlaku;</li>\n<li><strong>Hak Pembatasan</strong> &mdash; Meminta pembatasan pemrosesan data pribadi Anda dalam keadaan tertentu;</li>\n<li><strong>Hak Portabilitas</strong> &mdash; Memperoleh salinan data pribadi Anda dalam format yang umum digunakan dan dapat dibaca mesin;</li>\n<li><strong>Hak Keberatan</strong> &mdash; Mengajukan keberatan atas pemrosesan data pribadi Anda;</li>\n<li><strong>Hak Penarikan Persetujuan</strong> &mdash; Menarik kembali persetujuan yang telah diberikan untuk pemrosesan data tertentu.</li>\n</ul>\n<p>Sebagian data dapat Anda kelola langsung di aplikasi, yaitu kata sandi (tab Akun, menu Ubah Password) serta preferensi bahasa dan mode gelap. Perubahan data akun lainnya, seperti nama, alamat email, atau departemen, dilakukan oleh administrator Perusahaan Pengguna.</p>\n<p>Untuk melaksanakan hak-hak tersebut, silakan menghubungi Kami melalui kontak yang tercantum pada bagian akhir kebijakan ini. Permohonan akan diproses dalam jangka waktu <strong>14 (empat belas) hari kerja</strong> setelah verifikasi identitas pemohon.</p>\n<p><strong>Catatan:</strong> Pelaksanaan hak-hak tertentu (seperti penghapusan dan keberatan) dapat dipengaruhi oleh kebijakan Perusahaan Pengguna yang memberikan akun kepada Anda serta kewajiban hukum yang berlaku, termasuk kewajiban penyimpanan dokumen keuangan.</p>") }
    static var privacySection9Title: String { t("9. Local Storage and Tracking Technologies", "9. Penyimpanan Lokal dan Teknologi Pelacakan") }
    static var privacySection9Body: String { t("<p><strong>9.1.</strong> The app stores the following data on your device for operational purposes:</p>\n<ul>\n<li>A session token so that you stay logged in to your account;</li>\n<li>Your account data and the currently active workspace;</li>\n<li>Language and display mode preferences;</li>\n<li>Temporary copies (cache) of images, such as profile photos, and files you download to open.</li>\n</ul>\n<p><strong>9.2.</strong> The app <strong>does not use</strong> third-party advertising, analytics, or tracking services for advertising or profiling purposes. The Firebase component in the Android app is used only to receive push notifications.</p>", "<p><strong>9.1.</strong> Aplikasi menyimpan data berikut pada perangkat Anda untuk keperluan operasional:</p>\n<ul>\n<li>Token sesi agar Anda tetap masuk ke akun;</li>\n<li>Data akun dan workspace yang sedang aktif;</li>\n<li>Preferensi bahasa dan mode tampilan;</li>\n<li>Salinan sementara (cache) gambar, seperti foto profil, serta berkas yang Anda unduh untuk dibuka.</li>\n</ul>\n<p><strong>9.2.</strong> Aplikasi <strong>tidak menggunakan</strong> layanan iklan, analitik, atau pelacakan pihak ketiga untuk tujuan periklanan atau profiling. Komponen Firebase pada aplikasi Android hanya digunakan untuk menerima notifikasi push.</p>") }
    static var privacySection10Title: String { t("10. Cross-Border Data Transfers", "10. Transfer Data Lintas Batas") }
    static var privacySection10Body: String { t("<p><strong>10.1.</strong> In principle, personal data is processed and stored within the territory of the Republic of Indonesia.</p>\n<p><strong>10.2.</strong> If data needs to be transferred outside Indonesia (for example, for backup infrastructure), such a transfer will only be made to jurisdictions that provide an equivalent or higher level of data protection, or under an agreement containing adequate data protection clauses in accordance with the PDP Law.</p>\n<p><strong>10.3.</strong> The push notification services referred to in section 7.2 are operated by global providers, so the device token and notification content may be processed outside Indonesia by those providers.</p>", "<p><strong>10.1.</strong> Pada prinsipnya, data pribadi diproses dan disimpan di wilayah Republik Indonesia.</p>\n<p><strong>10.2.</strong> Apabila terdapat kebutuhan untuk mentransfer data ke luar wilayah Indonesia (misalnya untuk keperluan infrastruktur cadangan), transfer tersebut hanya akan dilakukan ke yurisdiksi yang memberikan tingkat perlindungan data yang setara atau lebih tinggi, atau berdasarkan perjanjian yang memuat klausul perlindungan data yang memadai sesuai ketentuan UU PDP.</p>\n<p><strong>10.3.</strong> Layanan notifikasi push sebagaimana dimaksud pada bagian 7.2 dioperasikan oleh penyedia global, sehingga token perangkat dan isi notifikasi dapat diproses di luar wilayah Indonesia oleh penyedia tersebut.</p>") }
    static var privacySection11Title: String { t("11. Children's Data Protection", "11. Perlindungan Data Anak") }
    static var privacySection11Body: String { t("<p>This Platform is not intended for use by individuals under 18 (eighteen) years of age. We do not knowingly collect personal data from children. If We become aware that children's data has been collected unintentionally, We will promptly delete it.</p>", "<p>Platform ini tidak ditujukan untuk digunakan oleh individu yang berusia di bawah 18 (delapan belas) tahun. Kami tidak secara sengaja mengumpulkan data pribadi dari anak-anak. Apabila Kami mengetahui bahwa data anak telah terkumpul secara tidak sengaja, Kami akan segera menghapus data tersebut.</p>") }
    static var privacySection12Title: String { t("12. Responsibilities of the Customer Company as Data Controller", "12. Tanggung Jawab Perusahaan Pengguna sebagai Pengendali Data") }
    static var privacySection12Body: String { t("<p><strong>12.1.</strong> In the context of a Customer Company using the Platform to manage its internal work and financial documents, the Customer Company acts as the <strong>Personal Data Controller</strong> and We act as the <strong>Personal Data Processor</strong> as defined in the PDP Law. Where the Customer Company is Us, We act as the Personal Data Controller.</p>\n<p><strong>12.2.</strong> The Customer Company is responsible for:</p>\n<ul>\n<li>Obtaining valid consent from its employees or users for data processing through the Platform;</li>\n<li>Ensuring compliance with the company's internal privacy policies and applicable laws and regulations;</li>\n<li>Managing user accounts and access rights within its organization responsibly, including deactivating accounts that are no longer entitled;</li>\n<li>Ensuring that third-party data entered into the Platform, such as payment recipient details and account numbers, is obtained and used lawfully.</li>\n</ul>", "<p><strong>12.1.</strong> Dalam konteks penggunaan Platform oleh Perusahaan Pengguna untuk mengelola pekerjaan dan dokumen keuangan internalnya, Perusahaan Pengguna bertindak sebagai <strong>Pengendali Data Pribadi</strong> dan Kami bertindak sebagai <strong>Prosesor Data Pribadi</strong> sesuai definisi dalam UU PDP. Apabila Perusahaan Pengguna adalah Kami sendiri, Kami bertindak sebagai Pengendali Data Pribadi.</p>\n<p><strong>12.2.</strong> Perusahaan Pengguna bertanggung jawab untuk:</p>\n<ul>\n<li>Memperoleh persetujuan yang sah dari karyawan atau penggunanya untuk pemrosesan data melalui Platform;</li>\n<li>Memastikan kepatuhan terhadap kebijakan privasi internal perusahaan dan peraturan perundang-undangan yang berlaku;</li>\n<li>Mengelola akun dan hak akses pengguna dalam organisasinya secara bertanggung jawab, termasuk menonaktifkan akun yang tidak lagi berhak;</li>\n<li>Memastikan data pihak lain yang diinput ke Platform, seperti data penerima pembayaran dan nomor rekening, diperoleh dan digunakan secara sah.</li>\n</ul>") }
    static var privacySection13Title: String { t("13. Data Security Incidents", "13. Insiden Keamanan Data") }
    static var privacySection13Body: String { t("<p><strong>13.1.</strong> In the event of a personal data breach, We will:</p>\n<ul>\n<li>Take immediate action to reduce the impact and prevent the incident from spreading;</li>\n<li>Notify the affected Customer Companies within <strong>3 x 24 hours</strong> after the incident is identified;</li>\n<li>Notify the competent supervisory authority in accordance with the PDP Law;</li>\n<li>Provide the necessary information to the affected data subjects.</li>\n</ul>", "<p><strong>13.1.</strong> Dalam hal terjadi insiden kebocoran data pribadi, Kami akan:</p>\n<ul>\n<li>Mengambil tindakan segera untuk mengurangi dampak dan mencegah perluasan insiden;</li>\n<li>Memberitahukan Perusahaan Pengguna yang terdampak dalam waktu <strong>3 x 24 jam</strong> setelah insiden teridentifikasi;</li>\n<li>Menyampaikan pemberitahuan kepada lembaga pengawas yang berwenang sesuai ketentuan UU PDP;</li>\n<li>Menyediakan informasi yang diperlukan kepada subjek data yang terdampak.</li>\n</ul>") }
    static var privacySection14Title: String { t("14. Changes to This Privacy Policy", "14. Perubahan Kebijakan Privasi") }
    static var privacySection14Body: String { t("<p>We may update this Privacy Policy from time to time to reflect changes in data management practices, app features, or applicable regulations. Material changes will be communicated through a notice in the Platform or by email at least <strong>14 (fourteen) days</strong> before they take effect. The latest version of this Privacy Policy will always be available from the Account menu in the app.</p>", "<p>Kami dapat memperbarui Kebijakan Privasi ini secara berkala untuk mencerminkan perubahan dalam praktik pengelolaan data, fitur aplikasi, atau peraturan yang berlaku. Perubahan material akan diinformasikan melalui pemberitahuan dalam Platform atau email minimal <strong>14 (empat belas) hari</strong> sebelum berlaku efektif. Versi terbaru Kebijakan Privasi ini akan selalu tersedia melalui menu Akun di aplikasi.</p>") }
    static var privacySection15Title: String { t("15. Data Protection Officer Contact", "15. Kontak Petugas Pelindungan Data") }
    static var privacySection15Body: String { t("<p>For questions, requests, or complaints regarding the processing of your personal data, please contact:</p>\n<p><strong>Personal Data Protection Officer (DPO)</strong><br>\nPT Aglift Teknologi Indonesia<br>\nEmail: <a href=\"mailto:privacy@aglift.com\">privacy@aglift.com</a><br>\nAlternative Email: <a href=\"mailto:dpo@aglift.com\">dpo@aglift.com</a><br>\nWebsite: <a href=\"https://www.aglift.com\">www.aglift.com</a></p>\n\n<p>By using AGLIFT SISTEM, you confirm that you have read, understood, and agreed to the Privacy Policy set out in this document.</p>", "<p>Untuk pertanyaan, permintaan, atau keluhan terkait pemrosesan data pribadi Anda, silakan hubungi:</p>\n<p><strong>Petugas Pelindungan Data Pribadi (DPO)</strong><br>\nPT Aglift Teknologi Indonesia<br>\nEmail: <a href=\"mailto:privacy@aglift.com\">privacy@aglift.com</a><br>\nEmail Alternatif: <a href=\"mailto:dpo@aglift.com\">dpo@aglift.com</a><br>\nWebsite: <a href=\"https://www.aglift.com\">www.aglift.com</a></p>\n\n<p>Dengan menggunakan AGLIFT SISTEM, Anda menyatakan bahwa Anda telah membaca, memahami, dan menyetujui Kebijakan Privasi yang tertuang dalam dokumen ini.</p>") }
    static var termsIntro: String { t("<p>Welcome to <strong>AGLIFT SISTEM</strong>. By accessing and using this application, you agree to and are bound by all of the terms and conditions set out below. Please read this document carefully before using our services.</p>", "<p>Selamat datang di <strong>AGLIFT SISTEM</strong>. Dengan mengakses dan menggunakan aplikasi ini, Anda menyetujui serta terikat oleh seluruh syarat dan ketentuan yang ditetapkan di bawah ini. Harap membaca dokumen ini secara saksama sebelum menggunakan layanan kami.</p>") }
    static var termsSection1Title: String { t("1. Definitions", "1. Definisi") }
    static var termsSection1Body: String { t("<p>In this document, the following terms have the following meanings:</p>\n<ul>\n<li><strong>\"Platform\"</strong> refers to the AGLIFT SISTEM mobile application for Android and iOS, including all features, modules, and the server services (API) that support it.</li>\n<li><strong>\"Company\"</strong> or <strong>\"We\"</strong> refers to PT Aglift Teknologi Indonesia as the provider and operator of the Platform.</li>\n<li><strong>\"Customer Company\"</strong> refers to a business entity or organization that has a workspace on the Platform and provides accounts to Users.</li>\n<li><strong>\"User\"</strong> or <strong>\"you\"</strong> refers to any individual given an account to access and/or use the Platform, including but not limited to administrators, managers, approvers, ticket agents, and team members.</li>\n<li><strong>\"Workspace\"</strong> refers to the work space belonging to one Customer Company on the Platform. One User account may belong to more than one Workspace.</li>\n<li><strong>\"Financial Documents\"</strong> refers to Advance, Reimbursement, Petty Cash, and Settlement requests created through the Platform.</li>\n<li><strong>\"Data\"</strong> refers to all information entered, uploaded, processed, or stored through the Platform.</li>\n</ul>", "<p>Dalam dokumen ini, istilah-istilah berikut memiliki pengertian sebagai berikut:</p>\n<ul>\n<li><strong>\"Platform\"</strong> merujuk pada aplikasi mobile AGLIFT SISTEM untuk Android dan iOS, termasuk seluruh fitur, modul, dan layanan server (API) yang mendukungnya.</li>\n<li><strong>\"Perusahaan\"</strong> atau <strong>\"Kami\"</strong> merujuk pada PT Aglift Teknologi Indonesia selaku penyedia dan pengelola Platform.</li>\n<li><strong>\"Perusahaan Pengguna\"</strong> merujuk pada badan usaha atau organisasi yang memiliki workspace di Platform dan memberikan akun kepada Pengguna.</li>\n<li><strong>\"Pengguna\"</strong> atau <strong>\"Anda\"</strong> merujuk pada setiap individu yang diberi akun untuk mengakses dan/atau menggunakan Platform, termasuk namun tidak terbatas pada administrator, manajer, approver, agen tiket, dan anggota tim.</li>\n<li><strong>\"Workspace\"</strong> merujuk pada ruang kerja milik satu Perusahaan Pengguna di Platform. Satu akun Pengguna dapat tergabung di lebih dari satu Workspace.</li>\n<li><strong>\"Dokumen Keuangan\"</strong> merujuk pada pengajuan Advance, Reimbursement, Petty Cash, dan Settlement yang dibuat melalui Platform.</li>\n<li><strong>\"Data\"</strong> merujuk pada seluruh informasi yang diinput, diunggah, diproses, atau disimpan melalui Platform.</li>\n</ul>") }
    static var termsSection2Title: String { t("2. Scope of Services", "2. Ruang Lingkup Layanan") }
    static var termsSection2Body: String { t("<p>AGLIFT SISTEM is a companion application to a company's internal work system that provides services including:</p>\n<ul>\n<li>Account access and Workspace selection;</li>\n<li>Management of projects, milestones, project members, and project discussions;</li>\n<li>Management of tasks and subtasks, including schedules and deadlines, comments, notes, and file attachments;</li>\n<li>Internal helpdesk tickets and their replies;</li>\n<li>Financial Document requests (Advance, Reimbursement, Petty Cash, and Settlement);</li>\n<li>A multi-level approval workflow for Financial Documents;</li>\n<li>In-app and push notifications;</li>\n<li>A work summary on the Home screen;</li>\n<li>Other features and modules according to the access rights granted by the Customer Company.</li>\n</ul>\n<p>We reserve the right to add, change, or discontinue certain features from time to time with reasonable notice to Users.</p>", "<p>AGLIFT SISTEM merupakan aplikasi pendamping sistem kerja internal perusahaan yang menyediakan layanan meliputi:</p>\n<ul>\n<li>Akses akun dan pemilihan Workspace;</li>\n<li>Pengelolaan proyek, milestone, anggota proyek, dan diskusi proyek;</li>\n<li>Pengelolaan tugas dan sub-tugas, termasuk jadwal dan tenggat, komentar, catatan, serta lampiran berkas;</li>\n<li>Tiket helpdesk internal beserta balasannya;</li>\n<li>Pengajuan Dokumen Keuangan (Advance, Reimbursement, Petty Cash, dan Settlement);</li>\n<li>Sistem persetujuan berjenjang (approval workflow) untuk Dokumen Keuangan;</li>\n<li>Notifikasi dalam aplikasi dan notifikasi push;</li>\n<li>Ringkasan pekerjaan di Beranda;</li>\n<li>Fitur dan modul lainnya sesuai hak akses yang diberikan oleh Perusahaan Pengguna.</li>\n</ul>\n<p>Kami berhak menambah, mengubah, atau menghentikan fitur tertentu dari waktu ke waktu dengan pemberitahuan yang wajar kepada Pengguna.</p>") }
    static var termsSection3Title: String { t("3. User Accounts", "3. Akun Pengguna") }
    static var termsSection3Body: String { t("<p><strong>3.1.</strong> User accounts are created and managed by the Customer Company's administrator. The app does not offer self-service account registration.</p>\n<p><strong>3.2.</strong> Each User is fully responsible for the confidentiality of their own account credentials (email and password). All activity carried out through a User's account, including submitting and approving Financial Documents, is deemed a valid action of that User.</p>\n<p><strong>3.3.</strong> Users must promptly notify Us and/or the Customer Company's administrator if they know of or suspect any unauthorized use of their account.</p>\n<p><strong>3.4.</strong> We and/or the Customer Company may suspend or deactivate the account of a User suspected of violating these terms without prior notice.</p>\n<p><strong>3.5.</strong> A User's access rights to each module are determined by the Customer Company's administrator. Menus and features that do not match the User's access rights will not be displayed.</p>", "<p><strong>3.1.</strong> Akun Pengguna dibuat dan dikelola oleh administrator Perusahaan Pengguna. Aplikasi tidak menyediakan pendaftaran akun secara mandiri.</p>\n<p><strong>3.2.</strong> Setiap Pengguna bertanggung jawab penuh atas kerahasiaan kredensial akun (email dan kata sandi) masing-masing. Segala aktivitas yang dilakukan melalui akun Pengguna, termasuk pengajuan dan persetujuan Dokumen Keuangan, dianggap sebagai tindakan yang sah dari Pengguna tersebut.</p>\n<p><strong>3.3.</strong> Pengguna wajib segera memberitahukan Kami dan/atau administrator Perusahaan Pengguna apabila mengetahui atau mencurigai adanya penggunaan tidak sah atas akun miliknya.</p>\n<p><strong>3.4.</strong> Kami dan/atau Perusahaan Pengguna berhak menangguhkan atau menonaktifkan akun Pengguna yang terindikasi melanggar ketentuan ini tanpa pemberitahuan terlebih dahulu.</p>\n<p><strong>3.5.</strong> Hak akses Pengguna pada setiap modul ditentukan oleh administrator Perusahaan Pengguna. Menu dan fitur yang tidak sesuai dengan hak akses Pengguna tidak akan ditampilkan.</p>") }
    static var termsSection4Title: String { t("4. User Rights and Obligations", "4. Hak dan Kewajiban Pengguna") }
    static var termsSection4Body: String { t("<p><strong>4.1. Users are entitled to:</strong></p>\n<ul>\n<li>Access and use the Platform's features according to the access rights granted by the Customer Company;</li>\n<li>Receive technical support in accordance with the service terms;</li>\n<li>Request an export of their data in accordance with the applicable procedure.</li>\n</ul>\n<p><strong>4.2. Users are obliged to:</strong></p>\n<ul>\n<li>Use the Platform only for lawful purposes and in accordance with applicable laws and regulations;</li>\n<li>Not take any action that may disrupt, damage, or endanger the integrity and security of the Platform;</li>\n<li>Not use the Platform to store, send, or distribute content that is unlawful, contains ethnic, religious, racial, or inter-group hatred (SARA), pornography, or other harmful content;</li>\n<li>Not reverse engineer, decompile, or otherwise attempt to access the Platform's source code;</li>\n<li>Not misuse work data, financial data, or the personal data of other Users accessed through the Platform for purposes outside the Customer Company's work needs;</li>\n<li>Ensure the accuracy and completeness of the data entered, including amounts, details, and account information in Financial Documents;</li>\n<li>Not upload files containing viruses or malicious code, or files that infringe the rights of others;</li>\n<li>Use the latest supported version of the app;</li>\n<li>Keep their account credentials safe and confidential.</li>\n</ul>", "<p><strong>4.1. Pengguna berhak:</strong></p>\n<ul>\n<li>Mengakses dan menggunakan fitur Platform sesuai hak akses yang diberikan oleh Perusahaan Pengguna;</li>\n<li>Memperoleh dukungan teknis sesuai dengan ketentuan layanan;</li>\n<li>Mengajukan permintaan ekspor data miliknya sesuai prosedur yang berlaku.</li>\n</ul>\n<p><strong>4.2. Pengguna berkewajiban:</strong></p>\n<ul>\n<li>Menggunakan Platform hanya untuk tujuan yang sah dan sesuai dengan peraturan perundang-undangan yang berlaku;</li>\n<li>Tidak melakukan tindakan yang dapat mengganggu, merusak, atau membahayakan integritas dan keamanan Platform;</li>\n<li>Tidak menggunakan Platform untuk menyimpan, mengirim, atau mendistribusikan konten yang bersifat melanggar hukum, mengandung unsur SARA, pornografi, atau konten berbahaya lainnya;</li>\n<li>Tidak melakukan reverse engineering, decompile, atau upaya lain untuk mengakses kode sumber Platform;</li>\n<li>Tidak menyalahgunakan data pekerjaan, data keuangan, maupun data pribadi Pengguna lain yang diakses melalui Platform untuk kepentingan di luar keperluan kerja Perusahaan Pengguna;</li>\n<li>Memastikan kebenaran dan kelengkapan data yang diinput, termasuk nominal, rincian, dan informasi rekening pada Dokumen Keuangan;</li>\n<li>Tidak mengunggah berkas yang mengandung virus atau kode berbahaya, maupun berkas yang melanggar hak pihak lain;</li>\n<li>Menggunakan versi aplikasi terbaru yang didukung;</li>\n<li>Menjaga keamanan dan kerahasiaan kredensial akun.</li>\n</ul>") }
    static var termsSection5Title: String { t("5. Intellectual Property Rights", "5. Hak Kekayaan Intelektual") }
    static var termsSection5Body: String { t("<p><strong>5.1.</strong> All intellectual property rights in the Platform, including but not limited to source code, interface design, logos, trademarks, documentation, and other related materials, are the exclusive property of PT Aglift Teknologi Indonesia and are protected by applicable intellectual property laws in the Republic of Indonesia and internationally.</p>\n<p><strong>5.2.</strong> Use of the Platform does not give Users ownership of Our intellectual property. Users are granted a limited, non-exclusive, non-transferable, and revocable license to use the Platform while their account is active.</p>\n<p><strong>5.3.</strong> Reproducing, distributing, modifying, or creating derivative works of the Platform without Our written consent is strictly prohibited.</p>", "<p><strong>5.1.</strong> Seluruh hak kekayaan intelektual atas Platform, termasuk namun tidak terbatas pada kode sumber, desain antarmuka, logo, merek dagang, dokumentasi, dan materi terkait lainnya, merupakan milik eksklusif PT Aglift Teknologi Indonesia dan dilindungi oleh hukum hak kekayaan intelektual yang berlaku di Republik Indonesia dan secara internasional.</p>\n<p><strong>5.2.</strong> Penggunaan Platform tidak memberikan Pengguna hak kepemilikan atas kekayaan intelektual Kami. Pengguna diberikan lisensi terbatas, non-eksklusif, tidak dapat dipindahtangankan, dan dapat dicabut untuk menggunakan Platform selama akun Pengguna aktif.</p>\n<p><strong>5.3.</strong> Dilarang keras mereproduksi, mendistribusikan, memodifikasi, atau membuat karya turunan dari Platform tanpa persetujuan tertulis dari Kami.</p>") }
    static var termsSection6Title: String { t("6. Service Availability, Maintenance, and App Updates", "6. Ketersediaan Layanan, Pemeliharaan, dan Pembaruan Aplikasi") }
    static var termsSection6Body: String { t("<p><strong>6.1.</strong> We strive to provide the Platform service with an availability (uptime) of at least <strong>99.5%</strong> per month, excluding scheduled maintenance periods.</p>\n<p><strong>6.2.</strong> Scheduled maintenance will be announced to Users at least <strong>24 (twenty-four) hours</strong> in advance through a notice in the Platform or an official email.</p>\n<p><strong>6.3.</strong> We are not responsible for service disruptions caused by circumstances beyond Our control (force majeure), including but not limited to natural disasters, internet network outages, cyberattacks, government policies, or other extraordinary events.</p>\n<p><strong>6.4.</strong> To maintain security and compatibility, every new version of the app must be installed. If the installed version is older than the latest version, the app will display the <strong>Update Required</strong> screen and cannot be used until the User updates it through the official app store.</p>", "<p><strong>6.1.</strong> Kami berupaya menyediakan layanan Platform dengan tingkat ketersediaan (uptime) minimal <strong>99.5%</strong> per bulan, tidak termasuk periode pemeliharaan terjadwal.</p>\n<p><strong>6.2.</strong> Pemeliharaan terjadwal akan diinformasikan kepada Pengguna minimal <strong>24 (dua puluh empat) jam</strong> sebelum pelaksanaan melalui pemberitahuan dalam Platform atau email resmi.</p>\n<p><strong>6.3.</strong> Kami tidak bertanggung jawab atas gangguan layanan yang disebabkan oleh keadaan di luar kendali Kami (force majeure), termasuk namun tidak terbatas pada bencana alam, gangguan jaringan internet, serangan siber, kebijakan pemerintah, atau peristiwa luar biasa lainnya.</p>\n<p><strong>6.4.</strong> Untuk menjaga keamanan dan kompatibilitas, setiap versi baru aplikasi wajib dipasang. Apabila versi yang terpasang lebih lama dari versi terbaru, aplikasi akan menampilkan layar <strong>Pembaruan Diperlukan</strong> dan tidak dapat digunakan sampai Pengguna memperbaruinya melalui toko aplikasi resmi.</p>") }
    static var termsSection7Title: String { t("7. Financial Documents and Approvals", "7. Dokumen Keuangan dan Persetujuan") }
    static var termsSection7Body: String { t("<p><strong>7.1.</strong> Financial Document requests submitted through the Platform are subject to the Customer Company's internal policies, including rules on categories, amount limits, and supporting evidence. The Platform is a recording and approval tool; payments or fund disbursements are made by the Customer Company, not by Us.</p>\n<p><strong>7.2.</strong> Financial Documents with Draft status can still be edited or deleted by their creator. Once submitted, a Financial Document cannot be changed and will be processed through the approval workflow set by the Customer Company. Rejected documents can be copied into a new Draft to be corrected and resubmitted.</p>\n<p><strong>7.3.</strong> Users are responsible for the accuracy of the amounts, details, and account information submitted. Incorrect submissions may be subject to action in accordance with the Customer Company's policies.</p>\n<p><strong>7.4.</strong> An approval or rejection given by an approver through the Platform is recorded as a valid action of that approver and becomes part of the Financial Document's history.</p>\n<p><strong>7.5.</strong> Advances that have been paid are accounted for through a Settlement in accordance with the Customer Company's policies. Any difference between the Advance amount and the actual expenses is returned or paid in accordance with those policies.</p>", "<p><strong>7.1.</strong> Pengajuan Dokumen Keuangan melalui Platform tunduk pada kebijakan internal Perusahaan Pengguna, termasuk ketentuan mengenai kategori, batas nominal, dan bukti pendukung. Platform merupakan sarana pencatatan dan persetujuan; pembayaran atau pencairan dana dilakukan oleh Perusahaan Pengguna dan bukan oleh Kami.</p>\n<p><strong>7.2.</strong> Dokumen Keuangan berstatus Draft masih dapat diubah atau dihapus oleh pembuatnya. Setelah diajukan, Dokumen Keuangan tidak dapat diubah dan akan diproses melalui alur persetujuan yang ditetapkan Perusahaan Pengguna. Dokumen yang ditolak dapat disalin menjadi Draft baru untuk diperbaiki dan diajukan kembali.</p>\n<p><strong>7.3.</strong> Pengguna bertanggung jawab atas kebenaran nominal, rincian, dan informasi rekening yang diajukan. Pengajuan yang tidak benar dapat dikenai tindakan sesuai kebijakan Perusahaan Pengguna.</p>\n<p><strong>7.4.</strong> Persetujuan atau penolakan yang diberikan approver melalui Platform tercatat sebagai tindakan sah approver tersebut dan menjadi bagian dari riwayat Dokumen Keuangan.</p>\n<p><strong>7.5.</strong> Advance yang telah dibayarkan dipertanggungjawabkan melalui Settlement sesuai kebijakan Perusahaan Pengguna. Selisih antara nilai Advance dan realisasi pengeluaran dikembalikan atau dibayarkan sesuai kebijakan tersebut.</p>") }
    static var termsSection8Title: String { t("8. Limitation of Liability", "8. Batasan Tanggung Jawab") }
    static var termsSection8Body: String { t("<p><strong>8.1.</strong> The Platform is provided <strong>\"as is\"</strong> and <strong>\"as available\"</strong>. We make no warranties, express or implied, including but not limited to warranties of fitness for a particular purpose or non-infringement.</p>\n<p><strong>8.2.</strong> We are not liable for losses arising from decisions, approvals, or payments made by the Customer Company based on data entered by Users, or from a User's negligence in keeping their account confidential and their device secure.</p>\n<p><strong>8.3.</strong> We are not liable for any indirect, incidental, special, or consequential losses arising from the use of or inability to use the Platform.</p>", "<p><strong>8.1.</strong> Platform disediakan <strong>\"sebagaimana adanya\" (as is)</strong> dan <strong>\"sebagaimana tersedia\" (as available)</strong>. Kami tidak memberikan jaminan, baik tersurat maupun tersirat, termasuk namun tidak terbatas pada jaminan kesesuaian untuk tujuan tertentu atau jaminan tidak adanya pelanggaran.</p>\n<p><strong>8.2.</strong> Kami tidak bertanggung jawab atas kerugian yang timbul dari keputusan, persetujuan, atau pembayaran yang dilakukan Perusahaan Pengguna berdasarkan data yang diinput Pengguna, maupun dari kelalaian Pengguna dalam menjaga kerahasiaan akun dan keamanan perangkatnya.</p>\n<p><strong>8.3.</strong> Kami tidak bertanggung jawab atas kerugian tidak langsung, insidental, khusus, atau konsekuensial yang timbul dari penggunaan atau ketidakmampuan menggunakan Platform.</p>") }
    static var termsSection9Title: String { t("9. Termination", "9. Pengakhiran") }
    static var termsSection9Body: String { t("<p><strong>9.1.</strong> The Customer Company may stop using the Platform at any time by giving written notice in accordance with the service agreement. The Customer Company's administrator may deactivate a User's account at any time, for example when an employment relationship ends.</p>\n<p><strong>9.2.</strong> We may terminate or suspend the access of a User and/or Customer Company in the event of a material breach of these terms.</p>\n<p><strong>9.3.</strong> After termination, the Customer Company has <strong>30 (thirty) calendar days</strong> to request a data export. After that period, We may permanently delete all of the Customer Company's data from Our systems.</p>\n<p><strong>9.4.</strong> Users can stop using the Platform by choosing Logout and uninstalling the app from their device. Work data and Financial Documents that have been created remain stored as the Customer Company's work records in accordance with the Privacy Policy.</p>", "<p><strong>9.1.</strong> Perusahaan Pengguna dapat menghentikan penggunaan Platform kapan saja dengan memberikan pemberitahuan tertulis sesuai ketentuan perjanjian layanan. Administrator Perusahaan Pengguna dapat menonaktifkan akun Pengguna kapan saja, misalnya ketika hubungan kerja berakhir.</p>\n<p><strong>9.2.</strong> Kami berhak menghentikan atau menangguhkan akses Pengguna dan/atau Perusahaan Pengguna apabila terjadi pelanggaran material terhadap ketentuan ini.</p>\n<p><strong>9.3.</strong> Setelah pengakhiran, Perusahaan Pengguna memiliki waktu <strong>30 (tiga puluh) hari kalender</strong> untuk mengajukan permintaan ekspor data. Setelah periode tersebut, Kami berhak menghapus seluruh data Perusahaan Pengguna dari sistem Kami secara permanen.</p>\n<p><strong>9.4.</strong> Pengguna dapat berhenti menggunakan Platform dengan memilih Keluar (logout) dan menghapus aplikasi dari perangkatnya. Data pekerjaan dan Dokumen Keuangan yang telah dibuat tetap tersimpan sebagai catatan kerja Perusahaan Pengguna sesuai Kebijakan Privasi.</p>") }
    static var termsSection10Title: String { t("10. Indemnification", "10. Ganti Rugi (Indemnifikasi)") }
    static var termsSection10Body: String { t("<p>Users and Customer Companies agree to release, defend, and indemnify Us, including Our directors, employees, and affiliates, from and against any claims, demands, losses, liabilities, and costs (including legal fees) arising from or related to a User's breach of these terms and conditions or unauthorized use of the Platform.</p>", "<p>Pengguna dan Perusahaan Pengguna setuju untuk membebaskan, melindungi, dan mengganti rugi Kami, termasuk direksi, karyawan, dan afiliasinya, dari dan terhadap setiap klaim, tuntutan, kerugian, kewajiban, dan biaya (termasuk biaya hukum) yang timbul dari atau terkait dengan pelanggaran Pengguna terhadap syarat dan ketentuan ini atau penggunaan Platform yang tidak sah.</p>") }
    static var termsSection11Title: String { t("11. Governing Law and Dispute Resolution", "11. Hukum yang Berlaku dan Penyelesaian Sengketa") }
    static var termsSection11Body: String { t("<p><strong>11.1.</strong> These Terms and Conditions are governed by and construed in accordance with the laws of the Republic of Indonesia.</p>\n<p><strong>11.2.</strong> Any dispute arising from or related to these terms and conditions will first be resolved through amicable deliberation within <strong>30 (thirty) calendar days</strong>.</p>\n<p><strong>11.3.</strong> If deliberation does not result in a settlement, the dispute will be resolved through the Indonesian National Board of Arbitration (BANI) in Jakarta in accordance with the applicable rules.</p>", "<p><strong>11.1.</strong> Syarat dan Ketentuan ini diatur dan ditafsirkan berdasarkan hukum Negara Republik Indonesia.</p>\n<p><strong>11.2.</strong> Setiap sengketa yang timbul dari atau terkait dengan syarat dan ketentuan ini akan diselesaikan terlebih dahulu secara musyawarah untuk mufakat dalam jangka waktu <strong>30 (tiga puluh) hari kalender</strong>.</p>\n<p><strong>11.3.</strong> Apabila musyawarah tidak berhasil mencapai penyelesaian, sengketa akan diselesaikan melalui Badan Arbitrase Nasional Indonesia (BANI) di Jakarta sesuai dengan peraturan yang berlaku.</p>") }
    static var termsSection12Title: String { t("12. Severability", "12. Keterpisahan (Severability)") }
    static var termsSection12Body: String { t("<p>If any provision of this document is declared invalid or unenforceable by a court or competent authority, the remaining provisions will remain in full force and effect.</p>", "<p>Apabila suatu ketentuan dalam dokumen ini dinyatakan tidak sah atau tidak dapat diberlakukan oleh pengadilan atau badan yang berwenang, ketentuan lainnya tetap berlaku secara penuh dan efektif.</p>") }
    static var termsSection13Title: String { t("13. Changes to the Terms and Conditions", "13. Perubahan Syarat dan Ketentuan") }
    static var termsSection13Body: String { t("<p>We may change or update these Terms and Conditions at any time. Material changes will be communicated through a notice in the Platform or by email at least <strong>14 (fourteen) days</strong> before they take effect. Continued use of the Platform after the changes take effect is deemed acceptance of the updated terms and conditions.</p>", "<p>Kami berhak untuk mengubah atau memperbarui Syarat dan Ketentuan ini sewaktu-waktu. Perubahan material akan diinformasikan melalui pemberitahuan dalam Platform atau email minimal <strong>14 (empat belas) hari</strong> sebelum berlaku efektif. Penggunaan Platform yang berkelanjutan setelah perubahan berlaku dianggap sebagai persetujuan terhadap syarat dan ketentuan yang telah diperbarui.</p>") }
    static var termsSection14Title: String { t("14. Contact", "14. Kontak") }
    static var termsSection14Body: String { t("<p>For questions, clarifications, or correspondence regarding these Terms and Conditions, please contact:</p>\n<p><strong>PT Aglift Teknologi Indonesia</strong><br>\nEmail: <a href=\"mailto:legal@aglift.com\">legal@aglift.com</a><br>\nWebsite: <a href=\"https://www.aglift.com\">www.aglift.com</a></p>\n\n<p>By using AGLIFT SISTEM, you confirm that you have read, understood, and agreed to all of the Terms and Conditions set out in this document.</p>", "<p>Untuk pertanyaan, klarifikasi, atau korespondensi terkait Syarat dan Ketentuan ini, silakan hubungi:</p>\n<p><strong>PT Aglift Teknologi Indonesia</strong><br>\nEmail: <a href=\"mailto:legal@aglift.com\">legal@aglift.com</a><br>\nWebsite: <a href=\"https://www.aglift.com\">www.aglift.com</a></p>\n\n<p>Dengan menggunakan AGLIFT SISTEM, Anda menyatakan bahwa Anda telah membaca, memahami, dan menyetujui seluruh Syarat dan Ketentuan yang tertuang dalam dokumen ini.</p>") }
}
