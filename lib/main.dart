import 'dart:async';

import 'app/modules/sync/services/spaces.dart'
    show Spaces, widgetVisibilityProvider;

import 'package:shared_preferences/shared_preferences.dart';

import 'app/modules/sync/views/password_reset.dart';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart'
    show kDebugMode, kIsWeb, defaultTargetPlatform;

import 'app/components/custom_snackbar.dart';

import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:flutter/services.dart';

import 'app/data/local/backup_service.dart';
import 'app/data/local/calendar_database.dart';
import 'app/data/local/my_shared_pref.dart';
import 'app/data/local/recovery_manifest_store.dart';
import 'app/data/local/recovery_service.dart';
import 'app/data/local/task_database.dart';
import 'app/bootstrap/bootstrap_root.dart';
import 'app/bootstrap/startup_sequence.dart';
import 'app/modules/recovery/recovery_entry_screen.dart';
import 'app/modules/ajustes/views/pages/util/notifications/notifications.dart';
import 'app/modules/notas/services/notificaciones_service.dart';
import 'app/modules/sync/services/supabase_sync_service.dart';
import 'app/modules/calendario_sistema/services/system_calendar_service.dart';

import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'app/routes/app_router.dart';
import 'config/theme/my_theme.dart';
import 'config/theme/theme_provider.dart';
import 'config/translations/localization_service.dart';
import 'firebase_options.dart';
import 'config/supabase_config.dart';

import 'package:intl/date_symbol_data_local.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb && Uri.base.queryParameters['recuperar'] == '1') {
    runApp(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: PasswordReset(),
      ),
    );
    return;
  }

  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
  }
  runApp(
    BootstrapRoot(
      initialize: _initializeBeforeApp,
      applicationBuilder: () => ProviderScope(child: buildApp()),
      recoveryBuilder: _buildStartupFailure,
    ),
  );
}

Future<RecoveryService> _createRecoveryService() async {
  final manifestStore = await createRecoveryManifestStore();
  final factory = kIsWeb ? databaseFactoryFfiWeb : databaseFactory;
  return RecoveryService(
    databaseFactory: factory,
    pathResolver: () async => RecoveryDatabasePaths(
      calendarTargetPath: await CalendarioDB().databasePath(),
      notesTargetPath: await NotasDB().databasePath(),
    ),
    manifestStore: manifestStore,
  );
}

Future<void> _initializeBeforeApp() async {
  await runPreProviderStartup(
    replayExternalManifest: () async {
      final recovery = await _createRecoveryService();
      await recovery.replayPendingManifest();
    },
    recoverLegacyJournal: AppBackupService.recoverPendingRestore,
    initializeNotifications: () async {
      await Notifications.instance.init();
      await NotificacionesService.instance.inicializar();
    },
    initializeMemory: initMemory,
    initializeDateFormatting: () async {
      await initializeDateFormatting('es_ES');
    },
  );

  // The Firebase web SDK may never finish loading on a disconnected device.
  if (kIsWeb) {
    unawaited(_initializeOptionalFirebase());
  } else {
    await _initializeOptionalFirebase();
  }

  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );
    supabaseInitialized = true;
    unawaited(
      SupabaseSyncService.instance.startIfLinked().then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          if (kDebugMode) {
            debugPrint(
              '[SUPABASE SYNC] Reanudación pendiente: ${error.runtimeType}',
            );
          }
        },
      ),
    );
    // Auto-importación opcional del calendario del sistema (no-op si
    // está desactivada o sin permiso).
    unawaited(
      SystemCalendarService.tryAutoImport().then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('[CALENDARIO SISTEMA] Auto-importación omitida: $error');
          debugPrintStack(stackTrace: stackTrace);
        },
      ),
    );
  } catch (error) {
    supabaseInitialized = false;
    if (kDebugMode) {
      debugPrint('[SUPABASE] Modo local: ${error.runtimeType}');
    }
  }
}

Future<void> _initializeOptionalFirebase() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (error, stackTrace) {
    debugPrint(
      '[FIREBASE] Sin servicios cloud; se mantiene el modo local: $error',
    );
    debugPrintStack(stackTrace: stackTrace);
  }
}

Widget _buildStartupFailure(
  BootstrapFailure failure,
  Future<void> Function() retry,
) => RecoveryEntryScreen(failure: failure, onRetry: retry);

Future<void> initMemory() async {
  await MySharedPref.init();
  Spaces.visibilityStore = await SharedPreferences.getInstance();
}

Widget buildApp() {
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    minTextAdapt: true,
    splitScreenMode: true,
    useInheritedMediaQuery: true,
    rebuildFactor: (old, data) => true,
    builder: (context, widget) {
      return Consumer(
        builder: (context, ref, _) {
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
            ref.watch(widgetVisibilityProvider);
          }
          final themeMode = ref.watch(themeModeProvider);
          final locale = ref.watch(localeProvider);

          return MaterialApp.router(
            scaffoldMessengerKey: CustomSnackBar.messengerKey,
            routerConfig: appRouter,
            title: 'Calendario',
            theme: MyTheme.getThemeData(isLight: true),
            darkTheme: MyTheme.getThemeData(isLight: false),
            themeMode: themeMode,
            locale: locale,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: LocalizationService.supportedLanguages.values,
            debugShowCheckedModeBanner: false,
            builder: (context, child) {
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
                return SafeArea(
                  top: false,
                  left: false,
                  right: false,
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: Theme.of(context).brightness == Brightness.light
                        ? SystemUiOverlayStyle.dark
                        : SystemUiOverlayStyle.light,
                    child: child ?? const SizedBox.shrink(),
                  ),
                );
              }
              return child ?? const SizedBox.shrink();
            },
          );
        },
      );
    },
  );
}
