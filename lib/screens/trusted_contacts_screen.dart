import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../main.dart'; // 🚀 IMPORT GLOBAL LANGUAGE LISTENER
import '../screens/tabs/home_tab.dart'; // Adjust path as needed

class TrustedContact {
  final String name;
  final String formattedPhone;

  TrustedContact({required this.name, required this.formattedPhone});
}

class TrustedContactsScreen extends StatefulWidget {
  const TrustedContactsScreen({super.key});

  @override
  State<TrustedContactsScreen> createState() => _TrustedContactsScreenState();
}

class _TrustedContactsScreenState extends State<TrustedContactsScreen> with TickerProviderStateMixin {
  bool _isLoading = false;
  bool _isFetchingContacts = true;

  List<Contact> _allContacts = [];
  List<Contact> _displayedContacts = [];
  final List<TrustedContact> _selectedContacts = [];
  
  final TextEditingController _searchController = TextEditingController();

  static const Color bgColor = Color(0xFF0D1117);
  static const Color primaryText = Color(0xFFF8FAFC);
  static const Color secondaryText = Color(0xFF94A3B8);
  static const Color accentLight = Color(0xFF60A5FA); 
  static const Color accentDark = Color(0xFF2563EB); 
  static const Color errorRed = Colors.redAccent;

  OverlayEntry? _overlayEntry;
  AnimationController? _alertAnimController;

  @override
  void initState() {
    super.initState();
    _fetchContacts();
    _searchController.addListener(_filterContacts);
  }

  Future<void> _fetchContacts() async {
    if (await Permission.contacts.request().isGranted) {
      try {
        List<Contact> contacts = await FlutterContacts.getAll(
          properties: {ContactProperty.name, ContactProperty.phone}
        );
        
        contacts = contacts.where((c) => c.phones.isNotEmpty).toList();
        
        setState(() {
          _allContacts = contacts;
          _displayedContacts = contacts;
          _isFetchingContacts = false;
        });
      } catch (e) {
        setState(() => _isFetchingContacts = false);
        _showCustomAlert(
          appLanguage.value == 'en' ? "Failed to read contacts from device." : "Échec de la lecture des contacts.",
          isError: true
        );
      }
    } else {
      setState(() => _isFetchingContacts = false);
      _showCustomAlert(
        appLanguage.value == 'en' 
            ? "Contact permission denied. Please enable it in settings." 
            : "Permission des contacts refusée.",
        isError: true
      );
    }
  }

  void _filterContacts() {
    final query = _searchController.text.toLowerCase().trim();
    
    setState(() {
      if (query.isEmpty) {
        _displayedContacts = _allContacts;
        return;
      }

      _displayedContacts = _allContacts.where((contact) {
        final String safeName = (contact.displayName as String?) ?? '';
        
        if (safeName.toLowerCase().contains(query)) return true;

        for (var phone in contact.phones) {
          final String safeNumber = (phone.number as String?) ?? '';
          final String digitsOnly = safeNumber.replaceAll(RegExp(r'\D'), ''); 
          
          if (safeNumber.contains(query) || digitsOnly.contains(query)) {
            return true;
          }
        }
        
        return false;
      }).toList();
    });
  }

  String? _getValidCameroonPhone(Contact contact) {
    if (contact.phones.isEmpty) return null;

    for (var phone in contact.phones) {
      final String safeNumber = (phone.number as String?) ?? '';
      String digits = safeNumber.replaceAll(RegExp(r'\D'), '');

      if (digits.startsWith('00237')) digits = digits.substring(5);
      if (digits.startsWith('237')) digits = digits.substring(3);

      if (digits.length == 9 && RegExp(r'^6[2456789]\d{7}$').hasMatch(digits)) {
        return '(+237) $digits';
      }
    }
    return null; 
  }

