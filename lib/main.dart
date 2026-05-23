import 'dart:ui' as ui; 
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart'; 
import 'screens/bootloader_screen.dart'; 

// 🚀 THE GLOBAL LISTENERS
// Because these are outside the class, ANY file in your app can import main.dart
// and instantly read or listen to appLanguage.value or isDarkMode.value!
final ValueNotifier<String> appLanguage = ValueNotifier<String>('en');
final ValueNotifier<bool> isDarkMode = ValueNotifier<bool>(true); // 🚀 Added Theme State

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize local storage
  await Hive.initFlutter();
  await Hive.openBox('safetiding_local'); 

  // 🚀 2. CAPTURE & SET GLOBAL PREFERENCES BEFORE THE APP BOOTS
  final prefs = await SharedPreferences.getInstance();
  
  // --- Setup Language ---
  String? savedLang = prefs.getString('user_lang');
  if (savedLang == null) {
    // Read device system language
    final String deviceLang = ui.PlatformDispatcher.instance.locale.languageCode;
    // If the phone is French, default to 'fr', otherwise default to 'en'
    savedLang = (deviceLang == 'fr') ? 'fr' : 'en';
    await prefs.setString('user_lang', savedLang);
  }
  // Set the global listener to the confirmed language immediately
  appLanguage.value = savedLang;

  // --- Setup Theme ---
  bool? savedTheme = prefs.getBool('is_dark_mode');
  if (savedTheme == null) {
    // Default to dark mode if never set
    savedTheme = true;
    await prefs.setBool('is_dark_mode', true);
  }
  // Set the global listener to the confirmed theme immediately
  isDarkMode.value = savedTheme;

  // 3. THIS IS WHERE FLUTTER CONNECTS TO SUPABASE
  await Supabase.initialize(
    url: 'https://feqxjkyhayxnuczxyapj.supabase.co', 
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImZlcXhqa3loYXl4bnVjenh5YXBqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzc4ODgxNDMsImV4cCI6MjA5MzQ2NDE0M30.zrJVAbkh_kMfzg9Z1kMAuDFCfndH5I5pDXxu8LcRqjk', 
  );

  runApp(const SafetiDingApp());
}

class SafetiDingApp extends StatelessWidget {
  const SafetiDingApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 🚀 LISTEN TO GLOBAL THEME INSTANTLY
    return ValueListenableBuilder<bool>(
      valueListenable: isDarkMode,
      builder: (context, isDark, child) {
        return MaterialApp(
          title: 'SafetiDing',
          debugShowCheckedModeBanner: false,
          theme: isDark
              ? ThemeData(
                  brightness: Brightness.dark,
                  scaffoldBackgroundColor: const Color(0xFF0D1117), // Sleek dark mode bg
                  colorScheme: const ColorScheme.dark(
                    primary: Color(0xFF60A5FA), // Accent Blue
                    error: Colors.redAccent,   
                  ),
                  fontFamily: 'Roboto',
                )
              : ThemeData(
                  brightness: Brightness.light,
                  scaffoldBackgroundColor: const Color(0xFFF1F5F9), // Crisp slate light bg
                  colorScheme: const ColorScheme.light(
                    primary: Color(0xFF2563EB), // Darker accent blue for contrast
                    error: Colors.redAccent,   
                  ),
                  fontFamily: 'Roboto',
                ),
          // App starts at the Bootloader
          home: const BootloaderScreen(),
        );
      },
    );
  }
}