import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photalchemy/app/app_controller.dart';
import 'package:photalchemy/app/app_shell.dart';
import 'package:photalchemy/features/auth/presentation/account_welcome_page.dart';
import 'package:photalchemy/features/intro/presentation/opening_sequence_page.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

class PhotalchemyApp extends StatelessWidget {
  const PhotalchemyApp({
    super.key,
    this.controller,
    this.showOpeningSequence = true,
    this.requireAccountOnLaunch = false,
    this.onQuit,
  });

  final AppController? controller;
  final bool showOpeningSequence;
  final bool requireAccountOnLaunch;
  final VoidCallback? onQuit;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Photalchemy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: PhotalchemyPixelColors.bgDark,
        colorScheme: const ColorScheme.dark(
          primary: PhotalchemyPixelColors.goldBright,
          onPrimary: Color(0xFF281702),
          secondary: PhotalchemyPixelColors.actionPurple,
          onSecondary: Colors.white,
          surface: PhotalchemyPixelColors.bgPanel,
          onSurface: Colors.white,
          outlineVariant: PhotalchemyPixelColors.bgFrameBorder,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: PhotalchemyPixelColors.bgPanel,
          foregroundColor: PhotalchemyPixelColors.goldBright,
          elevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: PhotalchemyPixelColors.bgPanel,
          indicatorColor: PhotalchemyPixelColors.bgFrameBorder,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: selected
                  ? PhotalchemyPixelColors.goldBright
                  : const Color(0xFFB5A9CC),
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected
                  ? PhotalchemyPixelColors.goldBright
                  : const Color(0xFFB5A9CC),
            );
          }),
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: PhotalchemyPixelColors.bgPanel,
          contentTextStyle: TextStyle(
            fontFamily: 'monospace',
            color: Colors.white,
          ),
        ),
        chipTheme: const ChipThemeData(
          backgroundColor: PhotalchemyPixelColors.bgDark,
          selectedColor: PhotalchemyPixelColors.bgFrameBorder,
          side: BorderSide(color: PhotalchemyPixelColors.bgFrameBorder),
          labelStyle: TextStyle(color: Colors.white),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: PhotalchemyPixelColors.bgDark,
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(
              color: PhotalchemyPixelColors.bgFrameBorder,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(
              color: PhotalchemyPixelColors.goldBright,
            ),
          ),
        ),
      ),
      home: _PhotalchemyRoot(
        controller: controller,
        showOpeningSequence: showOpeningSequence,
        requireAccountOnLaunch: requireAccountOnLaunch,
        onQuit: onQuit,
      ),
    );
  }
}

enum _RootScreen { menu, authGate, shell }

class _PhotalchemyRoot extends StatefulWidget {
  const _PhotalchemyRoot({
    this.controller,
    required this.showOpeningSequence,
    required this.requireAccountOnLaunch,
    this.onQuit,
  });

  final AppController? controller;
  final bool showOpeningSequence;
  final bool requireAccountOnLaunch;
  final VoidCallback? onQuit;

  @override
  State<_PhotalchemyRoot> createState() => _PhotalchemyRootState();
}

class _PhotalchemyRootState extends State<_PhotalchemyRoot> {
  late final AppController _controller;
  late final bool _ownsController;
  late _RootScreen _screen;
  bool _skipIntroOnNextMenuShow = false;
  bool _guestModeAccepted = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AppController();
    if (!widget.showOpeningSequence) {
      _screen = _RootScreen.shell;
    } else if (widget.requireAccountOnLaunch &&
        !_controller.isAuthenticated &&
        _controller.skipOpeningSequence) {
      _screen = _RootScreen.authGate;
    } else {
      _screen = _RootScreen.menu;
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _enterTab(int tabIndex) {
    _controller.selectTab(tabIndex);
    setState(() => _screen = _RootScreen.shell);
  }

  void _handleIntroFinished() {
    if (widget.requireAccountOnLaunch &&
        !_controller.isAuthenticated &&
        !_guestModeAccepted) {
      setState(() {
        _skipIntroOnNextMenuShow = true;
        _screen = _RootScreen.authGate;
      });
    }
  }

  void _continueAsGuest() {
    setState(() {
      _guestModeAccepted = true;
      _skipIntroOnNextMenuShow = true;
      _screen = _RootScreen.menu;
    });
  }

  void _openMissions() {
    _controller.openEnemySelect();
    _enterTab(2);
  }

  void _returnToMenu() {
    setState(() {
      _skipIntroOnNextMenuShow = true;
      _screen = _RootScreen.menu;
    });
  }

  Widget _buildMenu() {
    final shouldGateAfterIntro = widget.requireAccountOnLaunch &&
        !_controller.isAuthenticated &&
        !_guestModeAccepted &&
        !_skipIntroOnNextMenuShow &&
        !_controller.skipOpeningSequence;
    return OpeningSequencePage(
      skipIntro: _skipIntroOnNextMenuShow || _controller.skipOpeningSequence,
      isAuthenticated: _controller.isAuthenticated,
      displayName: _controller.displayName,
      onIntroFinished: shouldGateAfterIntro ? _handleIntroFinished : null,
      onPlayBattle: _openMissions,
      onBrewCard: () => _enterTab(0),
      onMyDeck: () => _enterTab(1),
      onOpenSettings: () => _enterTab(3),
      onQuit: widget.onQuit ?? SystemNavigator.pop,
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (_screen) {
      case _RootScreen.menu:
        return ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _buildMenu(),
        );
      case _RootScreen.authGate:
        return ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            if (_controller.isAuthenticated || _guestModeAccepted) {
              return _buildMenu();
            }
            return AccountWelcomePage(
              isAuthBusy: _controller.isAuthBusy,
              authErrorMessage: _controller.authErrorMessage,
              rememberMe: _controller.rememberMe,
              rememberedEmail: _controller.rememberedEmail,
              onSignInWithGoogle: _controller.signInWithGoogle,
              onSignInWithEmail: (email, password) =>
                  _controller.signInWithEmailAndPassword(
                email: email,
                password: password,
              ),
              onRegisterWithEmail: (email, password) =>
                  _controller.registerWithEmailAndPassword(
                email: email,
                password: password,
              ),
              onResetPassword: _controller.sendPasswordResetEmail,
              onToggleRememberMe: _controller.setRememberMe,
              onContinueAsGuest: _continueAsGuest,
            );
          },
        );
      case _RootScreen.shell:
        return AppShell(
          controller: _controller,
          onReturnToMenu: widget.showOpeningSequence ? _returnToMenu : null,
          onOpenMissions: widget.showOpeningSequence ? _openMissions : null,
        );
    }
  }
}