  void _toggleContactSelection(Contact contact) {
    FocusScope.of(context).unfocus();
    
    final String safeName = (contact.displayName as String?) ?? 'Unknown';
    final existingIndex = _selectedContacts.indexWhere((c) => c.name == safeName);
    
    if (existingIndex >= 0) {
      setState(() => _selectedContacts.removeAt(existingIndex));
      return;
    }

    if (_selectedContacts.length >= 5) {
      _showCustomAlert(
        appLanguage.value == 'en' ? "You can only select up to 5 contacts." : "Vous ne pouvez sélectionner que 5 contacts maximum.",
      );
      return;
    }

    final validPhone = _getValidCameroonPhone(contact);
    if (validPhone == null) {
      _showCustomAlert(
        appLanguage.value == 'en' 
            ? "This contact does not have a valid Cameroon mobile number." 
            : "Ce contact n'a pas de numéro mobile camerounais valide.",
      );
      return;
    }

    setState(() {
      _selectedContacts.add(TrustedContact(name: safeName, formattedPhone: validPhone));
    });
  }

  Future<void> _saveTrustedContacts() async {
    if (_selectedContacts.isEmpty) return;
    
    setState(() => _isLoading = true);
    
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        _showCustomAlert("Authentication error. Please log in again.");
        return;
      }
      
      final List<Map<String, dynamic>> contactsData = _selectedContacts.map((contact) {
        return {
          'user_id': user.id,
          'contact_name': contact.name,
          'phone_number': contact.formattedPhone, 
        };
      }).toList();

      await Supabase.instance.client.from('trusted_contacts').insert(contactsData);

      if (!mounted) return;
      
