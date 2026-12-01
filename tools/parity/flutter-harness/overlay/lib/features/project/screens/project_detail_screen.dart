import 'package:sistem_aglift/debug_env.dart';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/constants/app_permissions.dart';
import 'package:sistem_aglift/features/entity/providers/entity_provider.dart';
import 'package:sistem_aglift/features/permission/models/access_rules.dart';
import 'package:sistem_aglift/features/permission/providers/permission_provider.dart';
import 'package:sistem_aglift/features/project/models/discussion_category_model.dart';
import 'package:sistem_aglift/features/project/models/discussion_model.dart';
import 'package:sistem_aglift/features/project/models/milestone_model.dart';
import 'package:sistem_aglift/features/project/models/project_model.dart';
import 'package:sistem_aglift/features/project/providers/project_discussion_provider.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/features/project/providers/project_provider.dart';
import 'package:sistem_aglift/features/project/screens/discussion_detail_screen.dart';
import 'package:sistem_aglift/features/project/screens/project_form_screen.dart';
import 'package:sistem_aglift/features/project/screens/project_screen.dart'
    show showProjectDuplicateSheet;
import 'package:sistem_aglift/features/project/widgets/project_widgets.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/shared/widgets/html_text.dart';

// Header memakai palet kartu sapaan dashboard (navy + steel), bukan warna status.
const _kHeaderNavy = Color(0xFF00284F);
const _kSteel = Color(0xFFB8D2EC);
const _kHairline = Color.fromRGBO(150, 190, 230, 0.22);
const _kHeaderGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0A3463), Color(0xFF00284F), Color(0xFF001A36)],
  stops: [0.0, 0.6, 1.0],
);

// Ukuran isi kepala (dipakai widget DAN hitungan tinggi kepala; jaga agar sama).
const _kHeaderTitleStyle = TextStyle(
  fontSize: 20,
  fontWeight: FontWeight.w800,
  color: Colors.white,
  height: 1.25,
);
const _kHeaderTitleLine = 25.0; // 20 x 1.25
const _kHeaderMetaHeight = 22.0;
const _kHeaderProgressHeight = 18.0;

/// Skala huruf sistem; baris berteks di kepala ikut membesar bersama hurufnya.
double _headerTextScale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(20) / 20;

class ProjectDetailScreen extends StatefulWidget {
  static const int tabDiscussion = 3;

  final int projectId;
  final int initialTab;
  const ProjectDetailScreen({super.key, required this.projectId, this.initialTab = 0});

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _scrollCtrl = ScrollController();
  bool _isCollapsed = false;

