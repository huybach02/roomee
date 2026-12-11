import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/core/widgets/filter/app_filter_drawer.dart';
import 'package:roomee/core/widgets/filter/filter_field_config.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_repository.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/role/presentation/widgets/delete_role_dialog.dart';
import 'package:roomee/features/role/presentation/widgets/role_card.dart';

/// Danh sách vai trò của workspace, nhúng trong vùng nội dung của `LandlordScreen`.
class ListRoleScreen extends StatefulWidget {
  final String workspaceId;

  /// Mở danh sách nhân sự (nút "Xem nhân sự" sau khi xoá vai trò làm nhân sự mất vai trò chính).
  final VoidCallback? onViewStaffs;

  /// Repository dùng để tải catalog quyền cho bộ lọc theo mục (có thể mock trong test).
  final IRoleRepository? repository;

  const ListRoleScreen({
    super.key,
    required this.workspaceId,
    this.onViewStaffs,
    this.repository,
  });

  @override
  State<ListRoleScreen> createState() => _ListRoleScreenState();
}

class _ListRoleScreenState extends State<ListRoleScreen> {
  late final IRoleRepository _repository;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;
  String _search = '';

  bool _isFilterOpen = false;
  Map<String, dynamic> _filters = {};
  List<PermissionCatalogModel> _catalog = const [];
  bool _isLoadingCatalog = false;
  String? _catalogLocale;

