import '../models/body_measurement.dart';
import 'supabase_gateway.dart';

enum BodyAnalysisStatus {
  analyzed,
  providerNotConfigured,
  error,
}

class BodyAnalysisResponse {
  const BodyAnalysisResponse({
    required this.status,
    required this.message,
    this.measurement,
    this.requiresManualEntry = false,
  });

  final BodyAnalysisStatus status;
  final String message;
  final BodyMeasurement? measurement;
  final bool requiresManualEntry;
}

/// Client interface for the backend AI Body Measurement Engine.
/// Calls the Supabase Edge Function `analyze-body-measurements`.
/// Never fabricates measurements when no computer-vision model is configured.
class BodyAnalysisService {
  Future<BodyAnalysisResponse> requestPhotoAnalysis() async {
    final res = await SupabaseGateway.client.functions.invoke(
      'analyze-body-measurements',
      body: const {},
    );

    final data = res.data is Map<String, dynamic>
        ? res.data as Map<String, dynamic>
        : <String, dynamic>{};

    final statusStr = data['status'] as String?;

    if (statusStr == 'analyzed' && data['measurement'] is Map<String, dynamic>) {
      return BodyAnalysisResponse(
        status: BodyAnalysisStatus.analyzed,
        message: 'Body measurement estimates ready for your verification.',
        measurement: BodyMeasurement.fromJson(
          data['measurement'] as Map<String, dynamic>,
        ),
        requiresManualEntry: false,
      );
    }

    if (statusStr == 'provider_not_configured') {
      return BodyAnalysisResponse(
        status: BodyAnalysisStatus.providerNotConfigured,
        message: (data['message'] as String?) ??
            'Automated body measurement model is not yet configured. Please enter your verified measurements manually.',
        requiresManualEntry: true,
      );
    }

    return BodyAnalysisResponse(
      status: BodyAnalysisStatus.error,
      message: (data['error'] as String?) ??
          (data['message'] as String?) ??
          'Unable to analyze body photos right now. You can enter measurements manually.',
      requiresManualEntry: true,
    );
  }
}