  // Jarak gulir saat toolbar berganti dari chip kode + status menjadi judul
  // satu baris + status. Diisi ulang di _buildAppBar: tepat ketika judul besar
  // habis tergulir ke bawah toolbar (seperti judul besar iOS).
  double _collapseThreshold = 27.0;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this, initialIndex: widget.initialTab);
    _tabCtrl.addListener(_onTabChanged);
    _scrollCtrl.addListener(_onScroll);
    final debugTab = int.tryParse(aglDebugEnv['AGLIFT_PROJECT_TAB'] ?? '');
    if (debugTab != null) {
      Future.delayed(const Duration(milliseconds: 1500), () { if (mounted) _tabCtrl.animateTo(debugTab); });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProjectProvider>().fetchProjectDetail(widget.projectId);
      context.read<ProjectDiscussionProvider>().fetchCategories();
    });
  }

  void _onScroll() {
    final collapsed = _scrollCtrl.hasClients && _scrollCtrl.offset > _collapseThreshold;
    if (collapsed != _isCollapsed) setState(() => _isCollapsed = collapsed);
  }

  void _onTabChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _tabCtrl.removeListener(_onTabChanged);
    _tabCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<ProjectProvider>(
      builder: (context, provider, _) {
        if (provider.isLoadingDetail) {
          return _LoadingScaffold(isDark: isDark);
        }

        final current = provider.currentProject;
        if (current == null || current.id != widget.projectId) {
          if (provider.detailError != null) {
            return _ErrorScaffold(
              isDark: isDark,
              message: provider.detailError!,
              onRetry: () => provider.fetchProjectDetail(widget.projectId),
            );
          }
          return _LoadingScaffold(isDark: isDark);
        }

        final project = current;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: NestedScrollView(
            controller: _scrollCtrl,
            headerSliverBuilder: (_, innerBoxIsScrolled) => [
              _buildAppBar(isDark, project, provider),
            ],
            body: TabBarView(
              controller: _tabCtrl,
              children: [
                _OverviewTab(
                  project: project,
                  provider: provider,
                  isDark: isDark,
                  onOpenTab: (i) => _tabCtrl.animateTo(i),
                ),
                _MembersTab(provider: provider, isDark: isDark),
                _MilestonesTab(provider: provider, isDark: isDark),
                _DiscussionTab(isDark: isDark, projectId: widget.projectId),
              ],
            ),
          ),
        );
      },
    );
  }

  // Ukur lebar teks seperti yang akan tampil (ikut skala huruf sistem).
  double _measureText(String text, {required TextStyle style}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: ui.TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: double.infinity);
    return tp.width;
  }

  // Tinggi judul di kepala: 1 atau 2 baris, ikut skala huruf.
  double _headerTitleHeight(ProjectModel project) {
    final availableW = MediaQuery.sizeOf(context).width - 40; // padding 20 kiri-kanan
    final nameWraps = _measureText(
          project.projectName,
          style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
              .merge(_kHeaderTitleStyle),
        ) >
        availableW;
    return _kHeaderTitleLine * _headerTextScale(context) * (nameWraps ? 2 : 1);
  }

  // Tinggi kepala saat terbuka, TIDAK termasuk status bar (SliverAppBar
  // menambahkannya sendiri). Dari atas: toolbar 56 (chip kode + status ada di
  // toolbar) + 4 + judul (1 atau 2 baris) + 8 + baris tenggat + 10 + baris
  // progres + 64 (baris tab 48 + jarak 16). Baris berteks ikut skala huruf.
  double _computeExpandedHeight(double titleHeight) {
    final scale = _headerTextScale(context);
    return kToolbarHeight +
        4 +
        titleHeight +
        8 +
        _kHeaderMetaHeight * scale +
        10 +
        _kHeaderProgressHeight * scale +
        64;
  }

  SliverAppBar _buildAppBar(bool isDark, ProjectModel project, ProjectProvider provider) {
    final l10n = AppLocalizations.of(context);
    final statusDot = projectStatusDotColor(project.status);
    final statusLabel = projectStatusLabel(project.status, l10n);
    final code = project.projectShortCode;
    final titleHeight = _headerTitleHeight(project);
    final expandedHeight = _computeExpandedHeight(titleHeight);
    // Judul besar habis tergulir ke bawah toolbar pada jarak 4 + tingginya;
    // toolbar berganti ke judul satu baris tepat saat itu, supaya dua judul
    // tidak pernah tampil bersamaan.
    _collapseThreshold = (4 + titleHeight - 2).clamp(8.0, 400.0);

    return SliverAppBar(
      pinned: true,
      expandedHeight: expandedHeight,
      backgroundColor: _kHeaderNavy,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        color: Colors.white,
        onPressed: () => Navigator.pop(context),
      ),
      centerTitle: false,
      titleSpacing: 0,
      // Terbuka: chip kode + status di baris toolbar. Terlipat: keduanya
      // berganti menjadi judul satu baris + status.
      title: Stack(
        alignment: Alignment.centerLeft,
        children: [
          AnimatedOpacity(
            opacity: _isCollapsed ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 200),
            child: Row(
              children: [
                if (code != null && code.isNotEmpty) ...[
                  Flexible(child: _WhiteBadge(label: code, small: true)),
                  const SizedBox(width: 6),
                ],
                _WhiteBadge(label: statusLabel, pill: true, dot: statusDot),
              ],
            ),
          ),
          AnimatedOpacity(
            opacity: _isCollapsed ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    project.projectName,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: _WhiteBadge(label: statusLabel, pill: true, dot: statusDot),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [_AppBarMenu(isDark: isDark, project: project, provider: provider, projectId: widget.projectId)],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: _AppBarBackground(project: project, l10n: l10n),
      ),
      // Segmented control ala dashboard: track navy tipis, tab aktif pil putih
      // dengan teks navy, tab lain steel. Tinggi total tetap 48 (40 + 8).
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _kHairline),
            ),
            child: TabBar(
              controller: _tabCtrl,
              labelColor: _kHeaderNavy,
              unselectedLabelColor: _kSteel,
              labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              indicator: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: const EdgeInsets.all(4),
              // top 2 + Tab 36 + indicatorWeight 2 = 40 → label pas di tengah pil.
              // 8 kiri-kanan: dengan 16 label "Discussion" (bahasa Inggris) terpotong.
              labelPadding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
              splashBorderRadius: BorderRadius.circular(20),
              overlayColor: WidgetStateProperty.all(Colors.white.withValues(alpha: 0.08)),
              dividerColor: Colors.transparent,
              tabs: [
                Tab(height: 36, child: _MarqueeTabLabel(text: l10n.projectOverview, isActive: _tabCtrl.index == 0)),
                Tab(height: 36, child: _MarqueeTabLabel(text: l10n.taskMembers, isActive: _tabCtrl.index == 1)),
                Tab(height: 36, child: _MarqueeTabLabel(text: l10n.taskMilestone, isActive: _tabCtrl.index == 2)),
                Tab(height: 36, child: _MarqueeTabLabel(text: l10n.projectDiscussion, isActive: _tabCtrl.index == 3)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AppBar action menu
// ─────────────────────────────────────────────────────────────────────────────
class _AppBarMenu extends StatelessWidget {
  final bool isDark;
  final ProjectModel project;
  final ProjectProvider provider;
  final int projectId;

  const _AppBarMenu({
    required this.isDark,
    required this.project,
    required this.provider,
    required this.projectId,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final perm = context.watch<PermissionProvider>();
    final canEdit = !perm.isInitialized || perm.can(AppPermissions.editProjects);
    final canDuplicate = !perm.isInitialized || perm.can(AppPermissions.addProjects);
    final canDelete = !perm.isInitialized || perm.can(AppPermissions.deleteProjects);
    if (!canEdit && !canDuplicate && !canDelete) return const SizedBox.shrink();

    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: AppGlass.of(context).menu,
      onSelected: (v) async {
        if (v == 'edit') {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ProjectFormScreen(existing: project)),
          );
          if (context.mounted) provider.fetchProjectDetail(projectId);
        } else if (v == 'duplicate') {
          showProjectDuplicateSheet(context, project);
        } else if (v == 'delete') {
          showProjectDeleteDialog(
            context: context,
            project: project,
            provider: provider,
            onDeleted: () => Navigator.of(context).pop(),
          );
        }
      },
      itemBuilder: (_) => [
        if (canEdit)
          PopupMenuItem(
            value: 'edit',
            child: ProjectMenuEntry(icon: Icons.edit_rounded, label: l10n.projectEdit, color: AppColors.primary, isDark: isDark),
          ),
        if (canDuplicate)
          PopupMenuItem(
            value: 'duplicate',
            child: ProjectMenuEntry(icon: Icons.copy_rounded, label: l10n.projectDuplicate, color: AppColors.info, isDark: isDark),
          ),
        if (canDelete)
          PopupMenuItem(
            value: 'delete',
            child: ProjectMenuEntry(icon: Icons.delete_outline_rounded, label: l10n.projectDelete, color: AppColors.error, isDark: isDark),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// AppBar expanded background
// ─────────────────────────────────────────────────────────────────────────────
class _AppBarBackground extends StatelessWidget {
  final ProjectModel project;
  final AppLocalizations l10n;

  const _AppBarBackground({required this.project, required this.l10n});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: _kHeaderGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Cahaya lembut di kanan atas, sama dengan kartu sapaan dashboard.
          const Positioned(
            right: -60,
            top: -70,
            child: IgnorePointer(
              child: SizedBox(
                width: 220,
                height: 220,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Color.fromRGBO(74, 112, 153, 0.45), Color.fromRGBO(74, 112, 153, 0)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: _BelowToolbarFade(child: _content(context))),
        ],
      ),
    );
  }

  // Isi rata bawah; urutan dan ukurannya harus sama dengan hitungan di
  // _computeExpandedHeight (judul, 8, baris tenggat, 10, baris progres).
  Widget _content(BuildContext context) {
    return Padding(
      // 64 = 48 (TabBar height) + 16 (desired margin above TabBar)
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 64),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            project.projectName,
            style: _kHeaderTitleStyle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          _HeaderMeta(project: project, l10n: l10n),
          const SizedBox(height: 10),
          _HeaderProgress(pct: project.completionPercent ?? 0, l10n: l10n),
        ],
      ),
    );
  }
}

/// Isi kepala yang tergulir ke atas tidak boleh menimpa baris toolbar (chip
/// kode + status, atau judul terlipat): bagian yang masuk ke bawah toolbar
/// dipudarkan habis dalam 12 px terakhir.
class _BelowToolbarFade extends StatelessWidget {
  final Widget child;
  const _BelowToolbarFade({required this.child});

  @override
  Widget build(BuildContext context) {
    final settings = context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    if (settings == null) return child;
    // Tepi bawah toolbar dalam koordinat latar: latar setinggi maxExtent dan
    // ikut naik saat kepala terlipat. 48 = tinggi baris tab.
    final toolbarBottom = (settings.maxExtent - settings.currentExtent) + settings.minExtent - 48;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        final h = rect.height <= 0 ? 1.0 : rect.height;
        final end = (toolbarBottom / h).clamp(0.0, 1.0);
        final start = ((toolbarBottom - 12) / h).clamp(0.0, end);
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
          stops: [start, end],
        ).createShader(rect);
      },
      child: child,
    );
  }
}

