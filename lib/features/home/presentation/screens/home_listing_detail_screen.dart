import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/features/listing/presentation/widgets/listing_detail_view.dart';
import 'package:url_launcher/url_launcher.dart';

typedef HomeUrlLauncher = Future<bool> Function(Uri url, {LaunchMode? mode});

class HomeListingDetailScreen extends StatefulWidget {
  final String listingId;
  final IHomeListingRepository? repository;
  final HomeUrlLauncher? urlLauncher;

  const HomeListingDetailScreen({
    super.key,
    required this.listingId,
    this.repository,
    this.urlLauncher,
  });

  @override
  State<HomeListingDetailScreen> createState() =>
      _HomeListingDetailScreenState();
}

class _HomeListingDetailScreenState extends State<HomeListingDetailScreen> {
  late final IHomeListingRepository _repository =
      widget.repository ?? HomeListingRepository();

  ListingDetailModel? _detail;
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final detail = await _repository.getFeedListingDetail(widget.listingId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = error is ApiException ? error.message : t('listingLoadError');
      });
    }
  }

  Future<bool> _launch(
    Uri url, {
    LaunchMode mode = LaunchMode.platformDefault,
  }) async {
    try {
      if (widget.urlLauncher != null) {
        return await widget.urlLauncher!(url, mode: mode);
      }
      return await launchUrl(url, mode: mode);
    } catch (_) {
      return false;
    }
  }

  Future<void> _handleCall(ListingDetailModel detail) async {
    final phone = detail.workspace.contactPhone.trim();
    final launched = await _launch(Uri(scheme: 'tel', path: phone));
    if (!launched && mounted) {
      AppNotification.showError(context, t('homeLaunchPhoneError'));
    }
  }

  Future<void> _handleZalo(ListingDetailModel detail) async {
    final rawZalo = detail.workspace.contactZalo?.trim() ?? '';
    final cleanPhone = rawZalo.replaceAll(RegExp(r'[^\d]'), '');
    if (cleanPhone.isEmpty) {
      AppNotification.showError(context, t('homeLaunchZaloError'));
      return;
    }
    final launched = await _launch(
      Uri.parse('https://zalo.me/$cleanPhone'),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      AppNotification.showError(context, t('homeLaunchZaloError'));
    }
  }

  void _handleMessage() {
    context.push(
      AppRoutes.conversation,
      extra: <String, dynamic>{'listingId': widget.listingId},
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: DefaultColors.primary),
      );
    }

    final detail = _detail;
    if (detail != null) {
      return ListingDetailView(
        detail: detail,
        onCall: () => _handleCall(detail),
        onZalo: () => _handleZalo(detail),
        onMessage: _handleMessage,
      );
    }

    return AppEmptyState(
      icon: Icons.error_outline_rounded,
      iconColor: DefaultColors.danger,
      title: _error ?? t('listingLoadError'),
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

  @override
  Widget build(BuildContext context) {
    final listingTitle = _detail?.title?.trim() ?? '';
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
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          listingTitle.isEmpty ? t('listingDetailTitle') : listingTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
