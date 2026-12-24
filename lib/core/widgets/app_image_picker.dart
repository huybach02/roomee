import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/general/data/general_repository.dart';

typedef ImageUploadFn = Future<List<ImageModel>> Function(List<File> files);

enum _SlotStatus { uploading, done, error }

class _ImageSlot {
  final String keyId;
  File? localFile;
  String? path;
  String? url;
  _SlotStatus status;
  String? errorMessage;

  _ImageSlot({
    required this.keyId,
    this.localFile,
    this.path,
    this.url,
    required this.status,
  });

  bool get isUploading => status == _SlotStatus.uploading;
  bool get isDone => status == _SlotStatus.done && path != null;
  bool get isError => status == _SlotStatus.error;
}

/// Component upload ảnh dùng chung cho toàn project (hỗ trợ Single & Multiple).
///
/// Flow: chọn ảnh từ thư viện/camera -> gọi API upload dùng chung (`/general/upload`)
/// -> hiển thị preview -> trả danh sách `path` đã upload qua [onChanged] để form submit.
class AppImagePicker extends StatefulWidget {
  final bool isMultiple;
  final int maxImages;
  final List<ImageModel> initialImages;
  final String? workspaceId;
  final String? labelText;
  final String? helperText;
  final bool enabled;

  /// Cho chọn ảnh bìa (ảnh đầu tiên) khi [isMultiple].
  final bool allowSetCover;
  final ValueChanged<List<String>>? onChanged;
  final ValueChanged<List<ImageModel>>? onImagesChanged;
  final ValueChanged<bool>? onUploadingChanged;
  final ImageUploadFn? customUploader;
  final ImagePicker? imagePicker;

  const AppImagePicker({
    super.key,
    this.isMultiple = false,
    this.maxImages = 10,
    this.initialImages = const [],
    this.workspaceId,
    this.labelText,
    this.helperText,
    this.enabled = true,
    this.allowSetCover = false,
    this.onChanged,
    this.onImagesChanged,
    this.onUploadingChanged,
    this.customUploader,
    this.imagePicker,
  });

  @override
  State<AppImagePicker> createState() => _AppImagePickerState();

