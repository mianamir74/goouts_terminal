import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'order_service.dart';
import 'menu_service.dart';

/// Where GoOuts Partner is in resolving which verified business the
/// signed-in phone number operates. See [AuthService.resolveBusiness].
///
/// `leadPartnerOnly` added per design/PARTNER_ECOSYSTEM_ARCHITECTURE.md §5 —
/// a signed-in phone number that owns no verified /businesses doc but DOES
/// own a /lead_partners/{uid} doc (the driver-referral role) is not a
/// Partner in this app's sense at all: no Food/Stay/In-store modes, just a
/// read-only Earnings view. See LeadPartnerHomeScreen.
enum BusinessLookupStatus { idle, loading, none, multiple, resolved, leadPartnerOnly }

// ─────────────────────────────────────────────────────────────────────────────
// GoOuts Partner auth.
//
// REWRITTEN 11 September 2026 to replace email/password with the same
// phone-based Firebase Auth identity goouts_app already uses, per
// design/PARTNER_ECOSYSTEM_ARCHITECTURE.md §1/§2: "Never build a second
// login system for any of this... one phone number, one Firebase account,
// for life." Old methods (signIn(email,password), sendPasswordReset) are
// gone — nothing else in this package or goouts_terminal called them once
// pairing_screen.dart was superseded (checked).
//
// A signed-in phone number does not automatically operate anything: it must
// OWN (ownerUid) at least one /businesses doc with status == 'verified'.
// resolveBusiness() runs that lookup; selectBusiness() commits to one when
// there's a choice, or the app resolves it automatically for the common
// one-business case.
//
// merchantId / merchantName / merchantData are kept, same shape as before,
// because the existing Food-mode screens (OrderService, MenuService,
// order_history_screen.dart, printer_settings_screen.dart) all still key off
// the LEGACY `merchants` collection — a different id to the new /businesses
// doc's own id. merchantId is derived in selectBusiness() from
// business.food.menuId, falling back to the businessId itself.
//
// ⚠ FLAGGED: for businesses migrated from the old `partners` collection,
// `food.menuId` is currently always null — see
// admin_panel/functions/business_migration.js line ~168, which writes
// `food: {menuId: null, hygieneRating: null}` with the comment "no source
// data". So Food mode will show no orders/menu for those migrated
// businesses until an admin backfills that field (or a new merchants doc is
// provisioned at approval time and its id written back to business.food.
// menuId). Newly-approved businesses that never had a `merchants` doc will
// fall back to the businessId, which also won't match any legacy
// `merchants/{id}` doc until one is created for them. This linkage is a
// pre-existing gap in the data model, not something this pass invents or
// silently papers over.
class AuthService extends ChangeNotifier {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  static const _prefsSelectedBusinessKey =
      'goouts_partner_selected_business_id';

  User? _user;
  bool _isLoading = true;

  // Legacy food-mode fields — unchanged shape, new source.
  Map<String, dynamic>? _merchantData;
  String? _merchantId;

  // Which verified business (if any) this phone number is operating.
  BusinessLookupStatus _lookupStatus = BusinessLookupStatus.idle;
  List<Map<String, dynamic>> _candidates = [];
  String? _businessId;
  Map<String, dynamic>? _businessData;

  // ── Lead Partner (driver-referral role, /lead_partners/{uid}) ──────────
  // Looked up ALONGSIDE the /businesses lookup, not instead of it — a phone
  // number could in principle own both a verified business AND a Lead
  // Partner doc (unlikely, but the task's own instruction is "handle it
  // rather than crash"). Read-only: the Earnings screen is the only place
  // this is ever displayed, never a payout/withdraw affordance. See
  // design/PARTNER_ECOSYSTEM_ARCHITECTURE.md §5.
  Map<String, dynamic>? _leadPartnerData;
  Map<String, dynamic>? get leadPartnerData => _leadPartnerData;
  bool get isLeadPartner => _leadPartnerData != null;

