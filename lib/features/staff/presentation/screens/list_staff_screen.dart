import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_extension.dart';
import 'package:roomee/core/permission/permission_gate.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/core/widgets/filter/app_filter_drawer.dart';
import 'package:roomee/core/widgets/filter/filter_field_config.dart';
import 'package:roomee/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:roomee/features/staff/presentation/widgets/staff_card.dart';
import 'package:roomee/utils/constanst.dart';

class ListStaffScreen extends StatefulWidget {
  final String workspaceId;
  final bool embedded;

  const ListStaffScreen({
    super.key,
    required this.workspaceId,
    this.embedded = false,
  });

  @override
  State<ListStaffScreen> createState() => _ListStaffScreenState();
}

class _ListStaffScreenState extends State<ListStaffScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;
  String _search = '';
  late Map<String, dynamic> _filters;
  bool _isFilterOpen = false;

  @override
  void initState() {
    super.initState();
    _filters = _getDefaultFilters();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadStaffs();
    });
  }

  @override
  void didUpdateWidget(covariant ListStaffScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspaceId != widget.workspaceId) {
      _searchController.clear();
      _search = '';
      _filters = _getDefaultFilters();
      _isFilterOpen = false;
      _loadStaffs();
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (maxScroll - currentScroll <= 200) {
      _loadMoreStaffs();
    }
  }

  Map<String, dynamic> _getDefaultFilters() {
    final defaults = <String, dynamic>{};
    for (final config in _getFilterConfigs()) {
      if (config.type == FilterType.range) continue;
      if (config.defaultValue != null) {
        defaults[config.key] = config.defaultValue;
      }
    }
    return defaults;
  }

  int get _activeFilterCount {
    var count = 0;
    for (final config in _getFilterConfigs()) {
      final value = _filters[config.key];
      if (value != null && value != config.defaultValue) {
        count++;
      }
    }
    return count;
  }

  List<FilterFieldConfig> _getFilterConfigs() {
    return [
      FilterFieldConfig.chips(
        key: 'sortBy',
        title: t('sortBy'),
        defaultValue: 'createdAt:desc',
        isSort: true,
        options: [
          FilterOption(label: t('sortNewest'), value: 'createdAt:desc'),
          FilterOption(label: t('sortOldest'), value: 'createdAt:asc'),
          FilterOption(label: t('sortStaffCodeAsc'), value: 'staffCode:asc'),
          FilterOption(label: t('sortStaffCodeDesc'), value: 'staffCode:desc'),
          FilterOption(label: t('sortNameAZ'), value: 'fullName:asc'),
          FilterOption(label: t('sortNameZA'), value: 'fullName:desc'),
          FilterOption(label: t('sortJoinedAtDesc'), value: 'joinedAt:desc'),
          FilterOption(label: t('sortJoinedAtAsc'), value: 'joinedAt:asc'),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'employeeStatus',
        title: t('fields.employeeStatus'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(
            label: t('staffStatusProbation'),
            value: StaffEmploymentStatus.probation.value,
          ),
          FilterOption(
            label: t('staffStatusActive'),
            value: StaffEmploymentStatus.active.value,
          ),
          FilterOption(
            label: t('staffStatusOnLeave'),
            value: StaffEmploymentStatus.onLeave.value,
          ),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'isActive',
        title: t('fields.accountStatus'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(label: t('staffAccountActive'), value: true),
          FilterOption(label: t('staffAccountLocked'), value: false),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'isEmailVerified',
        title: t('staffPasswordStatus'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(label: t('staffPasswordSet'), value: true),
          FilterOption(label: t('staffPendingPassword'), value: false),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'hasLoggedIn',
        title: t('staffLoginStatus'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(label: t('staffLoggedInBefore'), value: true),
          FilterOption(label: t('staffLastLoginNever'), value: false),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'gender',
        title: t('fields.gender'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(label: t('genderMale'), value: Gender.male.name),
          FilterOption(label: t('genderFemale'), value: Gender.female.name),
          FilterOption(label: t('genderOther'), value: Gender.other.name),
        ],
      ),
    ];
  }

  Map<String, dynamic> _buildQueryParams() {
    final params = <String, dynamic>{};
    if (_search.isNotEmpty) params['search'] = _search;

    final sortList = <String>[];
    for (final config in _getFilterConfigs()) {
      final value = _filters[config.key];
      if (value == null || (value is String && value.isEmpty)) continue;

      if (config.isSort) {
        sortList.add(value.toString());
      } else {
        params[config.key] = value;
      }
    }

    if (sortList.isNotEmpty) {
      params['sort'] = sortList.join(',');
    }

    return params;
  }

  void _loadStaffs() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    context.read<StaffBloc>().add(
      StaffLoadEvent(
        workspaceId: widget.workspaceId,
        queryParameters: _buildQueryParams(),
      ),
    );
  }

  void _loadMoreStaffs() {
    context.read<StaffBloc>().add(
      StaffLoadMoreEvent(
        workspaceId: widget.workspaceId,
        queryParameters: _buildQueryParams(),
      ),
    );
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      _search = value.trim();
      _loadStaffs();
    });
  }

  Future<void> _openCreate() async {
    final result = await context.push<bool>(
      AppRoutes.createStaff,
      extra: {'workspaceId': widget.workspaceId},
    );
    if (result == true && mounted) {
      _loadStaffs();
    }
  }

  Future<void> _openEdit(StaffModel staff) async {
    final result = await context.push<bool>(
      AppRoutes.editStaff,
      extra: {'workspaceId': widget.workspaceId, 'staff': staff},
    );
    if (result == true && mounted) {
      _loadStaffs();
    }
  }

  Future<void> _openDetail(StaffModel staff) async {
    final result = await context.push<bool>(
      AppRoutes.staffDetail,
      extra: {'workspaceId': widget.workspaceId, 'staff': staff},
    );
    if (result == true && mounted) {
      _loadStaffs();
    }
  }

  void _handleDelete(StaffModel staff) {
    AppConfirmDialog.show(
      context,
      title: t('deleteConfirmTitle'),
      message: t('staffDeleteConfirm', {'name': staff.displayName}),
      confirmText: t('actionDelete'),
      isDanger: true,
      onConfirm: () {
        context.read<StaffBloc>().add(
          StaffDeleteEvent(workspaceId: widget.workspaceId, id: staff.id),
        );
      },
    );
  }

  Widget _buildFilterButton() {
    final count = _activeFilterCount;
    final isActive = count > 0;

    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IconButton(
              tooltip: t('filterTitle'),
              onPressed: () {
                setState(() {
                  _isFilterOpen = !_isFilterOpen;
                });
              },
              icon: Icon(
                Icons.tune_rounded,
                color: isActive
                    ? DefaultColors.primary
                    : DefaultColors.textSecondary,
              ),
              style: IconButton.styleFrom(
                backgroundColor: DefaultColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isActive
                        ? DefaultColors.primary
                        : DefaultColors.border,
                    width: isActive ? 1.5 : 1,
                  ),
                ),
              ),
            ),
          ),
          if (isActive)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: DefaultColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  count.toString(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(StaffLoaded? loaded) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t('staffTotal', {'count': (loaded?.total ?? 0).toString()}),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ),
              PermissionGate(
                permission: Perm.staffCreate,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: SizedBox(
                    width: 148,
                    child: AppButton(
                      text: t('staffAdd'),
                      height: 42,
                      fontSize: FontSizes.small + 1,
                      onPressed: _openCreate,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _searchController,
                  hintText: t('staffSearchHint'),
                  textInputAction: TextInputAction.search,
                  onChanged: _onSearchChanged,
                  prefixIcon: const Icon(
                    Icons.search,
                    color: DefaultColors.textSecondary,
                  ),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            color: DefaultColors.textSecondary,
                            size: 20,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            _search = '';
                            setState(() {});
                            _loadStaffs();
                          },
                        ),
                ),
              ),
              const SizedBox(width: 8),
              _buildFilterButton(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return AppEmptyState(
      icon: Icons.badge_outlined,
      title: t('staffEmptyTitle'),
      subtitle: t('staffEmptySubtitle'),
      action: PermissionGate(
        permission: Perm.staffCreate,
        child: SizedBox(
          width: 190,
          child: AppButton(text: t('staffAdd'), onPressed: _openCreate),
        ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return AppEmptyState(
      icon: Icons.error_outline_rounded,
      iconColor: DefaultColors.danger,
      title: message,
      action: SizedBox(
        width: 140,
        child: AppButton(
          text: t('retry'),
          type: AppButtonType.outline,
          onPressed: _loadStaffs,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = BlocConsumer<StaffBloc, StaffState>(
      listener: (context, state) {
        if (state is StaffDeleteSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('staffDeleteSuccess'));
          _loadStaffs();
        } else if (state is StaffFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      builder: (context, state) {
        final loaded =
            state is StaffLoaded && state.workspaceId == widget.workspaceId
            ? state
            : null;

        Widget body;
        if (state is StaffFailure) {
          body = _buildErrorState(state.message);
        } else if (loaded == null) {
          body = const Center(
            child: CircularProgressIndicator(color: DefaultColors.primary),
          );
        } else if (loaded.staffs.isEmpty) {
          body = _buildEmptyState();
        } else {
          body = RefreshIndicator(
            onRefresh: () async {
              _loadStaffs();
            },
            color: DefaultColors.primary,
            child: ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: loaded.staffs.length + (loaded.isLoadingMore ? 1 : 0),
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (index >= loaded.staffs.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: DefaultColors.primary,
                        ),
                      ),
                    ),
                  );
                }
                final staff = loaded.staffs[index];
                return StaffCard(
                  staff: staff,
                  onTap: () => _openDetail(staff),
                  onEdit: context.can(Perm.staffEdit)
                      ? () => _openEdit(staff)
                      : null,
                  onDelete: context.can(Perm.staffDelete)
                      ? () => _handleDelete(staff)
                      : null,
                );
              },
            ),
          );
        }

        return PopScope(
          canPop: !_isFilterOpen,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _isFilterOpen) {
              setState(() {
                _isFilterOpen = false;
              });
            }
          },
          child: Stack(
            children: [
              Column(
                children: [
                  _buildHeader(loaded),
                  Expanded(child: body),
                ],
              ),
              AppFilterDrawer(
                isOpen: _isFilterOpen,
                onClose: () {
                  setState(() {
                    _isFilterOpen = false;
                  });
                },
                configs: _getFilterConfigs(),
                initialFilters: _filters,
                onApply: (newFilters) {
                  setState(() {
                    _filters = Map<String, dynamic>.from(newFilters);
                  });
                  _loadStaffs();
                },
                onReset: () {
                  setState(() {
                    _filters = _getDefaultFilters();
                  });
                  _loadStaffs();
                },
              ),
            ],
          ),
        );
      },
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: DefaultColors.background,
      appBar: AppBar(
        backgroundColor: DefaultColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: DefaultColors.primary,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          t('staffListTitle'),
          style: const TextStyle(
            color: DefaultColors.primary,
            fontSize: FontSizes.medium,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: content,
    );
  }
}
