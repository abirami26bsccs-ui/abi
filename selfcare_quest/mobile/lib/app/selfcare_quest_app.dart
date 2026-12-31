import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/application/selfcare_controller.dart';
import '../features/shell/presentation/main_shell.dart';
import 'theme/app_theme.dart';

class SelfcareQuestApp extends StatefulWidget {
  const SelfcareQuestApp({required this.controller, super.key});

  final SelfcareController controller;

  @override
  State<SelfcareQuestApp> createState() => _SelfcareQuestAppState();
}

class _SelfcareQuestAppState extends State<SelfcareQuestApp> {
  late Future<void> _startup;

  @override
  void initState() {
    super.initState();
    _startup = widget.controller.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: widget.controller,
      child: MaterialApp(
        title: 'Selfcare Quest',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.light,
        home: FutureBuilder<void>(
          future: _startup,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _StartupError(
                error: snapshot.error!,
                onRetry: () => setState(
                  () => _startup = widget.controller.initialize(),
                ),
              );
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return const _StartupScreen();
            }
            return const MainShell();
          },
        ),
      ),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 18),
            Text('Getting your self-care space ready…'),
          ],
        ),
      ),
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 44,
                color: AppTheme.lavender,
              ),
              const SizedBox(height: 14),
              Text(
                'Your saved space could not be opened.',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                error.toString(),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
