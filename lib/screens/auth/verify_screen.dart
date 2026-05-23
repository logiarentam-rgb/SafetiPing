import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../main.dart'; // 🚀 IMPORT THE GLOBAL LANGUAGE NOTIFIER HERE
import '../trusted_contacts_screen.dart';

class VerifyScreen extends StatefulWidget {
  final String phoneNumber;
  final String firstName;
  final String lastName;
  final String password; 

  const VerifyScreen({
    super.key,
    required this.phoneNumber,
    required this.firstName,
    required this.lastName,
    required this.password,
  });

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> with TickerProviderStateMixin {
  bool _isLoading = false; 
  
  final List<TextEditingController> _controllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  static const Color bgColor = Color(0xFF0D1117); 
  static const Color primaryText = Color(0xFFF8FAFC); 
  static const Color secondaryText = Color(0xFF94A3B8);
  static const Color accentBlue = Color(0xFF0062FF);

  OverlayEntry? _overlayEntry;
  AnimationController? _alertAnimController;

  @override
  void initState() {
    super.initState();
    // 🚀 Removed local _loadLanguage! Handled globally now.
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _focusNodes[0].requestFocus();
    });
  }

  void _clearOtpBoxes() {
    for (var controller in _controllers) {
      controller.clear();
    }
    if (mounted) _focusNodes[0].requestFocus();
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

  Future<void> _handleVerify() async {
    // 🚀 Read the global language dynamically 
    final bool isEnglish = appLanguage.value == 'en';
    String otpCode = _controllers.map((c) => c.text).join();
    
    if (otpCode.length < 6) {
      _showCustomAlert(isEnglish ? "Please enter the full 6-digit code." : "Veuillez entrer le code à 6 chiffres.");
      return;
    }

    setState(() => _isLoading = true);
    FocusScope.of(context).unfocus();

    try {
      final response = await Supabase.instance.client.functions.invoke(
        'auth-signup',
        body: {
          'action': 'confirm',
          'phone': widget.phoneNumber,
          'otp': otpCode,
          'first_name': widget.firstName,
          'last_name': widget.lastName,
          'password': widget.password, 
        },
      );

      if (response.status == 200) {
        await Supabase.instance.client.auth.signInWithPassword(
          email: response.data['sys_id'], 
          password: response.data['sys_pw'],
        );

        if (!mounted) return;
        _showCustomAlert(isEnglish ? "Authentication Successful!" : "Authentification réussie !", isError: false);
        
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) {
            if (_overlayEntry != null) {
              _overlayEntry?.remove();
              _overlayEntry = null;
            }
            Navigator.pushAndRemoveUntil(
              context, 
              MaterialPageRoute(builder: (_) => const TrustedContactsScreen()), 
              (route) => false
            );
          }
        });
      } else {
        String rawError = response.data['error']?.toString().toLowerCase() ?? '';
        if (rawError.contains('invalid') || rawError.contains('wrong') || rawError.contains('incorrect') || rawError.contains('expired')) {
          _showCustomAlert(isEnglish ? "Invalid or expired code. Please try again." : "Code invalide ou expiré. Veuillez réessayer.");
          _clearOtpBoxes();
        } else {
          _showCustomAlert(response.data['error'] ?? (isEnglish ? "Verification failed." : "Échec de la vérification."));
          _clearOtpBoxes();
        }
      }
    } catch (e) {
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('socket') || errorString.contains('network') || errorString.contains('clientexception') || errorString.contains('failed host lookup')) {
        _showCustomAlert(isEnglish ? "No internet connection. Please check your network." : "Pas de connexion internet. Veuillez vérifier votre réseau.");
      } else {
        _showCustomAlert(isEnglish ? "System Error. Please try again." : "Erreur système. Veuillez réessayer.");
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  } 
  
  @override
  void dispose() {
    for (var f in _focusNodes) f.dispose();
    for (var c in _controllers) c.dispose();
    _alertAnimController?.dispose();
    if (_overlayEntry != null) {
      _overlayEntry?.remove();
    }
    super.dispose();
  }

  Widget _buildOrb(Color color) => Container(
    width: 300, 
    height: 300, 
    decoration: BoxDecoration(shape: BoxShape.circle, color: color)
  );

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
            leadingWidth: 80,
            leading: Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.only(left: 26.0), 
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
          body: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SizedBox.expand(
              child: Stack(
                children: [
                  Positioned(
                    top: -50,
                    left: -80,
                    child: _buildOrb(accentBlue.withOpacity(0.12)),
                  ),
                  Positioned(
                    bottom: -100,
                    right: -50,
                    child: _buildOrb(accentBlue.withOpacity(0.08)),
                  ),
                  Positioned.fill(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 90, sigmaY: 90), 
                      child: Container(color: Colors.transparent)
                    )
                  ),
                  SafeArea(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 26.0), 
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 10),
                          Text(
                            isEnglish ? "Verify Setup" : "Vérification", 
                            style: const TextStyle(
                              color: primaryText, 
                              fontSize: 34, 
                              fontWeight: FontWeight.w900, 
                              letterSpacing: -1.0
                            )
                          ),
                          const SizedBox(height: 12),
                          RichText(
                            text: TextSpan(
                              style: TextStyle(
                                color: secondaryText.withOpacity(0.8),
                                fontSize: 14,
                                height: 1.5,
                              ),
                              children: [
                                TextSpan(
                                  text: isEnglish 
                                      ? "Enter the 6-digit verification code sent to:\n" 
                                      : "Entrez le code de vérification à 6 chiffres envoyé à :\n",
                                ),
                                TextSpan(
                                  text: widget.phoneNumber,
                                  style: const TextStyle(
                                    color: accentBlue,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 40), 
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: List.generate(6, (index) => _buildOtpField(index)),
                          ),
                          const SizedBox(height: 40), 
                          GestureDetector(
                            onTap: _isLoading ? null : _handleVerify,
                            child: Container(
                              width: double.infinity, 
                              height: 56, 
                              decoration: BoxDecoration(
                                color: accentBlue, 
                                borderRadius: BorderRadius.circular(50), 
                                boxShadow: [
                                  BoxShadow(
                                    color: accentBlue.withOpacity(0.35),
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
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)
                                      ) 
                                    : Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            isEnglish ? "Verify & Initialize" : "Vérifier et Initialiser", 
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)
                                          ),
                                          const SizedBox(width: 8),
                                          const Icon(
                                            Icons.check_circle_outline_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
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

  Widget _buildOtpField(int index) {
    return Container(
      width: 44, 
      height: 56, 
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04), 
        borderRadius: BorderRadius.circular(12), 
        border: Border.all(
          color: _focusNodes[index].hasFocus ? accentBlue : Colors.white.withOpacity(0.1), 
          width: 1.5
        )
      ),
      child: Center(
        child: TextField(
          controller: _controllers[index], 
          focusNode: _focusNodes[index], 
          textAlign: TextAlign.center, 
          keyboardType: TextInputType.number, 
          maxLength: 1,
          style: const TextStyle(color: primaryText, fontSize: 24, fontWeight: FontWeight.bold),
          cursorColor: accentBlue,
          decoration: const InputDecoration(
            counterText: "", 
            border: InputBorder.none, 
            contentPadding: EdgeInsets.zero
          ),
          onChanged: (value) {
            if (value.isNotEmpty && index < 5) _focusNodes[index + 1].requestFocus();
            else if (value.isEmpty && index > 0) _focusNodes[index - 1].requestFocus();
            if (index == 5 && value.isNotEmpty) _handleVerify(); 
          },
        ),
      ),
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
    final color = widget.isError ? Colors.redAccent : const Color(0xFF0062FF);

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