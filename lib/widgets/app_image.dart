import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AppImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? errorWidget;
  final Widget? placeholder;

  const AppImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.errorWidget,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = url.trim();
    if (trimmedUrl.isEmpty) {
      return errorWidget ?? _defaultError();
    }

    if (trimmedUrl.startsWith('data:image')) {
      try {
        final commaIdx = trimmedUrl.indexOf(',');
        final base64Str = commaIdx != -1 ? trimmedUrl.substring(commaIdx + 1) : trimmedUrl;
        final bytes = base64Decode(base64Str);
        if (bytes.isEmpty) {
          return errorWidget ?? _defaultError();
        }
        return Image.memory(
          bytes,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, _, _) => errorWidget ?? _defaultError(),
        );
      } on FormatException {
        return errorWidget ?? _defaultError();
      } catch (_) {
        return errorWidget ?? _defaultError();
      }
    }

    return Image.network(
      trimmedUrl,
      fit: fit,
      width: width,
      height: height,
      loadingBuilder: placeholder != null
          ? (ctx, child, progress) {
              if (progress == null) return child;
              return placeholder!;
            }
          : null,
      errorBuilder: (_, _, _) => errorWidget ?? _defaultError(),
    );
  }

  Widget _defaultError() {
    return Container(
      width: width,
      height: height,
      color: AppColors.surfaceVariant,
      child: const Center(
        child: Icon(Icons.broken_image_rounded, color: AppColors.inactiveGrey, size: 28),
      ),
    );
  }
}