/// Satu baris tenggat di kepala: rentang tanggal + sisa hari / terlambat, atau
/// "Selesai pada ..." untuk proyek selesai, atau "Tanpa Deadline".
class _HeaderMeta extends StatelessWidget {
  final ProjectModel project;
  final AppLocalizations l10n;

  const _HeaderMeta({required this.project, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final loc = Localizations.localeOf(context).languageCode == 'id' ? 'id_ID' : 'en_US';
    final full = DateFormat('d MMM yyyy', loc);
    final short = DateFormat('d MMM', loc);

    var icon = Icons.event_rounded;
    Color iconColor = _kSteel;
    String text;
    Widget? trailing;

    if (project.isCompleted) {
      icon = Icons.check_circle_rounded;
      iconColor = projectStatusDotColor('completed');
      text = project.completedOn != null
          ? '${l10n.projectCompletedOn} ${full.format(project.completedOn!)}'
          : _range(full, short);
      if (text.isEmpty) text = projectStatusLabel(project.status, l10n);
    } else if (project.deadline != null) {
      text = _range(full, short);
      trailing = ProjectDeadlineChip(deadline: project.deadline!);
    } else {
      icon = Icons.event_busy_rounded;
      text = project.startDate != null
          ? '${full.format(project.startDate!)} · ${l10n.projectNoDeadline}'
          : l10n.projectNoDeadline;
    }

    return SizedBox(
      height: _kHeaderMetaHeight * _headerTextScale(context),
      child: Row(
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: _kSteel),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }

  /// "12 Okt – 5 Des 2026"; tahun mulai ikut ditulis bila berbeda tahun.
  String _range(DateFormat full, DateFormat short) {
    final s = project.startDate;
    final d = project.deadline;
    if (d == null) return s != null ? full.format(s) : '';
    if (s == null) return full.format(d);
    final a = s.year == d.year ? short.format(s) : full.format(s);
    return '$a – ${full.format(d)}';
  }
}

class _HeaderProgress extends StatelessWidget {
  final int pct;
  final AppLocalizations l10n;

  const _HeaderProgress({required this.pct, required this.l10n});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: l10n.projectProgress,
      value: '$pct%',
      child: ExcludeSemantics(
        child: SizedBox(
          height: _kHeaderProgressHeight * _headerTextScale(context),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct / 100,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor: const AlwaysStoppedAnimation(Colors.white),
                    minHeight: 6,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$pct%',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WhiteBadge extends StatelessWidget {
  final String label;
  final bool small;
  final bool pill;
  final Color? dot;

  const _WhiteBadge({required this.label, this.small = false, this.pill = false, this.dot});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: pill ? 10 : 8,
        vertical: small ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(pill ? 20 : 6),
        border: pill ? Border.all(color: Colors.white.withValues(alpha: 0.4)) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: small ? 10 : 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: small ? 0.5 : 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Overview Tab
// ─────────────────────────────────────────────────────────────────────────────
class _OverviewTab extends StatelessWidget {
  final ProjectModel project;
  final ProjectProvider provider;
  final bool isDark;
  final ValueChanged<int> onOpenTab;

  const _OverviewTab({
    required this.project,
    required this.provider,
    required this.isDark,
    required this.onOpenTab,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fmt = DateFormat('d MMM yyyy', Localizations.localeOf(context).languageCode == 'id' ? 'id_ID' : 'en_US');
    // Ringkasan anggota/milestone di Ikhtisar mengikuti izin tabnya.
    final access = AccessRules.of(context);
    final showMembers = access.canViewProjectMembers && provider.members.isNotEmpty;
    final showMilestones = access.canViewMilestones(project) && provider.milestones.isNotEmpty;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 40 + MediaQuery.paddingOf(context).bottom),
      children: [
        _InfoCard(
          project: project,
          members: showMembers ? provider.members : const [],
          isDark: isDark,
          fmt: fmt,
          l10n: l10n,
          onOpenMembers: () => onOpenTab(1),
        ),
        if (htmlToPlainText(project.projectSummary).isNotEmpty) ...[
          const SizedBox(height: 12),
          _TextCard(
            isDark: isDark,
            label: l10n.projectSummaryLabel,
            text: project.projectSummary!,
            icon: Icons.subject_rounded,
          ),
        ],
        // Catatan yang kosong ('' atau hanya tag HTML) tidak ditampilkan.
        if (htmlToPlainText(project.notes).isNotEmpty) ...[
          const SizedBox(height: 12),
          _TextCard(
            isDark: isDark,
            label: l10n.projectNotesLabel,
            text: project.notes!,
            icon: Icons.sticky_note_2_outlined,
          ),
        ],
        if (showMilestones) ...[
          const SizedBox(height: 12),
          _MilestonePreviewCard(
            milestones: provider.milestones,
            isDark: isDark,
            fmt: fmt,
            l10n: l10n,
            onOpen: () => onOpenTab(2),
          ),
        ],
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final ProjectModel project;
  final List<ProjectMemberModel> members;
  final bool isDark;
  final DateFormat fmt;
  final AppLocalizations l10n;
  final VoidCallback onOpenMembers;

  const _InfoCard({
    required this.project,
    required this.members,
    required this.isDark,
    required this.fmt,
    required this.l10n,
    required this.onOpenMembers,
  });

  @override
  Widget build(BuildContext context) {
    final glass = AppGlass.of(context);
    final numFmt = NumberFormat.decimalPattern(
        Localizations.localeOf(context).languageCode == 'id' ? 'id_ID' : 'en_US');

    final rows = <Widget>[
      ProjectInfoRow(
        icon: Icons.play_circle_outline_rounded,
        label: l10n.projectStartDate,
        value: project.startDate != null ? fmt.format(project.startDate!) : '-',
        isDark: isDark,
      ),
      ProjectInfoRow(
        icon: Icons.event_rounded,
        label: l10n.projectDeadlineLabel,
        value: project.deadline != null ? fmt.format(project.deadline!) : l10n.projectNoDeadline,
        isDark: isDark,
        valueColor: project.isOverdue ? glass.textInk(AppColors.error) : null,
      ),
      if (project.completedOn != null)
        ProjectInfoRow(
          icon: Icons.check_circle_outline_rounded,
          label: l10n.projectCompletedOn,
          value: fmt.format(project.completedOn!),
          isDark: isDark,
          valueColor: glass.textInk(AppColors.success),
        ),
      if (project.projectAdminName != null)
        ProjectInfoRow(
          icon: Icons.person_outline_rounded,
          label: l10n.projectAdmin,
          value: project.projectAdminName!,
          isDark: isDark,
        ),
      if (project.categoryName != null)
        ProjectInfoRow(
          icon: Icons.category_outlined,
          label: l10n.projectCategory,
          value: project.categoryName!,
          isDark: isDark,
        ),
      if (project.hoursAllocated != null)
        ProjectInfoRow(
          icon: Icons.timer_outlined,
          label: l10n.projectAllocatedHours,
          value: '${project.hoursAllocated!.toStringAsFixed(0)} ${l10n.hoursUnit}',
          isDark: isDark,
        ),
      if (project.projectBudget != null)
        ProjectInfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: l10n.projectBudget,
          value: '${project.currencySymbol ?? project.currencyCode ?? ''} ${numFmt.format(project.projectBudget)}'.trim(),
          isDark: isDark,
        ),
      // Anggota: tumpukan avatar; ketuk untuk membuka tab Anggota.
      if (members.isNotEmpty)
        ProjectInfoRow(
          icon: Icons.people_outline_rounded,
          label: l10n.taskMembers,
          isDark: isDark,
          onTap: onOpenMembers,
          valueWidget: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MemberAvatarStack(members: members, isDark: isDark),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 18, color: glass.ink2),
            ],
          ),
        ),
    ];

    return ProjectSectionCard(
      isDark: isDark,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 30, color: glass.sep),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _TextCard extends StatelessWidget {
  final bool isDark;
  final String label;
  final String text;
  final IconData icon;

  const _TextCard({required this.isDark, required this.label, required this.text, required this.icon});

  @override
  Widget build(BuildContext context) {
    return ProjectSectionCard(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProjectSectionHeader(icon: icon, label: label, isDark: isDark),
          const SizedBox(height: 8),
          HtmlText(
            text,
            linkColor: isDark ? AppColors.primaryLight : AppColors.primary,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white.withValues(alpha: 0.87) : AppColors.textPrimary,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pratinjau milestone di Ikhtisar; seluruh kartu membuka tab Milestone.
class _MilestonePreviewCard extends StatelessWidget {
  final List<MilestoneModel> milestones;
  final bool isDark;
  final DateFormat fmt;
  final AppLocalizations l10n;
  final VoidCallback onOpen;

  const _MilestonePreviewCard({
    required this.milestones,
    required this.isDark,
    required this.fmt,
    required this.l10n,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final glass = AppGlass.of(context);
    final completedCount = milestones.where((m) => m.isCompleted).length;

    return ProjectSectionCard(
      isDark: isDark,
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProjectSectionHeader(
            icon: Icons.flag_outlined,
            label: l10n.taskMilestone,
            isDark: isDark,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$completedCount/${milestones.length}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: glass.ink2),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 18, color: glass.ink2),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ...milestones.take(3).map((m) => _MilestonePill(milestone: m, isDark: isDark, fmt: fmt)),
          if (milestones.length > 3)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.projectMilestoneMoreCount(milestones.length - 3),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: glass.textInk(AppColors.primary),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MilestonePill extends StatelessWidget {
  final MilestoneModel milestone;
  final bool isDark;
  final DateFormat fmt;

  const _MilestonePill({required this.milestone, required this.isDark, required this.fmt});

  @override
  Widget build(BuildContext context) {
    final glass = AppGlass.of(context);
    final isCompleted = milestone.isCompleted;
    final isOverdue = !isCompleted &&
        milestone.endDate != null &&
        projectDeadlineDayDiff(milestone.endDate!) < 0;
    final Color color = isCompleted
        ? glass.textInk(AppColors.success)
        : isOverdue
            ? glass.textInk(AppColors.error)
            : glass.ink2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              milestone.milestoneTitle,
              style: TextStyle(
                fontSize: 13,
                color: isCompleted ? glass.ink2 : glass.ink,
                decoration: isCompleted ? TextDecoration.lineThrough : null,
                decorationColor: glass.ink2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (milestone.endDate != null) ...[
            const SizedBox(width: 8),
            Text(
              fmt.format(milestone.endDate!),
              style: TextStyle(
                fontSize: 11,
                fontWeight: isOverdue ? FontWeight.w600 : FontWeight.w400,
                color: isOverdue ? glass.textInk(AppColors.error) : glass.ink2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Avatar anggota (foto, cadangan inisial) — dipakai ubin anggota dan tumpukan di Ikhtisar.
class _MemberAvatar extends StatelessWidget {
  final ProjectMemberModel member;
  final double size;

  const _MemberAvatar({required this.member, required this.size});

  String get _initials {
    final parts = member.name.trim().split(' ');
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return member.name.isNotEmpty ? member.name[0].toUpperCase() : '?';
  }

  @override
  Widget build(BuildContext context) {
    final initials = Text(
      _initials,
      style: TextStyle(fontSize: size / 3, fontWeight: FontWeight.w800, color: Colors.white),
    );
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: member.avatar != null && member.avatar!.isNotEmpty
          ? ClipOval(
              child: CachedNetworkImage(
                imageUrl: member.avatar!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                placeholder: (context, url) => Center(child: initials),
                errorWidget: (context, url, err) => Center(child: initials),
              ),
            )
          : initials,
    );
  }
}

/// Maksimal empat avatar bertumpuk + "+N" untuk sisanya.
class _MemberAvatarStack extends StatelessWidget {
  final List<ProjectMemberModel> members;
  final bool isDark;

  const _MemberAvatarStack({required this.members, required this.isDark});

  static const _size = 27.0;
  static const _step = 20.0;

  @override
  Widget build(BuildContext context) {
    final glass = AppGlass.of(context);
    final show = members.take(4).toList();
    final extra = members.length - show.length;
    final count = show.length + (extra > 0 ? 1 : 0);
    final ring = Border.all(color: glass.fill, width: 1.5);

    return SizedBox(
      width: (count - 1) * _step + _size,
      height: _size,
      child: Stack(
        children: [
          for (var i = 0; i < show.length; i++)
            Positioned(
              left: i * _step,
              child: Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: ring),
                child: _MemberAvatar(member: show[i], size: _size - 3),
              ),
            ),
          if (extra > 0)
            Positioned(
              left: show.length * _step,
              child: Container(
                width: _size,
                height: _size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? Colors.white12 : AppColors.grey200,
                  border: ring,
                ),
                child: Text(
                  '+$extra',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: glass.ink2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Members Tab
// ─────────────────────────────────────────────────────────────────────────────
class _MembersTab extends StatelessWidget {
  final ProjectProvider provider;
  final bool isDark;

  const _MembersTab({required this.provider, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (!AccessRules.of(context).canViewProjectMembers) {
      return ProjectEmptyTab(
        icon: Icons.lock_outline_rounded,
        label: l10n.taskMembers,
        desc: l10n.accessDenied,
        isDark: isDark,
      );
    }

    if (provider.isLoadingMembers) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    final members = provider.members;

    if (members.isEmpty) {
      return ProjectEmptyTab(
        icon: Icons.group_add_rounded,
        label: l10n.projectNoMembers,
        desc: l10n.projectCollabDesc,
        isDark: isDark,
      );
    }

    final project = provider.currentProject;
    final currency = project?.currencySymbol ?? project?.currencyCode;
    final glass = AppGlass.of(context);

    // Satu kartu untuk semua anggota (dulu satu kartu melayang per anggota).
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 40 + MediaQuery.paddingOf(context).bottom),
      children: [
        ProjectSectionCard(
          isDark: isDark,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProjectSectionHeader(
                icon: Icons.people_outline_rounded,
                label: l10n.projectMemberCount(members.length),
                isDark: isDark,
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < members.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, indent: 54, color: glass.sep),
                _MemberTile(
                  member: members[i],
                  isDark: isDark,
                  currencySymbol: currency,
                  isAdmin: members[i].userId != null && members[i].userId == project?.projectAdminId,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  final ProjectMemberModel member;
  final bool isDark;
  final String? currencySymbol;
  final bool isAdmin;

  const _MemberTile({
    required this.member,
    required this.isDark,
    this.currencySymbol,
    this.isAdmin = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final glass = AppGlass.of(context);
    final email = member.email;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _MemberAvatar(member: member, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: glass.ink),
                      ),
                    ),
                    if (isAdmin) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          l10n.projectAdmin,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: glass.chipInk(AppColors.primary),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (email != null && email.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: glass.ink2),
                    ),
                  ),
              ],
            ),
          ),
          if (member.hourlyRate != null) ...[
            const SizedBox(width: 10),
            Text(
              l10n.ratePerHour('${currencySymbol ?? ''} ${NumberFormat.decimalPattern(Localizations.localeOf(context).languageCode == 'id' ? 'id_ID' : 'en_US').format(member.hourlyRate)}'.trim()),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: glass.ink2),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Milestones Tab
// ─────────────────────────────────────────────────────────────────────────────
class _MilestonesTab extends StatelessWidget {
  final ProjectProvider provider;
  final bool isDark;

  const _MilestonesTab({required this.provider, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (!AccessRules.of(context).canViewMilestones(provider.currentProject)) {
      return ProjectEmptyTab(
        icon: Icons.lock_outline_rounded,
        label: l10n.taskMilestone,
        desc: l10n.accessDenied,
        isDark: isDark,
      );
    }

    if (provider.isLoadingMilestones) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    final milestones = provider.milestones;

    if (milestones.isEmpty) {
      return ProjectEmptyTab(
        icon: Icons.flag_outlined,
        label: l10n.projectNoMilestones,
        desc: l10n.projectMilestoneDesc,
        isDark: isDark,
      );
    }

    final completedCount = milestones.where((m) => m.isCompleted).length;
    final progressRatio = completedCount / milestones.length;
    // Milestone berikutnya = yang pertama belum selesai (diberi penekanan).
    final nextIndex = milestones.indexWhere((m) => !m.isCompleted);

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 40 + MediaQuery.paddingOf(context).bottom),
      children: [
        _MilestoneSummaryBar(
          completedCount: completedCount,
          total: milestones.length,
          progressRatio: progressRatio,
          isDark: isDark,
          l10n: l10n,
        ),
        const SizedBox(height: 12),
        // Linimasa dalam satu kartu (dulu satu kartu per milestone).
        ProjectSectionCard(
          isDark: isDark,
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 2),
          child: Column(
            children: [
              for (var i = 0; i < milestones.length; i++)
                _MilestoneTimelineItem(
                  milestone: milestones[i],
                  isDark: isDark,
                  isLast: i == milestones.length - 1,
                  isNext: i == nextIndex,
                  currencySymbol: provider.currentProject?.currencySymbol,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MilestoneSummaryBar extends StatelessWidget {
  final int completedCount;
  final int total;
  final double progressRatio;
  final bool isDark;
  final AppLocalizations l10n;

  const _MilestoneSummaryBar({
    required this.completedCount,
    required this.total,
    required this.progressRatio,
    required this.isDark,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    return ProjectSectionCard(
      isDark: isDark,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                l10n.projectMilestoneCompleted(completedCount, total),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                '${(progressRatio * 100).round()}%',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppGlass.of(context).textInk(AppColors.success)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progressRatio,
              minHeight: 6,
              backgroundColor: AppGlass.of(context).sep,
              valueColor: const AlwaysStoppedAnimation(AppColors.success),
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris linimasa: simpul status di kiri (tersambung garis ke baris
/// berikutnya), judul + ringkasan, lalu rentang tanggal dan biaya.
class _MilestoneTimelineItem extends StatelessWidget {
  final MilestoneModel milestone;
  final bool isDark;
  final bool isLast;
  final bool isNext;
  final String? currencySymbol;

  const _MilestoneTimelineItem({
    required this.milestone,
    required this.isDark,
    required this.isLast,
    required this.isNext,
    this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final glass = AppGlass.of(context);
    final loc = Localizations.localeOf(context).languageCode == 'id' ? 'id_ID' : 'en_US';
    final full = DateFormat('d MMM yyyy', loc);
    final short = DateFormat('d MMM', loc);
    final isCompleted = milestone.isCompleted;
    final isOverdue = !isCompleted &&
        milestone.endDate != null &&
        projectDeadlineDayDiff(milestone.endDate!) < 0;

    final IconData nodeIcon;
    final Color nodeColor;
    if (isCompleted) {
      nodeIcon = Icons.check_circle_rounded;
      nodeColor = glass.textInk(AppColors.success);
    } else if (isOverdue) {
      nodeIcon = Icons.error_rounded;
      nodeColor = glass.textInk(AppColors.error);
    } else if (isNext) {
      nodeIcon = Icons.radio_button_checked_rounded;
      nodeColor = glass.accentInk(AppColors.primary);
    } else {
      nodeIcon = Icons.radio_button_unchecked_rounded;
      nodeColor = glass.ink2;
    }

    final summary = htmlToPlainText(milestone.summary);
    final dates = _dateRange(full, short);
    final cost = milestone.cost == null
        ? null
        : '${currencySymbol ?? milestone.currencyCode ?? ''} ${NumberFormat.decimalPattern(loc).format(milestone.cost)}'.trim();
    final dateColor = isOverdue ? glass.textInk(AppColors.error) : glass.ink2;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Icon(nodeIcon, size: 22, color: nodeColor),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: glass.sep,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 1, bottom: isLast ? 14 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          milestone.milestoneTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.35,
                            fontWeight: isNext ? FontWeight.w700 : FontWeight.w600,
                            color: isCompleted ? glass.ink2 : glass.ink,
                            decoration: isCompleted ? TextDecoration.lineThrough : null,
                            decorationColor: glass.ink2,
                          ),
                        ),
                      ),
                      if (isOverdue) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: isDark ? 0.2 : 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            l10n.projectMilestoneLate,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: glass.chipInk(AppColors.error),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (summary.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, height: 1.4, color: glass.ink2),
                      ),
                    ),
                  if (dates != null || cost != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: dates == null
                                ? const SizedBox.shrink()
                                : Row(
                                    children: [
                                      Icon(Icons.event_rounded, size: 12, color: dateColor),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          dates,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: isOverdue ? FontWeight.w600 : FontWeight.w500,
                                            color: dateColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          if (cost != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              cost,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: glass.ink),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "12 Okt – 22 Okt 2026"; tahun mulai ikut ditulis bila berbeda tahun.
  String? _dateRange(DateFormat full, DateFormat short) {
    final s = milestone.startDate;
    final e = milestone.endDate;
    if (s == null && e == null) return null;
    if (s == null) return full.format(e!);
    if (e == null) return full.format(s);
    final a = s.year == e.year ? short.format(s) : full.format(s);
    return '$a – ${full.format(e)}';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Discussion Tab
// ─────────────────────────────────────────────────────────────────────────────
class _DiscussionTab extends StatefulWidget {
  final bool isDark;
  final int projectId;

  const _DiscussionTab({required this.isDark, required this.projectId});

  @override
  State<_DiscussionTab> createState() => _DiscussionTabState();
}

class _DiscussionTabState extends State<_DiscussionTab> {
  int? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context
          .read<ProjectDiscussionProvider>()
          .fetchDiscussions(widget.projectId);
    });
  }

  List<DiscussionModel> _filtered(List<DiscussionModel> all) {
    if (_selectedCategoryId == null) return all;
    return all
        .where((d) => d.category?.id == _selectedCategoryId)
        .toList();
  }

  void _openCreate(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DiscussionFormSheet(
        isDark: widget.isDark,
        projectId: widget.projectId,
        discussion: null,
      ),
    );
  }

  void _openEdit(BuildContext context, DiscussionModel discussion) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DiscussionFormSheet(
        isDark: widget.isDark,
        projectId: widget.projectId,
        discussion: discussion,
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, DiscussionModel discussion) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: AppGlass.of(context).dialog,
        title: Text(
          l10n.delete,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: widget.isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        content: Text(
          l10n.discussionDeleteConfirm,
          style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel,
                style: TextStyle(color: AppGlass.of(context).ink2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete,
                style: TextStyle(color: AppGlass.of(context).textInk(AppColors.error))),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final provider = context.read<ProjectDiscussionProvider>();
    // ignore: use_build_context_synchronously
    final messenger = ScaffoldMessenger.of(context);
    final (ok, err) =
        await provider.deleteDiscussion(widget.projectId, discussion.id);
    if (!ok) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(err ?? l10n.discussionErrorDelete),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openDetail(BuildContext context, DiscussionModel discussion) {
    final currentUserId =
        context.read<EntityProvider>().selectedEntity?.id;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DiscussionDetailScreen(
          projectId: widget.projectId,
          discussion: discussion,
          currentUserId: currentUserId,
          isDark: widget.isDark,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;
    final access = AccessRules.of(context);
    final canView = access.canViewDiscussions;
    final canEdit = access.canEditDiscussion;
    final canDelete = access.canDeleteDiscussion;

    return Consumer<ProjectDiscussionProvider>(
      builder: (context, provider, _) {
        final filtered = _filtered(provider.discussions);

        return Stack(
          children: [
            Column(
              children: [
                if (canView && provider.categories.isNotEmpty)
                  _CategoryFilterRow(
                    categories: provider.categories,
                    selectedId: _selectedCategoryId,
                    isDark: isDark,
                    l10n: l10n,
                    onSelected: (id) =>
                        setState(() => _selectedCategoryId = id),
                  ),
                Expanded(
                  child: !canView
                      ? ProjectEmptyTab(
                          icon: Icons.lock_outline_rounded,
                          label: l10n.projectDiscussion,
                          desc: l10n.accessDenied,
                          isDark: isDark,
                        )
                      : provider.isLoadingDiscussions && filtered.isEmpty
                      ? const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.primary))
                      : provider.discussionError != null && filtered.isEmpty
                          ? _DiscussionErrorState(
                              message: provider.discussionError!,
                              onRetry: () => provider.fetchDiscussions(widget.projectId),
                            )
                      : filtered.isEmpty
                          ? ProjectEmptyTab(
                              icon: Icons.forum_outlined,
                              label: l10n.projectDiscussionEmpty,
                              desc: l10n.projectDiscussionEmptyDesc,
                              isDark: isDark,
                            )
                          : ListView.separated(
                              padding: EdgeInsets.fromLTRB(16, 16, 16, 96 + MediaQuery.paddingOf(context).bottom),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) => _DiscussionCard(
                                discussion: filtered[i],
                                isDark: isDark,
                                onTap: () =>
                                    _openDetail(context, filtered[i]),
                                onEdit: canEdit
                                    ? () => _openEdit(context, filtered[i])
                                    : null,
                                onDelete: canDelete
                                    ? () => _confirmDelete(context, filtered[i])
                                    : null,
                              ),
                            ),
                ),
              ],
            ),
            if (access.canAddDiscussion)
              Positioned(
                right: 16,
                bottom: 16 + MediaQuery.paddingOf(context).bottom,
                child: FloatingActionButton(
                  onPressed: () => _openCreate(context),
                  backgroundColor: AppColors.primary,
                  elevation: 3,
                  shape: const CircleBorder(),
                  child: const Icon(Icons.add_rounded, color: Colors.white),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Category filter row
// ─────────────────────────────────────────────────────────────────────────────
class _CategoryFilterRow extends StatelessWidget {
  final List<DiscussionCategoryModel> categories;
  final int? selectedId;
  final bool isDark;
  final AppLocalizations l10n;
  final ValueChanged<int?> onSelected;

  const _CategoryFilterRow({
    required this.categories,
    required this.selectedId,
    required this.isDark,
    required this.l10n,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          if (i == 0) {
            final isAll = selectedId == null;
            return _FilterChip(
              label: l10n.discussionAllCategories,
              color: AppColors.primary,
              selected: isAll,
              isDark: isDark,
              onTap: () => onSelected(null),
            );
          }
          final cat = categories[i - 1];
          final isSelected = selectedId == cat.id;
          return _FilterChip(
            label: cat.name,
            color: cat.flutterColor,
            selected: isSelected,
            isDark: isDark,
            onTap: () => onSelected(isSelected ? null : cat.id),
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? color : color.withValues(alpha: isDark ? 0.12 : 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color : color.withValues(alpha: 0.3),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected
                  ? Colors.white
                  : isDark
                      ? color.withValues(alpha: 0.9)
                      : color,
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Discussion card
// ─────────────────────────────────────────────────────────────────────────────
class _DiscussionCard extends StatelessWidget {
  final DiscussionModel discussion;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _DiscussionCard({
    required this.discussion,
    required this.isDark,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return GestureDetector(
      onTap: onTap,
      child: GlassSurface(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        borderRadius: BorderRadius.circular(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (discussion.category != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        discussion.category!.name,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppGlass.of(context).textInk(AppColors.primary),
                        ),
                      ),
                    ),
                  Text(
                    discussion.title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (discussion.createdAt != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      DateFormatter.relativeFromDateTime(discussion.createdAt),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppGlass.of(context).ink2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onEdit != null || onDelete != null)
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 18,
                  color: isDark ? Colors.white38 : AppColors.textDisabled,
                ),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                color: AppGlass.of(context).menu,
                onSelected: (v) {
                  if (v == 'edit') onEdit?.call();
                  if (v == 'delete') onDelete?.call();
                },
                itemBuilder: (_) => [
                  if (onEdit != null)
                    PopupMenuItem(
                      value: 'edit',
                      child: ProjectMenuEntry(
                        icon: Icons.edit_rounded,
                        label: l10n.discussionEditTitle,
                        color: AppColors.primary,
                        isDark: isDark,
                      ),
                    ),
                  if (onDelete != null)
                    PopupMenuItem(
                      value: 'delete',
                      child: ProjectMenuEntry(
                        icon: Icons.delete_outline_rounded,
                        label: l10n.delete,
                        color: AppColors.error,
                        isDark: isDark,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Discussion form bottom sheet (create & edit)
// ─────────────────────────────────────────────────────────────────────────────
class _DiscussionFormSheet extends StatefulWidget {
  final bool isDark;
  final int projectId;
  final DiscussionModel? discussion;

  const _DiscussionFormSheet({
    required this.isDark,
    required this.projectId,
    required this.discussion,
  });

  @override
  State<_DiscussionFormSheet> createState() => _DiscussionFormSheetState();
}

class _DiscussionFormSheetState extends State<_DiscussionFormSheet> {
  late final TextEditingController _titleCtrl;
  int? _selectedCategoryId;
  bool _isBusy = false;
  String? _error;

  bool get _isEdit => widget.discussion != null;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.discussion?.title ?? '');
    _selectedCategoryId = widget.discussion?.category?.id;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = l10n.discussionValidationTitleRequired);
      return;
    }
    if (_selectedCategoryId == null) {
      setState(() => _error = l10n.discussionValidationCategoryRequired);
      return;
    }

    setState(() {
      _isBusy = true;
      _error = null;
    });

    final provider = context.read<ProjectDiscussionProvider>();
    final (ok, err) = _isEdit
        ? await provider.updateDiscussion(
            widget.projectId,
            widget.discussion!.id,
            categoryId: _selectedCategoryId,
            title: title,
          )
        : await provider.createDiscussion(
            widget.projectId,
            categoryId: _selectedCategoryId!,
            title: title,
          );

    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        _isBusy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;
    final categories = context.read<ProjectDiscussionProvider>().categories;

    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: AppGlass.of(context).sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.paddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : AppColors.grey200,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _isEdit ? l10n.discussionEditTitle : l10n.discussionCreateTitle,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.discussionCategoryLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppGlass.of(context).ink2,
              ),
            ),
            const SizedBox(height: 8),
            if (categories.isEmpty)
              Text(
                l10n.discussionCategoryHint,
                style: TextStyle(
                    fontSize: 13, color: AppGlass.of(context).ink2),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) {
                  final sel = _selectedCategoryId == cat.id;
                  return GestureDetector(
                    onTap: () =>
                        setState(() => _selectedCategoryId = cat.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: sel
                            ? cat.flutterColor
                            : cat.flutterColor
                                .withValues(alpha: isDark ? 0.12 : 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: sel
                              ? cat.flutterColor
                              : cat.flutterColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        cat.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: sel
                              ? Colors.white
                              : isDark
                                  ? cat.flutterColor
                                      .withValues(alpha: 0.9)
                                  : cat.flutterColor,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            const SizedBox(height: 16),
            Text(
              l10n.discussionTitleLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppGlass.of(context).ink2,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleCtrl,
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: l10n.discussionTitleHint,
                hintStyle: TextStyle(
                    fontSize: 14, color: AppGlass.of(context).ink2),
                filled: true,
                fillColor: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 12),
              ),
              maxLines: 2,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.error)),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isBusy ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  disabledBackgroundColor:
                      AppColors.primary.withValues(alpha: 0.5),
                ),
                child: _isBusy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        _isEdit ? l10n.save : l10n.discussionCreateTitle,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Marquee tab label — scrolls text when the tab becomes active, returns to start
// ─────────────────────────────────────────────────────────────────────────────
class _MarqueeTabLabel extends StatefulWidget {
  final String text;
  final bool isActive;

  const _MarqueeTabLabel({required this.text, required this.isActive});

  @override
  State<_MarqueeTabLabel> createState() => _MarqueeTabLabelState();
}

class _MarqueeTabLabelState extends State<_MarqueeTabLabel> {
  final _ctrl = ScrollController();
  bool _animating = false;

  @override
  void didUpdateWidget(_MarqueeTabLabel old) {
    super.didUpdateWidget(old);
    if (widget.isActive && !old.isActive) _runMarquee();
  }

  Future<void> _runMarquee() async {
    if (_animating) return;
    // Let layout settle before reading maxScrollExtent
    await Future.delayed(const Duration(milliseconds: 50));
    if (!mounted || !_ctrl.hasClients) return;
    final max = _ctrl.position.maxScrollExtent;
    if (max <= 0) return;

    _animating = true;
    try {
      await _ctrl.animateTo(
        max,
        duration: Duration(milliseconds: (max * 20).round().clamp(700, 2800)),
        curve: Curves.easeInOut,
      );
      if (!mounted) return;
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      await _ctrl.animateTo(
        0,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOut,
      );
    } finally {
      _animating = false;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _ctrl,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Text(widget.text),
    );
  }
}

class _DiscussionErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _DiscussionErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.textDisabled),
            const SizedBox(height: 16),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2)),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: onRetry,
              icon: Icon(Icons.refresh_rounded, size: 16, color: AppGlass.of(context).accentInk(AppColors.primary)),
              label: Text(AppLocalizations.of(context).retry,
                  style: TextStyle(color: AppGlass.of(context).accentInk(AppColors.primary))),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingScaffold extends StatelessWidget {
  final bool isDark;

  const _LoadingScaffold({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: _kHeaderNavy,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: Colors.white,
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Error scaffold
// ─────────────────────────────────────────────────────────────────────────────
class _ErrorScaffold extends StatelessWidget {
  final bool isDark;
  final String message;
  final VoidCallback onRetry;

  const _ErrorScaffold({required this.isDark, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        flexibleSpace: const GlassBarBackground(),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: isDark ? Colors.white : AppColors.textPrimary,
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
              const SizedBox(height: 16),
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppGlass.of(context).ink2)),
              const SizedBox(height: 16),
              TextButton(
                onPressed: onRetry,
                child: Text(AppLocalizations.of(context).retry,
                    style: TextStyle(color: AppGlass.of(context).accentInk(AppColors.primary))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
