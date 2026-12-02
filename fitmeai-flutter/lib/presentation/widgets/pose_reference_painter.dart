import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/body_photo.dart';

/// Clean vector reference figure showing ideal Front-Facing vs Side-Facing
/// full-body photography posture for accurate fit evaluation.
class PoseReferenceIllustration extends StatelessWidget {
  const PoseReferenceIllustration({
    super.key,
    required this.photoType,
    this.height = 140,
  });

  final BodyPhotoType photoType;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: height * 0.72,
      decoration: BoxDecoration(
        color: AppTheme.surfaceBlush.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSoft),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(height * 0.65, height * 0.85),
            painter: _PosePainter(isFront: photoType == BodyPhotoType.front),
          ),
          Positioned(
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                photoType == BodyPhotoType.front ? 'Front Guide' : 'Side Guide',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryPlum,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PosePainter extends CustomPainter {
  const _PosePainter({required this.isFront});

  final bool isFront;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final guidePaint = Paint()
      ..color = AppTheme.accentGold.withValues(alpha: 0.4)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    // Frame corner guides
    canvas.drawLine(Offset(w * 0.12, h * 0.06), Offset(w * 0.88, h * 0.06), guidePaint);
    canvas.drawLine(Offset(w * 0.12, h * 0.92), Offset(w * 0.88, h * 0.92), guidePaint);

    final bodyPaint = Paint()
      ..color = AppTheme.primaryPlum.withValues(alpha: 0.82)
      ..style = PaintingStyle.fill;

    final cx = w * 0.5;
    // Head
    canvas.drawCircle(Offset(cx, h * 0.16), h * 0.065, bodyPaint);

    final path = Path();
    if (isFront) {
      // Front silhouette with arms slightly away from torso
      path.moveTo(cx - w * 0.17, h * 0.27);
      path.lineTo(cx + w * 0.17, h * 0.27);
      // Right arm out
      path.lineTo(cx + w * 0.28, h * 0.52);
      path.lineTo(cx + w * 0.22, h * 0.53);
      path.lineTo(cx + w * 0.14, h * 0.35);
      // Waist & hips
      path.lineTo(cx + w * 0.11, h * 0.44);
      path.lineTo(cx + w * 0.15, h * 0.56);
      // Right leg
      path.lineTo(cx + w * 0.11, h * 0.88);
      path.lineTo(cx + w * 0.04, h * 0.88);
      path.lineTo(cx + w * 0.01, h * 0.60);
      // Left leg
      path.lineTo(cx - w * 0.01, h * 0.60);
      path.lineTo(cx - w * 0.04, h * 0.88);
      path.lineTo(cx - w * 0.11, h * 0.88);
      // Left hip & waist
      path.lineTo(cx - w * 0.15, h * 0.56);
      path.lineTo(cx - w * 0.11, h * 0.44);
      path.lineTo(cx - w * 0.14, h * 0.35);
      // Left arm out
      path.lineTo(cx - w * 0.22, h * 0.53);
      path.lineTo(cx - w * 0.28, h * 0.52);
      path.close();
    } else {
      // Side profile silhouette facing right
      path.moveTo(cx - w * 0.06, h * 0.25);
      path.quadraticBezierTo(cx + w * 0.13, h * 0.32, cx + w * 0.09, h * 0.41);
      path.quadraticBezierTo(cx + w * 0.05, h * 0.47, cx + w * 0.09, h * 0.55);
      path.lineTo(cx + w * 0.07, h * 0.88);
      path.lineTo(cx - w * 0.04, h * 0.88);
      path.lineTo(cx - w * 0.08, h * 0.56);
      path.quadraticBezierTo(cx - w * 0.11, h * 0.46, cx - w * 0.07, h * 0.38);
      path.close();
    }

    canvas.drawPath(path, bodyPaint);
  }

  @override
  bool shouldRepaint(covariant _PosePainter oldDelegate) =>
      oldDelegate.isFront != isFront;
}
