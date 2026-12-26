// lib/services/network.service.dart
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../design/design.dart';
import 'socket.service.dart';

/// Network connectivity service monitoring device internet state.
/// Displays offline banner until reconnected, then briefly shows green restored status for 3s.
class NetworkService extends GetxService {
  final bool autoInit;
  final RxBool isOnline = true.obs;
  final RxBool isBannerVisible = false.obs;
  final RxBool isRestored = false.obs;
  final RxInt networkChangeCount = 0.obs;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _restoreTimer;
  bool _hasInitialCheck = false;
  String _lastRouteSignature = '';

  NetworkService({this.autoInit = true});

  @override
  void onInit() {
    super.onInit();
    if (autoInit) {
      initConnectivity();
    }
  }

  @override
  void onClose() {
    _restoreTimer?.cancel();
    _subscription?.cancel();
    super.onClose();
  }

  /// Initializes connectivity listener and triggers initial check.
  void initConnectivity([Connectivity? customConnectivity]) {
    final connectivity = customConnectivity ?? Connectivity();
    try {
      _subscription = connectivity.onConnectivityChanged.listen(
        handleConnectivityChange,
        onError: (err) {
          debugPrint('[NetworkService] Connectivity stream error: $err');
        },
      );

      connectivity.checkConnectivity().then(
        (results) {
          handleInitialConnectivity(results);
        },
        onError: (err) {
          debugPrint('[NetworkService] Initial connectivity check error: $err');
          _hasInitialCheck = true;
        },
      );
    } catch (e) {
      debugPrint('[NetworkService] Native connectivity plugin unavailable: $e');
      _hasInitialCheck = true;
    }
  }

  /// Handles the initial connectivity check without triggering false 'restored' banners.
  void handleInitialConnectivity(List<ConnectivityResult> results) {
    _hasInitialCheck = true;
    final isConnected = _isResultConnected(results);
    isOnline.value = isConnected;
    _lastRouteSignature = isConnected ? _routeSignature(results) : '';

    if (!isConnected) {
      isBannerVisible.value = true;
      isRestored.value = false;
    } else {
      isBannerVisible.value = false;
      isRestored.value = false;
    }
  }

  /// Processes network status changes from the Connectivity stream.
  void handleConnectivityChange(List<ConnectivityResult> results) {
    if (!_hasInitialCheck) {
      handleInitialConnectivity(results);
      return;
    }

    final isConnected = _isResultConnected(results);

    if (!isConnected) {
      // Transition to OFFLINE
      _restoreTimer?.cancel();
      _lastRouteSignature = '';
      isOnline.value = false;
      isRestored.value = false;
      isBannerVisible.value = true;
    } else {
      final nextSignature = _routeSignature(results);
      final routeSwitched =
          isOnline.value &&
          _lastRouteSignature.isNotEmpty &&
          nextSignature.isNotEmpty &&
          nextSignature != _lastRouteSignature;
      _lastRouteSignature = nextSignature;
      final wasOffline = !isOnline.value || isBannerVisible.value;

      // Transition to ONLINE
      if (wasOffline) {
        // Was previously offline: show green restored banner for 3 seconds
        isOnline.value = true;
        isRestored.value = true;
        isBannerVisible.value = true;

        _restoreTimer?.cancel();
        _restoreTimer = Timer(Design.timers.snackbar, () {
          isBannerVisible.value = false;
          isRestored.value = false;
        });
      } else {
        isOnline.value = true;
        isRestored.value = false;
        isBannerVisible.value = false;
      }

      if (wasOffline && Get.isRegistered<SocketService>()) {
        Get.find<SocketService>().reconnectIfNeeded();
      } else if (routeSwitched) {
        networkChangeCount.value++;
        if (Get.isRegistered<SocketService>()) {
          Get.find<SocketService>().handleNetworkRouteChanged();
        }
      }
    }
  }

  String _routeSignature(List<ConnectivityResult> results) {
    final active = results
        .where((r) => r != ConnectivityResult.none)
        .map((r) => r.name)
        .toList()
      ..sort();
    return active.join(',');
  }

  bool _isResultConnected(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((r) => r != ConnectivityResult.none);
  }

  // ===== TEST / SIMULATION HELPERS =====

  /// Manually simulate going offline (useful for tests or demo mode).
  void simulateOffline() {
    _hasInitialCheck = true;
    handleConnectivityChange([ConnectivityResult.none]);
  }

  /// Manually simulate reconnecting (useful for tests or demo mode).
  void simulateOnline() {
    _hasInitialCheck = true;
    handleConnectivityChange([ConnectivityResult.wifi]);
  }

  /// Resets state and cancels any pending timers.
  void reset() {
    _restoreTimer?.cancel();
    _hasInitialCheck = false;
    _lastRouteSignature = '';
    networkChangeCount.value = 0;
    isOnline.value = true;
    isBannerVisible.value = false;
    isRestored.value = false;
  }
}
