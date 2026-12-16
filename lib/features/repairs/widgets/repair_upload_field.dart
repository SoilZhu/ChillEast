import '../../../core/platform/local_file_image.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'authenticated_bxpt_image.dart';

/// 报修表单已附加的本地/远端图片
class RepairAttachedImage {
  final RepairAttachment attachment;
  final String? localFilePath;

  const RepairAttachedImage({
    required this.attachment,
    this.localFilePath,
  });
}

/// 报修表单图片上传与预览字段组件
class RepairUploadField extends StatelessWidget {
  final RepairField field;
  final List<RepairAttachedImage> images;
  final bool isUploading;
  final bool isRequired;
  final VoidCallback onAddTap;
  final void Function(RepairAttachedImage image) onDeleteTap;

  const RepairUploadField({
    super.key,
    required this.field,
    required this.images,
    required this.isUploading,
    required this.isRequired,
    required this.onAddTap,
    required this.onDeleteTap,
  });

  void _previewImage(
    BuildContext context,
    RepairAttachment attachment, [
    String? localPath,
  ]) {
    final TransformationController transformationController = TransformationController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              transformationController: transformationController,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: localPath != null
                    ? buildLocalFileImage(
                        localPath,
                        fit: BoxFit.contain,
                      )
                    : AuthenticatedBxptImage(
                        url: attachment.downloadUrl,
                        fit: BoxFit.contain,
                        loadingWidget: const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                        errorWidget: const Center(
                          child: Icon(Icons.broken_image_rounded,
                              size: 48, color: Colors.white70),
                        ),
                      ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () {
                  transformationController.value = Matrix4.identity();
                  Navigator.pop(ctx);
                },
              ),
            ),
          ],
        ),
      ),
    ).then((_) {
      transformationController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white24 : const Color(0xFFDADCE0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Text(
                  '${field.label}${isRequired ? ' *' : ''}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: .85),
                  ),
                ),
                if (images.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    '(${images.length})',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.textTheme.bodySmall?.color
                          ?.withValues(alpha: .7),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ...images.map((item) => Stack(
                    clipBehavior: Clip.none,
                    children: [
                      GestureDetector(
                        onTap: () => _previewImage(
                          context,
                          item.attachment,
                          item.localFilePath,
                        ),
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: borderColor,
                              width: 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: item.localFilePath != null
                              ? buildLocalFileImage(
                                  item.localFilePath!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Center(
                                    child: Icon(Icons.broken_image_rounded,
                                        size: 26),
                                  ),
                                )
                              : AuthenticatedBxptImage(
                                  url: item.attachment.thumbnailUrl ??
                                      item.attachment.downloadUrl,
                                  fit: BoxFit.cover,
                                  loadingWidget: const Center(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  ),
                                  errorWidget: const Center(
                                    child: Icon(Icons.image_outlined, size: 26),
                                  ),
                                ),
                        ),
                      ),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: GestureDetector(
                          onTap: () => onDeleteTap(item),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Colors.redAccent,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )),
              if (isUploading)
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: borderColor,
                      width: 1,
                    ),
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF09C489),
                      ),
                    ),
                  ),
                ),
              InkWell(
                onTap: isUploading ? null : onAddTap,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: borderColor,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 22,
                        color: theme.hintColor,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.repairsUploadImage,
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
