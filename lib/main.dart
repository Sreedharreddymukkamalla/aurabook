import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import 'screens/navigation_bar.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Supabase
  await SupabaseService.initialize();

  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Audiobook Narrator',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0E0E29),
        primaryColor: const Color(0xFF4838D1),
        fontFamily: 'Poppins',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4838D1),
          brightness: Brightness.dark,
          surface: const Color(0xFF0E0E29),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0E0E29),
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      home: const NavigationBarScreen(),
    );
  }
}
