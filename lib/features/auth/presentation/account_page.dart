import 'package:flutter/material.dart';
import 'package:photalchemy/features/intro/presentation/pixel_art_theme.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    this.isAuthenticated = false,
    this.isAuthBusy = false,
    this.authErrorMessage,
    this.userId,
    this.email,
    this.displayName,
    this.notificationsEnabled = false,
    this.victoriesCount = 0,
    this.defeatsCount = 0,
    this.totalEncounters = 0,
    this.cardsCount = 0,
    this.clearedMissionsCount = 0,
    this.totalMissionsCount = 4,
    this.rememberMe = true,
    this.rememberedEmail,
    this.locationEnabled = false,
    this.skipOpeningSequence = false,
    this.onSignIn,
    this.onSignInWithEmail,
    this.onRegisterWithEmail,
    this.onResetPassword,
    this.onToggleRememberMe,
    this.onUpdateDisplayName,
    this.onToggleLocation,
    this.onToggleSkipOpening,
    this.onClearLocalData,
    this.onDeleteAccount,
    this.onSignOut,
    this.onToggleNotifications,
    this.onSendDemoNotification,
  });

  final bool isAuthenticated;
  final bool isAuthBusy;
  final String? authErrorMessage;
  final String? userId;
  final String? email;
  final String? displayName;
  final bool notificationsEnabled;
  final int victoriesCount;
  final int defeatsCount;
  final int totalEncounters;
  final int cardsCount;
  final int clearedMissionsCount;
  final int totalMissionsCount;
  final bool rememberMe;
  final String? rememberedEmail;
  final bool locationEnabled;
  final bool skipOpeningSequence;
  final VoidCallback? onSignIn;
  final void Function(String email, String password)? onSignInWithEmail;
  final void Function(String email, String password)? onRegisterWithEmail;
  final ValueChanged<String>? onResetPassword;
  final ValueChanged<bool>? onToggleRememberMe;
  final ValueChanged<String>? onUpdateDisplayName;
  final ValueChanged<bool>? onToggleLocation;
  final ValueChanged<bool>? onToggleSkipOpening;
  final VoidCallback? onClearLocalData;
  final Future<void> Function()? onDeleteAccount;
  final VoidCallback? onSignOut;
  final ValueChanged<bool>? onToggleNotifications;
  final VoidCallback? onSendDemoNotification;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final TextEditingController _emailController;
  final TextEditingController _passwordController =
      TextEditingController(text: 'Photalchemy2026!');
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(
      text: widget.rememberedEmail ?? 'alchemist@photalchemy.io',
    );
  }

  @override
  void didUpdateWidget(covariant AccountPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rememberedEmail != oldWidget.rememberedEmail &&
        widget.rememberedEmail != null &&
        _emailController.text == 'alchemist@photalchemy.io') {
      _emailController.text = widget.rememberedEmail!;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _showEditNameDialog() async {
    final controller = TextEditingController(
      text: widget.displayName ?? 'Master Alchemist',
    );
    final updated = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: PhotalchemyPixelColors.bgPanel,
          shape: const RoundedRectangleBorder(
            side: BorderSide(
              color: PhotalchemyPixelColors.goldBright,
              width: 2,
            ),
          ),
          title: const Text(
            'Edit Alchemist Name',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: PhotalchemyPixelColors.goldBright,
            ),
          ),
          content: TextField(
            key: const Key('edit_display_name_field'),
            controller: controller,
            autofocus: true,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            decoration: const InputDecoration(
              labelText: 'Alchemist Name',
              isDense: true,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm_edit_name_button'),
              onPressed: () =>
                  Navigator.of(context).pop(controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (updated != null && updated.isNotEmpty) {
      widget.onUpdateDisplayName?.call(updated);
    }
  }

  Future<void> _showDeleteAccountDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          key: const Key('delete_account_dialog'),
          backgroundColor: PhotalchemyPixelColors.bgPanel,
          shape: const RoundedRectangleBorder(
            side: BorderSide(
              color: PhotalchemyPixelColors.quitRed,
              width: 2,
            ),
          ),
          title: const Text(
            'Delete Account & Data?',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFFFF8C8C),
            ),
          ),
          content: const Text(
            'This permanently deletes your Firebase Auth account, profile, saved cards, and dungeon battle history. This cannot be undone.',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: Color(0xFFD9D0E8),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm_delete_account_button'),
              style: FilledButton.styleFrom(
                backgroundColor: PhotalchemyPixelColors.quitRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('DELETE FOREVER'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await widget.onDeleteAccount?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSettingsControls =
        (widget.isAuthenticated && widget.onToggleNotifications != null) ||
            widget.onToggleLocation != null ||
            widget.onToggleSkipOpening != null ||
            widget.onClearLocalData != null;

    return Container(
      color: PhotalchemyPixelColors.bgDark,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Material(
              color: PhotalchemyPixelColors.bgPanel,
              shape: const RoundedRectangleBorder(
                side: BorderSide(
                  color: PhotalchemyPixelColors.bgFrameBorder,
                  width: 2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: PhotalchemyPixelColors.bgDark,
                        border: Border.all(
                          color: PhotalchemyPixelColors.goldBright,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        widget.isAuthenticated
                            ? Icons.person
                            : Icons.person_outline,
                        size: 30,
                        color: PhotalchemyPixelColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.isAuthenticated
                          ? 'Alchemist Account'
                          : 'Guest Alchemist',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: PhotalchemyPixelColors.goldBright,
                      ),
                    ),
                    if (widget.isAuthenticated) ...[
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.displayName ?? 'Master Alchemist',
                            key: const Key('account_display_name'),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          if (widget.onUpdateDisplayName != null)
                            IconButton(
                              key: const Key('account_edit_name_button'),
                              tooltip: 'Edit Alchemist Name',
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: PhotalchemyPixelColors.cyanBracket,
                              ),
                              onPressed: widget.isAuthBusy
                                  ? null
                                  : _showEditNameDialog,
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      widget.isAuthenticated
                          ? (widget.email ?? 'ID: ${widget.userId}')
                          : 'Sign in or create a Firebase account to sync your cards.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Color(0xFFD9D0E8),
                      ),
                    ),
                    if (widget.isAuthenticated &&
                        widget.userId != null &&
                        widget.email != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Firebase UID: ${widget.userId}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10,
                          color: Color(0xFFB5A9CC),
                        ),
                      ),
                    ],
                    if (widget.authErrorMessage != null &&
                        !widget.isAuthenticated) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: PhotalchemyPixelColors.quitRed.withAlpha(45),
                          border: Border.all(
                            color: PhotalchemyPixelColors.quitRed,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          widget.authErrorMessage!,
                          key: const Key('auth_error_banner'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            color: Color(0xFFFFB4B4),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    if (!widget.isAuthenticated &&
                        widget.onSignInWithEmail != null) ...[
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('auth_email_field'),
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Firebase Email',
                          border: const OutlineInputBorder(),
                          isDense: true,
                          suffixIcon: IconButton(
                            tooltip: 'Clear email',
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: _emailController.clear,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('auth_password_field'),
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Password (min 6 chars)',
                          border: const OutlineInputBorder(),
                          isDense: true,
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                key: const Key(
                                    'auth_toggle_password_visibility'),
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Clear password',
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: _passwordController.clear,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.onToggleRememberMe != null ||
                          widget.onResetPassword != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (widget.onToggleRememberMe != null)
                              Expanded(
                                child: CheckboxListTile(
                                  key:
                                      const Key('account_remember_me_checkbox'),
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  title: const Text(
                                    'Remember Me',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                    ),
                                  ),
                                  value: widget.rememberMe,
                                  onChanged: widget.isAuthBusy
                                      ? null
                                      : (val) => widget.onToggleRememberMe!(
                                            val ?? true,
                                          ),
                                ),
                              ),
                            if (widget.onResetPassword != null)
                              TextButton(
                                key: const Key('auth_reset_password_button'),
                                onPressed: widget.isAuthBusy
                                    ? null
                                    : () => widget.onResetPassword!(
                                          _emailController.text,
                                        ),
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: widget.isAuthBusy
                                  ? null
                                  : () => widget.onSignInWithEmail!(
                                        _emailController.text,
                                        _passwordController.text,
                                      ),
                              icon: const Icon(
                                Icons.verified_user_outlined,
                                size: 18,
                              ),
                              label: const Text('Sign In (Email)'),
                            ),
                          ),
                          if (widget.onRegisterWithEmail != null) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: widget.isAuthBusy
                                    ? null
                                    : () => widget.onRegisterWithEmail!(
                                          _emailController.text,
                                          _passwordController.text,
                                        ),
                                icon: const Icon(
                                  Icons.person_add_alt_1_outlined,
                                  size: 18,
                                ),
                                label: const Text('Create Account'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                    if (!widget.isAuthenticated) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: widget.isAuthBusy ? null : widget.onSignIn,
                          icon: const Icon(Icons.login),
                          label: const Text('Sign in with Google'),
                        ),
                      ),
                    ],
                    if (widget.isAuthenticated) ...[
                      const Divider(
                        height: 24,
                        color: PhotalchemyPixelColors.bgFrameBorder,
                      ),
                      Text(
                        'Dungeon Record: ${widget.victoriesCount}W – ${widget.defeatsCount}L (${widget.totalEncounters} matches)',
                        key: const Key('account_battle_record'),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: PhotalchemyPixelColors.goldBright,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Cards: ${widget.cardsCount} • Missions: ${widget.clearedMissionsCount}/${widget.totalMissionsCount}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: Color(0xFFB5A9CC),
                        ),
                      ),
                    ],
                    if (hasSettingsControls) ...[
                      const Divider(
                        height: 24,
                        color: PhotalchemyPixelColors.bgFrameBorder,
                      ),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'SETTINGS',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.4,
                            color: PhotalchemyPixelColors.cyanBracket,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (widget.isAuthenticated &&
                          widget.onToggleNotifications != null) ...[
                        // Keep a single Switch on AccountPage for FCM compatibility.
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Dungeon Alerts (FCM)',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: const Text(
                            'Opt-in to receive exploration & encounter notifications.',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: Color(0xFFB5A9CC),
                            ),
                          ),
                          value: widget.notificationsEnabled,
                          onChanged: widget.onToggleNotifications,
                        ),
                        if (widget.notificationsEnabled &&
                            widget.onSendDemoNotification != null) ...[
                          const SizedBox(height: 6),
                          FilledButton.tonalIcon(
                            onPressed: widget.onSendDemoNotification,
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            label: const Text('Send Demo FCM Alert'),
                          ),
                        ],
                      ],
                      if (widget.onToggleLocation != null)
                        CheckboxListTile(
                          key: const Key('settings_location_checkbox'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text(
                            'Local Location Rarity (KVKK)',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: const Text(
                            'On-device ~1.1km bonus; never synced to cloud.',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              color: Color(0xFFB5A9CC),
                            ),
                          ),
                          value: widget.locationEnabled,
                          onChanged: (val) =>
                              widget.onToggleLocation!(val ?? false),
                        ),
                      if (widget.onToggleSkipOpening != null)
                        CheckboxListTile(
                          key: const Key('settings_skip_intro_checkbox'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text(
                            'Skip Opening Animation',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: const Text(
                            'Open directly to Main Menu on startup.',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              color: Color(0xFFB5A9CC),
                            ),
                          ),
                          value: widget.skipOpeningSequence,
                          onChanged: (val) =>
                              widget.onToggleSkipOpening!(val ?? false),
                        ),
                      if (widget.onClearLocalData != null) ...[
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const Key('settings_clear_local_data_button'),
                            onPressed: widget.isAuthBusy
                                ? null
                                : widget.onClearLocalData,
                            icon: const Icon(Icons.cleaning_services_outlined),
                            label: const Text('Clear Local Cache'),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 12),
                    if (widget.isAuthenticated) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed:
                              widget.isAuthBusy ? null : widget.onSignOut,
                          icon: const Icon(Icons.logout),
                          label: const Text('Sign Out'),
                        ),
                      ),
                      if (widget.onDeleteAccount != null) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            key: const Key('account_delete_button'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFFF8C8C),
                              side: const BorderSide(
                                color: PhotalchemyPixelColors.quitRed,
                                width: 1.5,
                              ),
                            ),
                            onPressed: widget.isAuthBusy
                                ? null
                                : _showDeleteAccountDialog,
                            icon: const Icon(Icons.delete_forever_outlined),
                            label: const Text('Delete Account & Data'),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