      _showCustomAlert(
        appLanguage.value == 'en' ? "Trusted contacts saved successfully!" : "Contacts de confiance enregistrés !", 
        isError: false
      );
      
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) {
          Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomeTab()), (route) => false);
        }
      });
      
    } on PostgrestException catch (e) {
      _showCustomAlert("DB Error: ${e.message}", isError: true);
    } catch (e) {
      _showCustomAlert("App Error: $e", isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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

    _alertAnimController = AnimationController(vsync: this, duration: const Duration(seconds: 8));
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
            message: message, isError: isError, controller: _alertAnimController!,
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

  @override
  void dispose() {
    _searchController.dispose();
    _alertAnimController?.dispose();
    if (_overlayEntry != null) _overlayEntry?.remove();
    super.dispose();
  }

  Widget _buildOrb(Color color) => Container(
    width: 300, height: 300, 
    decoration: BoxDecoration(shape: BoxShape.circle, color: color)
  );

  @override
  Widget build(BuildContext context) {
    // 🚀 WRAP THE SCREEN IN THE GLOBAL LISTENER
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
            automaticallyImplyLeading: false, 
            title: Text(
              isEnglish ? "Trusted Contacts" : "Contacts de Confiance",
              style: const TextStyle(color: primaryText, fontWeight: FontWeight.bold, fontSize: 18),
            ),
            centerTitle: true,
          ),
          body: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SizedBox.expand(
              child: Stack(
                children: [
                  Positioned(top: -50, left: -80, child: _buildOrb(accentDark.withOpacity(0.12))),
                  Positioned(bottom: -100, right: -50, child: _buildOrb(accentLight.withOpacity(0.08))),
                  Positioned.fill(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 90, sigmaY: 90), child: Container(color: Colors.transparent))),
                  
                  SafeArea(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 26.0, vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  isEnglish 
                                      ? "Select up to 5 of your most trusted contacts for emergencies." 
                                      : "Sélectionnez jusqu'à 5 de vos contacts les plus fiables en cas d'urgence.",
                                  style: TextStyle(color: secondaryText.withOpacity(0.8), fontSize: 14),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: accentDark.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: accentLight.withOpacity(0.3)),
                                ),
                                child: Text(
                                  "${_selectedContacts.length} / 5",
                                  style: const TextStyle(color: accentLight, fontWeight: FontWeight.bold),
                                ),
                              )
                            ],
                          ),
                        ),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 26.0, vertical: 10),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white.withOpacity(0.1)),
                            ),
                            child: TextField(
                              controller: _searchController,
                              style: const TextStyle(color: primaryText),
                              decoration: InputDecoration(
                                hintText: isEnglish ? "Search name or number..." : "Rechercher un nom ou numéro...",
                                hintStyle: TextStyle(color: secondaryText.withOpacity(0.5)),
                                prefixIcon: Icon(Icons.search, color: secondaryText.withOpacity(0.7)),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ),
                        ),

                        Expanded(
                          child: _isFetchingContacts 
                              ? const Center(child: CircularProgressIndicator(color: accentLight))
                              : _displayedContacts.isEmpty
                                  ? Center(
                                      child: Text(
                                        isEnglish ? "No contacts found." : "Aucun contact trouvé.",
                                        style: TextStyle(color: secondaryText),
                                      ),
                                    )
                                  : ListView.builder(
                                      padding: const EdgeInsets.only(top: 10, bottom: 100),
                                      itemCount: _displayedContacts.length,
                                      itemBuilder: (context, index) {
                                        final contact = _displayedContacts[index];
                                        
                                        final String safeName = (contact.displayName as String?) ?? 'Unknown';
                                        final String safeInitial = safeName.isNotEmpty ? safeName[0].toUpperCase() : "?";
                                        final String safePhone = contact.phones.isNotEmpty ? ((contact.phones.first.number as String?) ?? '') : '';
                                        
                                        final isSelected = _selectedContacts.any((c) => c.name == safeName);

                                        return ListTile(
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 26.0, vertical: 4),
                                          leading: CircleAvatar(
                                            backgroundColor: isSelected ? accentDark : Colors.white.withOpacity(0.1),
                                            child: Text(
                                              safeInitial,
                                              style: TextStyle(
                                                color: isSelected ? Colors.white : primaryText, 
                                                fontWeight: FontWeight.bold
                                              ),
                                            ),
                                          ),
                                          title: Text(
                                            safeName,
                                            style: const TextStyle(color: primaryText, fontWeight: FontWeight.w500),
                                          ),
                                          subtitle: Text(
                                            safePhone,
                                            style: TextStyle(color: secondaryText.withOpacity(0.7), fontSize: 13),
                                          ),
                                          trailing: isSelected 
                                              ? const Icon(Icons.check_circle_rounded, color: accentLight)
                                              : Icon(Icons.circle_outlined, color: Colors.white.withOpacity(0.2)),
                                          onTap: () => _toggleContactSelection(contact),
                                        );
                                      },
                                    ),
                        ),
                      ],
                    ),
                  ),

                  if (_selectedContacts.isNotEmpty)
                    Positioned(
                      bottom: 0, left: 0, right: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(26, 20, 26, 40),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter, end: Alignment.topCenter,
                            colors: [bgColor, bgColor.withOpacity(0.0)],
                          )
                        ),
                        child: GestureDetector(
                          onTap: _isLoading ? null : _saveTrustedContacts,
                          child: Container(
                            width: double.infinity,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [accentLight, accentDark]),
                              borderRadius: BorderRadius.circular(50),
                              boxShadow: [
                                BoxShadow(color: accentDark.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 6)),
                              ],
                            ),
                            child: Center(
                              child: _isLoading 
                                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                                  : Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          isEnglish ? "Save ${_selectedContacts.length} Contacts" : "Enregistrer ${_selectedContacts.length} contacts", 
                                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                                      ],
                                    ),
                            ),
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
}

class _CustomAlertWidget extends StatefulWidget {
  final String message;
  final bool isError;
  final AnimationController controller;
  final VoidCallback onDismiss;

  const _CustomAlertWidget({required this.message, required this.isError, required this.controller, required this.onDismiss});

  @override
  State<_CustomAlertWidget> createState() => _CustomAlertWidgetState();
}

class _CustomAlertWidgetState extends State<_CustomAlertWidget> {
  bool _isPaused = false;
  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
      if (_isPaused) widget.controller.stop(); else widget.controller.forward();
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
                boxShadow: [BoxShadow(color: color.withOpacity(0.2), blurRadius: 15, offset: const Offset(0, 4))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(widget.isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, color: color),
                      const SizedBox(width: 12),
                      Expanded(child: Text(widget.message, style: const TextStyle(color: Color(0xFFF8FAFC), fontSize: 14, fontWeight: FontWeight.w500))),
                      GestureDetector(
                        onTap: widget.onDismiss,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), shape: BoxShape.circle),
                          child: const Icon(Icons.close_rounded, color: Colors.white, size: 16),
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
                          valueColor: AlwaysStoppedAnimation<Color>(_isPaused ? Colors.white.withOpacity(0.5) : color),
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