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
import 'package:roomee/features/room/presentation/bloc/room_bloc.dart';
import 'package:roomee/features/room/presentation/widgets/room_card.dart';

class ListRoomScreen extends StatefulWidget {
  final String workspaceId;
  final bool isActive;

  const ListRoomScreen({
    super.key,
    required this.workspaceId,
    required this.isActive,
  });

  @override
  State<ListRoomScreen> createState() => _ListRoomScreenState();
}

class _ListRoomScreenState extends State<ListRoomScreen> {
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
    if (widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureLoaded();
      });
    }
  }

  @override
  void didUpdateWidget(covariant ListRoomScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspaceId != widget.workspaceId) {
      _searchController.clear();
      _search = '';
      _filters = _getDefaultFilters();
      _isFilterOpen = false;
      if (widget.isActive) {
        _loadRooms();
      }
    } else if (!oldWidget.isActive && widget.isActive) {
      _ensureLoaded();
    } else if (!widget.isActive && _isFilterOpen) {
      _isFilterOpen = false;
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
      _loadMoreRooms();
    }
  }

  Map<String, dynamic> _buildQueryParams() {
    final queryParams = <String, dynamic>{};
    if (_search.isNotEmpty) queryParams['search'] = _search;

    final sortList = <String>[];
    for (final config in _getFilterConfigs()) {
      if (config.type == FilterType.range) {
        final min = _filters[config.minKey];
        final max = _filters[config.maxKey];
        if (min != null) queryParams[config.minKey!] = min;
        if (max != null) queryParams[config.maxKey!] = max;
        continue;
      }

      final value = _filters[config.key];
      if (value == null || (value is String && value.isEmpty)) continue;

      if (config.isSort) {
        sortList.add(value.toString());
      } else {
        queryParams[config.key] = value;
      }
    }

    if (sortList.isNotEmpty) {
      queryParams['sort'] = sortList.join(',');
    }

    return queryParams;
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
      if (config.type == FilterType.range) {
        if (_filters[config.minKey] != null) count++;
        if (_filters[config.maxKey] != null) count++;
        continue;
      }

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
        defaultValue: 'code:asc',
        isSort: true,
        options: [
          FilterOption(label: t('sortRoomCodeAsc'), value: 'code:asc'),
          FilterOption(label: t('sortRoomCodeDesc'), value: 'code:desc'),
          FilterOption(label: t('sortRentPriceAsc'), value: 'rentPrice:asc'),
          FilterOption(label: t('sortRentPriceDesc'), value: 'rentPrice:desc'),
          FilterOption(label: t('sortAreaAsc'), value: 'area:asc'),
          FilterOption(label: t('sortAreaDesc'), value: 'area:desc'),
          FilterOption(label: t('sortNewest'), value: 'createdAt:desc'),
          FilterOption(label: t('sortOldest'), value: 'createdAt:asc'),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'status',
        title: t('fields.status'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(label: t('roomStatusAvailable'), value: 'available'),
          FilterOption(label: t('roomStatusOccupied'), value: 'occupied'),
          FilterOption(label: t('roomStatusMaintenance'), value: 'maintenance'),
          FilterOption(label: t('roomStatusInactive'), value: 'inactive'),
        ],
      ),
      FilterFieldConfig.range(
        title: t('fields.roomFloor'),
        minKey: 'minFloor',
        maxKey: 'maxFloor',
      ),
      FilterFieldConfig.range(
        title: t('fields.rentPrice'),
        minKey: 'minRentPrice',
        maxKey: 'maxRentPrice',
        unit: 'đ',
        formatThousands: true,
      ),
      FilterFieldConfig.range(
        title: t('fields.roomArea'),
        minKey: 'minArea',
        maxKey: 'maxArea',
        allowDecimal: true,
      ),
    ];
  }

  void _ensureLoaded() {
    final state = context.read<RoomBloc>().state;
    if (state is RoomLoaded && state.workspaceId == widget.workspaceId) {
      return;
    }
    _loadRooms();
  }

  void _loadRooms() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    context.read<RoomBloc>().add(
      RoomLoadEvent(
        workspaceId: widget.workspaceId,
        queryParameters: _buildQueryParams(),
      ),
    );
  }

  void _loadMoreRooms() {
    context.read<RoomBloc>().add(
      RoomLoadMoreEvent(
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
      _loadRooms();
    });
  }

  Future<void> _openCreate() async {
    final result = await context.push<bool>(
      AppRoutes.createRoom,
      extra: {'workspaceId': widget.workspaceId},
    );
    if (result == true && mounted) {
      _loadRooms();
    }
  }

  Future<void> _openEdit(RoomModel room) async {
    final result = await context.push<bool>(
      AppRoutes.editRoom,
      extra: {'workspaceId': widget.workspaceId, 'room': room},
    );
    if (result == true && mounted) {
      _loadRooms();
    }
  }

  Future<void> _openDetail(RoomModel room) async {
    final result = await context.push<bool>(
      AppRoutes.roomDetail,
      extra: {'workspaceId': widget.workspaceId, 'room': room},
    );
    if (result == true && mounted) {
      _loadRooms();
    }
  }

  void _handleDuplicate(RoomModel room) {
    context.read<RoomBloc>().add(
      RoomDuplicateEvent(workspaceId: widget.workspaceId, id: room.id),
    );
  }

  void _handleDelete(RoomModel room) {
    AppConfirmDialog.show(
      context,
      title: t('deleteConfirmTitle'),
      message: t('roomDeleteConfirm', {'name': room.displayName}),
      confirmText: t('actionDelete'),
      isDanger: true,
      onConfirm: () {
        context.read<RoomBloc>().add(
          RoomDeleteEvent(workspaceId: widget.workspaceId, id: room.id),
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

  Widget _buildHeader(RoomLoaded? loaded) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('roomListTitle'),
                      style: const TextStyle(
                        fontSize: FontSizes.medium,
                        fontWeight: FontWeight.bold,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('roomTotal', {
                        'count': (loaded?.total ?? 0).toString(),
                      }),
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              PermissionGate(
                permission: Perm.roomCreate,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: SizedBox(
                    width: 148,
                    child: AppButton(
                      text: t('roomAdd'),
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
                  hintText: t('roomSearchHint'),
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
                            _loadRooms();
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

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(color: DefaultColors.primary),
    );
  }

  Widget _buildEmptyState() {
    return AppEmptyState(
      icon: Icons.meeting_room_outlined,
      title: t('roomEmptyTitle'),
      subtitle: t('roomEmptySubtitle'),
      action: PermissionGate(
        permission: Perm.roomCreate,
        child: SizedBox(
          width: 190,
          child: AppButton(text: t('roomAdd'), onPressed: _openCreate),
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
          onPressed: _loadRooms,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RoomBloc, RoomState>(
      listener: (context, state) {
        if (state is RoomDeleteSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('roomDeleteSuccess'));
          _loadRooms();
        } else if (state is RoomDuplicateSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('roomDuplicateSuccess'));
          _loadRooms();
        } else if (state is RoomFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      builder: (context, state) {
        if (!widget.isActive) {
          return const SizedBox.shrink();
        }

        final loaded =
            state is RoomLoaded && state.workspaceId == widget.workspaceId
            ? state
            : null;

        Widget body;
        if (state is RoomFailure) {
          body = _buildErrorState(state.message);
        } else if (loaded == null) {
          body = _buildLoadingState();
        } else if (loaded.rooms.isEmpty) {
          body = _buildEmptyState();
        } else {
          body = RefreshIndicator(
            onRefresh: () async {
              _loadRooms();
            },
            color: DefaultColors.primary,
            child: ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: loaded.rooms.length + (loaded.isLoadingMore ? 1 : 0),
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (index >= loaded.rooms.length) {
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
                return RoomCard(
                  room: loaded.rooms[index],
                  onTap: () => _openDetail(loaded.rooms[index]),
                  onEdit: context.can(Perm.roomEdit)
                      ? () => _openEdit(loaded.rooms[index])
                      : null,
                  onDuplicate: context.can(Perm.roomCreate)
                      ? () => _handleDuplicate(loaded.rooms[index])
                      : null,
                  onDelete: context.can(Perm.roomDelete)
                      ? () => _handleDelete(loaded.rooms[index])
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
                  _loadRooms();
                },
                onReset: () {
                  setState(() {
                    _filters = _getDefaultFilters();
                  });
                  _loadRooms();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
