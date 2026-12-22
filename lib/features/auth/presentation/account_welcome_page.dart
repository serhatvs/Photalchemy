import 'package:flutter/material.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

/// First-launch pixel-art account screen shown after the opening sequence when
/// the player is not yet signed in, letting them Sign In, Create Account, or
/// explicitly continue in local-save Guest Mode.
class AccountWelcomePage extends StatefulWidget {
  const AccountWelcomePage({
    super.key,
    this.isAuthBusy = false,
    this.authErrorMessage,
    this.rememberMe = true,
    this.rememberedEmail,
    this.onSignInWithGoogle,
    required this.onSignInWithEmail,
    required this.onRegisterWithEmail,
    this.onResetPassword,
    this.onToggleRememberMe,
    required this.onContinueAsGuest,
  });

  final bool isAuthBusy;
  final String? authErrorMessage;
  final bool rememberMe;
  final String? rememberedEmail;
  final VoidCallback? onSignInWithGoogle;
  final void Function(String email, String password) onSignInWithEmail;
  final void Function(String email, String password) onRegisterWithEmail;
  final ValueChanged<String>? onResetPassword;
  final ValueChanged<bool>? onToggleRememberMe;
  final VoidCallback onContinueAsGuest;

  @override
  State<AccountWelcomePage> createState() => _AccountWelcomePageState();
}

class _AccountWelcomePageState extends State<AccountWelcomePage> {
  late final TextEditingController _emailController;
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(
      text: widget.rememberedEmail ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant AccountWelcomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rememberedEmail != oldWidget.rememberedEmail &&
        widget.rememberedEmail != null &&
        _emailController.text.isEmpty) {
      _emailController.text = widget.rememberedEmail!;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PhotalchemyPixelColors.bgDark,
      body: SafeArea(
        child: Container(
          color: PhotalchemyPixelColors.bgDark,
          padding: const EdgeInsets.all(6),
          child: Container(
            decoration: BoxDecoration(
              color: PhotalchemyPixelColors.bgDark,
              border: Border.all(
                color: PhotalchemyPixelColors.bgFrameBorder,
                width: 2,
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 38).clamp(0, 2000),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: PhotalchemyPixelColors.bgPanel,
                            border: Border.all(
                              color: PhotalchemyPixelColors.goldBright,
                              width: 2,
                            ),
                          ),
                          child: const Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: PixelBitmapText(
                                'PHOTALCHEMY',
                                color: PhotalchemyPixelColors.goldBright,
                                pixelSize: 2.8,
                                letterSpacingPixels: 1,
                                outlineColor: PhotalchemyPixelColors.goldDark,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Material(
                          color: PhotalchemyPixelColors.bgPanel,
                          shape: Border.all(
                            color: PhotalchemyPixelColors.bgFrameBorder,
                            width: 1.5,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'SAVE YOUR ALCHEMIST DECK',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: PhotalchemyPixelColors.goldBright,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Sign in or create an account to save brewed characters and dungeon progress to your profile, or continue as Guest to save locally on this phone.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    color: Color(0xFFD9D0E8),
                                  ),
                                ),
                                if (widget.isAuthBusy) ...[
                                  const SizedBox(height: 10),
                                  const LinearProgressIndicator(),
                                ],
                                const SizedBox(height: 12),
                                TextField(
                                  key: const Key('welcome_email_field'),
                                  controller: _emailController,
                                  enabled: !widget.isAuthBusy,
                                  keyboardType: TextInputType.emailAddress,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 13,
                                  ),
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    hintText: 'alchemist@domain.com',
                                    prefixIcon: Icon(Icons.email_outlined),
                                    isDense: true,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  key: const Key('welcome_password_field'),
                                  controller: _passwordController,
                                  enabled: !widget.isAuthBusy,
                                  obscureText: _obscurePassword,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 13,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: 'Password (6+ chars)',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    isDense: true,
                                    suffixIcon: IconButton(
                                      key: const Key(
                                        'welcome_toggle_password_visibility',
                                      ),
                                      tooltip: _obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Expanded(
                                      child: CheckboxListTile(
                                        key: const Key(
                                          'welcome_remember_me_checkbox',
                                        ),
                                        contentPadding: EdgeInsets.zero,
                                        dense: true,
                                        controlAffinity:
                                            ListTileControlAffinity.leading,
                                        value: widget.rememberMe,
                                        onChanged: widget.isAuthBusy
                                            ? null
                                            : (val) => widget.onToggleRememberMe
                                                ?.call(val ?? true),
                                        title: const Text(
                                          'Remember me',
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (widget.onResetPassword != null)
                                      TextButton(
                                        key: const Key(
                                          'welcome_forgot_password_button',
                                        ),
                                        onPressed: widget.isAuthBusy
                                            ? null
                                            : () => widget.onResetPassword!(
                                                  _emailController.text,
                                                ),
                                        child: const Text(
                                          'Forgot Password?',
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (widget.authErrorMessage != null) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    key: const Key('welcome_auth_error_banner'),
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF3A1622),
                                      border: Border.all(
                                        color: PhotalchemyPixelColors.quitRed,
                                      ),
                                    ),
                                    child: Text(
                                      widget.authErrorMessage!,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 11,
                                        color: Color(0xFFFFB4B4),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        key:
                                            const Key('welcome_sign_in_button'),
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              PhotalchemyPixelColors.playGold,
                                          foregroundColor:
                                              const Color(0xFF281702),
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.zero,
                                          ),
                                        ),
                                        onPressed: widget.isAuthBusy
                                            ? null
                                            : () => widget.onSignInWithEmail(
                                                  _emailController.text,
                                                  _passwordController.text,
                                                ),
                                        icon: const Icon(Icons.login, size: 18),
                                        label: const Text(
                                          'SIGN IN',
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        key: const Key(
                                          'welcome_register_button',
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor:
                                              PhotalchemyPixelColors
                                                  .actionPurple,
                                          foregroundColor: Colors.white,
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.zero,
                                          ),
                                        ),
                                        onPressed: widget.isAuthBusy
                                            ? null
                                            : () => widget.onRegisterWithEmail(
                                                  _emailController.text,
                                                  _passwordController.text,
                                                ),
                                        icon: const Icon(
                                          Icons.person_add_outlined,
                                          size: 18,
                                        ),
                                        label: const Text(
                                          'REGISTER',
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (widget.onSignInWithGoogle != null) ...[
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    key: const Key(
                                      'welcome_google_sign_in_button',
                                    ),
                                    onPressed: widget.isAuthBusy
                                        ? null
                                        : widget.onSignInWithGoogle,
                                    icon: const Icon(
                                      Icons.g_mobiledata,
                                      size: 20,
                                    ),
                                    label: const Text(
                                      'Sign in with Google',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                TextButton.icon(
                                  key: const Key(
                                    'welcome_continue_guest_button',
                                  ),
                                  onPressed: widget.isAuthBusy
                                      ? null
                                      : widget.onContinueAsGuest,
                                  icon: const Icon(
                                    Icons.save_outlined,
                                    size: 18,
                                    color: PhotalchemyPixelColors.cyanBracket,
                                  ),
                                  label: const Text(
                                    'CONTINUE AS GUEST (LOCAL SAVE)',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: PhotalchemyPixelColors.cyanBracket,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