  // ── Food-mode service wiring ────────────────────────────────────────────
  // OrderService/MenuService are app-lifetime singletons (one instance per
  // process, shared across whichever business is currently signed in on
  // this tablet — see their own file headers). AuthService holds optional
  // references, set once from main.dart, purely so signOut() below can tear
  // their listeners and cached state down. Nothing else here reads or
  // depends on them.
  OrderService? _orderService;
  MenuService? _menuService;

  void attachFoodServices(OrderService orderService, MenuService menuService) {
    _orderService = orderService;
    _menuService = menuService;
  }

  // ── Stay-mode PIN gate (in-memory only — see partner_shell.dart) ───────
  // Never persisted to local storage: an app relaunch must always re-prompt
  // for the PIN, and this field is what makes that guaranteed rather than
  // merely intended.
  DateTime? lastStayUnlockAt;

  void markStayUnlocked() {
    lastStayUnlockAt = DateTime.now();
    notifyListeners();
  }

  bool get stayUnlockValid =>
      lastStayUnlockAt != null &&
      DateTime.now().difference(lastStayUnlockAt!) < const Duration(minutes: 10);

  bool get isLoading => _isLoading;
  bool get isLoggedIn => _user != null;
  User? get user => _user;

  Map<String, dynamic>? get merchantData => _merchantData;
  String get merchantId => _merchantId ?? '';
  String get merchantName {
    final legacy = _merchantData?['businessName'] as String?;
    if (legacy != null && legacy.isNotEmpty) return legacy;
    return businessName;
  }

  BusinessLookupStatus get businessLookupStatus => _lookupStatus;
  List<Map<String, dynamic>> get candidateBusinesses => _candidates;
  String get businessId => _businessId ?? '';
  Map<String, dynamic>? get businessData => _businessData;
  List<String> get lines =>
      List<String>.from((_businessData?['lines'] as List?) ?? const []);
  String get businessName {
    final trading = _businessData?['tradingName'] as String?;
    if (trading != null && trading.isNotEmpty) return trading;
    final legal = _businessData?['legalName'] as String?;
    if (legal != null && legal.isNotEmpty) return legal;
    return 'GoOuts Partner';
  }

  AuthService() {
    _auth.authStateChanges().listen(_onAuthStateChanged);
  }

  Future<void> _onAuthStateChanged(User? user) async {
    _user = user;
    if (user == null) {
      _merchantData = null;
      _merchantId = null;
      _businessId = null;
      _businessData = null;
      _candidates = [];
      _leadPartnerData = null;
      _lookupStatus = BusinessLookupStatus.idle;
    }
    _isLoading = false;
    notifyListeners();
  }

