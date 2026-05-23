import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../main.dart'; // 🚀 IMPORT THE GLOBAL LANGUAGE NOTIFIER HERE
import 'verify_screen.dart';
import 'login_screen.dart';

class _PhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 9) digits = digits.substring(0, 9);

    String formatted = '';
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && i % 3 == 0) formatted += ' ';
      formatted += digits[i];
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  bool _hasMinLength = false;
  bool _hasUppercase = false;
  bool _hasNumber = false;

  static const Color bgColor = Color(0xFF0D1117);
  static const Color primaryText = Color(0xFFF8FAFC);
  static const Color secondaryText = Color(0xFF94A3B8);
  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color errorRed = Colors.redAccent;

  OverlayEntry? _overlayEntry;
  AnimationController? _alertAnimController;

  @override
  void initState() {
    super.initState();
    // 🚀 We no longer need _loadLanguage() here because it's handled globally!
    _passwordController.addListener(_updateStrength);
  }

  void _updateStrength() {
    final pass = _passwordController.text;
    setState(() {
      _hasMinLength = pass.length >= 7;
      _hasUppercase = pass.contains(RegExp(r'[A-Z]'));
      _hasNumber = pass.contains(RegExp(r'[0-9]'));
    });
  }

  // 🚀 INSTANT GLOBAL TOGGLE
  Future<void> _toggleLanguage() async {
    final newLang = appLanguage.value == 'en' ? 'fr' : 'en';
    
    // This instantly updates every screen currently listening to it
    appLanguage.value = newLang; 
    
    // Save it in the background for the next time they open the app
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_lang', newLang); 
  }

  void _showCustomAlert(String message, {bool isError = true}) {
    if (!mounted) return;

    if (_overlayEntry != null) {
      _overlayEntry?.remove();
      _overlayEntry = null;
    }
    if (_alertAnimController != null) {
      _alertAnimController?.stop();
      _alertAnimController?.dispose();
    }

    _alertAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );

    _alertAnimController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 150), () {
          if (_overlayEntry != null) {
            _overlayEntry?.remove();
            _overlayEntry = null;
          }
        });
      }
    });

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 15,
        left: 20,
        right: 20,
        child: Material(
          color: Colors.transparent,
          child: _CustomAlertWidget(
            message: message,
            isError: isError,
            controller: _alertAnimController!,
            onDismiss: () {
              if (_overlayEntry != null) {
                _overlayEntry?.remove();
                _overlayEntry = null;
              }
            },
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
    _alertAnimController!.forward();
  }

  Future<void> _handleSignUp() async {
    // Read the global language right when the button is pressed
    final bool isEnglish = appLanguage.value == 'en';
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      _showCustomAlert(
        isEnglish
            ? "Please fix the errors in the form."
            : "Veuillez corriger les erreurs.",
        isError: true,
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final savedPhone = prefs.getString('pending_phone');
    final savedTime = prefs.getInt('resend_timestamp');

    final currentPhone = _phoneController.text.replaceAll(' ', '').trim();

    if (savedPhone == currentPhone && savedTime != null) {
      int now = DateTime.now().millisecondsSinceEpoch;
      int diffSeconds = (now - savedTime) ~/ 1000;
      if (diffSeconds < 60) {
        _showCustomAlert(
          isEnglish
              ? "Please wait before requesting again."
              : "Veuillez patienter avant de réessayer.",
        );
        return;
      }
    }

    setState(() => _isLoading = true);
    final String fullPhoneNumber = '+237$currentPhone';

    try {
      final response = await Supabase.instance.client.functions.invoke(
        'auth-signup',
        body: {
          'action': 'request',
          'phone': fullPhoneNumber,
          'first_name': _nameController.text.trim(),
          'last_name': '',
          'password': _passwordController.text,
        },
      );

      if (response.status == 200) {
        await prefs.setString('pending_phone', currentPhone);
        await prefs.setInt(
          'resend_timestamp',
          DateTime.now().millisecondsSinceEpoch,
        );

        _showCustomAlert(
          isEnglish ? "Account setup code sent!" : "Code de création envoyé !",
          isError: false,
        );

        if (mounted) {
          Future.delayed(const Duration(milliseconds: 1500), () {
            if (mounted) {
              if (_overlayEntry != null) {
                _overlayEntry?.remove();
                _overlayEntry = null;
              }
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VerifyScreen(
                    phoneNumber: fullPhoneNumber,
                    firstName: _nameController.text.trim(),
                    lastName: "",
                    password: _passwordController.text,
                  ),
                ),
              );
            }
          });
        }
      } else {
        _showCustomAlert(
          response.data['error'] ??
              (isEnglish ? "Sign up failed." : "L'inscription a échoué."),
        );
      }
    } catch (e) {
      debugPrint("Auth Error: $e");
      _showCustomAlert(
        isEnglish
            ? "Network error. Check your connection."
            : "Erreur réseau. Vérifiez votre connexion.",
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _alertAnimController?.dispose();
    if (_overlayEntry != null) {
      _overlayEntry?.remove();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 🚀 WRAP THE ENTIRE SCREEN IN THE GLOBAL LISTENER
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, currentLang, child) {
        final bool isEnglish = currentLang == 'en';

        return Scaffold(
          backgroundColor: bgColor,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leadingWidth: 70,
            leading: Padding(
              padding: const EdgeInsets.only(left: 24.0),
              child: Center(
                child: ClipOval(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: GestureDetector(
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        if (Navigator.canPop(context)) Navigator.pop(context);
                      },
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                            width: 1,
                          ),
                        ),
                        child: const Icon(
                          Icons.arrow_back_rounded,
                          color: primaryText,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 24.0),
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: GestureDetector(
                        onTap: _toggleLanguage,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.language_rounded, color: secondaryText.withOpacity(0.8), size: 16),
                              const SizedBox(width: 6),
                              Text(
                                isEnglish ? "EN" : "FR",
                                style: const TextStyle(
                                  color: primaryText,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SizedBox.expand(
              child: Stack(
                children: [
                  Positioned(
                    top: -50,
                    left: -80,
                    child: _buildOrb(const Color(0xFF2563EB).withOpacity(0.12)),
                  ),
                  Positioned(
                    bottom: -100,
                    right: -50,
                    child: _buildOrb(const Color(0xFF60A5FA).withOpacity(0.08)),
                  ),
                  Positioned.fill(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 90, sigmaY: 90),
                      child: Container(color: Colors.transparent),
                    ),
                  ),

                  SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 26.0),
                      child: Form(
                        key: _formKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 10),
                            Text(
                              isEnglish
                                  ? "Join SafetiDing"
                                  : "Rejoindre SafetiDing",
                              style: const TextStyle(
                                color: primaryText,
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -1.0,
                              ),
                            ),
                            const SizedBox(height: 8),

                            _TypeWriterSubtitle(isEnglish: isEnglish),

                            const SizedBox(height: 30),

                            _buildGlassInputField(
                              controller: _nameController,
                              isEnglish: isEnglish,
                              labelEn: "Full Name",
                              labelFr: "Nom complet",
                              icon: Icons.person_outline_rounded,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return isEnglish ? "Required" : "Requis";
                                }
                                if (value.trim().length < 2) {
                                  return isEnglish
                                      ? "Min 2 characters"
                                      : "Min 2 caractères";
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 18),

                            _buildGlassInputField(
                              controller: _phoneController,
                              isEnglish: isEnglish,
                              labelEn: "WhatsApp Number",
                              labelFr: "Numéro WhatsApp",
                              icon: Icons.phone_outlined,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                _PhoneFormatter(),
                              ],
                              prefix: "+237  ",
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return isEnglish ? "Required" : "Requis";
                                }
                                final cleanPhone = value.replaceAll(' ', '');
                                if (cleanPhone.length < 9) {
                                  return isEnglish
                                      ? "Number too short"
                                      : "Numéro trop court";
                                }
                                if (!RegExp(
                                  r'^6[2456789]\d{7}$',
                                ).hasMatch(cleanPhone)) {
                                  return isEnglish
                                      ? "Invalid Cameroon number"
                                      : "Format de numéro invalide";
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 18),

                            _buildGlassInputField(
                              controller: _passwordController,
                              isEnglish: isEnglish,
                              labelEn: "Password",
                              labelFr: "Mot de Passe",
                              icon: Icons.lock_outline_rounded,
                              isPassword: true,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return isEnglish ? "Required" : "Requis";
                                }
                                if (!_hasMinLength ||
                                    (!_hasUppercase) ||
                                    (!_hasNumber)) {
                                  return isEnglish
                                      ? "Weak Password"
                                      : "Mot de Passe faible";
                                }
                                return null;
                              },
                            ),

                            AnimatedSize(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutBack,
                              child: _passwordController.text.isNotEmpty
                                  ? _buildStrengthMeter(isEnglish)
                                  : const SizedBox.shrink(),
                            ),

                            const SizedBox(height: 40),

                            GestureDetector(
                              onTap: _isLoading ? null : _handleSignUp,
                              child: Container(
                                width: double.infinity,
                                height: 56,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF60A5FA),
                                      Color(0xFF2563EB),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(50),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF2563EB).withOpacity(0.3),
                                      blurRadius: 15,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: _isLoading
                                      ? const SizedBox(
                                          height: 22,
                                          width: 22,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              isEnglish
                                                  ? "Create Account"
                                                  : "Créer mon compte",
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 16,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            const Icon(
                                              Icons.arrow_forward_rounded,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 24),
                            _buildLoginRow(isEnglish),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    );
  }

  // Passing isEnglish to the strength meter
  Widget _buildStrengthMeter(bool isEnglish) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 10, right: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _strengthIndicator(
            _hasMinLength,
            isEnglish ? "7+ characters" : "7+ caractères",
          ),
          const SizedBox(width: 8),
          _strengthIndicator(
            _hasUppercase,
            isEnglish ? "1+ Uppercase" : "1+ Majuscule",
          ),
          const SizedBox(width: 8),
          _strengthIndicator(
            _hasNumber,
            isEnglish ? "1+ Number" : "1+ Chiffre",
          ),
        ],
      ),
    );
  }

  Widget _strengthIndicator(bool isActive, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 4,
            decoration: BoxDecoration(
              color: isActive ? accentBlue : Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(2),
              boxShadow: isActive
                  ? [const BoxShadow(color: accentBlue, blurRadius: 4)]
                  : [],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: isActive ? accentBlue : secondaryText.withOpacity(0.4),
              fontSize: 10,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrb(Color color) => Container(
    width: 300,
    height: 300,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );

  Widget _buildGlassInputField({
    required TextEditingController controller,
    required bool isEnglish,
    required String labelEn,
    required String labelFr,
    required IconData icon,
    bool isPassword = false,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? prefix,
    String? Function(String?)? validator,
  }) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child: TextFormField(
        controller: controller,
        obscureText: isPassword && _obscurePassword,
        style: const TextStyle(color: primaryText, fontSize: 15),
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        validator: validator,
        cursorColor: accentBlue,
        decoration: InputDecoration(
          labelText: isEnglish ? labelEn : labelFr,
          prefixText: prefix,
          prefixStyle: const TextStyle(
            color: primaryText,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),

          labelStyle: WidgetStateTextStyle.resolveWith((states) {
            return TextStyle(
              color: secondaryText.withOpacity(0.7),
              fontSize: 15,
            );
          }),

          floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
            if (states.contains(WidgetState.error)) {
              return const TextStyle(
                color: errorRed,
                fontWeight: FontWeight.w600,
              );
            }
            if (states.contains(WidgetState.focused)) {
              return const TextStyle(
                color: accentBlue,
                fontWeight: FontWeight.w600,
              );
            }
            return TextStyle(color: secondaryText.withOpacity(0.7));
          }),

          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 6.0),
            child: Icon(icon, color: secondaryText.withOpacity(0.7), size: 22),
          ),
          suffixIcon: isPassword
              ? IconButton(
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    transitionBuilder: (child, anim) => RotationTransition(
                      turns: child.key == const ValueKey('on')
                          ? Tween<double>(begin: 1, end: 0).animate(anim)
                          : Tween<double>(begin: 0.5, end: 1).animate(anim),
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      key: ValueKey(_obscurePassword ? 'off' : 'on'),
                      color: secondaryText.withOpacity(0.7),
                      size: 20,
                    ),
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                )
              : null,
          filled: true,
          fillColor: Colors.white.withOpacity(0.04),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 18,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Colors.white.withOpacity(0.1),
              width: 1,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Colors.white.withOpacity(0.1),
              width: 1,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: accentBlue, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: errorRed, width: 1),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: errorRed, width: 1.5),
          ),
          errorStyle: const TextStyle(
            color: errorRed,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildLoginRow(bool isEnglish) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          isEnglish
              ? "Already have an account? "
              : "Vous avez déjà un compte ? ",
          style: TextStyle(color: secondaryText.withOpacity(0.8), fontSize: 14),
        ),
        GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            );
          },
          child: Text(
            isEnglish ? "Log In" : "Se connecter",
            style: const TextStyle(
              color: accentBlue,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              decoration: TextDecoration.underline,
              decorationColor: accentBlue,
              shadows: [Shadow(color: accentBlue, blurRadius: 4)],
            ),
          ),
        ),
      ],
    );
  }
}

