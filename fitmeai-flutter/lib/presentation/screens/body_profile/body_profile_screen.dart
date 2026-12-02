import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/body_photo.dart';
import '../../../data/services/body_analysis_service.dart';
import '../../state/app_state_scope.dart';
import '../../widgets/pose_reference_painter.dart';

class BodyProfileScreen extends StatefulWidget {
  const BodyProfileScreen({super.key});

  @override
  State<BodyProfileScreen> createState() => _BodyProfileScreenState();
}

class _BodyProfileScreenState extends State<BodyProfileScreen> {
  final _picker = ImagePicker();
  final _basicsFormKey = GlobalKey<FormState>();
  final _measFormKey = GlobalKey<FormState>();

  final _feetCtrl = TextEditingController();
  final _inchesCtrl = TextEditingController();
  final _heightCmCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  final _bustCtrl = TextEditingController();
  final _waistCtrl = TextEditingController();
  final _hipsCtrl = TextEditingController();
  final _shoulderCtrl = TextEditingController();
  final _inseamCtrl = TextEditingController();

  bool _hydrated = false;
  bool _lastUseUs = true;
  String? _photoError;
  String? _aiNotice;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = AppStateScope.of(context);
    if (!_hydrated || _lastUseUs != appState.useUsUnits) {
      _hydrateControllers();
      _hydrated = true;
      _lastUseUs = appState.useUsUnits;
    }
  }

  void _hydrateControllers() {
    final appState = AppStateScope.read(context);
    final useUs = appState.useUsUnits;
    final profile = appState.profile;
    final m = appState.activeMeasurement;

    if (profile?.heightCm != null) {
      final hCm = profile!.heightCm!;
      _heightCmCtrl.text = hCm.toStringAsFixed(1);
      final fi = UnitConverter.cmToFeetAndInches(hCm);
      _feetCtrl.text = fi.feet.toString();
      _inchesCtrl.text = fi.inches.toStringAsFixed(1);
    }

    if (profile?.weightKg != null) {
      final w = profile!.weightKg!;
      _weightCtrl.text = useUs
          ? UnitConverter.kgToLbs(w).toStringAsFixed(1)
          : w.toStringAsFixed(1);
    }

    String fmtLen(double? cm) {
      if (cm == null) return '';
      return useUs
          ? UnitConverter.cmToInches(cm).toStringAsFixed(1)
          : cm.toStringAsFixed(1);
    }

    _bustCtrl.text = fmtLen(m?.bustCm);
    _waistCtrl.text = fmtLen(m?.waistCm);
    _hipsCtrl.text = fmtLen(m?.hipsCm);
    _shoulderCtrl.text = fmtLen(m?.shoulderWidthCm);
    _inseamCtrl.text = fmtLen(m?.inseamCm);
  }

  @override
  void dispose() {
    _feetCtrl.dispose();
    _inchesCtrl.dispose();
    _heightCmCtrl.dispose();
    _weightCtrl.dispose();
    _bustCtrl.dispose();
    _waistCtrl.dispose();
    _hipsCtrl.dispose();
    _shoulderCtrl.dispose();
    _inseamCtrl.dispose();
    super.dispose();
  }

  Future<bool> _ensurePhotoConsent() async {
    final appState = AppStateScope.read(context);
    if (appState.profile?.photoConsentGranted == true) return true;

    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Body Photo Privacy & Consent'),
        content: const Text(
          'FitMeAI stores your front and side body photographs in private, encrypted storage accessible only to you and authorized measurement services.\n\n'
          'Do you explicitly consent to FitMeAI storing and processing your body photos for clothing size estimation? You can delete your photos at any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Decline'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('I Consent'),
          ),
        ],
      ),
    );

    if (agreed != true) return false;
    await appState.grantPhotoConsent();
    return true;
  }

  Future<void> _pickAndUploadPhoto(
    BodyPhotoType type,
    ImageSource source,
  ) async {
    setState(() => _photoError = null);
    try {
      final hasConsent = await _ensurePhotoConsent();
      if (!hasConsent) return;

      final xfile = await _picker.pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 90,
      );
      if (xfile == null) return;

      final bytes = await xfile.readAsBytes();
      if (!mounted) return;
      final saved = await AppStateScope.read(context).uploadBodyPhoto(
        type: type,
        bytes: bytes,
        fileName: xfile.name,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved.qualityNotes ??
                '${type == BodyPhotoType.front ? 'Front' : 'Side'} photo uploaded privately.',
          ),
          backgroundColor: AppTheme.statusSuccess,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _photoError = e.toString().replaceFirst('Invalid argument(s): ', ''));
      }
    }
  }

  Future<void> _deletePhoto(BodyPhoto photo) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Photograph?'),
        content: const Text(
          'This removes the photograph permanently from your private FitMeAI storage.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.statusError),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await AppStateScope.read(context).deleteBodyPhoto(photo);
  }

  Future<void> _saveBasics() async {
    if (!_basicsFormKey.currentState!.validate()) return;
    final appState = AppStateScope.read(context);
    final useUs = appState.useUsUnits;

    double? heightCm;
    if (useUs) {
      final ft = int.tryParse(_feetCtrl.text.trim()) ?? 0;
      final inch = double.tryParse(_inchesCtrl.text.trim()) ?? 0;
      heightCm = UnitConverter.feetAndInchesToCm(ft, inch);
    } else {
      heightCm = double.tryParse(_heightCmCtrl.text.trim());
    }

    final hErr = Validators.validateHeightCm(heightCm);
    if (hErr != null) {
      _showSnack(hErr, isError: true);
      return;
    }

    double? weightKg;
    final rawWeight = _weightCtrl.text.trim();
    if (rawWeight.isNotEmpty) {
      final wParsed = double.tryParse(rawWeight);
      if (wParsed == null) {
        _showSnack('Enter a valid numeric weight.', isError: true);
        return;
      }
      weightKg = useUs ? UnitConverter.lbsToKg(wParsed) : wParsed;
      final wErr = Validators.validateOptionalWeightKg(weightKg);
      if (wErr != null) {
        _showSnack(wErr, isError: true);
        return;
      }
    }

    try {
      await appState.saveProfileBasics(
        heightCm: heightCm!,
        weightKg: weightKg,
        clearWeight: rawWeight.isEmpty,
      );
      if (mounted) {
        _showSnack('Height & weight saved to your private profile.');
      }
    } catch (e) {
      if (mounted) _showSnack('Failed to save profile: $e', isError: true);
    }
  }

  Future<void> _runAiBodyAnalysis() async {
    final appState = AppStateScope.read(context);
    setState(() => _aiNotice = null);

    if (appState.profile?.heightCm == null) {
      _showSnack('Please save your height first.', isError: true);
      return;
    }
    if (appState.frontPhoto == null || appState.sidePhoto == null) {
      _showSnack('Upload both Front and Side photos before running AI analysis.', isError: true);
      return;
    }

    try {
      final res = await appState.analyzeBodyPhotos();
      if (!mounted) return;
      setState(() => _aiNotice = res.message);
      if (res.status == BodyAnalysisStatus.analyzed) {
        _hydrateControllers();
        _showSnack('Body measurement estimates loaded — review and confirm below.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _aiNotice =
              'Body measurement service is unavailable ($e). Enter your verified measurements manually below.';
        });
      }
    }
  }

  Future<void> _saveMeasurements() async {
    if (!_measFormKey.currentState!.validate()) return;
    final appState = AppStateScope.read(context);
    final useUs = appState.useUsUnits;

    double? parseLen(TextEditingController ctrl) {
      final raw = ctrl.text.trim();
      if (raw.isEmpty) return null;
      final val = double.tryParse(raw);
      if (val == null) return null;
      return useUs ? UnitConverter.inchesToCm(val) : val;
    }

    final bust = parseLen(_bustCtrl);
    final waist = parseLen(_waistCtrl);
    final hips = parseLen(_hipsCtrl);
    final shoulder = parseLen(_shoulderCtrl);
    final inseam = parseLen(_inseamCtrl);

    if (bust == null && waist == null && hips == null) {
      _showSnack('Enter at least Bust, Waist, or Hips measurement.', isError: true);
      return;
    }

    try {
      await appState.saveVerifiedMeasurements(
        bustCm: bust,
        waistCm: waist,
        hipsCm: hips,
        shoulderWidthCm: shoulder,
        inseamCm: inseam,
      );
      if (mounted) {
        _showSnack('Verified body measurements saved!');
      }
    } catch (e) {
      if (mounted) _showSnack('Failed to save measurements: $e', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.statusError : AppTheme.statusSuccess,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final useUs = appState.useUsUnits;
    final unitSuffix = useUs ? 'in' : 'cm';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Body Profile'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'us', label: Text('US')),
                ButtonSegment(value: 'metric', label: Text('Metric')),
              ],
              selected: {useUs ? 'us' : 'metric'},
              onSelectionChanged: (sel) => appState.setPreferredUnits(sel.first),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // 1. Height (Mandatory) & Weight (Optional)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Form(
                key: _basicsFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '1. Height & Optional Weight',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Height is mandatory for scale calibration. Weight is optional.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    if (useUs)
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _feetCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Height (ft) *',
                                hintText: '5',
                              ),
                              validator: (v) {
                                final n = int.tryParse((v ?? '').trim());
                                if (n == null || n < 3 || n > 7) return '3–7 ft';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _inchesCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Height (in) *',
                                hintText: '5.5',
                              ),
                              validator: (v) {
                                final n = double.tryParse((v ?? '').trim());
                                if (n == null || n < 0 || n >= 12) return '0–11.9 in';
                                return null;
                              },
                            ),
                          ),
                        ],
                      )
                    else
                      TextFormField(
                        controller: _heightCmCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Height (cm) *',
                          hintText: '166.0',
                        ),
                        validator: (v) =>
                            Validators.validateHeightCm(double.tryParse((v ?? '').trim())),
                      ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _weightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Weight (${useUs ? 'lbs' : 'kg'}) — Optional',
                        hintText: useUs ? 'e.g., 138' : 'e.g., 62.5',
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: appState.isBusy ? null : _saveBasics,
                      child: const Text('Save Height & Weight'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. Explicit Consent + Front & Side Photo Sections
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '2. Private Full-Body Photographs',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Stored in private storage accessible only to you. Explicit consent is required before uploading or processing.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.bgIvory,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          appState.profile?.photoConsentGranted == true
                              ? Icons.verified_user
                              : Icons.privacy_tip_outlined,
                          color: appState.profile?.photoConsentGranted == true
                              ? AppTheme.statusSuccess
                              : AppTheme.accentRose,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            appState.profile?.photoConsentGranted == true
                                ? 'Consent granted for private photo processing.'
                                : 'Consent not yet granted. You will be asked before uploading.',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        if (appState.profile?.photoConsentGranted != true)
                          TextButton(
                            onPressed: _ensurePhotoConsent,
                            child: const Text('Review'),
                          ),
                      ],
                    ),
                  ),
                  if (_photoError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.statusError.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _photoError!,
                        style: const TextStyle(
                          color: AppTheme.statusError,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _PhotoUploadCard(
                    title: 'Front-Facing Full-Body Photo',
                    instructions:
                        'Stand straight facing the camera in fitted clothing, feet shoulder-width apart, arms slightly away from your sides, head-to-toe visible.',
                    photoType: BodyPhotoType.front,
                    photo: appState.frontPhoto,
                    busy: appState.isBusy,
                    onPick: (src) => _pickAndUploadPhoto(BodyPhotoType.front, src),
                    onDelete: appState.frontPhoto == null
                        ? null
                        : () => _deletePhoto(appState.frontPhoto!),
                  ),
                  const SizedBox(height: 14),
                  _PhotoUploadCard(
                    title: 'Side-Facing Full-Body Photo',
                    instructions:
                        'Turn 90° to the side in good lighting, stand naturally upright, arms relaxed at your sides, full body visible from head to toe.',
                    photoType: BodyPhotoType.side,
                    photo: appState.sidePhoto,
                    busy: appState.isBusy,
                    onPick: (src) => _pickAndUploadPhoto(BodyPhotoType.side, src),
                    onDelete: appState.sidePhoto == null
                        ? null
                        : () => _deletePhoto(appState.sidePhoto!),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: appState.isBusy ? null : _runAiBodyAnalysis,
                    icon: const Icon(Icons.biotech_outlined),
                    label: const Text('Analyze Photos with Body Measurement Engine'),
                  ),
                  if (_aiNotice != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.statusInfo.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.statusInfo.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        _aiNotice!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. Verified Body Measurements (Manual Entry / Confirmation)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Form(
                key: _measFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '3. Confirmed Body Measurements ($unitSuffix)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Enter or verify your exact body measurements. FitMeAI uses these directly when scoring product size charts.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _MeasurementField(
                            controller: _bustCtrl,
                            label: 'Bust ($unitSuffix)',
                            hint: useUs ? '35.5' : '90.0',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _MeasurementField(
                            controller: _waistCtrl,
                            label: 'Waist ($unitSuffix)',
                            hint: useUs ? '28.0' : '71.0',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _MeasurementField(
                            controller: _hipsCtrl,
                            label: 'Hips ($unitSuffix)',
                            hint: useUs ? '38.5' : '98.0',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _MeasurementField(
                            controller: _shoulderCtrl,
                            label: 'Shoulders ($unitSuffix)',
                            hint: useUs ? '15.5' : '39.5',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _MeasurementField(
                      controller: _inseamCtrl,
                      label: 'Inseam ($unitSuffix) — Optional',
                      hint: useUs ? '29.5' : '75.0',
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: appState.isBusy ? null : _saveMeasurements,
                      child: const Text('Confirm & Save Measurements'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoUploadCard extends StatelessWidget {
  const _PhotoUploadCard({
    required this.title,
    required this.instructions,
    required this.photoType,
    required this.photo,
    required this.busy,
    required this.onPick,
    this.onDelete,
  });

  final String title;
  final String instructions;
  final BodyPhotoType photoType;
  final BodyPhoto? photo;
  final bool busy;
  final void Function(ImageSource source) onPick;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.bgIvory,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
              ),
              if (photo != null)
                const Icon(Icons.check_circle, color: AppTheme.statusSuccess, size: 18),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (photo?.signedPreviewUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    photo!.signedPreviewUrl!,
                    height: 140,
                    width: 100,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        PoseReferenceIllustration(photoType: photoType, height: 140),
                  ),
                )
              else
                PoseReferenceIllustration(photoType: photoType, height: 140),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      instructions,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.camera_alt_outlined, size: 16),
                          label: Text(photo == null ? 'Camera' : 'Retake'),
                          onPressed: busy ? null : () => onPick(ImageSource.camera),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.photo_library_outlined, size: 16),
                          label: Text(photo == null ? 'Gallery' : 'Replace'),
                          onPressed: busy ? null : () => onPick(ImageSource.gallery),
                        ),
                        if (onDelete != null)
                          ActionChip(
                            avatar: const Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: AppTheme.statusError,
                            ),
                            label: const Text(
                              'Delete',
                              style: TextStyle(color: AppTheme.statusError),
                            ),
                            onPressed: busy ? null : onDelete,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MeasurementField extends StatelessWidget {
  const _MeasurementField({
    required this.controller,
    required this.label,
    required this.hint,
  });

  final TextEditingController controller;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, hintText: hint),
      validator: (v) {
        final raw = (v ?? '').trim();
        if (raw.isEmpty) return null;
        final n = double.tryParse(raw);
        if (n == null || n <= 0) return 'Invalid';
        return null;
      },
    );
  }
}
