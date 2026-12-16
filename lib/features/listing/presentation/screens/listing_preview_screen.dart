import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/listing/data/listing_repository.dart';
import 'package:roomee/features/listing/presentation/widgets/listing_detail_view.dart';

/// Truyền [detail] khi xem trước từ form chưa lưu, hoặc [listingId] khi mở tin đã lưu.
class ListingPreviewScreen extends StatefulWidget {
  final String workspaceId;
  final String? listingId;
  final ListingDetailModel? detail;
  final IListingRepository? listingRepository;

  const ListingPreviewScreen({
    super.key,
    required this.workspaceId,
    this.listingId,
    this.detail,
    this.listingRepository,
  }) : assert(listingId != null || detail != null);

  @override
  State<ListingPreviewScreen> createState() => _ListingPreviewScreenState();
}

class _ListingPreviewScreenState extends State<ListingPreviewScreen> {
  late ListingDetailModel? _detail = widget.detail;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_detail == null) _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final listing = await (widget.listingRepository ?? ListingRepository())
          .getListingById(widget.workspaceId, widget.listingId!);
      if (!mounted) return;
      setState(() => _detail = listing.detail);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is ApiException ? e.message : t('listingLoadError'),
      );
    }
  }

  Widget _buildBody() {
    final detail = _detail;
    if (detail != null) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: AppBanner(
              type: AppBannerType.info,
              title: t('listingPreviewNote'),
            ),
          ),
          Expanded(child: ListingDetailView(detail: detail)),
        ],
      );
    }

    if (_error != null) {
      return AppEmptyState(
        icon: Icons.error_outline_rounded,
        iconColor: DefaultColors.danger,
        title: _error!,
        action: SizedBox(
          width: 140,
          child: AppButton(
            text: t('retry'),
            type: AppButtonType.outline,
            onPressed: _load,
          ),
        ),
      );
    }

    return const Center(
      child: CircularProgressIndicator(color: DefaultColors.primary),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DefaultColors.white,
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
          t('listingPreview'),
          style: const TextStyle(
            color: DefaultColors.primary,
            fontSize: FontSizes.medium,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(child: _buildBody()),
    );
  }
}