  String _deletingRoleName = '';
  String _togglingRoleName = '';

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? RoleRepository();
    _filters = _getDefaultFilters();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadRoles();
      _loadCatalog();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeCode = Localizations.maybeLocaleOf(context)?.languageCode;
    if (_catalogLocale != null &&
        localeCode != null &&
        _catalogLocale != localeCode) {
      _loadCatalog();
    }
  }

  @override
  void didUpdateWidget(covariant ListRoleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspaceId != widget.workspaceId) {
      _searchController.clear();
      _search = '';
      _filters = _getDefaultFilters();
      _isFilterOpen = false;
      _loadRoles();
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

  Future<void> _loadCatalog() async {
    if (_isLoadingCatalog) return;
    _isLoadingCatalog = true;
    final localeCode = Localizations.maybeLocaleOf(context)?.languageCode;
    try {
      final catalog = await _repository.getPermissionCatalog();
      if (mounted) {
        setState(() {
          _catalog = catalog;
          _catalogLocale = localeCode;
        });
      }
    } catch (_) {
      // Bộ lọc quyền theo mục là tùy chọn; thất bại vẫn dùng bình thường các bộ lọc khác.
    } finally {
      _isLoadingCatalog = false;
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
      if (value is List) {
        if (value.isNotEmpty) count++;
      } else if (value != null && value != config.defaultValue) {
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
          FilterOption(label: t('sortNameAZ'), value: 'name:asc'),
          FilterOption(label: t('sortNameZA'), value: 'name:desc'),
          FilterOption(
            label: t('sortAssignmentsDesc'),
            value: 'assignmentCount:desc',
          ),
          FilterOption(
            label: t('sortAssignmentsAsc'),
            value: 'assignmentCount:asc',
          ),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'isActive',
        title: t('fields.roleStatus'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(label: t('roleStatusActive'), value: true),
          FilterOption(label: t('roleStatusInactive'), value: false),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'inUse',
        title: t('roleUsageStatus'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(label: t('roleInUse'), value: true),
          FilterOption(label: t('roleUnused'), value: false),
        ],
      ),
      if (_catalog.isNotEmpty)
        FilterFieldConfig.multiChips(
          key: 'modules',
          title: t('rolePermissionModules'),
          options: _catalog
              .map((m) => FilterOption(label: m.label, value: m.module))
              .toList(),
        ),
    ];
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= 200) {
      context.read<RoleBloc>().add(
        RoleLoadMoreEvent(
          workspaceId: widget.workspaceId,
          queryParameters: _buildQueryParams(),
        ),
      );
    }
  }

  Map<String, dynamic> _buildQueryParams() {
    final params = <String, dynamic>{};
    if (_search.isNotEmpty) params['search'] = _search;

    final sortList = <String>[];
    for (final config in _getFilterConfigs()) {
      final value = _filters[config.key];
      if (value == null ||
          (value is String && value.isEmpty) ||
          (value is List && value.isEmpty)) {
        continue;
      }

      if (config.isSort) {
        sortList.add(value.toString());
      } else if (value is List) {
        params[config.key] = value.join(',');
      } else {
        params[config.key] = value;
      }
    }

    if (sortList.isNotEmpty) {
      params['sort'] = sortList.join(',');
    }

    return params;
  }

  void _loadRoles() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    context.read<RoleBloc>().add(
      RoleLoadEvent(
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
      _loadRoles();
    });
  }

  Future<void> _openForm([RoleModel? role]) async {
    final result = await context.push<bool>(
      AppRoutes.roleForm,
      extra: {'workspaceId': widget.workspaceId, 'role': role},
    );
    if (result == true && mounted) {
      _loadRoles();
    }
  }

  Future<void> _openDetail(RoleModel role) async {
    final result = await context.push<Object>(
      AppRoutes.roleDetail,
      extra: {'workspaceId': widget.workspaceId, 'role': role},
    );
    if (!mounted || result == null) return;
    if (result is RoleDeleteResultModel) {
      DeleteRoleDialog.showResult(
        context,
        result,
        onViewStaffs: widget.onViewStaffs,
      );
    }
    _loadRoles();
  }

  void _handleDelete(RoleModel role) {
    _deletingRoleName = role.name;
    DeleteRoleDialog.request(
      context,
      workspaceId: widget.workspaceId,
      role: role,
    );
  }

  void _handleToggleStatus(RoleModel role, bool isActive) {
    _togglingRoleName = role.name;
    DeleteRoleDialog.requestToggleStatus(
      context,
      workspaceId: widget.workspaceId,
      role: role,
      isActive: isActive,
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
                final opening = !_isFilterOpen;
                setState(() {
                  _isFilterOpen = opening;
                });
                if (opening && _catalog.isEmpty) {
                  _loadCatalog();
                }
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

  Widget _buildHeader(RoleLoaded? loaded) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t('roleTotal', {'count': (loaded?.total ?? 0).toString()}),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 148,
                child: AppButton(
                  text: t('createRole'),
                  height: 42,
                  fontSize: FontSizes.small + 1,
                  onPressed: _openForm,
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
                  hintText: t('roleSearchHint'),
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
                            _loadRoles();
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
      icon: Icons.admin_panel_settings_outlined,
      title: t('roleEmptyTitle'),
      subtitle: t('roleEmptySubtitle'),
      action: SizedBox(
        width: 190,
        child: AppButton(text: t('createRole'), onPressed: _openForm),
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
          onPressed: _loadRoles,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RoleBloc, RoleState>(
      listener: (context, state) {
        if (state is RoleDeleteSuccess &&
            state.workspaceId == widget.workspaceId) {
          DeleteRoleDialog.showResult(
            context,
            state.result,
            onViewStaffs: widget.onViewStaffs,
          );
          _loadRoles();
        } else if (state is RoleDeleteInUse &&
            state.workspaceId == widget.workspaceId) {
          DeleteRoleDialog.confirmForce(
            context,
            state: state,
            roleName: _deletingRoleName,
          );
        } else if (state is RoleToggleStatusSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('roleStatusUpdateSuccess'));
          if (_filters['isActive'] != null) {
            _loadRoles();
          }
        } else if (state is RoleDeactivateInUse &&
            state.workspaceId == widget.workspaceId) {
          DeleteRoleDialog.confirmForceDeactivate(
            context,
            state: state,
            roleName: _togglingRoleName,
          );
        } else if (state is RoleFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      builder: (context, state) {
        final loaded =
            state is RoleLoaded && state.workspaceId == widget.workspaceId
            ? state
            : null;

        Widget body;
        if (state is RoleFailure) {
          body = _buildErrorState(state.message);
        } else if (loaded == null) {
          body = const Center(
            child: CircularProgressIndicator(color: DefaultColors.primary),
          );
        } else if (loaded.roles.isEmpty) {
          body = _buildEmptyState();
        } else {
          body = RefreshIndicator(
            onRefresh: () async => _loadRoles(),
            color: DefaultColors.primary,
            child: ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: loaded.roles.length + (loaded.isLoadingMore ? 1 : 0),
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (index >= loaded.roles.length) {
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
                final role = loaded.roles[index];
                return RoleCard(
                  role: role,
                  onTap: () => _openDetail(role),
                  onEdit: () => _openForm(role),
                  onDelete: () => _handleDelete(role),
                  onToggleStatus: (value) => _handleToggleStatus(role, value),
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
                  _loadRoles();
                },
                onReset: () {
                  setState(() {
                    _filters = _getDefaultFilters();
                  });
                  _loadRoles();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
