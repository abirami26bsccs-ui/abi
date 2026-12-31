import 'package:flutter/material.dart';

import '../features/home/presentation/home_page.dart';
import 'theme/app_theme.dart';

class SelfcareQuestApp extends StatelessWidget {
  const SelfcareQuestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Selfcare Quest',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const HomePage(),
    );
  }
}
