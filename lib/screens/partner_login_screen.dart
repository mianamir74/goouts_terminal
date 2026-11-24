// GOOUTS PARTNER LOGIN
//
// Phone-based sign-in, replacing the old email/password pairing_screen.dart
// (superseded — see that file's header). Same identity as the consumer app:
// one Firebase phone-auth account, no separate password, per
// design/PARTNER_ECOSYSTEM_ARCHITECTURE.md §1 and §2. Pattern (verifyPhoneNumber
// -> codeSent -> 6-digit OTP screen) mirrors goouts_app's
// screens/login_screen.dart + screens/otp_screen.dart, minus the extra PIN
// step — goouts_app's PIN is a consumer-account-specific second factor
// backed by its own /users doc; GoOuts Partner's real gate is the
// businesses lookup that runs straight after the phone number is verified,
// so no PIN is added here.
//
// Two steps in one screen (phone entry, then the code) rather than a
// second named route — AuthGate is what actually decides what's on screen
// next, driven by AuthService's ChangeNotifier state.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:goouts_partner_core/goouts_partner_core.dart';

enum _Step { phone, otp }

class PartnerLoginScreen extends StatefulWidget {
  const PartnerLoginScreen({super.key});

  @override
  State<PartnerLoginScreen> createState() => _PartnerLoginScreenState();
}

class _PartnerLoginScreenState extends State<PartnerLoginScreen> {
  _Step _step = _Step.phone;

