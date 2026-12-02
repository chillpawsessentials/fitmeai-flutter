import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../data/models/analysis_history_item.dart';
import '../../data/models/body_measurement.dart';
import '../../data/models/body_photo.dart';
import '../../data/models/fit_recommendation.dart';
import '../../data/models/product_info.dart';
import '../../data/models/user_profile.dart';
import '../../data/services/account_service.dart';
import '../../data/services/auth_service.dart';
import '../../data/services/body_analysis_service.dart';
import '../../data/services/fit_recommendation_service.dart';
import '../../data/services/photo_storage_service.dart';
import '../../data/services/product_analysis_service.dart';
import '../../data/services/profile_service.dart';
import '../../data/services/supabase_gateway.dart';

class AppState extends ChangeNotifier {
  AppState({
    AuthService? authService,
    ProfileService? profileService,
    PhotoStorageService? photoService,
    BodyAnalysisService? bodyAnalysisService,
    ProductAnalysisService? productService,
    FitRecommendationService? fitService,
    AccountService? accountService,
  })  : _authService = authService ?? AuthService(),
        _profileService = profileService ?? ProfileService(),
        _photoService = photoService ?? PhotoStorageService(),
        _bodyAnalysisService = bodyAnalysisService ?? BodyAnalysisService(),
        _productService = productService ?? ProductAnalysisService(),
        _fitService = fitService ?? FitRecommendationService(),
        _accountService = accountService ?? AccountService();

  final AuthService _authService;
  final ProfileService _profileService;
  final PhotoStorageService _photoService;
  final BodyAnalysisService _bodyAnalysisService;
  final ProductAnalysisService _productService;
  final FitRecommendationService _fitService;
  final AccountService _accountService;

  StreamSubscription<AuthState>? _authSub;

  bool _initialized = false;
  bool _backendConfigured = false;
  bool _busy = false;
  bool _pendingPasswordRecovery = false;
  String? _errorMessage;

  UserProfile? _profile;
  List<BodyPhoto> _photos = [];
  BodyMeasurement? _activeMeasurement;
  List<AnalysisHistoryItem> _history = [];

  bool get isInitialized => _initialized;
  bool get isBackendConfigured => _backendConfigured;
  bool get isBusy => _busy;
  bool get pendingPasswordRecovery => _pendingPasswordRecovery;
  String? get errorMessage => _errorMessage;

  User? get currentUser => _authService.currentUser;
  bool get isAuthenticated => _backendConfigured && currentUser != null;

  UserProfile? get profile => _profile;
  bool get useUsUnits => _profile?.useUsUnits ?? true;
  List<BodyPhoto> get photos => _photos;
  BodyPhoto? get frontPhoto =>
      _photos.where((p) => p.photoType == BodyPhotoType.front).firstOrNull;
  BodyPhoto? get sidePhoto =>
      _photos.where((p) => p.photoType == BodyPhotoType.side).firstOrNull;
  BodyMeasurement? get activeMeasurement => _activeMeasurement;
  List<AnalysisHistoryItem> get history => _history;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      _backendConfigured = await SupabaseGateway.initializeFromEnvOrPrefs();
      if (_backendConfigured) {
        _attachAuthListener();
        if (currentUser != null) {
          await refreshAllUserData();
        }
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  void _attachAuthListener() {
    _authSub?.cancel();
    _authSub = _authService.onAuthStateChange.listen((data) async {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        _pendingPasswordRecovery = true;
        notifyListeners();
      } else if (data.event == AuthChangeEvent.signedIn) {
        await refreshAllUserData();
      } else if (data.event == AuthChangeEvent.signedOut) {
        _clearUserState();
        notifyListeners();
      }
    });
  }

