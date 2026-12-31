import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app/selfcare_quest_app.dart';
import 'core/application/selfcare_controller.dart';
import 'core/config/app_config.dart';
import 'core/data/api_client.dart';
import 'core/data/api_selfcare_repository.dart';
import 'core/data/session_store.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'platform/storage/secure_session_storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final sessionExpired = ValueNotifier<int>(0);
  final sessionStore = SessionStore(
    storage: const MethodChannelSecureSessionStorage(),
  );
  final apiClient = ApiClient(
    baseUrl: AppConfig.apiBaseUrl,
    sessionStore: sessionStore,
    onSessionExpired: () => sessionExpired.value += 1,
  );
  final authRepository = AuthRepositoryImpl(apiClient);
  final selfcareRepository = ApiSelfcareRepository(apiClient);

  runApp(
    SelfcareQuestApp(
      controller: SelfcareController(selfcareRepository),
      authRepository: authRepository,
      sessionExpiredListenable: sessionExpired,
    ),
  );
}
