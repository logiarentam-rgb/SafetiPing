import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../main.dart';
import '../auth/signup_screen.dart';

// ── Profile data helpers ─────────────────────────────────────────────

// Parses user_237XXXXXXXXX@safetiding.auth → "+237 XXX XXX XXX"
String _profilePhone(String? email) {
  if (email == null) return '';
  final m = RegExp(r'user_237(\d+)@').firstMatch(email);
  if (m == null) return '';
  final d = m.group(1) ?? '';
  if (d.length == 9)
    return '+237 ${d.substring(0, 3)} ${d.substring(3, 6)} ${d.substring(6)}';
  return '+237 $d';
}

String _initials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) return '?';
  if (words.length == 1) return words[0][0].toUpperCase();
  return '${words[0][0]}${words[1][0]}'.toUpperCase();
}

// ─────────────────────────────────────────────────────────────────────

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  String _fullName = '';

  @override
  void initState() {
    super.initState();
    _fetchProfileName();
  }

  Future<void> _fetchProfileName() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('full_name')
          .eq('id', userId)
          .single();
      if (mounted) {
        setState(() {
          _fullName = (data['full_name'] as String? ?? '').trim();
        });
      }
    } catch (_) {}
  }

  Future<void> _switchTheme(bool isDark) async {
    isDarkMode.value = isDark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', isDark);
  }

  Future<void> _toggleLanguage(String currentLang) async {
    final newLang = currentLang == 'en' ? 'fr' : 'en';
    appLanguage.value = newLang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_lang', newLang);
  }

  Future<void> _handleSignOut(BuildContext context) async {
    await Supabase.instance.client.auth.signOut();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SignupScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, currentLang, child) {
        final bool isEnglish = currentLang == 'en';

        return ValueListenableBuilder<bool>(
          valueListenable: isDarkMode,
          builder: (context, isDark, child) {
            // --- DYNAMIC COLOR PALETTE ---
            final Color scaffoldBg = isDark
                ? const Color(0xFF121212)
                : const Color(0xFFF3F4F6);
            final Color cardBg = isDark
                ? const Color(0xFF1C1C1E)
                : Colors.white;
            final Color primaryText = isDark
                ? Colors.white
                : const Color(0xFF111827);
            final Color secondaryText = isDark
                ? const Color(0xFF9CA3AF)
                : const Color(0xFF6B7280);
            final Color accentColor = isDark
                ? const Color(0xFFD4FF00)
                : const Color(0xFF2563EB);
            final Color dividerColor = isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.05);

            final user = Supabase.instance.client.auth.currentUser;
            final String name = _fullName.isNotEmpty ? _fullName : 'User';
            final String phone = _profilePhone(user?.email);

            return Container(
              color: scaffoldBg,
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ).copyWith(bottom: 120),
                  child: Column(
                    children: [
                      // --- HEADER ---
                      Text(
                        isEnglish ? "Settings" : "Paramètres",
                        style: TextStyle(
                          color: primaryText,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 30),

                      // --- 1. PROFILE CARD ---
                      _SettingsGroup(
                        cardBg: cardBg,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Row(
                              children: [
                                // Initials avatar — brand gradient, no network image
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF60A5FA),
                                        Color(0xFF2563EB),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      _initials(name),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: TextStyle(
                                          color: primaryText,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        phone,
                                        style: TextStyle(
                                          color: secondaryText,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  CupertinoIcons.chevron_right,
                                  color: secondaryText,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // --- 2. NOTIFICATIONS & GENERAL ---
                      _SettingsGroup(
                        cardBg: cardBg,
                        children: [
                          _SettingsRow(
                            icon: CupertinoIcons.bell,
                            title: isEnglish
                                ? "Pause notifications"
                                : "Suspendre les notifications",
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            trailing: CupertinoSwitch(
                              value: true, // Placeholder
                              activeColor: accentColor,
                              onChanged: (val) {},
                            ),
                          ),
                          _buildDivider(dividerColor),
                          _SettingsRow(
                            icon: CupertinoIcons.settings,
                            title: isEnglish
                                ? "General settings"
                                : "Paramètres généraux",
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            trailing: Icon(
                              CupertinoIcons.chevron_right,
                              color: secondaryText,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // --- 3. PREFERENCES (THEME & LANGUAGE) ---
                      _SettingsGroup(
                        cardBg: cardBg,
                        children: [
                          _SettingsRow(
                            icon: CupertinoIcons.moon,
                            title: isEnglish ? "Dark mode" : "Mode sombre",
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            trailing: CupertinoSwitch(
                              value: isDark,
                              activeColor: isDark ? Colors.white : accentColor,
                              thumbColor: isDark ? Colors.black : Colors.white,
                              trackColor: isDark
                                  ? const Color(0xFF374151)
                                  : const Color(0xFFE5E7EB),
                              onChanged: (val) => _switchTheme(val),
                            ),
                          ),
                          _buildDivider(dividerColor),
                          GestureDetector(
                            onTap: () => _toggleLanguage(currentLang),
                            behavior: HitTestBehavior.opaque,
                            child: _SettingsRow(
                              icon: CupertinoIcons.globe,
                              title: isEnglish ? "Language" : "Langue",
                              primaryText: primaryText,
                              secondaryText: secondaryText,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    currentLang.toUpperCase(),
                                    style: TextStyle(
                                      color: secondaryText,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    CupertinoIcons.chevron_right,
                                    color: secondaryText,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _buildDivider(dividerColor),
                          _SettingsRow(
                            icon: CupertinoIcons.person_2,
                            title: isEnglish ? "My Contacts" : "Mes Contacts",
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            trailing: Icon(
                              CupertinoIcons.chevron_right,
                              color: secondaryText,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // --- 4. HELP & LEGAL ---
                      _SettingsGroup(
                        cardBg: cardBg,
                        children: [
                          _SettingsRow(
                            icon: CupertinoIcons.question_circle,
                            title: "FAQ",
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            trailing: Icon(
                              CupertinoIcons.chevron_right,
                              color: secondaryText,
                              size: 20,
                            ),
                          ),
                          _buildDivider(dividerColor),
                          _SettingsRow(
                            icon: CupertinoIcons.info_circle,
                            title: isEnglish
                                ? "Terms of service"
                                : "Conditions d'utilisation",
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            trailing: Icon(
                              CupertinoIcons.chevron_right,
                              color: secondaryText,
                              size: 20,
                            ),
                          ),
                          _buildDivider(dividerColor),
                          _SettingsRow(
                            icon: CupertinoIcons.doc_text,
                            title: isEnglish
                                ? "User policy"
                                : "Politique utilisateur",
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                            trailing: Icon(
                              CupertinoIcons.chevron_right,
                              color: secondaryText,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),

                      // --- LOGOUT BUTTON ---
                      GestureDetector(
                        onTap: () => _handleSignOut(context),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                CupertinoIcons.square_arrow_right,
                                color: Color(0xFFEF4444),
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isEnglish ? "Log Out" : "Se Déconnecter",
                                style: const TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDivider(Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 40, top: 4, bottom: 4),
      child: Divider(color: color, thickness: 1, height: 1),
    );
  }
}

// --- REUSABLE WIDGETS FOR THIS SPECIFIC LAYOUT ---

class _SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  final Color cardBg;

  const _SettingsGroup({required this.children, required this.cardBg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color primaryText;
  final Color secondaryText;
  final Widget trailing;

  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.primaryText,
    required this.secondaryText,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, color: secondaryText, size: 22),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: primaryText,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}
