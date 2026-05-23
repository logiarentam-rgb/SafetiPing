import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../main.dart';

// ── MODEL (mirrors trusted_contacts Supabase table) ──────────────────
class _NetContact {
  final String id;
  final String name;
  final String phone;

  _NetContact({required this.id, required this.name, required this.phone});

  factory _NetContact.fromRow(Map<String, dynamic> r) => _NetContact(
        id: r['id'].toString(),
        name: (r['contact_name'] as String?) ?? '',
        phone: (r['phone_number'] as String?) ?? '',
      );
}

// ── HELPERS ───────────────────────────────────────────────────────────

String _initials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) return '?';
  if (words.length == 1) return words[0][0].toUpperCase();
  return '${words[0][0]}${words[1][0]}'.toUpperCase();
}

Color _avatarColor(String name) {
  const palette = [
    Color(0xFF60A5FA), Color(0xFF34D399), Color(0xFFF59E0B),
    Color(0xFFA78BFA), Color(0xFFF87171), Color(0xFF38BDF8),
    Color(0xFFFB7185), Color(0xFF4ADE80),
  ];
  if (name.isEmpty) return palette[0];
  return palette[name.codeUnitAt(0) % palette.length];
}

// Strip to the 9 core Cameroon digits for comparison
String _normalizePhone(String phone) {
  String d = phone.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00237')) d = d.substring(5);
  if (d.startsWith('237'))   d = d.substring(3);
  return d;
}

// =====================================================================
//  NETWORK TAB
// =====================================================================
class NetworkTab extends StatefulWidget {
  const NetworkTab({super.key});

  @override
  State<NetworkTab> createState() => _NetworkTabState();
}

class _NetworkTabState extends State<NetworkTab> with TickerProviderStateMixin {
  List<_NetContact> _contacts = [];
  bool _isLoading = true;

  OverlayEntry?          _overlayEntry;
  AnimationController?   _alertCtrl;

  @override
  void initState() {
    super.initState();
    _fetchContacts();
  }

  @override
  void dispose() {
    _alertCtrl?.dispose();
    _overlayEntry?.remove();
    super.dispose();
  }

  // ── DATA ─────────────────────────────────────────────────────────────

