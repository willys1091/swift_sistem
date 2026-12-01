import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:sistem_aglift/core/constants/app_colors.dart';
import 'package:sistem_aglift/core/theme/app_glass.dart';
import 'package:sistem_aglift/shared/widgets/glass_surface.dart';
import 'package:sistem_aglift/core/constants/app_permissions.dart';
import 'package:sistem_aglift/core/constants/app_strings.dart';
import 'package:sistem_aglift/core/services/push_notification_service.dart';
import 'package:sistem_aglift/core/utils/date_formatter.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';
import 'package:sistem_aglift/features/auth/providers/auth_provider.dart';
import 'package:sistem_aglift/features/dashboard/providers/dashboard_provider.dart';
import 'package:sistem_aglift/features/entity/models/entity_model.dart';
import 'package:sistem_aglift/features/entity/providers/entity_provider.dart';
import 'package:sistem_aglift/features/theme/providers/theme_provider.dart';
import 'package:sistem_aglift/shared/widgets/custom_appbar.dart';
import 'package:sistem_aglift/shared/widgets/switch_loading_overlay.dart';
import 'package:sistem_aglift/shared/widgets/floating_nav_bar.dart';
import 'package:sistem_aglift/features/approval/screens/approval_screen.dart';
import 'package:sistem_aglift/features/approval/providers/approval_provider.dart';
import 'package:sistem_aglift/features/my_task/models/task_model.dart';
import 'package:sistem_aglift/features/my_task/providers/my_task_provider.dart';
import 'package:sistem_aglift/features/my_task/screens/my_task_screen.dart';
import 'package:sistem_aglift/features/my_task/screens/task_detail_screen.dart';
import 'package:sistem_aglift/features/my_task/screens/task_form_screen.dart';
import 'package:sistem_aglift/features/my_task/widgets/priority_utils.dart';
import 'package:sistem_aglift/features/project/providers/project_provider.dart';
import 'package:sistem_aglift/features/project/screens/project_form_screen.dart';
import 'package:sistem_aglift/features/ticket/providers/ticket_provider.dart';
import 'package:sistem_aglift/features/ticket/screens/ticket_form_screen.dart';
import 'package:sistem_aglift/features/more/screens/more_screen.dart';
import 'package:sistem_aglift/features/profile/screens/profile_screen.dart';
import 'package:sistem_aglift/features/project/screens/project_screen.dart';
import 'package:sistem_aglift/features/ticket/screens/ticket_screen.dart';
import 'package:sistem_aglift/features/finance_request/models/finance_request_model.dart';
import 'package:sistem_aglift/features/finance_request/providers/finance_request_provider.dart';
import 'package:sistem_aglift/features/finance_request/widgets/finance_request_widgets.dart';
import 'package:sistem_aglift/features/settlement/screens/settlement_detail_screen.dart';
import 'package:sistem_aglift/features/settlement/screens/settlement_screen.dart';
import 'package:sistem_aglift/features/settlement/widgets/settlement_advance_picker.dart';
import 'package:sistem_aglift/features/settlement/widgets/settlement_detail_form.dart';
import 'package:sistem_aglift/features/permission/providers/permission_provider.dart';
import 'package:sistem_aglift/features/notification/providers/notification_provider.dart';
import 'package:sistem_aglift/features/notification/screens/notification_screen.dart';
import 'package:sistem_aglift/features/notification/widgets/notification_widgets.dart';
import 'package:sistem_aglift/shared/widgets/centered_refresh_indicator.dart';
import 'package:sistem_aglift/shared/widgets/menu_grid.dart';
import 'package:sistem_aglift/shared/widgets/skeleton_shimmer.dart';
import 'package:sistem_aglift/debug_env.dart';
import 'package:sistem_aglift/features/my_task/widgets/task_filter_sheet.dart';
import 'package:sistem_aglift/features/my_task/widgets/edit_task_sheet.dart';
import 'package:sistem_aglift/features/project/widgets/project_filter_sheet.dart';
import 'package:sistem_aglift/features/ticket/widgets/ticket_filter_sheet.dart';
import 'package:sistem_aglift/features/inbox/providers/inbox_provider.dart';
import 'package:sistem_aglift/features/project/screens/project_detail_screen.dart';
import 'package:sistem_aglift/features/ticket/screens/ticket_detail_screen.dart';
import 'package:sistem_aglift/features/finance/screens/finance_screen.dart';
import 'package:sistem_aglift/features/inbox/screens/inbox_screen.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:sistem_aglift/shared/widgets/custom_alert_dialog.dart';
import 'package:sistem_aglift/shared/widgets/custom_snackbar.dart';
import 'package:sistem_aglift/features/auth/screens/login_screen.dart';
import 'package:sistem_aglift/features/profile/screens/change_password_screen.dart';
import 'package:sistem_aglift/features/profile/models/help_content.dart';
import 'package:sistem_aglift/features/profile/screens/faq_screen.dart';
import 'package:sistem_aglift/features/profile/screens/legal_screen.dart';
import 'package:sistem_aglift/features/finance_request/screens/finance_request_screen.dart';
import 'package:sistem_aglift/features/finance_request/screens/finance_request_detail_screen.dart';
import 'package:sistem_aglift/features/finance_request/screens/finance_request_form_screen.dart';
import 'package:sistem_aglift/features/finance_request/widgets/finance_request_detail_form.dart';
import 'package:sistem_aglift/features/project/models/project_model.dart';
import 'package:sistem_aglift/features/app_version/models/app_version_response.dart';
import 'package:sistem_aglift/features/app_version/screens/update_required_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  NavItem _currentNav = switch (aglDebugEnv['AGLIFT_TAB']) {
    'approval' => NavItem.approval,
    'mytask' => NavItem.myTask,
    'account' => NavItem.account,
    _ => NavItem.home,
  };

  void _debugRoute() {
    final route = aglDebugEnv['AGLIFT_ROUTE'];
    if (route == null || route.isEmpty) return;
    final parts = route.split(':');
    final id = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final financeKind = FinanceRequestKind.values.where((k) => k.name == (parts.length > 1 ? parts[1] : '')).firstOrNull;
    Widget financeScoped(Widget child) => ChangeNotifierProvider<FinanceRequestProvider>.value(
          value: context.read<FinanceRequestRegistry>().of(financeKind!),
          child: child,
        );
    Widget? screen = switch (parts[0]) {
      'taskDetail' => TaskDetailScreen(taskId: id, initialTab: parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0),
      'taskForm' => const TaskFormScreen(),
      'projects' => const ProjectScreen(),
      'projectDetail' => ProjectDetailScreen(projectId: id, initialTab: parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0),
      'projectForm' => const ProjectFormScreen(),
      'projectEdit' => _AglProjectEdit(projectId: id),
      'tickets' => const TicketScreen(),
      'ticketDetail' => TicketDetailScreen(ticketId: id),
      'ticketForm' => const TicketFormScreen(),
      'changePassword' => const ChangePasswordScreen(),
      'more' => const MoreScreen(),
      'finance' => const FinanceScreen(),
      'settlements' => const SettlementScreen(),
      'settlementDetail' => SettlementDetailScreen(settlementId: id),
      'financeRequests' when financeKind != null => financeScoped(const FinanceRequestScreen()),
      'financeRequestDetail' when financeKind != null =>
        financeScoped(FinanceRequestDetailScreen(requestId: parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0)),
      'financeRequestForm' when financeKind != null => financeScoped(const FinanceRequestFormScreen()),
      'financeRequestEdit' when financeKind != null =>
        financeScoped(_AglFinanceEdit(requestId: parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0)),
      'inbox' => ChangeNotifierProvider(create: (_) => InboxProvider(), child: const InboxScreen()),
      'notifications' => const NotificationScreen(),
      'faq' => const FaqScreen(),
      'privacyPolicy' => const LegalScreen(document: LegalDocument.privacyPolicy),
      'termsConditions' => const LegalScreen(document: LegalDocument.termsConditions),
      'updateRequired' => UpdateRequiredScreen(
          payload: AppVersionPayload(
            latestVersion: '9.9.9',
            androidUrl: 'https://play.google.com/store/apps/details?id=com.aglift.sistem_aglift',
            iosUrl: 'https://apps.apple.com/app/id0000000000',
            notes: parts.length > 1 ? parts.sublist(1).join(':') : '',
          ),
          currentVersion: '1.0.0',
        ),
      _ => null,
    };
    if (screen != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    }
  }

  void _debugAction() {
    final raw = aglDebugEnv['AGLIFT_ACTION'];
    if (raw == null || raw.isEmpty) return;
    final idx = raw.indexOf(':');
    final name = idx < 0 ? raw : raw.substring(0, idx);
    final arg = idx < 0 ? '' : raw.substring(idx + 1);
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (!mounted) return;
      switch (name) {
        case 'notifUnread':
          context.read<NotificationProvider>().setUnreadOnly(true);
        case 'notifOpen':
          final provider = context.read<NotificationProvider>();
          final index = int.tryParse(arg) ?? -1;
          Future<void> open() async {
            for (var i = 0; i < 40 && provider.items.isEmpty; i++) {
              await Future.delayed(const Duration(milliseconds: 250));
            }
            if (!mounted || index < 0 || index >= provider.items.length) return;
            openNotification(context, provider.items[index]);
          }
          open();
        case 'settlementCreate':
          showSettlementAdvancePicker(context);
        case 'settlementDetailForm':
          showSettlementDetailForm(context, settlementId: int.tryParse(arg) ?? 0);
        case 'financeRequestDetailForm':
          final financeArgs = arg.split(':');
          final kind = FinanceRequestKind.values.where((k) => k.name == financeArgs.first).firstOrNull;
          if (kind != null) {
            final financeProvider = context.read<FinanceRequestRegistry>().of(kind);
            final scopeKey = GlobalKey();
            final scope = OverlayEntry(
              builder: (_) => ChangeNotifierProvider<FinanceRequestProvider>.value(
                value: financeProvider,
                child: SizedBox.shrink(key: scopeKey),
              ),
            );
            Overlay.of(context).insert(scope);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final scoped = scopeKey.currentContext;
              if (scoped == null) {
                scope.remove();
                return;
              }
              showFinanceRequestDetailForm(
                scoped,
                headerId: financeArgs.length > 1 ? int.tryParse(financeArgs[1]) ?? 0 : 0,
              ).whenComplete(scope.remove);
            });
          }
        case 'taskFilter':
          showTaskFilterSheet(context);
        case 'projectFilter':
          showProjectFilterSheet(context);
        case 'ticketFilter':
          showTicketFilterSheet(context);
        case 'projectDuplicate':
          final p = context.read<ProjectProvider>().projects.where((p) => p.id == int.tryParse(arg)).firstOrNull;
          if (p != null) showProjectDuplicateSheet(context, p);
        case 'taskEdit':
          final t = context.read<MyTaskProvider>().currentTask;
          if (t != null) showEditTaskSheet(context, t);
        case 'logoutDialog':
          final l10n = AppLocalizations.of(context);
          showDialog(
            context: context,
            builder: (_) => CustomAlertDialog(
              title: l10n.logout,
              message: l10n.profileLogoutNote,
              onConfirm: () {},
            ),
          );
        case 'confirmDialog':
          final l10n = AppLocalizations.of(context);
          CustomAlertDialog.show(
            context,
            title: l10n.delete,
            message: l10n.taskCommentDeleteConfirm,
            confirmLabel: l10n.delete,
            cancelLabel: l10n.cancel,
            confirmColor: AppColors.error,
          );
        case 'snackbar':
          CustomSnackbar.show(context, message: AppLocalizations.of(context).approvalApproved, type: SnackbarType.success);
        case 'snackQuick':
          CustomSnackbar.show(context, message: AppLocalizations.of(context).approvalApproved, type: SnackbarType.success);
          _openAddMenu();
        case 'toast':
          Fluttertoast.showToast(msg: AppLocalizations.of(context).ticketReplyEmptyValidation, backgroundColor: AppColors.error, textColor: Colors.white);
        case 'goLogin':
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (_) => false,
          );
        case 'taskDeleteDialog':
          final l10n = AppLocalizations.of(context);
          showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(l10n.taskDeleteDialogTitle,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              content: Text(l10n.taskDeleteDialogContent),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l10n.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: TextButton.styleFrom(foregroundColor: AppGlass.of(context).accentInk(AppColors.error)),
                  child: Text(l10n.taskDeleteConfirm),
                ),
              ],
            ),
          );
        case 'myTaskDue':
          _openMyTask(arg);
        case 'quickAdd':
          _openAddMenu();
      }
    });
  }
  bool _isAddOpen = false;
  final _menuKey = GlobalKey<_QuickAddMenuState>();
  OverlayEntry? _overlayEntry;
  Timer? _midnightTimer;
  TaskFilter? _myTaskFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Jadwalkan permission refresh sekali per hari di 00:01.
    // Handles: admin ubah permission di web — efektif mulai hari kerja berikutnya.
    _scheduleMidnightRefresh();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _debugRoute();
      _debugAction();
      context.read<DashboardProvider>()
        ..resetState()
        ..fetchDashboard();
      context.read<MyTaskProvider>().fetchTasks();
      context.read<ApprovalProvider>()
        ..resetState()
        ..fetchApprovals();
      context.read<NotificationProvider>()
        ..resetState()
        ..refreshSummary();
      context.read<PushNotificationService>()
        ..markRoutingReady()
        ..start();
      final entityProvider = context.read<EntityProvider>();
      if (entityProvider.entities.isEmpty) entityProvider.fetchWorkspaces();
      await entityProvider.fetchUserDetails();
      if (mounted) {
        final prefersDark = entityProvider.userPrefersDark;
        if (prefersDark != null) {
          context.read<ThemeProvider>().applyFromApi(prefersDark);
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightTimer?.cancel();
    _overlayEntry?.remove();
    _overlayEntry = null;
    super.dispose();
  }

  void _refreshPermissions({bool force = false}) {
    if (!mounted) return;
    final entity = context.read<EntityProvider>().selectedEntity;
    if (entity == null || entity.companyId == null) return;
    context.read<PermissionProvider>().fetchPermissions(
      userId: entity.id,
      companyId: entity.companyId!,
      force: force,
    );
  }

  /// Jadwalkan satu-shot timer ke 00:01 malam ini (atau besok jika sudah lewat).
  /// Saat fired → force-fetch permission + jadwalkan ulang untuk besok.
  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now      = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1, 0, 1);
    _midnightTimer = Timer(midnight.difference(now), () {
      _refreshPermissions(force: true);
      if (mounted) context.read<DashboardProvider>().fetchDashboard();
      _scheduleMidnightRefresh(); // jadwalkan ulang untuk besok
    });
  }

  /// True jika permission terakhir di-fetch pada hari yang berbeda dari hari ini.
  bool _isNewDay() {
    final lastFetched = context.read<PermissionProvider>().lastFetchedAt;
    if (lastFetched == null) return true;
    final now = DateTime.now();
    return lastFetched.day   != now.day   ||
           lastFetched.month != now.month ||
           lastFetched.year  != now.year;
  }

  /// Refresh permission saat kembali ke foreground, tapi hanya jika hari sudah berganti.
  /// Entity switch tetap selalu force-fetch (lihat _onEntitySwitched).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Hanya fetch ulang jika hari sudah berganti sejak fetch terakhir
      if (_isNewDay()) _refreshPermissions(force: true);
      if (mounted) context.read<DashboardProvider>().fetchDashboard();
      if (mounted) context.read<NotificationProvider>().refreshSummary();
    } else if (state == AppLifecycleState.paused) {
      // Reset midnight timer saat app di-background — hindari drift
      _scheduleMidnightRefresh();
    }
  }

  void _setNav(NavItem item, {TaskFilter? taskFilter}) {
    if (_currentNav == NavItem.myTask && item != NavItem.myTask) {
      final tasks = context.read<MyTaskProvider>();
      if (tasks.filter.hasActiveFilter) tasks.clearFilter();
    }
    if (item == NavItem.home && _currentNav != NavItem.home) {
      context.read<DashboardProvider>().fetchDashboard();
      context.read<NotificationProvider>().refreshSummary();
    }
    setState(() {
      _currentNav = item;
      _myTaskFilter = taskFilter;
    });
  }

  void _openMyTask(String due) {
    final summary = context.read<DashboardProvider>().data?.tasks;
    if (summary == null) {
      _setNav(NavItem.myTask);
      return;
    }
    _setNav(NavItem.myTask, taskFilter: TaskFilter(scope: 'assigned', due: due));
  }

  void _openMyTaskWeek() {
    _setNav(
      NavItem.myTask,
      taskFilter: const TaskFilter(
        scope: 'assigned',
        due: 'upcoming',
        dueDays: DashboardProvider.deadlineWeekDays,
      ),
    );
  }

  void _openTaskDetail(TaskModel task) {
    final dashboard = context.read<DashboardProvider>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(taskId: task.id, initialTask: task),
      ),
    ).then((_) => dashboard.fetchDashboard());
  }

  Future<void> _openNotifications() async {
    final notifications = context.read<NotificationProvider>();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationScreen()),
    );
    notifications.refreshSummary();
  }

  bool _tasksHidden(BuildContext context) {
    final data = context.watch<DashboardProvider>().data;
    final forbidden = context.select<MyTaskProvider, bool>((p) => p.forbidden);
    final perm = context.watch<PermissionProvider>();
    return (data?.tasksUnavailable ?? false) ||
        forbidden ||
        (perm.isInitialized && !perm.can(AppPermissions.viewTasks));
  }

  void _openAddMenu() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isAddOpen = true);
    _overlayEntry = OverlayEntry(
      builder: (_) => _QuickAddMenu(
        key: _menuKey,
        onDismiss: _onAddMenuDismissed,
        onSelect: _onQuickAdd,
      ),
    );
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _onQuickAdd(_QuickAddAction action) {
    switch (action) {
      case _QuickAddAction.task:
        _openCreateTask();
      case _QuickAddAction.project:
        _openCreateProject();
      case _QuickAddAction.ticket:
        _openCreateTicket();
      case _QuickAddAction.advance:
        openFinanceRequestCreate(context, FinanceRequestKind.advance);
      case _QuickAddAction.settlement:
        _openCreateSettlement();
      case _QuickAddAction.reimbursement:
        openFinanceRequestCreate(context, FinanceRequestKind.reimbursement);
      case _QuickAddAction.pettyCash:
        openFinanceRequestCreate(context, FinanceRequestKind.pettyCash);
    }
  }

  Future<void> _openCreateSettlement() async {
    final created = await showSettlementAdvancePicker(context);
    if (!mounted || created == null) return;
    _push(SettlementDetailScreen(settlementId: created.id));
  }

  void _openCreateTask() {
    final dashboard = context.read<DashboardProvider>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<MyTaskProvider>(),
          child: const TaskFormScreen(),
        ),
      ),
    ).then((_) => dashboard.fetchDashboard());
  }

  void _openCreateProject() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<ProjectProvider>(),
          child: const ProjectFormScreen(),
        ),
      ),
    );
  }

  void _openCreateTicket() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: context.read<TicketProvider>(),
          child: const TicketFormScreen(),
        ),
      ),
    );
  }

  void _onAddMenuDismissed() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    setState(() => _isAddOpen = false);
  }

  void _closeAddMenu() {
    if (_isAddOpen) {
      _menuKey.currentState?.dismiss();
    }
  }

  void _showEntitySwitcher() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
      builder: (_) => _EntitySwitcherSheet(
        onSelected: _onEntitySwitched,
      ),
    );
  }

  Future<void> _onEntitySwitched(EntityModel entity) async {
    await SwitchLoadingOverlay.show(
      context,
      minDuration: const Duration(milliseconds: 800),
      action: () async {
        final entityProvider    = context.read<EntityProvider>();
        final dashboardProvider = context.read<DashboardProvider>();
        final permProvider      = context.read<PermissionProvider>();
        final taskProvider      = context.read<MyTaskProvider>();
        final approvalProvider  = context.read<ApprovalProvider>();
        final notifications     = context.read<NotificationProvider>();
        final push              = context.read<PushNotificationService>();

        // Reset dulu agar semua can() langsung return false selama fetch
        permProvider.resetState();
        dashboardProvider.resetState();
        approvalProvider.resetState();
        notifications.resetState();
        context.read<FinanceRequestRegistry>().resetAll();

        await entityProvider.selectEntity(entity);
        if (!mounted) return;
        unawaited(push.registerToken());

        // Fetch permissions fresh untuk entity baru
        if (entity.companyId != null) {
          unawaited(permProvider.fetchPermissions(
            userId: entity.id,
            companyId: entity.companyId!,
            force: true,
          ));
        }

        dashboardProvider.fetchDashboard();
        taskProvider.fetchTasks();
        approvalProvider.fetchApprovals();
        notifications.refreshSummary();
        await entityProvider.fetchUserDetails();
        if (mounted) {
          final prefersDark = entityProvider.userPrefersDark;
          if (prefersDark != null) {
            context.read<ThemeProvider>().applyFromApi(prefersDark);
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width >= 600;

    return PopScope(
      canPop: !_isAddOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeAddMenu();
      },
      child: Scaffold(
      appBar: CustomAppBar(
        title: AppStrings.appName,
        showBack: false,
        actions: [
          Consumer<NotificationProvider>(
            builder: (context, notifications, _) => _NotificationBell(
              count: notifications.unreadCount ?? 0,
              onTap: _openNotifications,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          // ── Konten utama ──────────────────────────────────────────────
          Positioned.fill(
            child: isTablet
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 800),
                      child: _buildBody(),
                    ),
                  )
                : _buildBody(),
          ),

          // ── Gradient fade ke nav bar ──────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: 110,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppGlass.of(context).page.withValues(alpha: 0),
                      AppGlass.of(context).page.withValues(alpha: 0.6),
                    ],
                    stops: const [0.0, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // ── Floating nav bar ──────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Consumer<ApprovalProvider>(
                  builder: (context, approval, _) => FloatingNavBar(
                    current: _currentNav,
                    isAddOpen: _isAddOpen,
                    approvalBadge: approval.pendingCount,
                    onTap: (item) {
                      if (item == NavItem.add) {
                        _isAddOpen ? _closeAddMenu() : _openAddMenu();
                        return;
                      }
                      if (_isAddOpen) _closeAddMenu();
                      _setNav(item);
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildBody() {
    switch (_currentNav) {
      case NavItem.approval:
        return const ApprovalScreen();
      case NavItem.myTask:
        return MyTaskScreen(initialFilter: _myTaskFilter);
      case NavItem.account:
        return const ProfileScreen();
      default:
        return CenteredRefreshIndicator(
          onRefresh: () async {
            final dashboard = context.read<DashboardProvider>();
            final entity = context.read<EntityProvider>();
            final tasks = context.read<MyTaskProvider>();
            final approvals = context.read<ApprovalProvider>();
            final notifications = context.read<NotificationProvider>();
            await Future.wait([
              dashboard.fetchDashboard(),
              tasks.fetchTasks(),
              approvals.fetchApprovals(),
              notifications.refreshSummary(),
            ]);
            await entity.fetchUserDetails();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 80),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGreeting(),
                _buildQuickAccess(),
                if (!_tasksHidden(context)) _buildTodayTasks(context),
                _buildPendingApprovals(context),
                if (!_tasksHidden(context)) _buildDeadlineWeek(context),
              ],
            ),
          ),
        );
    }
  }

  Widget _buildTodayTasks(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = context.watch<MyTaskProvider>();
    final summary = context.watch<DashboardProvider>().data?.tasks;
    final todayTasks = summary?.todayItems ??
        provider.tasks.where((t) => t.isDueToday && !t.isCompleted).toList();
    final count = summary?.todayOpen ?? todayTasks.length;
    final doneToday = summary?.todayCompleted ??
        provider.tasks.where((t) => t.isDueToday && t.isCompleted).length;
    final failed = summary == null && provider.tasks.isEmpty && !provider.isLoading && provider.error != null && !provider.forbidden;
    final displayTasks = todayTasks.take(3).toList();
    final extra = count - displayTasks.length;
    final borderColor = AppGlass.of(context).sep;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Row(
            children: [
              Text(
                l10n.dashboardTodayTasks,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              _CountBadge(
                count: count,
                color: isDark ? AppColors.primaryLight : AppColors.primary,
                isDark: isDark,
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => _openMyTask('today'),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.dashboardSeeAll,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppGlass.of(context).wallpaperInk(AppColors.primary),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded,
                          size: 12, color: AppGlass.of(context).wallpaperInk(AppColors.primary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Card
          GlassSurface(
            child: count == 0 && summary == null && provider.isLoading && provider.tasks.isEmpty
                ? const _TodayEmptySkeleton()
                : count == 0 && failed
                ? _TodayEmptyState(
                    icon: Icons.cloud_off_rounded,
                    color: AppGlass.of(context).ink2,
                    title: l10n.dashboardTasksLoadFailed,
                    subtitle: l10n.dashboardPullToRetry,
                    isDark: isDark,
                  )
                : count == 0 && doneToday > 0
                ? _TodayEmptyState(
                    icon: Icons.task_alt_rounded,
                    color: AppColors.success,
                    title: l10n.dashboardTodayAllDone,
                    subtitle: l10n.dashboardTodayAllDoneHint(doneToday),
                    isDark: isDark,
                  )
                : count == 0
                ? _TodayEmptyState(
                    icon: Icons.event_available_rounded,
                    color: AppColors.success,
                    title: l10n.dashboardNoTodayTasks,
                    subtitle: l10n.dashboardNoTodayTasksHint,
                    isDark: isDark,
                  )
                : Column(
                    children: [
                      ...displayTasks.asMap().entries.map((entry) {
                        final i = entry.key;
                        final task = entry.value;
                        final priorityColor =
                            PriorityUtils.colorOf(task.priority);
                        final priorityLabel =
                            PriorityUtils.labelOf(task.priority);
                        final isLast =
                            i == displayTasks.length - 1 && extra == 0;
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 11),
                              child: Row(
                                children: [
                                  // Colored dot
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: priorityColor,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  // Task heading
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          task.heading,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: isDark
                                                ? Colors.white
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                        if (task.projectName != null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            task.projectName!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppGlass.of(context).ink2,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Priority badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: priorityColor
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      priorityLabel,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppGlass.of(context).chipInk(priorityColor),
                                      ),
                                    ),
                                  ),
                                  if (task.isOverdue) ...[
                                    const SizedBox(width: 6),
                                    const Text('⚠️', style: TextStyle(fontSize: 12)),
                                  ],
                                ],
                              ),
                            ),
                            if (!isLast)
                              Divider(
                                height: 1,
                                indent: 32,
                                endIndent: 14,
                                color: borderColor,
                              ),
                          ],
                        );
                      }),
                      if (extra > 0)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                          child: Text(
                            l10n.dashboardMoreItems(extra),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppGlass.of(context).ink2,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingApprovals(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final approval = context.watch<ApprovalProvider>();
    final pending = approval.pendingApprovals;
    if (pending.isEmpty || approval.errorMessage != null) {
      return const SizedBox.shrink();
    }

    final displayItems = pending.take(3).toList();
    final borderColor = AppGlass.of(context).sep;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: l10n.dashboardPendingApprovals,
            count: pending.length,
            color: isDark ? AppColors.primaryLight : AppColors.primary,
            isDark: isDark,
            onSeeAll: () => _setNav(NavItem.approval),
          ),
          const SizedBox(height: 10),
          _SectionCard(
            isDark: isDark,
            child: Column(
              children: displayItems.asMap().entries.map((entry) {
                final i = entry.key;
                final item = entry.value;
                final isLast = i == displayItems.length - 1;
                final color = ApprovalModuleBadge.colorOf(item.module);
                final openable = canOpenApprovalDocument(item);
                final time = DateFormatter.relativeTime(item.requestedAt);
                final meta = item.requestedByName.isNotEmpty
                    ? '${item.requestedByName} · $time'
                    : time;
                return Column(
                  children: [
                    InkWell(
                      onTap: openable
                          ? () => openApprovalDocument(context, item)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                ApprovalModuleBadge.iconOf(item.module),
                                size: 16,
                                color: AppGlass.of(context).accentInk(color),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: isDark
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    meta,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppGlass.of(context).ink2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (openable) ...[
                              const SizedBox(width: 8),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: AppGlass.of(context).ink2,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (!isLast)
                      Divider(
                        height: 1,
                        indent: 54,
                        endIndent: 14,
                        color: borderColor,
                      ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeadlineWeek(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dash = context.watch<DashboardProvider>();
    if (dash.data != null && dash.data!.tasks == null) {
      return const SizedBox.shrink();
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final overdue = dash.overdueTasks;
    final week = dash.weekTasks;
    const maxRows = DashboardProvider.deadlineLimit;
    final overdueShown =
        math.min(overdue.length, math.max(2, maxRows - week.length));
    final weekShown = math.min(week.length, maxRows - overdueShown);
    final rows = [
      ...overdue.take(overdueShown).map((t) => (task: t, overdue: true)),
      ...week.take(weekShown).map((t) => (task: t, overdue: false)),
    ];
    final count = dash.weekTotal;
    final borderColor = AppGlass.of(context).sep;

    int? dayDiff(String? dueDate) {
      final d = dueDate == null ? null : DateTime.tryParse(dueDate);
      if (d == null) return null;
      return DateTime(d.year, d.month, d.day).difference(today).inDays;
    }

    final Widget body;
    if (!dash.deadlinesLoaded && dash.deadlinesFailed) {
      body = _CompactEmpty(
        icon: Icons.cloud_off_rounded,
        color: AppGlass.of(context).ink2,
        text: l10n.dashboardTasksLoadFailed,
        isDark: isDark,
      );
    } else if (!dash.deadlinesLoaded) {
      body = const _TodayEmptySkeleton();
    } else if (rows.isEmpty) {
      body = _CompactEmpty(
        icon: Icons.event_available_rounded,
        color: AppColors.success,
        text: l10n.dashboardDeadlineWeekEmpty,
        isDark: isDark,
      );
    } else {
      body = Column(
        children: [
          ...rows.asMap().entries.map((entry) {
            final i = entry.key;
            final task = entry.value.task;
            final isOverdue = entry.value.overdue;
            final isLast = i == rows.length - 1 && dash.overdueTotal == 0;
            final diff = dayDiff(task.dueDate);
            final String label;
            final Color labelColor;
            if (diff == null) {
              label = '—';
              labelColor = AppColors.info;
            } else if (isOverdue) {
              label = l10n.daysLate(math.max(1, -diff));
              labelColor = AppColors.error;
            } else if (diff == 1) {
              label = l10n.dueTomorrow;
              labelColor = AppColors.warning;
            } else {
              label = l10n.daysLeft(diff);
              labelColor = AppColors.info;
            }
            final iconColor = isOverdue ? AppColors.error : AppColors.primary;

            return Column(
              children: [
                InkWell(
                  onTap: () => _openTaskDetail(task),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: iconColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            isOverdue
                                ? Icons.warning_amber_rounded
                                : Icons.task_alt_rounded,
                            size: 16,
                            color: AppGlass.of(context).accentInk(iconColor),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                task.heading,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: isDark
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                              if (task.projectName != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  task.projectName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppGlass.of(context).ink2,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: labelColor.withValues(
                                alpha: labelColor == AppColors.warning
                                    ? 0.15
                                    : 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppGlass.of(context).chipInk(labelColor),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!isLast)
                  Divider(
                    height: 1,
                    indent: 54,
                    endIndent: 14,
                    color: borderColor,
                  ),
              ],
            );
          }),
          if (dash.overdueTotal > 0)
            InkWell(
              onTap: () => _openMyTask('overdue'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        size: 14,
                        color: AppGlass.of(context).accentInk(AppColors.error)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.dashboardOverdueTasks(dash.overdueTotal),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppGlass.of(context).textInk(AppColors.error),
                        ),
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded,
                        size: 12,
                        color: AppGlass.of(context).accentInk(AppColors.error)),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: l10n.dashboardDeadlineWeek,
            count: count,
            color: isDark ? Colors.red.shade200 : Colors.red.shade800,
            background: AppColors.error,
            isDark: isDark,
            onSeeAll: _openMyTaskWeek,
          ),
          const SizedBox(height: 10),
          _SectionCard(isDark: isDark, child: body),
        ],
      ),
    );
  }

  Widget _buildQuickAccess() {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.dashboardQuickAccess,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          MenuGrid(
            items: [
              MenuGridItem(
                icon: Icons.task_alt_rounded,
                label: l10n.myTask,
                color: AppColors.primary,
                onTap: () => _setNav(NavItem.myTask),
              ),
              MenuGridItem(
                icon: Icons.folder_special_rounded,
                label: l10n.project,
                color: const Color(0xFF5C6BC0),
                onTap: () => _push(const ProjectScreen()),
              ),
              MenuGridItem(
                icon: Icons.confirmation_number_rounded,
                label: l10n.ticket,
                color: const Color(0xFFFF7043),
                onTap: () => _push(const TicketScreen()),
              ),
              MenuGridItem(
                icon: Icons.payments_rounded,
                label: l10n.financeAdvance,
                color: const Color(0xFFF57C00),
                onTap: () => openFinanceRequests(context, FinanceRequestKind.advance),
              ),
              MenuGridItem(
                icon: Icons.fact_check_rounded,
                label: l10n.financeSettlement,
                color: const Color(0xFF0288D1),
                onTap: () => _push(const SettlementScreen()),
              ),
              MenuGridItem(
                icon: Icons.receipt_long_rounded,
                label: l10n.financeReimburseShort,
                color: const Color(0xFFC2185B),
                onTap: () => openFinanceRequests(context, FinanceRequestKind.reimbursement),
              ),
              MenuGridItem(
                icon: Icons.savings_rounded,
                label: l10n.financePettyCash,
                color: const Color(0xFF2E7D32),
                onTap: () => openFinanceRequests(context, FinanceRequestKind.pettyCash),
              ),
              MenuGridItem(
                icon: Icons.grid_view_rounded,
                label: l10n.more,
                color: const Color(0xFF607D8B),
                onTap: () => _push(MoreScreen(onSelectTab: (item) {
                  Navigator.pop(context);
                  _setNav(item);
                })),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _push(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  Widget _buildGreeting() {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final hour = now.hour;
    final String greeting;
    final IconData greetingIcon;

    if (hour < 11) {
      greeting = l10n.greetingMorning;
      greetingIcon = Icons.wb_sunny_outlined;
    } else if (hour < 15) {
      greeting = l10n.greetingAfternoon;
      greetingIcon = Icons.wb_sunny_rounded;
    } else if (hour < 18) {
      greeting = l10n.greetingEvening;
      greetingIcon = Icons.wb_twilight_rounded;
    } else {
      greeting = l10n.greetingNight;
      greetingIcon = Icons.nights_stay_outlined;
    }

    final locale = Localizations.localeOf(context);
    final dateLocale = locale.languageCode == 'id' ? 'id_ID' : 'en_US';
    final dateStr = DateFormat('EEEE, d MMM', dateLocale).format(now);
    final entityProvider = context.watch<EntityProvider>();
    final auth = context.watch<AuthProvider>();
    final userName = entityProvider.selectedEntity?.userName ?? auth.currentUser?.name ?? l10n.defaultUserName;
    final entity = entityProvider.selectedEntity;
    const steel = Color(0xFFB8D2EC);
    const hairline = Color.fromRGBO(150, 190, 230, 0.22);
    final workspaceName = (entity?.companyName.isNotEmpty ?? false) ? entity!.companyName : (entity?.appName ?? '—');
    final canSwitch = entityProvider.entities.length > 1;

    final taskProvider = context.watch<MyTaskProvider>();
    final dash = context.watch<DashboardProvider>();
    final summary = dash.data?.tasks;
    final tasksLoading = summary == null && taskProvider.tasks.isEmpty && (taskProvider.isLoading || taskProvider.error != null);
    final todayTasks = taskProvider.tasks.where((t) => t.isDueToday).toList();
    final todayTotal = summary != null ? summary.todayOpen + summary.todayCompleted : todayTasks.length;
    final todayDone = summary?.todayCompleted ?? todayTasks.where((t) => t.isCompleted).length;
    final deadlineCount = dash.weekTotal;
    final approval = context.watch<ApprovalProvider>();
    final pending = approval.pendingCount;
    final approvalLoading = pending == 0 && (approval.isLoading || approval.errorMessage != null);
    final unreadNotifications =
        context.select<NotificationProvider, int?>((p) => p.unreadCount);
    final tasksHidden = _tasksHidden(context);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0A3463), Color(0xFF00284F), Color(0xFF001A36)],
          stops: [0.0, 0.6, 1.0],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00284F).withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              right: -60,
              top: -70,
              child: Container(
                width: 220,
                height: 220,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color.fromRGBO(74, 112, 153, 0.45),
                      Color.fromRGBO(74, 112, 153, 0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(greetingIcon, color: Colors.white70, size: 16),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '$greeting · $dateStr',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.white.withValues(alpha: 0.8),
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              userName,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 1.2,
                              ),
                            ),
                            if (entity?.department != null) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.work_outline_rounded, size: 12, color: steel),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      entity!.department!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, color: steel),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (entity != null) ...[
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: canSwitch ? _showEntitySwitcher : null,
                                behavior: HitTestBehavior.opaque,
                                child: Row(
                                  children: [
                                    const Icon(Icons.business_rounded, size: 12, color: steel),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        workspaceName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    if (canSwitch) ...[
                                      const SizedBox(width: 4),
                                      const Icon(Icons.swap_horiz_rounded, size: 15, color: Colors.white),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (!tasksHidden) ...[
                        const SizedBox(width: 12),
                        _TodayProgressRing(
                          done: todayDone,
                          total: todayTotal,
                          loading: tasksLoading,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(height: 1, color: hairline),
                  const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        // Approval menunggu
                        Expanded(
                          child: _GreetingStat(
                            value: approvalLoading ? '—' : '$pending',
                            label: l10n.approvalTitle,
                            onTap: () => _setNav(NavItem.approval),
                          ),
                        ),
                        const VerticalDivider(width: 1, thickness: 1, color: hairline),
                        if (tasksHidden)
                          Expanded(
                            child: _GreetingStat(
                              value: unreadNotifications == null
                                  ? '—'
                                  : '$unreadNotifications',
                              label: l10n.dashboardNotifications,
                              onTap: _openNotifications,
                            ),
                          )
                        else ...[
                          Expanded(
                            child: _GreetingStat(
                              value: dash.deadlinesLoaded ? '${dash.overdueTotal}' : '—',
                              label: l10n.sectionOverdue,
                              onTap: () => _openMyTask('overdue'),
                            ),
                          ),
                          const VerticalDivider(width: 1, thickness: 1, color: hairline),
                          Expanded(
                            child: _GreetingStat(
                              value: dash.deadlinesLoaded ? '$deadlineCount' : '—',
                              label: l10n.dashboardStatDeadlines,
                              onTap: _openMyTaskWeek,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayEmptyState extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool isDark;

  const _TodayEmptyState({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.2 : 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppGlass.of(context).ink2,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayEmptySkeleton extends StatelessWidget {
  const _TodayEmptySkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(14),
      child: SkeletonShimmer(
        child: Row(
          children: [
            SkeletonBone(height: 36, width: 36, radius: 10),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBone(height: 12, width: 160),
                  SizedBox(height: 8),
                  SkeletonBone(height: 10, width: 220),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationBell extends StatelessWidget {
  final int count;
  final VoidCallback onTap;

  const _NotificationBell({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;

    return Semantics(
      label: '${l10n.dashboardNotifications}: $count',
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
                  ),
                  child: Icon(Icons.notifications_rounded, size: 20, color: accent),
                ),
                if (count > 0)
                  Positioned(
                    top: -3,
                    right: -4,
                    child: Container(
                      height: 18,
                      constraints: const BoxConstraints(minWidth: 18),
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: isDark ? AppColors.darkSurface : Colors.white,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  final Color color;
  final Color? background;
  final bool isDark;
  final VoidCallback onSeeAll;

  const _SectionHeader({
    required this.title,
    required this.count,
    required this.color,
    required this.isDark,
    required this.onSeeAll,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 8),
                _CountBadge(
                  count: count,
                  color: color,
                  background: background,
                  isDark: isDark,
                ),
              ],
            ],
          ),
        ),
        GestureDetector(
          onTap: onSeeAll,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.dashboardSeeAll,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppGlass.of(context).wallpaperInk(AppColors.primary),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.arrow_forward_rounded,
                    size: 12, color: AppGlass.of(context).wallpaperInk(AppColors.primary)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final bool isDark;
  final Widget child;

  const _SectionCard({required this.isDark, required this.child});

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
  }
}

class _CompactEmpty extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final bool isDark;

  const _CompactEmpty({
    required this.icon,
    required this.color,
    required this.text,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white70 : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GreetingStat extends StatelessWidget {
  final String value;
  final String label;
  final VoidCallback? onTap;

  const _GreetingStat({required this.value, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFFB8D2EC)),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayProgressRing extends StatelessWidget {
  final int done;
  final int total;
  final bool loading;

  const _TodayProgressRing({
    required this.done,
    required this.total,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = loading ? '—' : (total == 0 ? '0' : '$done/$total');
    final caption = total == 0 ? l10n.dashboardRingToday : l10n.dashboardRingDone;
    var lit = loading || total == 0 ? 0 : (12 * done / total).round();
    if (done > 0 && lit == 0) lit = 1;
    if (done < total && lit == 12) lit = 11;

    return Semantics(
      label: '${caption.replaceAll('\n', ' ')}: $value',
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: SizedBox(
          width: 84,
          height: 84,
          child: CustomPaint(
            painter: _ProgressRingPainter(lit),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 58,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        value,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  SizedBox(
                    width: 54,
                    child: Text(
                      caption.toUpperCase(),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFB8D2EC),
                        letterSpacing: 0.4,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  final Color color;
  final Color? background;
  final bool isDark;

  const _CountBadge({
    required this.count,
    required this.color,
    required this.isDark,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: (background ?? color).withValues(alpha: isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  final int lit;

  const _ProgressRingPainter(this.lit);

  static const _dim = Color(0xFF7D9BBB);
  static const _bright = Color(0xFFC9DCEE);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 128;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: 54.5 * scale,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 * scale
      ..strokeCap = StrokeCap.butt;
    for (var k = 0; k < 12; k++) {
      paint.color = k < lit
          ? Color.lerp(_dim, _bright, lit == 1 ? 1 : k / (lit - 1))!
          : const Color.fromRGBO(255, 255, 255, 0.18);
      canvas.drawArc(
        rect,
        (-87 + k * 30) * math.pi / 180,
        24 * math.pi / 180,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) => oldDelegate.lit != lit;
}

// ─────────────────────────────────────────────
// ─────────────────────────────────────────────
// Bottom sheet: pilih entitas
// ─────────────────────────────────────────────
class _EntitySwitcherSheet extends StatelessWidget {
  final Future<void> Function(EntityModel) onSelected;

  const _EntitySwitcherSheet({required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.6,
      ),
      child: GlassSurface(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        fill: AppGlass.of(context).sheet,
        blur: 30,
        elevated: false,
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppGlass.of(context).ink2.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
              child: Row(
                children: [
                  Text(
                    AppLocalizations.of(context).switchWorkspace,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppGlass.of(context).ink,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded,
                        color: AppGlass.of(context).ink2, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // List entitas — scrollable
            Flexible(
              child: Consumer<EntityProvider>(
                builder: (context, provider, _) {
                  if (provider.isLoading) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                          strokeWidth: 2.5,
                        ),
                      ),
                    );
                  }

                  if (provider.entities.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          AppLocalizations.of(context).noEntitiesAvailable,
                          style: TextStyle(color: AppGlass.of(context).ink2),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: EdgeInsets.only(
                      top: 12,
                      bottom: bottomPadding + 12,
                    ),
                    itemCount: provider.entities.length,
                    separatorBuilder: (context, i) =>
                        const Divider(height: 1, indent: 72),
                    itemBuilder: (context, i) {
                      final entity = provider.entities[i];
                      final isActive = provider.selectedEntity?.id == entity.id;

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 4),
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: isActive
                                ? AppColors.primary
                                : AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.business_rounded,
                            size: 22,
                            color: isActive
                                ? Colors.white
                                : AppGlass.of(context)
                                    .accentInk(AppColors.primary),
                          ),
                        ),
                        title: Text(
                          entity.companyName,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isActive
                                ? AppGlass.of(context).textInk(AppColors.primary)
                                : AppGlass.of(context).ink,
                          ),
                        ),
                        subtitle: Text(
                          entity.appName,
                          style: TextStyle(
                              fontSize: 12, color: AppGlass.of(context).ink2),
                        ),
                        trailing: isActive
                            ? Icon(Icons.check_circle_rounded,
                                color: AppGlass.of(context)
                                    .accentInk(AppColors.primary),
                                size: 20)
                            : null,
                        onTap: isActive
                            ? null
                            : () async {
                                Navigator.pop(context);
                                await onSelected(entity);
                              },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Interactive quick-add overlay
// ─────────────────────────────────────────────
class _QuickAddMenu extends StatefulWidget {
  final VoidCallback onDismiss;
  final ValueChanged<_QuickAddAction> onSelect;
  const _QuickAddMenu({super.key, required this.onDismiss, required this.onSelect});

  @override
  State<_QuickAddMenu> createState() => _QuickAddMenuState();
}

class _QuickAddMenuState extends State<_QuickAddMenu>
    with TickerProviderStateMixin {
  late AnimationController _ctrl;
  late final AnimationController _spin =
      AnimationController.unbounded(vsync: this, value: _dialStep);

  bool _closing = false;
  int _lastSlot = 1;
  Offset _dialCenter = Offset.zero;
  double? _dragAngle;
  final List<_SpinSample> _samples = [];
  final Stopwatch _clock = Stopwatch()..start();

  List<_QuickAddOption> _workItems(AppLocalizations l10n) => [
        _QuickAddOption(
          icon: Icons.folder_rounded,
          label: l10n.project,
          description: l10n.dashboardQuickAddProjectDesc,
          gradientColors: const [Color(0xFF1D82F5), Color(0xFF0A3463)],
          action: _QuickAddAction.project,
        ),
        _QuickAddOption(
          icon: Icons.task_alt_rounded,
          label: l10n.dashboardTask,
          description: l10n.dashboardQuickAddTaskDesc,
          gradientColors: const [Color(0xFF26C6DA), Color(0xFF00838F)],
          action: _QuickAddAction.task,
        ),
        _QuickAddOption(
          icon: Icons.confirmation_number_rounded,
          label: l10n.ticket,
          description: l10n.dashboardQuickAddTicketDesc,
          gradientColors: const [Color(0xFFFF7043), Color(0xFFBF360C)],
          action: _QuickAddAction.ticket,
        ),
      ];

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    final freeze = double.tryParse(aglDebugEnv['AGLIFT_FAN_T'] ?? '');
    if (freeze != null) {
      _ctrl.value = freeze;
    } else {
      _ctrl.forward();
    }
    _spin.addListener(_onSpinChanged);
  }

  @override
  void dispose() {
    _spin.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _onSpinChanged() {
    final slot = (_spin.value / _dialStep).round();
    if (slot != _lastSlot) {
      _lastSlot = slot;
      HapticFeedback.selectionClick();
    }
  }

  double _angleAt(Offset p) =>
      math.atan2(_dialCenter.dy - p.dy, p.dx - _dialCenter.dx) * 180 / math.pi;

  static double _wrapDegrees(double d) {
    var v = d % 360;
    if (v > 180) v -= 360;
    if (v < -180) v += 360;
    return v;
  }

  void _onPanStart(DragStartDetails d) {
    if (_closing || _ctrl.value < 1) return;
    _spin.stop();
    _dragAngle = _angleAt(d.localPosition);
    _samples
      ..clear()
      ..add(_SpinSample(_clock.elapsedMilliseconds, _spin.value));
  }

  void _onPanUpdate(DragUpdateDetails d) {
    final previous = _dragAngle;
    if (previous == null) return;
    final angle = _angleAt(d.localPosition);
    _dragAngle = angle;
    _spin.value += _wrapDegrees(angle - previous);
    final now = _clock.elapsedMilliseconds;
    _samples.add(_SpinSample(now, _spin.value));
    while (_samples.length > 2 && now - _samples.first.ms > 90) {
      _samples.removeAt(0);
    }
  }

  void _onPanEnd([DragEndDetails? _]) {
    if (_dragAngle == null) return;
    _dragAngle = null;
    final first = _samples.first;
    final last = _samples.last;
    final dt = last.ms - first.ms;
    final velocity = dt > 0
        ? ((last.theta - first.theta) / dt * 1000).clamp(-1600.0, 1600.0)
        : 0.0;
    if (velocity.abs() < 120) {
      _snapDial();
      return;
    }
    _spin
        .animateWith(FrictionSimulation(
          0.0107,
          _spin.value,
          velocity,
          tolerance: const Tolerance(velocity: 40),
        ))
        .then((_) {
      if (mounted && !_closing) _snapDial();
    });
  }

  void _snapDial() {
    final target = (_spin.value / _dialStep).round() * _dialStep;
    _spin.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> dismiss() async {
    if (_closing) return;
    _closing = true;
    _spin.stop();
    await _ctrl.animateBack(0, duration: const Duration(milliseconds: 220),
        curve: Curves.easeInCubic);
    widget.onDismiss();
  }

  void _onItemTap(_QuickAddOption opt) {
    if (_closing) return;
    dismiss().then((_) {
      if (!mounted) return;
      widget.onSelect(opt.action);
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safeBottom = MediaQuery.of(context).padding.bottom;
    // tinggi nav bar: barHeight(68) + padding(4) + safeBottom
    final navBarH = 68.0 + 4.0 + safeBottom;

    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
      animation: Listenable.merge([_ctrl, _spin]),
      builder: (context, _) {
        final t = _ctrl.value;
        return BlockSemantics(
          child: MediaQuery.withNoTextScaling(
          child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd: _onPanEnd,
          onPanCancel: _onPanEnd,
          child: Stack(
          children: [
            // ── Backdrop ─────────────────────────────────────────────
            Positioned.fill(
              child: GestureDetector(
                onTap: dismiss,
                child: Container(
                  color: Colors.black.withValues(
                    alpha: 0.45 * const Interval(0.0, 0.3, curve: Curves.easeOut).transform(t),
                  ),
                ),
              ),
            ),

            // ── Roda pilihan (bisa diputar) ──────────────────────────
            ..._buildDial(size, navBarH, t),
          ],
        ),
        ),
        ),
        );
      },
    ),
    );
  }

  List<_QuickAddOption> _financeItems(AppLocalizations l10n) => [
        _QuickAddOption(
          icon: Icons.payments_rounded,
          label: l10n.financeAdvance,
          description: l10n.financeAdvance,
          gradientColors: const [Color(0xFFFFA726), Color(0xFFE65100)],
          action: _QuickAddAction.advance,
        ),
        _QuickAddOption(
          icon: Icons.fact_check_rounded,
          label: l10n.financeSettlement,
          description: l10n.financeSettlement,
          gradientColors: const [Color(0xFF29B6F6), Color(0xFF01579B)],
          action: _QuickAddAction.settlement,
        ),
        _QuickAddOption(
          icon: Icons.receipt_long_rounded,
          label: l10n.financeReimburseShort,
          description: l10n.financeReimbursement,
          gradientColors: const [Color(0xFFEC407A), Color(0xFF880E4F)],
          action: _QuickAddAction.reimbursement,
        ),
        _QuickAddOption(
          icon: Icons.savings_rounded,
          label: l10n.financePettyCash,
          description: l10n.financePettyCash,
          gradientColors: const [Color(0xFF66BB6A), Color(0xFF1B5E20)],
          action: _QuickAddAction.pettyCash,
        ),
      ];

  static const _discCurve = Cubic(0.2, 0.85, 0.25, 1.0);
  static const _flyCurve = Cubic(0.34, 1.45, 0.6, 1.0);
  static const _dialStep = 36.0;
  static const _fanCircle = 46.0;
  static const _fanItemWidth = 80.0;
  static const _fanItemHeight = 72.0;
  static const _fanCircleAnchor = Alignment(0, _fanCircle / _fanItemHeight - 1);

  double _slotOffset(int i, double theta, int count) {
    var d = (i - theta / _dialStep) % count;
    if (d >= count / 2) d -= count;
    return d;
  }

  List<Widget> _buildDial(Size size, double navBarH, double t) {
    final cx = size.width / 2;
    final cy = size.height - navBarH + 34;
    _dialCenter = Offset(cx, cy);
    final radius = math.min(160.0, size.width / 2 - 44);
    final discR = radius + 52;
    final l10n = AppLocalizations.of(context);
    final options = [..._workItems(l10n), ..._financeItems(l10n)];
    final spinIn = _closing ? 0.0 : 70 * (1 - Curves.easeOutCubic.transform(t));
    final theta = _spin.value + spinIn;
    final active = ((theta / _dialStep).round() % options.length + options.length) % options.length;
    final activeOption = options[active];
    final captionOpacity = const Interval(0.55, 0.85).transform(t);

    final items = <({double emphasis, Widget child})>[];
    for (var i = 0; i < options.length; i++) {
      final angle = 90 - _slotOffset(i, theta, options.length) * _dialStep;
      final offTop = _wrapDegrees(angle - 90).abs();
      final emphasis = 1 + 0.22 * (1 - offTop / (_dialStep * 0.65)).clamp(0.0, 1.0);
      items.add((
        emphasis: emphasis,
        child: _dialItem(options[i], i, cx, cy, radius, angle, emphasis, t),
      ));
    }
    items.sort((a, b) => a.emphasis.compareTo(b.emphasis));

    return [
      Positioned(
        left: cx - discR,
        top: cy - discR,
        width: discR * 2,
        height: discR * 2,
        child: IgnorePointer(
          child: Transform.scale(
            scale: const Interval(0.0, 0.45, curve: _discCurve).transform(t),
            child: _DialDisc(
              theta: theta,
              step: _dialStep,
              trackRadius: radius,
              tickRadius: discR - 22,
              reveal: const Interval(0.2, 0.6).transform(t),
            ),
          ),
        ),
      ),
      for (final item in items) item.child,
      Positioned(
        left: cx - 120,
        width: 240,
        top: cy - discR - 58,
        child: IgnorePointer(
          child: Opacity(
            opacity: captionOpacity,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  // Hampir pekat: pada 0.85 label Akses Cepat di belakangnya ikut terbaca.
                  color: const Color(0xFF001A36).withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      activeOption.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 2))],
                      ),
                    ),
                    if (activeOption.description != activeOption.label) ...[
                      const SizedBox(height: 2),
                      Text(
                        activeOption.description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.85),
                          shadows: const [Shadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 1))],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: cx - 25,
        top: cy - 25,
        child: Opacity(
          opacity: const Interval(0.0, 0.15).transform(t),
          child: GestureDetector(
            onTap: dismiss,
            child: const _FanCloseButton(),
          ),
        ),
      ),
    ];
  }

  Widget _dialItem(_QuickAddOption option, int i, double cx, double cy, double radius,
      double angleDeg, double emphasis, double t) {
    final delay = 0.11 + i * 0.05;
    final p = Interval(delay, delay + 0.55, curve: _flyCurve).transform(t);
    final fade = Interval(delay, delay + 0.2, curve: Curves.easeOut).transform(t);
    final angle = angleDeg * math.pi / 180;
    final visible = ((math.sin(angle) + 0.1) / 0.32).clamp(0.0, 1.0);
    final x = cx + radius * math.cos(angle) * p;
    final y = cy - radius * math.sin(angle) * p;

    return Positioned(
      left: x - _fanItemWidth / 2,
      top: y - _fanCircle / 2,
      width: _fanItemWidth,
      height: _fanItemHeight,
      child: IgnorePointer(
        ignoring: visible < 0.35,
        child: Opacity(
          opacity: fade * visible,
          child: Transform.scale(
            scale: (0.2 + 0.8 * p) * emphasis,
            alignment: _fanCircleAnchor,
            child: _FanAction(
              option: option,
              size: _fanCircle,
              anchor: _fanCircleAnchor,
              onTap: () => _onItemTap(option),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpinSample {
  final int ms;
  final double theta;

  const _SpinSample(this.ms, this.theta);
}

// ─────────────────────────────────────────────────────────────────────────────
// Data model & pill widget
// ─────────────────────────────────────────────────────────────────────────────
enum _QuickAddAction { project, task, ticket, advance, settlement, reimbursement, pettyCash }

class _QuickAddOption {
  final IconData icon;
  final String label;
  final String description;
  final List<Color> gradientColors;
  final _QuickAddAction action;

  const _QuickAddOption({
    required this.icon,
    required this.label,
    required this.description,
    required this.gradientColors,
    required this.action,
  });
}

class _DialDisc extends StatelessWidget {
  final double theta;
  final double step;
  final double trackRadius;
  final double tickRadius;
  final double reveal;

  const _DialDisc({
    required this.theta,
    required this.step,
    required this.trackRadius,
    required this.tickRadius,
    required this.reveal,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment(-0.35, -1),
          end: Alignment(0.35, 1),
          colors: [Color(0xFF0A3463), Color(0xFF00284F), Color(0xFF001A36)],
          stops: [0.0, 0.55, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: Color.fromRGBO(0, 20, 50, 0.8),
            blurRadius: 40,
            spreadRadius: -14,
            offset: Offset(0, -12),
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: _DialPainter(
          theta: theta,
          step: step,
          trackRadius: trackRadius,
          tickRadius: tickRadius,
          reveal: reveal,
        ),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: Alignment(0.4, -0.64),
              radius: 0.35,
              colors: [
                Color.fromRGBO(74, 112, 153, 0.45),
                Color.fromRGBO(74, 112, 153, 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  final double theta;
  final double step;
  final double trackRadius;
  final double tickRadius;
  final double reveal;

  const _DialPainter({
    required this.theta,
    required this.step,
    required this.trackRadius,
    required this.tickRadius,
    required this.reveal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (reveal <= 0) return;
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Color.fromRGBO(150, 190, 230, 0.22 * reveal);
    canvas.drawCircle(center, trackRadius, paint);

    paint.strokeCap = StrokeCap.round;
    final minor = step / 4;
    final count = (360 / minor).round();
    for (var k = 0; k < count; k++) {
      final major = k % 4 == 0;
      final a = (90 + k * minor + theta) * math.pi / 180;
      final dir = Offset(math.cos(a), -math.sin(a));
      final half = major ? 7.0 : 5.0;
      paint
        ..strokeWidth = major ? 3 : 2
        ..color = major
            ? Color.fromRGBO(201, 220, 238, 0.85 * reveal)
            : Color.fromRGBO(176, 199, 221, 0.35 * reveal);
      canvas.drawLine(center + dir * (tickRadius - half), center + dir * (tickRadius + half), paint);
    }

    final tipY = center.dy - size.height / 2 + 19;
    final pointer = Path()
      ..moveTo(center.dx - 7, tipY - 9)
      ..lineTo(center.dx + 7, tipY - 9)
      ..lineTo(center.dx, tipY)
      ..close();
    canvas.drawPath(
      pointer,
      Paint()..color = Color.fromRGBO(201, 220, 238, reveal),
    );
  }

  @override
  bool shouldRepaint(covariant _DialPainter oldDelegate) =>
      oldDelegate.theta != theta ||
      oldDelegate.step != step ||
      oldDelegate.trackRadius != trackRadius ||
      oldDelegate.tickRadius != tickRadius ||
      oldDelegate.reveal != reveal;
}

class _FanAction extends StatefulWidget {
  final _QuickAddOption option;
  final double size;
  final Alignment anchor;
  final VoidCallback onTap;

  const _FanAction({
    required this.option,
    required this.size,
    required this.anchor,
    required this.onTap,
  });

  @override
  State<_FanAction> createState() => _FanActionState();
}

class _FanActionState extends State<_FanAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.86 : 1.0,
        alignment: widget.anchor,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: Column(
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: widget.option.gradientColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: 2),
                boxShadow: [
                  BoxShadow(
                    color: widget.option.gradientColors.last.withValues(alpha: 0.5),
                    blurRadius: 14,
                    spreadRadius: -2,
                    offset: const Offset(0, 5),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(widget.option.icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              widget.option.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                shadows: [
                  Shadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 1)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FanCloseButton extends StatelessWidget {
  const _FanCloseButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF6B6B), Color(0xFFD32F2F)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD32F2F).withValues(alpha: 0.55),
            blurRadius: 18,
            spreadRadius: -2,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Transform.rotate(
        angle: math.pi / 4,
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
      ),
    );
  }
}

class _AglFinanceEdit extends StatefulWidget {
  final int requestId;

  const _AglFinanceEdit({required this.requestId});

  @override
  State<_AglFinanceEdit> createState() => _AglFinanceEditState();
}

class _AglFinanceEditState extends State<_AglFinanceEdit> {
  FinanceRequestModel? _model;

  @override
  void initState() {
    super.initState();
    final provider = context.read<FinanceRequestProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      provider.fetchDetail(widget.requestId).then((_) {
        if (mounted) setState(() => _model = provider.current);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = _model;
    if (model == null) return const Scaffold(body: SizedBox.shrink());
    return FinanceRequestFormScreen(existing: model);
  }
}

class _AglProjectEdit extends StatefulWidget {
  final int projectId;

  const _AglProjectEdit({required this.projectId});

  @override
  State<_AglProjectEdit> createState() => _AglProjectEditState();
}

class _AglProjectEditState extends State<_AglProjectEdit> {
  ProjectModel? _model;

  @override
  void initState() {
    super.initState();
    final provider = context.read<ProjectProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      provider.fetchProjectDetail(widget.projectId).then((_) {
        if (mounted) setState(() => _model = provider.currentProject);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = _model;
    if (model == null) return const Scaffold(body: SizedBox.shrink());
    return ProjectFormScreen(existing: model);
  }
}
