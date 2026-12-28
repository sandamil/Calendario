import 'dart:math';

import 'package:calendario2/config/util/retry_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/my_colors.dart';
import 'app_loading_indicator.dart';

class AppImage extends StatefulWidget {
  const AppImage({
    super.key,
    required this.image,
    this.fit = BoxFit.scaleDown,
    this.alignment = Alignment.center,
    this.duration,
    this.syncDuration,
    this.distractor = false,
    this.progress = false,
    this.color,
    this.scale,
  });

  final ImageProvider? image;
  final BoxFit fit;
  final Alignment alignment;
  final Duration? duration;
  final Duration? syncDuration;
  final bool distractor;
  final bool progress;
  final Color? color;
  final double? scale;

  @override
  State<AppImage> createState() => _AppImageState();
}

class _AppImageState extends State<AppImage> {
  ImageProvider? _displayImage;
  ImageProvider? _sourceImage;

  @override
  void didChangeDependencies() {
    _updateImage();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(AppImage oldWidget) {
    _updateImage();
    super.didUpdateWidget(oldWidget);
  }

  void _updateImage() {
    if (widget.image == _sourceImage) return;
    _sourceImage = widget.image;
    _displayImage = _capImageSize(_addRetry(_sourceImage));
  }

  @override
  Widget build(BuildContext context) {
    final image = _displayImage;
    if (image == null) return const SizedBox.shrink();
    return Image(
      key: ObjectKey(image),
      image: image,
      fit: widget.fit,
      alignment: widget.alignment,
      frameBuilder: (_, child, frame, sync) {
        if (frame == null) return const SizedBox.shrink();
        final duration = sync
            ? (widget.syncDuration ?? Duration.zero)
            : (widget.duration ?? const Duration(milliseconds: 300));
        if (duration == Duration.zero) return child;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: duration,
          child: child,
          builder: (_, opacity, child) =>
              Opacity(opacity: opacity, child: child),
        );
      },
      loadingBuilder: (_, child, event) {
        if (event == null || (!widget.distractor && !widget.progress)) {
          return child;
        }
        final total = event.expectedTotalBytes;
        final value = widget.progress && total != null && total > 0
            ? (event.cumulativeBytesLoaded / total).clamp(0.0, 1.0)
            : null;
        return Center(
          child: AppLoadingIndicator(value: value, color: widget.color),
        );
      },
      errorBuilder: (_, error, stack) => Container(
        padding: EdgeInsets.all(8.h),
        alignment: Alignment.center,
        child: LayoutBuilder(
          builder: (_, constraints) {
            double size = min(
              constraints.biggest.width,
              constraints.biggest.height,
            );
            if (size < 16) return const SizedBox();
            return Icon(
              Icons.image_not_supported_outlined,
              color: white.withValues(alpha: 0.1),
              size: min(size, 32.h),
            );
          },
        ),
      ),
    );
  }

  ImageProvider? _addRetry(ImageProvider? image) {
    return image == null ? image : RetryImage(image);
  }

  ImageProvider? _capImageSize(ImageProvider? image) {
    if (image == null || widget.scale == null) return image;
    final MediaQueryData mq = MediaQuery.of(context);
    final Size screenSize = mq.size * mq.devicePixelRatio * widget.scale!;
    return ResizeImage(image, width: screenSize.width.round());
  }
}