class _CustomAlertWidget extends StatefulWidget {
  final String message;
  final bool isError;
  final AnimationController controller;
  final VoidCallback onDismiss;

  const _CustomAlertWidget({
    required this.message,
    required this.isError,
    required this.controller,
    required this.onDismiss,
  });

  @override
  State<_CustomAlertWidget> createState() => _CustomAlertWidgetState();
}

class _CustomAlertWidgetState extends State<_CustomAlertWidget> {
  bool _isPaused = false;

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
      if (_isPaused) {
        widget.controller.stop();
      } else {
        widget.controller.forward();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isError ? Colors.redAccent : const Color(0xFF60A5FA);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, -50 * (1 - value)),
          child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
        );
      },
      child: GestureDetector(
        onTap: _togglePause,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1117).withOpacity(0.80),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withOpacity(0.5), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.2),
                    blurRadius: 15,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        widget.isError
                            ? Icons.error_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        color: color,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.message,
                          style: const TextStyle(
                            color: Color(0xFFF8FAFC),
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: widget.onDismiss,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AnimatedBuilder(
                    animation: widget.controller,
                    builder: (context, child) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(1.5),
                        child: LinearProgressIndicator(
                          value: 1.0 - widget.controller.value,
                          minHeight: 3,
                          backgroundColor: Colors.white.withOpacity(0.1),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _isPaused
                                ? Colors.white.withOpacity(0.5)
                                : color,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeWriterSubtitle extends StatefulWidget {
  final bool isEnglish;
  const _TypeWriterSubtitle({required this.isEnglish});

  @override
  State<_TypeWriterSubtitle> createState() => _TypeWriterSubtitleState();
}

class _TypeWriterSubtitleState extends State<_TypeWriterSubtitle> {
  late List<String> _words;
  String _currentText = "";
  int _wordIndex = 0;
  bool _isDeleting = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _initWords();
    _startTyping();
  }

  @override
  void didUpdateWidget(_TypeWriterSubtitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Because of the ValueListenableBuilder, this gets triggered instantly when the language toggles!
    if (oldWidget.isEnglish != widget.isEnglish) {
      _timer?.cancel();
      setState(() {
        _initWords();
        _currentText = "";
        _wordIndex = 0;
        _isDeleting = false;
      });
      _startTyping();
    }
  }

  void _initWords() {
    _words = widget.isEnglish
        ? ["Full Name...", "WhatsApp Number...", "Password..."]
        : ["Nom complet...", "Numéro WhatsApp...", "Mot de Passe..."];
  }

  void _startTyping() {
    _timer = Timer.periodic(const Duration(milliseconds: 90), (timer) {
      if (!mounted) return;
      String targetWord = _words[_wordIndex];

      setState(() {
        if (_isDeleting) {
          _currentText = targetWord.substring(0, _currentText.length - 1);
          if (_currentText.isEmpty) {
            _isDeleting = false;
            _wordIndex = (_wordIndex + 1) % _words.length;
            timer.cancel();
            Future.delayed(const Duration(milliseconds: 300), _startTyping);
          }
        } else {
          _currentText = targetWord.substring(0, _currentText.length + 1);
          if (_currentText == targetWord) {
            _isDeleting = true;
            timer.cancel();
            Future.delayed(const Duration(milliseconds: 1500), _startTyping);
          }
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: const Color(0xFF94A3B8).withOpacity(0.8),
          fontSize: 14,
          height: 1.5,
        ),
        children: [
          TextSpan(
            text: widget.isEnglish
                ? "Please enter your: "
                : "Veuillez entrer votre : ",
          ),
          TextSpan(
            text: _currentText,
            style: const TextStyle(
              color: Color(0xFF60A5FA),
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(
            text: "|",
            style: TextStyle(
              color: DateTime.now().millisecondsSinceEpoch % 1000 < 500
                  ? const Color(0xFF60A5FA)
                  : Colors.transparent,
              fontWeight: FontWeight.w300,
            ),
          ),
        ],
      ),
    );
  }
}