  final _phoneController = TextEditingController();
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());

  bool _isLoading = false;
  String? _error;

  String _fullPhone = '';
  String _verificationId = '';
  int? _resendToken;

  int _secondsLeft = 60;
  bool _canResend = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phoneController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startTimer() {
    _secondsLeft = 60;
    _canResend = false;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _canResend = true);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  Future<void> _sendCode() async {
    final raw = _phoneController.text.trim();
    if (raw.length < 10) {
      setState(() => _error = 'Enter a valid UK mobile number.');
      return;
    }
    final fullPhone = '+44${raw.startsWith('0') ? raw.substring(1) : raw}';
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final auth = context.read<AuthService>();
    await auth.sendOtp(
      phoneNumber: fullPhone,
      onCodeSent: (verificationId, resendToken) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _fullPhone = fullPhone;
          _verificationId = verificationId;
          _resendToken = resendToken;
          _step = _Step.otp;
        });
        _startTimer();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _otpFocusNodes[0].requestFocus();
        });
      },
      onAutoVerified: () {
        if (!mounted) return;
        setState(() => _isLoading = false);
        context.read<AuthService>().resolveBusiness();
      },
      onError: (message) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _error = message;
        });
      },
    );
  }

  Future<void> _resendCode() async {
    if (!_canResend || _fullPhone.isEmpty) return;
    _startTimer();
    final auth = context.read<AuthService>();
    await auth.resendOtp(
      phoneNumber: _fullPhone,
      resendToken: _resendToken,
      onCodeSent: (verificationId, resendToken) {
        if (!mounted) return;
        setState(() {
          _verificationId = verificationId;
          _resendToken = resendToken;
        });
      },
      onError: (message) {
        if (!mounted) return;
        setState(() => _error = message);
      },
    );
  }

  String get _otp => _otpControllers.map((c) => c.text).join();

  Future<void> _verify() async {
    if (_otp.length != 6 || _isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final auth = context.read<AuthService>();
    final error = await auth.verifyOtp(
      verificationId: _verificationId,
      smsCode: _otp,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _isLoading = false;
        _error = error;
      });
      for (final c in _otpControllers) {
        c.clear();
      }
      _otpFocusNodes[0].requestFocus();
      return;
    }
    // Signed in. AuthGate reacts to isLoggedIn on its own, but the business
    // lookup itself has to be kicked off explicitly, same as the
    // auto-verified path above.
    await auth.resolveBusiness();
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  void _onOtpChanged(String value, int index) {
    if (_error != null) setState(() => _error = null);

    if (value.length == 6) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      if (digits.length == 6) {
        for (int i = 0; i < 6; i++) {
          _otpControllers[i].text = digits[i];
        }
        _otpFocusNodes[5].requestFocus();
        setState(() {});
        _verify();
      }
      return;
    }

    if (value.isNotEmpty && index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    }
    setState(() {});
    if (index == 5 && value.isNotEmpty && _otp.length == 6) {
      _verify();
    }
  }

  void _backToPhone() {
    _timer?.cancel();
    setState(() {
      _step = _Step.phone;
      _error = null;
      for (final c in _otpControllers) {
        c.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0D1B3E), Color(0xFF081425)],
          ),
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _brandPanel(),
              _formPanel(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _brandPanel() {
    return Container(
      width: 420,
      height: 480,
      padding: const EdgeInsets.all(48),
      decoration: const BoxDecoration(
        color: GoOutsDarkColors.brand,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          bottomLeft: Radius.circular(20),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text('GOOUTS PARTNER',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1)),
          ),
          const SizedBox(height: 32),
          const Text('One account.\nEvery mode you run.',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  height: 1.2)),
          const SizedBox(height: 20),
          const Text(
            'Sign in with the same phone number you used on GoOuts — '
            'no separate password.',
            style: TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
          ),
          const Spacer(),
          Row(
            children: [
              _featureDot('Food'),
              _featureDot('Stay'),
              _featureDot('In-Store'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _featureDot(String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                  color: Colors.white70, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _formPanel() {
    return Container(
      width: 420,
      height: 480,
      padding: const EdgeInsets.all(48),
      decoration: const BoxDecoration(
        color: GoOutsDarkColors.surface,
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: _step == _Step.phone ? _phoneStep() : _otpStep(),
    );
  }

  Widget _phoneStep() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Sign in',
            style: TextStyle(
                fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white)),
        const Text('Enter your mobile number to continue',
            style: TextStyle(color: Colors.white54)),
        const SizedBox(height: 36),
        Row(
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: GoOutsDarkColors.navy,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.flag_rounded, size: 16, color: GoOutsDarkColors.brand),
                  SizedBox(width: 6),
                  Text('+44',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                maxLength: 11,
                autofocus: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(color: Colors.white),
                onSubmitted: (_) => _sendCode(),
                decoration: const InputDecoration(
                  counterText: '',
                  hintText: '07xxxxxxxxx',
                  prefixIcon: Icon(Icons.phone_outlined, color: Colors.white38),
                ),
              ),
            ),
          ],
        ),
        if (_error != null) _errorBanner(),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: GoOutsDarkColors.brand,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: _isLoading ? null : _sendCode,
            child: _isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child:
                        CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Send Code',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Widget _otpStep() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white54),
              onPressed: _backToPhone,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            const SizedBox(width: 8),
            const Text('Enter code',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
          ],
        ),
        const SizedBox(height: 6),
        Text('We sent a 6-digit code to $_fullPhone',
            style: const TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(6, (index) {
            return SizedBox(
              width: 44,
              height: 52,
              child: TextField(
                controller: _otpControllers[index],
                focusNode: _otpFocusNodes[index],
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: index == 0 ? 6 : 1,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                    color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                decoration: const InputDecoration(counterText: ''),
                onChanged: (v) => _onOtpChanged(v, index),
              ),
            );
          }),
        ),
        if (_error != null) _errorBanner(),
        const SizedBox(height: 18),
        GestureDetector(
          onTap: _canResend ? _resendCode : null,
          child: Text(
            _canResend ? 'Resend code' : 'Resend in ${_secondsLeft}s',
            style: TextStyle(
                fontSize: 13,
                color: _canResend ? GoOutsDarkColors.brand : Colors.white38,
                fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: GoOutsDarkColors.brand,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: (_isLoading || _otp.length != 6) ? null : _verify,
            child: _isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child:
                        CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Verify',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Widget _errorBanner() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 18),
            const SizedBox(width: 8),
            Expanded(
                child: Text(_error!,
                    style: const TextStyle(color: Colors.red, fontSize: 13))),
          ],
        ),
      ),
    );
  }
}
