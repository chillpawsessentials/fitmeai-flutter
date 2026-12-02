import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../config/app_config.dart';

class ImageValidationResult {
  const ImageValidationResult({
    required this.isValid,
    this.errorMessage,
    this.warningMessage,
    this.mimeType,
    this.fileSizeBytes,
    this.width,
    this.height,
  });

  final bool isValid;
  final String? errorMessage;
  final String? warningMessage;
  final String? mimeType;
  final int? fileSizeBytes;
  final int? width;
  final int? height;
}

/// Validates customer body photographs for file type, size, decode integrity,
/// resolution, and full-body portrait aspect ratio before private upload.
class ImageValidator {
  ImageValidator._();

  static ImageValidationResult validateBytes(
    Uint8List bytes, {
    required String fileName,
  }) {
    if (bytes.isEmpty) {
      return const ImageValidationResult(
        isValid: false,
        errorMessage: 'Selected file is empty.',
      );
    }

    if (bytes.length > AppConfig.maxPhotoBytes) {
      return const ImageValidationResult(
        isValid: false,
        errorMessage: 'Photo exceeds the 10 MB limit. Please choose a smaller image.',
      );
    }

    final mime = _detectMimeType(bytes, fileName);
    if (mime == null) {
      return const ImageValidationResult(
        isValid: false,
        errorMessage: 'Unsupported file type. Please upload a JPEG, PNG, or WebP photo.',
      );
    }

    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return const ImageValidationResult(
        isValid: false,
        errorMessage: 'The image file appears corrupted or unreadable.',
      );
    }

    final width = decoded.width;
    final height = decoded.height;

    if (width < AppConfig.minPhotoWidthPx || height < AppConfig.minPhotoHeightPx) {
      return ImageValidationResult(
        isValid: false,
        errorMessage:
            'Resolution is too low (${width}x$height px). Use a clear full-body photo at least '
            '${AppConfig.minPhotoWidthPx}x${AppConfig.minPhotoHeightPx} px.',
        mimeType: mime,
        fileSizeBytes: bytes.length,
        width: width,
        height: height,
      );
    }

    String? warning;
    if (width > height) {
      warning =
          'This photo is landscape (${width}x$height). Portrait orientation usually captures head-to-toe posture more clearly.';
    }

    return ImageValidationResult(
      isValid: true,
      warningMessage: warning,
      mimeType: mime,
      fileSizeBytes: bytes.length,
      width: width,
      height: height,
    );
  }

  static String? _detectMimeType(Uint8List bytes, String fileName) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }

    final lower = fileName.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return null;
  }
}
