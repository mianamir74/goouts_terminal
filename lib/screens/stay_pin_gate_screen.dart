// STAY MODE PIN GATE — shared-tablet safeguard.
//
// Written 11 September 2026, GoOuts Partner review Fix 5, built exactly as
// the review proposed: a short PIN, set once (or reset) from
// partner_account_screen.dart, required the first time Stay mode opens in a
// session and again after 10 minutes since the last successful unlock.
//
// WHY THIS EXISTS: stay_mode_screen.dart shows real guest booking data
// (check-in/out dates, guest counts, payout amounts) on a device that sits
// in a kitchen where anyone on shift can pick it up. Food mode has no such
// gate because 86ing an item or seeing today's food orders isn't the same
// exposure as another person's booking and stay details.
//
// This screen is pushed by partner_shell.dart INSTEAD of StayModeScreen
// whenever AuthService.stayUnlockValid is false. It never persists
// anything locally — AuthService.lastStayUnlockAt is in-memory only, so an
// app relaunch always lands back here.
//
// The hash/verify round-trip is entirely server-side
// (functions/partner_mode_pin.js) — this screen never computes or compares
// a hash itself, only sends the raw digits the operator just typed.
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';

class StayPinGateScreen extends StatefulWidget {
  final VoidCallback onUnlocked;

  /// When true, skips the hasPartnerModePin check and goes straight to the
  /// "set a PIN" step regardless of whether one already exists — used by
  /// partner_account_screen.dart's "Change Stay PIN" action, where the
  /// owner has explicitly chosen to set a new one rather than unlock with
  /// the current one.
  final bool forceSetNew;

  const StayPinGateScreen({
    super.key,
    required this.onUnlocked,
    this.forceSetNew = false,
  });

  @override
  State<StayPinGateScreen> createState() => _StayPinGateScreenState();
}

enum _GateStep { loading, verify, setNew }

class _StayPinGateScreenState extends State<StayPinGateScreen> {
  final _functions = FirebaseFunctions.instanceFor(region: 'europe-west1');

  _GateStep _step = _GateStep.loading;
  final _pinCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.forceSetNew) {
      _step = _GateStep.setNew;
    } else {
      _checkHasPin();
    }
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkHasPin() async {
    try {
      final res = await _functions.httpsCallable('hasPartnerModePin').call();
      final hasPin = (res.data as Map?)?['hasPin'] == true;
      if (!mounted) return;
      setState(() => _step = hasPin ? _GateStep.verify : _GateStep.setNew);
    } catch (e) {
      if (!mounted) return;
      // Defensive default: if the check itself fails (offline, etc.), fall
      // back to asking for a PIN to be set rather than silently letting
      // Stay mode through with no gate at all.
      setState(() {
        _step = _GateStep.setNew;
        _error = 'Could not check your PIN status. If you already have one, '
            'just enter it below.';
      });
    }
  }

  bool get _pinLooksValid =>
      RegExp(r'^\d{4,6}$').hasMatch(_pinCtrl.text);

  Future<void> _verify() async {
    if (!_pinLooksValid || _isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      await _functions
          .httpsCallable('verifyPartnerModePin')
          .call({'pin': _pinCtrl.text});
      if (!mounted) return;
      context.read<AuthService>().markStayUnlocked();
      widget.onUnlocked();
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _pinCtrl.clear();
        _error = switch (e.code) {
          'resource-exhausted' =>
            'Too many incorrect attempts. Try again in a few minutes.',
          'permission-denied' => 'Incorrect PIN.',
          'failed-precondition' => 'No PIN has been set yet.',
          _ => e.message ?? 'Could not verify that PIN. Please try again.',
        };
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not verify that PIN. Please try again.';
      });
    }
  }

  Future<void> _setPin() async {
    if (!_pinLooksValid || _isLoading) return;
    if (_pinCtrl.text != _confirmCtrl.text) {
      setState(() => _error = 'The two PINs do not match.');
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      await _functions
          .httpsCallable('setPartnerModePin')
          .call({'pin': _pinCtrl.text});
      if (!mounted) return;
      context.read<AuthService>().markStayUnlocked();
      widget.onUnlocked();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not set that PIN. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GoOutsDarkColors.navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: _step == _GateStep.loading
                  ? const CircularProgressIndicator(
                      color: GoOutsDarkColors.brand)
                  : _content(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    final settingNew = _step == _GateStep.setNew;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.lock_outline, color: GoOutsDarkColors.brand, size: 40),
        const SizedBox(height: 16),
        Text(
          settingNew ? 'Set a Stay-mode PIN' : 'Enter your Stay-mode PIN',
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          settingNew
              ? 'Stay mode shows guest booking details, so it needs its own '
                  'PIN before it can be opened on this shared tablet. Choose '
                  '4-6 digits.'
              : 'This device is shared — re-enter your PIN to open Stay '
                  'mode.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white60, fontSize: 13),
        ),
        const SizedBox(height: 24),
        _pinField(_pinCtrl, settingNew ? 'CHOOSE A PIN' : 'PIN'),
        if (settingNew) ...[
          const SizedBox(height: 14),
          _pinField(_confirmCtrl, 'CONFIRM PIN'),
        ],
        if (_error != null) ...[
          const SizedBox(height: 14),
          Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: GoOutsDarkColors.danger, fontSize: 13)),
        ],
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: GoOutsDarkColors.brand,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: (_isLoading || !_pinLooksValid)
                ? null
                : (settingNew ? _setPin : _verify),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.black))
                : Text(settingNew ? 'Set PIN' : 'Unlock'),
          ),
        ),
        // Only offer Back when this screen was actually pushed (the
        // partner_account_screen.dart "Change PIN" route) — when it is
        // shown inline as the Stay mode gate in partner_shell.dart there is
        // nothing to pop back to except away from Stay mode, which the mode
        // switcher already does.
        if (Navigator.of(context).canPop()) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Back',
                style: TextStyle(color: Colors.white38)),
          ),
        ],
      ],
    );
  }

  Widget _pinField(TextEditingController controller, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white38,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          style: const TextStyle(
              color: Colors.white, fontSize: 24, letterSpacing: 8),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: GoOutsDarkColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
            setState(() {});
          },
        ),
      ],
    );
  }
}
