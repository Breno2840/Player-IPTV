import 'package:flutter/material.dart';
import 'screens/channel_list_screen.dart';
import 'screens/setup_screen.dart';
import 'services/settings_service.dart';

void main() => runApp(const PlayerIptvApp());

class PlayerIptvApp extends StatelessWidget {
  const PlayerIptvApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Player IPTV',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7657E8), brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF101018),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF101018), centerTitle: false),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: const Color(0xFF1B1B27),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF303040))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF7657E8), width: 1.5)),
      ),
      cardTheme: CardThemeData(color: const Color(0xFF1A1A25), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    ),
    home: const _EntryGate(),
  );
}

class _EntryGate extends StatelessWidget {
  const _EntryGate();
  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: SettingsService.readBaseUrl(),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Scaffold(body: Center(child: CircularProgressIndicator()));
      return snapshot.data == null || snapshot.data!.isEmpty ? const SetupScreen() : const ChannelListScreen();
    },
  );
}
