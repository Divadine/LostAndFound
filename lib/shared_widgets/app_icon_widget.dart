import 'package:flutter/cupertino.dart';
import 'package:flutter_svg/svg.dart';

class AppIconWidget extends StatelessWidget {
  final String assetPath;
  final double? size;
  final double? height;
  final double? width;
  final Color? color;
  final BoxFit fit;

  const AppIconWidget({
    super.key,
    required this.assetPath,
    this.size,
    this.height,
    this.color,
    this.fit = BoxFit.contain, this.width,
  });

  bool get _isSvg => assetPath.toLowerCase().endsWith('.svg');

  @override
  Widget build(BuildContext context) {
    if (_isSvg) {
      return SvgPicture.asset(
        assetPath,
        width: width ?? size,
        height: height ?? size,
        fit: fit,
        colorFilter: color != null
            ? ColorFilter.mode(color!, BlendMode.srcIn)
            : null,
      );
    }

    return Image.asset(
      assetPath,
      width: width ?? size,
      height: height ?? size,
      fit: fit,
      color: color,
    );
  }
}