  Future<void> _fetchContacts() async {
    setState(() => _isLoading = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) { setState(() => _isLoading = false); return; }

      final data = await Supabase.instance.client
          .from('trusted_contacts')
          .select()
          .eq('user_id', user.id)
          .order('contact_name', ascending: true);

      setState(() {
        _contacts = (data as List).map((r) => _NetContact.fromRow(r)).toList();
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
      _alert(
        appLanguage.value == 'en' ? 'Failed to load contacts' : 'Chargement échoué',
        isError: true,
      );
    }
  }

  Future<void> _removeContact(_NetContact c) async {
    final bool isEnglish = appLanguage.value == 'en';
    try {
      await Supabase.instance.client
          .from('trusted_contacts')
          .delete()
          .eq('id', c.id);
      setState(() => _contacts.removeWhere((x) => x.id == c.id));
      _alert(isEnglish ? '${c.name} removed from your network' : '${c.name} retiré de votre réseau');
    } catch (_) {
      _alert(isEnglish ? 'Could not remove contact' : 'Suppression échouée', isError: true);
    }
  }

  // ── CUSTOM ALERT (same style as login/signup, but theme-aware) ───────

  void _alert(String message, {bool isError = false}) {
    if (!mounted) return;

    _overlayEntry?.remove();
    _overlayEntry = null;
    _alertCtrl?.stop();
    _alertCtrl?.dispose();

    _alertCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 5));
    _alertCtrl!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 150), () {
          _overlayEntry?.remove();
          _overlayEntry = null;
        });
      }
    });

    _overlayEntry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 15,
        left: 20, right: 20,
        child: Material(
          color: Colors.transparent,
          child: _CustomAlert(
            message: message,
            isError: isError,
            isDark: isDarkMode.value,
            controller: _alertCtrl!,
            onDismiss: () { _overlayEntry?.remove(); _overlayEntry = null; },
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
    _alertCtrl!.forward();
  }

  // ── MODAL ────────────────────────────────────────────────────────────

  void _openAddModal(bool isDark, bool isEnglish) {
    // Build a set of already-stored normalized phone digits for dedup
    final existingPhones = _contacts.map((c) => _normalizePhone(c.phone)).toSet();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddContactModal(
        isDark: isDark,
        isEnglish: isEnglish,
        existingPhones: existingPhones,
        onSaved: (count) {
          _fetchContacts();
          _alert(isEnglish
              ? "$count contact${count == 1 ? '' : 's'} added & WhatsApp invite sent!"
              : "$count contact${count == 1 ? '' : 's'} ajouté${count == 1 ? '' : 's'} & invitation envoyée !");
        },
      ),
    );
  }

  // ── BUILD ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, lang, _) {
        final bool isEnglish = lang == 'en';

        return ValueListenableBuilder<bool>(
          valueListenable: isDarkMode,
          builder: (context, isDark, _) {
            final Color bg           = isDark ? const Color(0xFF0D1117) : const Color(0xFFF1F5F9);
            final Color primaryText  = isDark ? Colors.white            : const Color(0xFF111827);
            final Color secondaryText = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);

            return Scaffold(
              backgroundColor: bg,
              body: Stack(
                children: [
                  Positioned(top: -80, right: -60,
                      child: _Orb(color: const Color(0xFF2563EB).withValues(alpha: 0.12), size: 300)),
                  Positioned(bottom: -60, left: -80,
                      child: _Orb(color: const Color(0xFF60A5FA).withValues(alpha: 0.08), size: 260)),
                  Positioned.fill(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
                      child: Container(color: Colors.transparent),
                    ),
                  ),

                  SafeArea(
                    child: Column(
                      children: [
                        // ── HEADER ──────────────────────────────────────
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isEnglish ? "My Network" : "Mon Réseau",
                                      style: TextStyle(
                                        color: primaryText, fontSize: 28,
                                        fontWeight: FontWeight.bold, letterSpacing: -0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _isLoading
                                          ? '…'
                                          : isEnglish
                                              ? "${_contacts.length} trusted contact${_contacts.length == 1 ? '' : 's'}"
                                              : "${_contacts.length} contact${_contacts.length == 1 ? '' : 's'} de confiance",
                                      style: TextStyle(color: secondaryText, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              GestureDetector(
                                onTap: () => _openAddModal(isDark, isEnglish),
                                child: Container(
                                  width: 44, height: 44,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                        colors: [Color(0xFF60A5FA), Color(0xFF2563EB)]),
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [BoxShadow(
                                        color: const Color(0xFF2563EB).withValues(alpha: 0.4),
                                        blurRadius: 12, offset: const Offset(0, 4))],
                                  ),
                                  child: const Icon(CupertinoIcons.person_badge_plus,
                                      color: Colors.white, size: 20),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // ── LIST ────────────────────────────────────────
                        Expanded(
                          child: _isLoading
                              ? const Center(
                                  child: CircularProgressIndicator(color: Color(0xFF60A5FA)))
                              : _contacts.isEmpty
                                  ? _EmptyState(
                                      isDark: isDark, isEnglish: isEnglish,
                                      primaryText: primaryText, secondaryText: secondaryText,
                                      onAdd: () => _openAddModal(isDark, isEnglish),
                                    )
                                  : RefreshIndicator(
                                      onRefresh: _fetchContacts,
                                      color: const Color(0xFF60A5FA),
                                      child: ListView.builder(
                                        padding: const EdgeInsets.only(bottom: 120),
                                        itemCount: _contacts.length,
                                        itemBuilder: (context, i) => _ContactCard(
                                          contact: _contacts[i],
                                          isDark: isDark,
                                          isEnglish: isEnglish,
                                          primaryText: primaryText,
                                          secondaryText: secondaryText,
                                          onRemove: () => _removeContact(_contacts[i]),
                                        ),
                                      ),
                                    ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// =====================================================================
//  CONTACT CARD
// =====================================================================
class _ContactCard extends StatelessWidget {
  final _NetContact contact;
  final bool isDark;
  final bool isEnglish;
  final Color primaryText;
  final Color secondaryText;
  final VoidCallback onRemove;

  const _ContactCard({
    required this.contact, required this.isDark, required this.isEnglish,
    required this.primaryText, required this.secondaryText, required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final color = _avatarColor(contact.name);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.045) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
        ),
        boxShadow: isDark ? [] : [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 3))
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [color, color.withValues(alpha: 0.65)],
                begin: Alignment.topLeft, end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: Text(_initials(contact.name),
                  style: const TextStyle(color: Colors.white, fontSize: 17,
                      fontWeight: FontWeight.bold, letterSpacing: 0.5)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(contact.name,
                    style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text(contact.phone,
                    style: TextStyle(color: secondaryText, fontSize: 13),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _confirmRemove(context),
            child: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(CupertinoIcons.trash, color: Color(0xFFEF4444), size: 16),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmRemove(BuildContext context) {
    showCupertinoDialog(
      context: context,
      builder: (_) => CupertinoAlertDialog(
        title: Text(isEnglish ? "Remove Contact?" : "Retirer le contact ?"),
        content: Text(isEnglish
            ? "Remove ${contact.name} from your trusted network?"
            : "Retirer ${contact.name} de votre réseau de confiance ?"),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: Text(isEnglish ? "Cancel" : "Annuler"),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () { Navigator.pop(context); onRemove(); },
            child: Text(isEnglish ? "Remove" : "Retirer"),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
//  ADD CONTACT MODAL
// =====================================================================
class _AddContactModal extends StatefulWidget {
  final bool isDark;
  final bool isEnglish;
  final Set<String> existingPhones; // normalized 9-digit cores already saved
  final void Function(int count) onSaved;

  const _AddContactModal({
    required this.isDark, required this.isEnglish,
    required this.existingPhones, required this.onSaved,
  });

  @override
  State<_AddContactModal> createState() => _AddContactModalState();
}

class _AddContactModalState extends State<_AddContactModal>
    with TickerProviderStateMixin {

  bool _isFetching = true;
  bool _isSaving   = false;
  List<Contact> _allContacts = [];
  List<Contact> _displayed   = [];
  final List<Map<String, String>> _selected = [];
  final TextEditingController _search = TextEditingController();

  OverlayEntry?        _overlayEntry;
  AnimationController? _alertCtrl;

  @override
  void initState() {
    super.initState();
    _loadDeviceContacts();
    _search.addListener(_filter);
  }

  @override
  void dispose() {
    _search.dispose();
    _alertCtrl?.dispose();
    _overlayEntry?.remove();
    super.dispose();
  }

  // ── ALERT ────────────────────────────────────────────────────────────

  void _alert(String message, {bool isError = true}) {
    if (!mounted) return;

    _overlayEntry?.remove();
    _overlayEntry = null;
    _alertCtrl?.stop();
    _alertCtrl?.dispose();

    _alertCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 5));
    _alertCtrl!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 150), () {
          _overlayEntry?.remove();
          _overlayEntry = null;
        });
      }
    });

    _overlayEntry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 15,
        left: 20, right: 20,
        child: Material(
          color: Colors.transparent,
          child: _CustomAlert(
            message: message,
            isError: isError,
            isDark: widget.isDark,
            controller: _alertCtrl!,
            onDismiss: () { _overlayEntry?.remove(); _overlayEntry = null; },
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
    _alertCtrl!.forward();
  }

  // ── CONTACTS ─────────────────────────────────────────────────────────

  Future<void> _loadDeviceContacts() async {
    if (!await Permission.contacts.request().isGranted) {
      setState(() => _isFetching = false);
      _alert(widget.isEnglish
          ? 'Contact permission denied. Enable it in Settings.'
          : 'Permission refusée. Activez-la dans les Paramètres.');
      return;
    }
    try {
      final contacts = await FlutterContacts.getAll(
          properties: {ContactProperty.name, ContactProperty.phone});
      final withPhones = contacts.where((c) => c.phones.isNotEmpty).toList();
      setState(() {
        _allContacts = withPhones;
        _displayed   = withPhones;
        _isFetching  = false;
      });
    } catch (_) {
      setState(() => _isFetching = false);
    }
  }

  void _filter() {
    final q = _search.text.toLowerCase().trim();
    setState(() {
      _displayed = q.isEmpty
          ? _allContacts
          : _allContacts.where((c) {
              final name  = (c.displayName ?? '').toLowerCase();
              final phone = c.phones.isNotEmpty ? c.phones.first.number : '';
              return name.contains(q) || phone.contains(q);
            }).toList();
    });
  }

  String? _validPhone(Contact c) {
    for (var p in c.phones) {
      String d = p.number.replaceAll(RegExp(r'\D'), '');
      if (d.startsWith('00237')) d = d.substring(5);
      if (d.startsWith('237'))   d = d.substring(3);
      if (d.length == 9 && RegExp(r'^6[2456789]\d{7}$').hasMatch(d)) {
        return '(+237) $d';
      }
    }
    return null;
  }

  void _toggle(Contact c) {
    final String name = c.displayName ?? '';
    final existingIdx = _selected.indexWhere((s) => s['name'] == name);

    // Deselect if already in our pick list
    if (existingIdx >= 0) {
      setState(() => _selected.removeAt(existingIdx));
      return;
    }

    // Validate phone
    final phone = _validPhone(c);
    if (phone == null) {
      _alert(widget.isEnglish
          ? 'No valid Cameroon number found for $name'
          : 'Aucun numéro camerounais valide pour $name');
      return;
    }

    // Duplicate guard — already saved in Supabase
    final normalized = _normalizePhone(phone);
    if (widget.existingPhones.contains(normalized)) {
      _alert(widget.isEnglish
          ? '$name is already in your trusted network'
          : '$name est déjà dans votre réseau de confiance');
      return;
    }

    setState(() => _selected.add({'name': name, 'phone': phone}));
  }

  bool _isAlreadySaved(Contact c) {
    final phone = _validPhone(c);
    if (phone == null) return false;
    return widget.existingPhones.contains(_normalizePhone(phone));
  }

  Future<void> _save() async {
    if (_selected.isEmpty) return;
    setState(() => _isSaving = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;

      await Supabase.instance.client.from('trusted_contacts').insert(
        _selected.map((s) => {
          'user_id': user.id,
          'contact_name': s['name'],
          'phone_number': s['phone'],
        }).toList(),
      );

      final count = _selected.length;
      if (!mounted) return;
      Navigator.pop(context);
      widget.onSaved(count);
    } on PostgrestException catch (e) {
      _alert('DB Error: ${e.message}');
    } catch (e) {
      _alert(widget.isEnglish ? 'An error occurred' : 'Une erreur est survenue');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color bg        = widget.isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final Color primary   = widget.isDark ? Colors.white            : const Color(0xFF111827);
    final Color secondary = widget.isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);
    final Color fieldBg   = widget.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.04);

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              width: 38, height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 16),
              decoration: BoxDecoration(
                color: widget.isDark
                    ? Colors.white.withValues(alpha: 0.15)
                    : Colors.black.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Title row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isEnglish ? "Add to Network" : "Ajouter au Réseau",
                          style: TextStyle(color: primary, fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.isEnglish
                              ? "Pick contacts from your phone"
                              : "Choisissez des contacts de votre téléphone",
                          style: TextStyle(color: secondary, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  if (_selected.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF60A5FA).withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        "${_selected.length} ${widget.isEnglish ? 'selected' : 'sélectionné${_selected.length > 1 ? 's' : ''}'}",
                        style: const TextStyle(
                            color: Color(0xFF60A5FA), fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Search bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: fieldBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: widget.isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                child: TextField(
                  controller: _search,
                  style: TextStyle(color: primary, fontSize: 15),
                  decoration: InputDecoration(
                    hintText: widget.isEnglish
                        ? "Search name or number…"
                        : "Rechercher nom ou numéro…",
                    hintStyle: TextStyle(color: secondary.withValues(alpha: 0.6), fontSize: 15),
                    prefixIcon: Icon(Icons.search_rounded, color: secondary, size: 20),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Contact list
            Expanded(
              child: _isFetching
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF60A5FA)))
                  : _displayed.isEmpty
                      ? Center(child: Text(
                          widget.isEnglish ? "No contacts found." : "Aucun contact trouvé.",
                          style: TextStyle(color: secondary)))
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.only(top: 4, bottom: 100),
                          itemCount: _displayed.length,
                          itemBuilder: (context, i) {
                            final c         = _displayed[i];
                            final String name  = c.displayName ?? '';
                            final String phone = c.phones.isNotEmpty ? c.phones.first.number : '';
                            final bool isSelected  = _selected.any((s) => s['name'] == name);
                            final bool alreadySaved = _isAlreadySaved(c);
                            final Color color = _avatarColor(name);

                            return Opacity(
                              opacity: alreadySaved ? 0.45 : 1.0,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 4),
                                leading: Container(
                                  width: 44, height: 44,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: isSelected
                                        ? const LinearGradient(colors: [Color(0xFF60A5FA), Color(0xFF2563EB)])
                                        : LinearGradient(colors: [color, color.withValues(alpha: 0.65)]),
                                  ),
                                  child: Center(
                                    child: Text(_initials(name),
                                        style: const TextStyle(color: Colors.white,
                                            fontSize: 15, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(name,
                                          style: TextStyle(color: primary, fontWeight: FontWeight.w500)),
                                    ),
                                    if (alreadySaved)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          widget.isEnglish ? "Added" : "Ajouté",
                                          style: const TextStyle(
                                              color: Color(0xFF22C55E), fontSize: 11,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                  ],
                                ),
                                subtitle: Text(phone,
                                    style: TextStyle(
                                        color: secondary.withValues(alpha: 0.75), fontSize: 13)),
                                trailing: alreadySaved
                                    ? const Icon(Icons.check_circle_rounded,
                                        color: Color(0xFF22C55E), size: 22)
                                    : isSelected
                                        ? const Icon(Icons.check_circle_rounded,
                                            color: Color(0xFF60A5FA))
                                        : Icon(Icons.circle_outlined,
                                            color: secondary.withValues(alpha: 0.3)),
                                onTap: alreadySaved ? null : () => _toggle(c),
                              ),
                            );
                          },
                        ),
            ),

            // Save CTA
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _selected.isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      key: const ValueKey('cta'),
                      padding: EdgeInsets.fromLTRB(
                          20, 10, 20, MediaQuery.of(context).padding.bottom + 16),
                      child: GestureDetector(
                        onTap: _isSaving ? null : _save,
                        child: Container(
                          width: double.infinity, height: 54,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Color(0xFF60A5FA), Color(0xFF2563EB)]),
                            borderRadius: BorderRadius.circular(27),
                            boxShadow: [BoxShadow(
                                color: const Color(0xFF2563EB).withValues(alpha: 0.4),
                                blurRadius: 15, offset: const Offset(0, 6))],
                          ),
                          child: Center(
                            child: _isSaving
                                ? const SizedBox(
                                    width: 22, height: 22,
                                    child: CircularProgressIndicator(
                                        color: Colors.white, strokeWidth: 2.5))
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.arrow_forward_rounded,
                                          color: Colors.white, size: 20),
                                      const SizedBox(width: 10),
                                      Text(
                                        widget.isEnglish
                                            ? "Add ${_selected.length} Contact${_selected.length == 1 ? '' : 's'}"
                                            : "Ajouter ${_selected.length} contact${_selected.length == 1 ? '' : 's'}",
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16),
                                      ),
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
    );
  }
}

// =====================================================================
//  CUSTOM ALERT — pausable, dismissable, theme-aware
//  Same behaviour as login/signup screens, with light-mode support
// =====================================================================
class _CustomAlert extends StatefulWidget {
  final String message;
  final bool isError;
  final bool isDark;
  final AnimationController controller;
  final VoidCallback onDismiss;

  const _CustomAlert({
    required this.message,
    required this.isError,
    required this.isDark,
    required this.controller,
    required this.onDismiss,
  });

  @override
  State<_CustomAlert> createState() => _CustomAlertState();
}

class _CustomAlertState extends State<_CustomAlert> {
  bool _isPaused = false;

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
      if (_isPaused) { widget.controller.stop(); } else { widget.controller.forward(); }
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color accent   = widget.isError ? Colors.redAccent : const Color(0xFF60A5FA);
    // Theme-aware colours
    final Color bgColor  = widget.isDark
        ? const Color(0xFF0D1117).withValues(alpha: 0.90)
        : Colors.white.withValues(alpha: 0.95);
    final Color textColor = widget.isDark ? const Color(0xFFF8FAFC) : const Color(0xFF111827);
    final Color closeBg  = widget.isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.07);
    final Color closeIcon = widget.isDark ? Colors.white : const Color(0xFF374151);
    final Color trackBg  = widget.isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.08);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Transform.translate(
        offset: Offset(0, -50 * (1 - value)),
        child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
      ),
      child: GestureDetector(
        onTap: _togglePause,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accent.withValues(alpha: 0.5), width: 1),
                boxShadow: [
                  BoxShadow(color: accent.withValues(alpha: 0.18), blurRadius: 15, offset: const Offset(0, 4)),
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
                        color: accent,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(widget.message,
                            style: TextStyle(color: textColor, fontSize: 14,
                                fontWeight: FontWeight.w500)),
                      ),
                      GestureDetector(
                        onTap: widget.onDismiss,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: closeBg, shape: BoxShape.circle),
                          child: Icon(Icons.close_rounded, color: closeIcon, size: 16),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AnimatedBuilder(
                    animation: widget.controller,
                    builder: (_, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(1.5),
                      child: LinearProgressIndicator(
                        value: 1.0 - widget.controller.value,
                        minHeight: 3,
                        backgroundColor: trackBg,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _isPaused ? accent.withValues(alpha: 0.4) : accent,
                        ),
                      ),
                    ),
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

// =====================================================================
//  SMALL HELPERS
// =====================================================================
class _Orb extends StatelessWidget {
  final Color color;
  final double size;
  const _Orb({required this.color, required this.size});

  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );
}

class _EmptyState extends StatelessWidget {
  final bool isDark;
  final bool isEnglish;
  final Color primaryText;
  final Color secondaryText;
  final VoidCallback onAdd;

  const _EmptyState({
    required this.isDark, required this.isEnglish,
    required this.primaryText, required this.secondaryText, required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.person_2_fill, size: 60,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : Colors.black.withValues(alpha: 0.1)),
            const SizedBox(height: 18),
            Text(
              isEnglish ? "Your network is empty" : "Votre réseau est vide",
              style: TextStyle(color: primaryText, fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              isEnglish
                  ? "Add trusted contacts who will be alerted in an emergency."
                  : "Ajoutez des contacts de confiance qui seront alertés en cas d'urgence.",
              style: TextStyle(color: secondaryText, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: onAdd,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFF60A5FA), Color(0xFF2563EB)]),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [BoxShadow(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                      blurRadius: 12, offset: const Offset(0, 5))],
                ),
                child: Text(
                  isEnglish ? "Add First Contact" : "Ajouter un Contact",
                  style: const TextStyle(color: Colors.white,
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