  Future<void> configureBackend({
    required String url,
    required String anonKey,
  }) async {
    _setBusy(true);
    try {
      _backendConfigured = await SupabaseGateway.configureAndInitialize(
        url: url,
        anonKey: anonKey,
      );
      _attachAuthListener();
      if (currentUser != null) {
        await refreshAllUserData();
      }
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    _setBusy(true);
    try {
      await _authService.signIn(email: email, password: password);
      await refreshAllUserData();
      _errorMessage = null;
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) async {
    _setBusy(true);
    try {
      final res = await _authService.signUp(
        email: email,
        password: password,
        fullName: fullName,
      );
      if (res.session != null) {
        await refreshAllUserData();
      }
      _errorMessage = null;
      return res;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    _setBusy(true);
    try {
      await _authService.sendPasswordResetEmail(email);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> updatePassword(String newPassword) async {
    _setBusy(true);
    try {
      await _authService.updatePassword(newPassword);
      _pendingPasswordRecovery = false;
    } finally {
      _setBusy(false);
    }
  }

  void clearPasswordRecoveryFlag() {
    _pendingPasswordRecovery = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    _setBusy(true);
    try {
      await _authService.signOut();
      _clearUserState();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> refreshAllUserData() async {
    final user = currentUser;
    if (user == null || !_backendConfigured) return;

    final results = await Future.wait([
      _profileService.fetchProfile(user.id),
      _photoService.fetchUserPhotos(user.id),
      _profileService.fetchActiveMeasurement(user.id),
      _fitService.fetchHistory(user.id),
    ]);

    _profile = (results[0] as UserProfile?) ??
        UserProfile(
          id: user.id,
          email: user.email,
          fullName: user.userMetadata?['full_name'] as String?,
        );
    _photos = results[1] as List<BodyPhoto>;
    _activeMeasurement = results[2] as BodyMeasurement?;
    _history = results[3] as List<AnalysisHistoryItem>;
    notifyListeners();
  }

  Future<void> saveProfileBasics({
    required double heightCm,
    double? weightKg,
    bool clearWeight = false,
    String? fullName,
    String? preferredUnitSystem,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Not signed in.');
    _setBusy(true);
    try {
      final base = _profile ?? UserProfile(id: user.id, email: user.email);
      final updated = base.copyWith(
        heightCm: heightCm,
        weightKg: weightKg,
        clearWeight: clearWeight,
        fullName: fullName,
        preferredUnitSystem: preferredUnitSystem,
        onboardingCompleted: true,
      );
      _profile = await _profileService.upsertProfile(updated);

      if (_activeMeasurement != null) {
        _activeMeasurement = await _profileService.saveMeasurements(
          BodyMeasurement(
            userId: user.id,
            bustCm: _activeMeasurement!.bustCm,
            waistCm: _activeMeasurement!.waistCm,
            hipsCm: _activeMeasurement!.hipsCm,
            shoulderWidthCm: _activeMeasurement!.shoulderWidthCm,
            inseamCm: _activeMeasurement!.inseamCm,
            heightCm: heightCm,
            weightKg: clearWeight ? null : (weightKg ?? _activeMeasurement!.weightKg),
            measurementSource: _activeMeasurement!.measurementSource,
            modelProvider: _activeMeasurement!.modelProvider,
            uncertaintyNotes: _activeMeasurement!.uncertaintyNotes,
            isVerifiedByUser: _activeMeasurement!.isVerifiedByUser,
          ),
        );
      }
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> setPreferredUnits(String unitSystem) async {
    final user = currentUser;
    if (user == null) return;
    final base = _profile ?? UserProfile(id: user.id, email: user.email);
    _profile = await _profileService.upsertProfile(
      base.copyWith(preferredUnitSystem: unitSystem),
    );
    notifyListeners();
  }

  Future<void> grantPhotoConsent() async {
    final user = currentUser;
    if (user == null) throw StateError('Not signed in.');
    _profile = await _profileService.grantPhotoConsent(user.id);
    notifyListeners();
  }

  Future<BodyPhoto> uploadBodyPhoto({
    required BodyPhotoType type,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Not signed in.');

    var consentAt = _profile?.photoConsentGrantedAt;
    if (_profile?.photoConsentGranted != true || consentAt == null) {
      throw StateError('Explicit consent is required before uploading photos.');
    }

    _setBusy(true);
    try {
      final saved = await _photoService.uploadOrReplacePhoto(
        userId: user.id,
        photoType: type,
        bytes: bytes,
        fileName: fileName,
        consentGrantedAt: consentAt,
      );
      _photos = [
        ..._photos.where((p) => p.photoType != type),
        saved,
      ];
      notifyListeners();
      return saved;
    } finally {
      _setBusy(false);
    }
  }

  Future<void> deleteBodyPhoto(BodyPhoto photo) async {
    final user = currentUser;
    if (user == null) return;
    _setBusy(true);
    try {
      await _photoService.deletePhoto(userId: user.id, photo: photo);
      _photos = _photos.where((p) => p.id != photo.id).toList();
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<BodyAnalysisResponse> analyzeBodyPhotos() async {
    _setBusy(true);
    try {
      final res = await _bodyAnalysisService.requestPhotoAnalysis();
      if (res.measurement != null) {
        _activeMeasurement = res.measurement;
        notifyListeners();
      }
      return res;
    } finally {
      _setBusy(false);
    }
  }

  Future<BodyMeasurement> saveVerifiedMeasurements({
    double? bustCm,
    double? waistCm,
    double? hipsCm,
    double? shoulderWidthCm,
    double? inseamCm,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Not signed in.');
    _setBusy(true);
    try {
      final saved = await _profileService.saveMeasurements(
        BodyMeasurement(
          userId: user.id,
          bustCm: bustCm,
          waistCm: waistCm,
          hipsCm: hipsCm,
          shoulderWidthCm: shoulderWidthCm,
          inseamCm: inseamCm,
          heightCm: _profile?.heightCm,
          weightKg: _profile?.weightKg,
          measurementSource: _activeMeasurement?.measurementSource == 'cv_model'
              ? 'hybrid'
              : 'manual',
          isVerifiedByUser: true,
        ),
      );
      _activeMeasurement = saved;
      notifyListeners();
      return saved;
    } finally {
      _setBusy(false);
    }
  }

  Future<ProductInfo> analyzeProductUrl({
    required String url,
    required ProductCategory categoryHint,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Not signed in.');
    _setBusy(true);
    try {
      return await _productService.analyzeProductUrl(
        userId: user.id,
        url: url,
        categoryHint: categoryHint,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<ProductInfo> saveProductWithSizeChart(ProductInfo product) async {
    final user = currentUser;
    if (user == null) throw StateError('Not signed in.');
    _setBusy(true);
    try {
      return await _productService.saveManualOrEditedProduct(
        userId: user.id,
        product: product,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<FitRecommendation> runFitRecommendation(ProductInfo product) async {
    final user = currentUser;
    if (user == null) throw StateError('Not signed in.');
    _setBusy(true);
    try {
      final rec = await _fitService.generateRecommendation(
        userId: user.id,
        product: product,
        activeMeasurement: _activeMeasurement,
      );
      _history = await _fitService.fetchHistory(user.id);
      notifyListeners();
      return rec;
    } finally {
      _setBusy(false);
    }
  }

  Future<FitRecommendationResult?> loadHistoryDetail(
    AnalysisHistoryItem item,
  ) async {
    final user = currentUser;
    if (user == null) return null;
    _setBusy(true);
    try {
      return await _fitService.fetchHistoryDetail(userId: user.id, item: item);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> deleteHistoryItem(String historyId) async {
    final user = currentUser;
    if (user == null) return;
    await _fitService.deleteHistoryItem(userId: user.id, historyId: historyId);
    _history = _history.where((h) => h.id != historyId).toList();
    notifyListeners();
  }

  Future<void> deleteAccountAndData() async {
    final user = currentUser;
    if (user == null) return;
    _setBusy(true);
    try {
      await _accountService.deleteAccountAndData(user.id);
      _clearUserState();
    } finally {
      _setBusy(false);
    }
  }

  void _clearUserState() {
    _profile = null;
    _photos = [];
    _activeMeasurement = null;
    _history = [];
    _pendingPasswordRecovery = false;
  }

  void _setBusy(bool v) {
    _busy = v;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