  /// Hỏi lấy ảnh từ thư viện hay camera, null nếu người dùng đóng bảng chọn.
  static Future<ImageSource?> chooseSource(BuildContext context) {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: DefaultColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('imagePickerChooseSource'),
                  style: const TextStyle(
                    fontSize: FontSizes.standardUp,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DefaultColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.photo_library_outlined,
                      color: DefaultColors.primary,
                    ),
                  ),
                  title: Text(
                    t('imagePickerGallery'),
                    style: const TextStyle(
                      fontSize: FontSizes.standard,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DefaultColors.secondary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.camera_alt_outlined,
                      color: DefaultColors.secondary,
                    ),
                  ),
                  title: Text(
                    t('imagePickerCamera'),
                    style: const TextStyle(
                      fontSize: FontSizes.standard,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Hiển thị dialog xem trước ảnh toàn màn hình (dùng cho cả form & detail).
  static Future<void> showImagePreview(
    BuildContext context, {
    File? localFile,
    String? imageUrl,
  }) async {
    if (localFile == null && (imageUrl == null || imageUrl.isEmpty)) return;

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: Stack(
            alignment: Alignment.center,
            children: [
              InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: localFile != null
                      ? Image.file(localFile, fit: BoxFit.contain)
                      : Image.network(
                          imageUrl!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Container(
                            padding: const EdgeInsets.all(32),
                            color: DefaultColors.white,
                            child: const Icon(
                              Icons.broken_image_outlined,
                              size: 48,
                              color: DefaultColors.textHint,
                            ),
                          ),
                        ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: Colors.black54,
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: DefaultColors.white),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AppImagePickerState extends State<AppImagePicker> {
  late final ImagePicker _picker;
  late final IImageUploadRepository _uploadRepository;
  final List<_ImageSlot> _slots = [];
  int _counter = 0;
  bool _lastUploadingState = false;

  int get _effectiveMax => widget.isMultiple ? widget.maxImages : 1;

  @override
  void initState() {
    super.initState();
    _picker = widget.imagePicker ?? ImagePicker();
    _uploadRepository = GeneralRepository();

    final initial = widget.initialImages.take(_effectiveMax);
    for (final img in initial) {
      if (img.path.trim().isEmpty) continue;
      _slots.add(
        _ImageSlot(
          keyId: _nextKey(),
          path: img.path,
          url: img.url.isNotEmpty ? img.url : img.path,
          status: _SlotStatus.done,
        ),
      );
    }
  }

  String _nextKey() {
    _counter += 1;
    return 'img_slot_$_counter';
  }

  void _emitChanges() {
    final doneSlots = _slots.where((s) => s.isDone);
    widget.onChanged?.call(
      doneSlots.map((s) => s.path!).toList(growable: false),
    );
    widget.onImagesChanged?.call([
      for (final (index, slot) in doneSlots.indexed)
        ImageModel(
          path: slot.path!,
          url: slot.url ?? '',
          sortOrder: index,
        ),
    ]);

    final isUploading = _slots.any((s) => s.isUploading);
    if (isUploading != _lastUploadingState) {
      _lastUploadingState = isUploading;
      widget.onUploadingChanged?.call(isUploading);
    }
  }

  Future<List<ImageModel>> _performUpload(List<File> files) {
    if (widget.customUploader != null) {
      return widget.customUploader!(files);
    }
    return _uploadRepository.uploadImages(
      files,
      workspaceId: widget.workspaceId,
    );
  }

  Future<void> _showSourceBottomSheet() async {
    if (!widget.enabled) return;

    final remaining = _effectiveMax - _slots.length;
    if (widget.isMultiple && remaining <= 0) {
      AppNotification.showWarning(
        context,
        t('imagePickerMaxReached', {'max': '$_effectiveMax'}),
      );
      return;
    }

    final source = await AppImagePicker.chooseSource(context);
    if (source == null || !mounted) return;
    await _pickAndUpload(source);
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    final List<File> selectedFiles = [];

    if (widget.isMultiple && source == ImageSource.gallery) {
      final remaining = _effectiveMax - _slots.length;
      if (remaining <= 0) return;

      final picked = await _picker.pickMultiImage(
        limit: remaining > 1 ? remaining : null,
        imageQuality: 85,
      );
      if (picked.isEmpty) return;

      for (final xFile in picked.take(remaining)) {
        selectedFiles.add(File(xFile.path));
      }
    } else {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (picked == null) return;
      selectedFiles.add(File(picked.path));
    }

    if (!mounted || selectedFiles.isEmpty) return;

    final newSlots = selectedFiles
        .map(
          (file) => _ImageSlot(
            keyId: _nextKey(),
            localFile: file,
            status: _SlotStatus.uploading,
          ),
        )
        .toList();

    setState(() {
      if (!widget.isMultiple) {
        _slots.clear();
      }
      _slots.addAll(newSlots);
    });
    _emitChanges();

    await _uploadSlots(newSlots);
  }

  Future<void> _uploadSlots(List<_ImageSlot> targetSlots) async {
    final files = targetSlots
        .map((slot) => slot.localFile)
        .whereType<File>()
        .toList();
    if (files.isEmpty) return;

    try {
      final uploaded = await _performUpload(files);
      if (!mounted) return;

      setState(() {
        for (int i = 0; i < targetSlots.length; i++) {
          final slot = targetSlots[i];
          if (!_slots.contains(slot)) continue;

          if (i < uploaded.length) {
            slot.path = uploaded[i].path;
            slot.url = uploaded[i].url;
            slot.status = _SlotStatus.done;
            slot.errorMessage = null;
          } else {
            slot.status = _SlotStatus.error;
            slot.errorMessage = t('imagePickerUploadFailed');
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      final message = e is ApiException ? e.message : t('imagePickerUploadFailed');

      setState(() {
        for (final slot in targetSlots) {
          if (!_slots.contains(slot)) continue;
          slot.status = _SlotStatus.error;
          slot.errorMessage = message;
        }
      });

      AppNotification.showError(context, message);
    } finally {
      if (mounted) {
        _emitChanges();
      }
    }
  }

  Future<void> _retrySlot(_ImageSlot slot) async {
    if (!widget.enabled || slot.localFile == null || slot.isUploading) return;

    setState(() {
      slot.status = _SlotStatus.uploading;
      slot.errorMessage = null;
    });
    _emitChanges();

    await _uploadSlots([slot]);
  }

  void _removeSlot(_ImageSlot slot) {
    if (!widget.enabled) return;

    setState(() {
      _slots.remove(slot);
    });
    _emitChanges();
  }

  void _setCover(_ImageSlot slot) {
    setState(() {
      _slots
        ..remove(slot)
        ..insert(0, slot);
    });
    _emitChanges();
  }

  Widget _buildImageContent(_ImageSlot slot) {
    if (slot.localFile != null) {
      return Image.file(
        slot.localFile!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _buildBrokenPlaceholder(),
      );
    }

    if (slot.url != null && slot.url!.isNotEmpty) {
      return Image.network(
        slot.url!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: DefaultColors.primary,
              ),
            ),
          );
        },
        errorBuilder: (_, _, _) => _buildBrokenPlaceholder(),
      );
    }

    return _buildBrokenPlaceholder();
  }

  Widget _buildBrokenPlaceholder() {
    return Container(
      color: DefaultColors.background,
      alignment: Alignment.center,
      child: const Icon(
        Icons.broken_image_outlined,
        color: DefaultColors.textHint,
        size: 28,
      ),
    );
  }

  Widget _buildSlotOverlay(_ImageSlot slot) {
    if (slot.isUploading) {
      return Container(
        color: Colors.black.withValues(alpha: 0.45),
        alignment: Alignment.center,
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: DefaultColors.white,
          ),
        ),
      );
    }

    if (slot.isError) {
      return InkWell(
        onTap: () => _retrySlot(slot),
        child: Container(
          color: DefaultColors.danger.withValues(alpha: 0.65),
          padding: const EdgeInsets.all(6),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.refresh_rounded,
                color: DefaultColors.white,
                size: 24,
              ),
              const SizedBox(height: 2),
              Text(
                t('imagePickerRetry'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: DefaultColors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildRemoveButton(_ImageSlot slot) {
    if (!widget.enabled) return const SizedBox.shrink();

    return Positioned(
      top: 6,
      right: 6,
      child: GestureDetector(
        onTap: () => _removeSlot(slot),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.65),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.close,
            size: 15,
            color: DefaultColors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildCoverControl(_ImageSlot slot) {
    if (slot == _slots.firstWhere((s) => s.isDone)) {
      return Positioned(
        left: 6,
        bottom: 6,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: DefaultColors.secondary,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            t('imagePickerCover'),
            style: const TextStyle(
              color: DefaultColors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    if (!widget.enabled) return const SizedBox.shrink();

    return Positioned(
      left: 6,
      bottom: 6,
      child: Tooltip(
        message: t('imagePickerSetCover'),
        child: GestureDetector(
          onTap: () => _setCover(slot),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.star_border_rounded,
              size: 18,
              color: DefaultColors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSinglePicker() {
    if (_slots.isEmpty) {
      return InkWell(
        onTap: widget.enabled ? _showSourceBottomSheet : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          height: 148,
          decoration: BoxDecoration(
            color: DefaultColors.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DefaultColors.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DefaultColors.primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 28,
                  color: DefaultColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t('imagePickerAdd'),
                style: const TextStyle(
                  fontSize: FontSizes.standard,
                  fontWeight: FontWeight.w600,
                  color: DefaultColors.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final slot = _slots.first;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        height: 168,
        decoration: BoxDecoration(
          border: Border.all(color: DefaultColors.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: () => AppImagePicker.showImagePreview(
                context,
                localFile: slot.localFile,
                imageUrl: slot.url,
              ),
              child: _buildImageContent(slot),
            ),
            _buildSlotOverlay(slot),
            _buildRemoveButton(slot),
            if (widget.enabled && !slot.isUploading)
              Positioned(
                bottom: 8,
                right: 8,
                child: GestureDetector(
                  onTap: _showSourceBottomSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.camera_alt_outlined,
                          size: 14,
                          color: DefaultColors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          t('imagePickerAdd'),
                          style: const TextStyle(
                            color: DefaultColors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiplePicker() {
    const double tileSize = 96;

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final slot in _slots)
          SizedBox(
            key: ValueKey(slot.keyId),
            width: tileSize,
            height: tileSize,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  color: DefaultColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: DefaultColors.border),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      onTap: () => AppImagePicker.showImagePreview(
                        context,
                        localFile: slot.localFile,
                        imageUrl: slot.url,
                      ),
                      child: _buildImageContent(slot),
                    ),
                    _buildSlotOverlay(slot),
                    _buildRemoveButton(slot),
                    if (widget.allowSetCover && slot.isDone)
                      _buildCoverControl(slot),
                  ],
                ),
              ),
            ),
          ),
        if (widget.enabled && _slots.length < _effectiveMax)
          InkWell(
            onTap: _showSourceBottomSheet,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: tileSize,
              height: tileSize,
              decoration: BoxDecoration(
                color: DefaultColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: DefaultColors.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 26,
                    color: DefaultColors.primary,
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      t('imagePickerAddMore'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: DefaultColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.labelText != null && widget.labelText!.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.labelText!,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.w600,
                    color: DefaultColors.textPrimary,
                  ),
                ),
              ),
              if (widget.isMultiple)
                Text(
                  t('imagePickerCount', {
                    'count': '${_slots.length}',
                    'max': '$_effectiveMax',
                  }),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        widget.isMultiple ? _buildMultiplePicker() : _buildSinglePicker(),
        if (widget.helperText != null && widget.helperText!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            widget.helperText!,
            style: const TextStyle(
              fontSize: FontSizes.small,
              color: DefaultColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