  // ── Phone sign-in ──────────────────────────────────────────────────────

  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function() onAutoVerified,
    required void Function(String message) onError,
  }) async {
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            await _auth.signInWithCredential(credential);
            onAutoVerified();
          } catch (e) {
            onError(
                'Auto-verification failed. Please enter the code manually.');
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          onError(e.message ?? 'Failed to send the code. Please try again.');
        },
        codeSent: (String verificationId, int? resendToken) {
          onCodeSent(verificationId, resendToken);
        },
        codeAutoRetrievalTimeout: (String verificationId) {},
      );
    } catch (e) {
      onError(
          'Could not send a verification code. Check your connection and try again.');
    }
  }

  Future<void> resendOtp({
    required String phoneNumber,
    required int? resendToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(String message) onError,
  }) async {
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        forceResendingToken: resendToken,
        verificationCompleted: (_) {},
        verificationFailed: (FirebaseAuthException e) {
          onError(e.message ?? 'Failed to resend the code.');
        },
        codeSent: (String verificationId, int? newResendToken) {
          onCodeSent(verificationId, newResendToken);
        },
        codeAutoRetrievalTimeout: (_) {},
      );
    } catch (e) {
      onError(
          'Could not resend the code. Check your connection and try again.');
    }
  }

  /// Returns null on success, or a user-facing error message.
  Future<String?> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      await _auth.signInWithCredential(credential);
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'invalid-verification-code':
          return 'Incorrect code. Please try again.';
        case 'session-expired':
          return 'This code has expired. Request a new one.';
        default:
          return e.message ?? 'Could not verify that code. Please try again.';
      }
    } catch (e) {
      return 'Could not verify that code. Please try again.';
    }
  }

  // ── Business resolution ────────────────────────────────────────────────

  /// Looks up every /businesses doc this signed-in phone number owns with
  /// status == 'verified'. Sets [businessLookupStatus] to none / multiple /
  /// resolved — auto-selecting when there is exactly one match, and also
  /// when more than one match but a previous choice is remembered and still
  /// among them.
  Future<void> resolveBusiness() async {
    final uid = _user?.uid;
    if (uid == null) return;

    _lookupStatus = BusinessLookupStatus.loading;
    notifyListeners();

    try {
      // Looked up together, not sequentially, so a phone number that has
      // both a verified business AND a Lead Partner doc doesn't pay for two
      // round trips — but each read gets its OWN error handling below, so a
      // transient failure in one (e.g. the lead_partners read) can never
      // fail the other. Previously both were awaited inside a single
      // Future.wait wrapped in one try/catch: a blip on the lead_partners
      // read threw before the (successful) business query result was ever
      // used, and the outer catch locked out a real, verified business
      // Partner with "no business found". Each lookup below resolves to
      // null on its own failure instead of rejecting the pair.
      Future<QuerySnapshot<Map<String, dynamic>>?> queryVerifiedBusinesses() async {
        try {
          return await _db
              .collection('businesses')
              .where('ownerUid', isEqualTo: uid)
              .where('status', isEqualTo: 'verified')
              .get();
        } catch (e) {
          debugPrint('AuthService.resolveBusiness business query error: $e');
          return null;
        }
      }

      Future<DocumentSnapshot<Map<String, dynamic>>?> readLeadPartnerDoc() async {
        try {
          return await _db.collection('lead_partners').doc(uid).get();
        } catch (e) {
          debugPrint('AuthService.resolveBusiness lead partner read error: $e');
          return null;
        }
      }

      final results = await Future.wait<Object?>(
        [queryVerifiedBusinesses(), readLeadPartnerDoc()],
      );
      final snap = results[0] as QuerySnapshot<Map<String, dynamic>>?;
      final leadPartnerDoc = results[1] as DocumentSnapshot<Map<String, dynamic>>?;
      _leadPartnerData = (leadPartnerDoc != null && leadPartnerDoc.exists)
          ? leadPartnerDoc.data()
          : null;

      if (snap == null) {
        // The business query itself failed — genuinely can't tell whether
        // this phone number owns a verified business, but that failure is
        // independent of the (already-resolved) lead partner outcome above.
        _candidates = [];
        _lookupStatus = _leadPartnerData != null
            ? BusinessLookupStatus.leadPartnerOnly
            : BusinessLookupStatus.none;
        notifyListeners();
        return;
      }

      final matches = snap.docs
          .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
          .toList();

      if (matches.isEmpty) {
        _candidates = [];
        if (_leadPartnerData != null) {
          // No verified business, but this phone number IS a Lead Partner —
          // route to the earnings-only view, not "no account found".
          _lookupStatus = BusinessLookupStatus.leadPartnerOnly;
        } else {
          _lookupStatus = BusinessLookupStatus.none;
        }
        notifyListeners();
        return;
      }

      if (matches.length == 1) {
        await selectBusiness(matches.first['id'] as String, matches.first);
        return;
      }

      // More than one verified business for this phone number — reuse a
      // remembered choice if it's still among today's matches, else ask.
      try {
        final prefs = await SharedPreferences.getInstance();
        final remembered = prefs.getString(_prefsSelectedBusinessKey);
        if (remembered != null) {
          for (final b in matches) {
            if (b['id'] == remembered) {
              await selectBusiness(remembered, b);
              return;
            }
          }
        }
      } catch (_) {
        // Non-fatal — falls through to the picker.
      }

      _candidates = matches;
      _lookupStatus = BusinessLookupStatus.multiple;
      notifyListeners();
    } catch (e) {
      // Only reachable now for errors outside the two decoupled reads above
      // (e.g. the matches-processing/selectBusiness flow) — deliberately
      // does NOT touch _leadPartnerData, which was already independently
      // and correctly resolved (or safely nulled) above.
      debugPrint('AuthService.resolveBusiness error: $e');
      _candidates = [];
      _lookupStatus = BusinessLookupStatus.none;
      notifyListeners();
    }
  }

  /// Commits to operating as one business. Also derives merchantId for the
  /// existing Food-mode screens — see the file header note on why this is
  /// not simply the business doc's own id.
  Future<void> selectBusiness(
      String businessId, Map<String, dynamic> data) async {
    _businessId = businessId;
    _businessData = data;

    final food = (data['food'] as Map?)?.cast<String, dynamic>();
    final derivedMerchantId = (food?['menuId'] as String?)?.trim();
    _merchantId = (derivedMerchantId != null && derivedMerchantId.isNotEmpty)
        ? derivedMerchantId
        : businessId;

    await _loadMerchantData(_merchantId!);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsSelectedBusinessKey, businessId);
    } catch (_) {}

    _lookupStatus = BusinessLookupStatus.resolved;
    notifyListeners();
  }

  Future<void> _loadMerchantData(String merchantId) async {
    if (merchantId.isEmpty) return;
    try {
      final doc = await _db.collection('merchants').doc(merchantId).get();
      _merchantData = doc.exists ? doc.data() : <String, dynamic>{};
    } catch (e) {
      debugPrint('Error loading merchant data: $e');
      _merchantData = <String, dynamic>{};
    }
  }

  // ── Sign out ────────────────────────────────────────────────────────────

  Future<void> signOut() async {
    await _auth.signOut();
    _merchantData = null;
    _merchantId = null;
    _businessId = null;
    _businessData = null;
    _candidates = [];
    _leadPartnerData = null;
    _lookupStatus = BusinessLookupStatus.idle;
    // Never carry a PIN unlock across accounts on a shared tablet.
    lastStayUnlockAt = null;
    // ⚠ CRITICAL — shared-tablet data leak fix. Without this, OrderService's
    // and MenuService's Firestore listeners (attached for the PREVIOUS
    // business) keep running after sign-out, since both are app-lifetime
    // singletons that outlive this sign-out. If a different business signs
    // in next on this same device, those stale listeners can still fire and
    // overwrite the new business's live orders/menu with the old one's data.
    // reset() cancels the subscription and clears all cached state.
    _orderService?.reset();
    _menuService?.reset();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } catch (_) {}
    notifyListeners();
  }

  // ── Terminal-only operational writes ────────────────────────────────────
  //
  // ⚠ CHANGED 11 September 2026 — GoOuts Partner review Fix 2. These used to
  // write straight to /merchants/{id}, which required that collection's
  // Firestore rules to allow any signed-in user to update it — a severe
  // pre-existing hole (see firestore.rules' comment on the /merchants
  // block). That rule is now admin-only, so these go through the
  // setMerchantOnlineStatus Cloud Function instead, which verifies with the
  // Admin SDK that this caller owns a verified business linked to this
  // merchant before writing. Still defensive/non-throwing: a shared kitchen
  // tablet must not crash on an online/busy toggle tap.
  final _functions = FirebaseFunctions.instanceFor(region: 'europe-west1');

  Future<void> setOnlineStatus(bool isOnline) async {
    if (merchantId.isEmpty) return;
    try {
      await _functions.httpsCallable('setMerchantOnlineStatus').call({
        'merchantId': merchantId,
        'isOnline': isOnline,
      });
    } catch (e) {
      debugPrint('AuthService.setOnlineStatus error: $e');
    }
  }

  Future<void> setBusyMode(bool isBusy) async {
    if (merchantId.isEmpty) return;
    try {
      await _functions.httpsCallable('setMerchantOnlineStatus').call({
        'merchantId': merchantId,
        'busyMode': isBusy,
      });
    } catch (e) {
      debugPrint('AuthService.setBusyMode error: $e');
    }
  }
}
