import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';

import 'core/display_mode_service.dart';
import 'state/auth_controller.dart';
import 'state/controller_providers.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/login_screen.dart';
import 'ui/theme/app_dimens.dart';
import 'ui/theme/app_theme.dart';
import 'ui/util/app_localizations.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android) {
    MediaKit.ensureInitialized();
  }
  runApp(const ProviderScope(child: RespApp()));
}

class RespApp extends ConsumerStatefulWidget {
  const RespApp({super.key});

  @override
  ConsumerState<RespApp> createState() => _RespAppState();
}

class _RespAppState extends ConsumerState<RespApp> {
  @override
  void initState() {
    super.initState();
    unawaited(DisplayModeService.preferHighRefreshRate());
  }

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        final lightScheme = lightDynamic?.harmonized();
        final darkScheme = darkDynamic?.harmonized();
        return MaterialApp(
          title: '响应',
          debugShowCheckedModeBanner: false,
          locale: appLocale,
          supportedLocales: appSupportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: AppTheme.light(lightScheme),
          darkTheme: AppTheme.dark(darkScheme),
          themeMode: ThemeMode.system,
          home: const _AuthGate(),
        );
      },
    );
  }
}

/// 仅依赖认证状态在启动 / 登录 / 主界面之间切换；其余高频通知不会触达此处，
/// 故 [MaterialApp] 只构建一次，避免随会话状态全树重建。
class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        return switch (auth.authStatus) {
          AuthStatus.restoring => const _SplashScreen(),
          AuthStatus.signedIn => const HomeScreen(),
          AuthStatus.signingIn ||
          AuthStatus.signedOut ||
          AuthStatus.failed => const LoginScreen(),
        };
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primaryContainer,
              ),
              child: Text(
                '响',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              '响应',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SizedBox.square(
              dimension: AppIconSize.lg,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}
