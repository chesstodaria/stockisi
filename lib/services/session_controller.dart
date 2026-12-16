import 'package:flutter/foundation.dart';

import '../data/repositories/auth_repository.dart';
import '../data/repositories/session_device_repository.dart';
import '../models/operator_profile.dart';
import 'device_id_store.dart';

/// Operator yang sedang login, dibagikan ke semua layar lewat `provider`.
///
/// Juga pemegang dua langkah yang harus berurutan: mendaftarkan sesi perangkat
/// setelah login, dan melepasnya sebelum logout.
class SessionController extends ChangeNotifier {
  final AuthRepository _auth;
  final SessionDeviceRepository _devices;
  final DeviceIdStore _deviceIds;

  SessionController(this._auth, this._devices, this._deviceIds);

  OperatorProfile? _operator;
  OperatorProfile? get operator => _operator;
  bool get isSignedIn => _operator != null;

  /// Dipanggil Splash. Mengembalikan true kalau sesi tersimpan masih
  /// berlaku. Kegagalan apa pun dianggap belum login.
  Future<bool> restore() async {
    try {
      _operator = await _auth.restoreSession();
    } catch (_) {
      _operator = null;
    }
    notifyListeners();
    return _operator != null;
  }

  /// Meneruskan exception repository apa adanya supaya layar Login bisa
  /// menampilkan pesannya.
  Future<void> login(String nik, String password) async {
    _operator = await _auth.login(nik, password);
    notifyListeners();
  }

  /// Logout selalu mengosongkan sesi di perangkat, termasuk saat server tidak
  /// bisa dihubungi.
  ///
  /// Sesi perangkat dilepas **sebelum** `signOut`, karena RPC `end_session`
  /// membaca identitas dari JWT dan `signOut` mematikan JWT itu. Kegagalan
  /// melepas sesi diabaikan: akibatnya hanya dialog "Akun sedang dipakai"
  /// saat login berikutnya, dan operator tetap bisa memilih "Gunakan di sini".
  Future<void> logout() async {
    final operator = _operator;
    if (operator != null) {
      try {
        final deviceId = await _deviceIds.read();
        await _devices.unregister(operator.nik, deviceId);
      } catch (_) {
        // Best-effort; lihat komentar di atas.
      }
    }
    try {
      await _auth.logout();
    } finally {
      _operator = null;
      notifyListeners();
    }
  }
}
