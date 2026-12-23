// lib/screens/settings/security_page.dart
// Sécurité : changement de l'identifiant et du code admin, déconnexion.
// Les erreurs de AuthService.changeCredentials sont affichées telles quelles,
// avec le message d'avertissement sur l'irréversibilité du code.

import 'package:flutter/material.dart';

import '../../config/edition.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/ui/app_card.dart';
import '../../widgets/ui/app_snack.dart';
import '../../widgets/ui/app_text_field.dart';
import '../../widgets/ui/section_header.dart';

class SecurityPage extends StatefulWidget {
  final VoidCallback? onLogout;
  final Future<void> Function()? onPasswordChanged;
  final Edition edition;
  final AuthService? authService;

  const SecurityPage({
    super.key,
    this.onLogout,
    this.onPasswordChanged,
    this.edition = Edition.admin,
    this.authService,
  });

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _disableCodeController = TextEditingController();
  late final AuthService _authService =
      widget.authService ?? AuthService(edition: widget.edition);

  bool _obscure = true;
  bool _isSaving = false;
  bool _clientLoaded = false;
  bool _passwordEnabled = false;
  bool _creatingPassword = false;
  bool _biometricLoaded = false;
  bool _biometricAvailable = false;
  bool _biometricUnlock = false;
  String? _error;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _disableCodeController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.edition.isClient) _loadClientStatus();
    _loadBiometrics();
  }

  Future<void> _loadClientStatus() async {
    final enabled = await _authService.isPasswordEnabled;
    if (!mounted) return;
    setState(() {
      _passwordEnabled = enabled;
      _clientLoaded = true;
    });
  }

  Future<void> _loadBiometrics() async {
    final available = await _authService.isBiometricAvailable();
    final enabled = await _authService.isBiometricUnlockEnabled();
    if (!mounted) return;
    setState(() {
      _biometricAvailable = available;
      _biometricUnlock = enabled;
      _biometricLoaded = true;
    });
  }

  Future<void> _toggleBiometric(bool value) async {
    final saved = await _authService.setBiometricUnlockEnabled(value);
    if (!mounted) return;
    if (!saved) {
      AppSnack.error(
        context,
        'Empreinte indisponible sur cet appareil pour le moment.',
      );
      setState(() {
        _biometricAvailable = false;
        _biometricUnlock = false;
      });
      return;
    }
    setState(() => _biometricUnlock = value);
  }

  Widget _buildBiometricCard() {
    if (!_biometricLoaded || !_biometricAvailable) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xs,
          ),
          secondary: const Icon(Icons.fingerprint),
          title: const Text(
            'Déverrouiller par empreinte au lieu du code, une fois par jour',
          ),
          value: _biometricUnlock,
          onChanged: _isSaving ? null : _toggleBiometric,
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_passwordController.text != _confirmController.text) {
      setState(() => _error = 'Les deux codes ne correspondent pas.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final result = await _authService.changeCredentials(
      currentPassword: _currentPasswordController.text,
      newUsername: _usernameController.text,
      newPassword: _passwordController.text,
    );

    if (!mounted) return;

    switch (result) {
      case CredentialChangeResult.success:
        setState(() {
          _isSaving = false;
          _currentPasswordController.clear();
          _usernameController.clear();
          _passwordController.clear();
          _confirmController.clear();
        });
        AppSnack.success(context, 'Identifiant et code mis à jour');
        break;
      case CredentialChangeResult.wrongCurrentPassword:
        setState(() {
          _isSaving = false;
          _error = 'Le code actuel est incorrect.';
        });
        break;
      case CredentialChangeResult.invalidFormat:
        setState(() {
          _isSaving = false;
          _error = 'Identifiant : 3 à 20 caractères sans espace au début ni '
              'à la fin. Code : 4 à 12 caractères.';
        });
        break;
      case CredentialChangeResult.passwordAlreadyEnabled:
        setState(() {
          _isSaving = false;
          _error = 'La protection par mot de passe est déjà activée.';
        });
        break;
      case CredentialChangeResult.passwordNotEnabled:
        setState(() {
          _isSaving = false;
          _error = 'La protection par mot de passe n’est pas activée.';
        });
        break;
    }
  }

  Future<void> _logout() async {
    await _authService.logout();
    if (!mounted) return;
    widget.onLogout?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.edition.isClient) return _buildClient(context);
    return _buildAdmin(context);
  }

  Widget _buildAdmin(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Sécurité')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: colors.warning.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 20, color: colors.warning),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Notez bien votre code : il ne peut pas être récupéré',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(
              title: 'Identifiants administrateur',
              subtitle: 'Connexion requise une fois par jour',
              icon: Icons.lock_outline,
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                children: [
                  AppTextField(
                    controller: _currentPasswordController,
                    label: 'Code actuel',
                    icon: Icons.lock_outline,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.next,
                    suffix: IconButton(
                      tooltip:
                          _obscure ? 'Afficher les codes' : 'Masquer les codes',
                      icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Saisissez votre code actuel';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _usernameController,
                    label: 'Nouvel identifiant',
                    icon: Icons.person_outline,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      final username = value?.trim() ?? '';
                      if (username.length < 3 || username.length > 20) {
                        return '3 à 20 caractères';
                      }
                      if (username != value) {
                        return 'Pas d\'espace au début ni à la fin';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _passwordController,
                    label: 'Nouveau code',
                    icon: Icons.password_outlined,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      final code = value ?? '';
                      if (code.length < 4 || code.length > 12) {
                        return '4 à 12 caractères';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _confirmController,
                    label: 'Confirmation du nouveau code',
                    icon: Icons.password_outlined,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Confirmez le nouveau code';
                      }
                      return null;
                    },
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Icon(Icons.error_outline,
                            size: 18, color: colors.danger),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            _error!,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isSaving ? null : _submit,
                      child: _isSaving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.onPrimary,
                              ),
                            )
                          : const Text('Enregistrer'),
                    ),
                  ),
                ],
              ),
            ),
            _buildBiometricCard(),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(
              title: 'Session',
              subtitle: 'La connexion est demandée une fois par jour',
              icon: Icons.logout,
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xs,
                ),
                minVerticalPadding: AppSpacing.md,
                leading: Icon(Icons.logout, color: colors.danger),
                title: Text(
                  'Se déconnecter',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: _logout,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClient(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    if (!_clientLoaded) {
      return Scaffold(
        backgroundColor: colors.canvas,
        appBar: AppBar(title: const Text('Sécurité')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: const Text('Sécurité')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          AppCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.xs,
              ),
              title: Text(
                'Mot de passe quotidien',
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                _passwordEnabled
                    ? 'La connexion est demandée une fois par jour.'
                    : 'L’application s’ouvrira directement sans connexion.',
              ),
              value: _passwordEnabled || _creatingPassword,
              onChanged: _isSaving
                  ? null
                  : (enabled) {
                      if (_passwordEnabled && !enabled) {
                        _disablePassword();
                      } else {
                        setState(() {
                          _creatingPassword = enabled;
                          _error = null;
                        });
                      }
                    },
            ),
          ),
          if (_passwordEnabled) _buildBiometricCard(),
          if (_creatingPassword && !_passwordEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(
              title: 'Créer vos identifiants',
              subtitle: 'Le code ne peut pas être récupéré',
              icon: Icons.lock_outline,
            ),
            const SizedBox(height: AppSpacing.md),
            _buildClientCredentialCreation(context),
          ],
          if (_passwordEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: colors.warning.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 20, color: colors.warning),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Notez bien votre code : il ne peut pas être récupéré',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(
              title: 'Changer les identifiants',
              subtitle: 'Connexion requise pour enregistrer',
              icon: Icons.manage_accounts_outlined,
            ),
            const SizedBox(height: AppSpacing.md),
            _buildClientCredentialChange(context),
            const SizedBox(height: AppSpacing.xl),
            AppCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xs,
                ),
                minVerticalPadding: AppSpacing.md,
                leading: Icon(Icons.logout, color: colors.danger),
                title: Text(
                  'Se déconnecter',
                  style: textTheme.bodyLarge?.copyWith(
                    color: colors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: _isSaving ? null : _logout,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClientCredentialCreation(BuildContext context) {
    final colors = AppColors.of(context);
    return AppCard(
      child: Column(
        children: [
          AppTextField(
            controller: _usernameController,
            label: 'Identifiant',
            icon: Icons.person_outline,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _passwordController,
            label: 'Code (4 à 12 caractères)',
            icon: Icons.password_outlined,
            obscureText: _obscure,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _confirmController,
            label: 'Confirmer le code',
            icon: Icons.password_outlined,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _enablePassword(),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _error!,
              style: TextStyle(color: colors.danger),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _isSaving ? null : _enablePassword,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Activer le mot de passe'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClientCredentialChange(BuildContext context) {
    final colors = AppColors.of(context);
    return Form(
      key: _formKey,
      child: AppCard(
        child: Column(
          children: [
            AppTextField(
              controller: _currentPasswordController,
              label: 'Code actuel',
              icon: Icons.lock_outline,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              validator: (value) => value == null || value.isEmpty
                  ? 'Saisissez votre code actuel'
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _usernameController,
              label: 'Nouvel identifiant',
              icon: Icons.person_outline,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final username = value?.trim() ?? '';
                if (username.length < 3 || username.length > 20) {
                  return '3 à 20 caractères';
                }
                if (username != value) {
                  return 'Pas d’espace au début ni à la fin';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _passwordController,
              label: 'Nouveau code',
              icon: Icons.password_outlined,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final code = value ?? '';
                return code.length < 4 || code.length > 12
                    ? '4 à 12 caractères'
                    : null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: _confirmController,
              label: 'Confirmation du nouveau code',
              icon: Icons.password_outlined,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              validator: (value) => value == _passwordController.text
                  ? null
                  : 'Les deux codes ne correspondent pas',
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _error!,
                style: TextStyle(color: colors.danger),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSaving ? null : _submit,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Enregistrer'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _enablePassword() async {
    final username = _usernameController.text;
    final code = _passwordController.text;
    if (username != username.trim() ||
        username.length < 3 ||
        username.length > 20) {
      setState(() {
        _error =
            'Identifiant : 3 à 20 caractères sans espace au début ni à la fin.';
      });
      return;
    }
    if (code.length < 4 || code.length > 12) {
      setState(() => _error = 'Le code doit contenir 4 à 12 caractères.');
      return;
    }
    if (code != _confirmController.text) {
      setState(() => _error = 'Les deux codes ne correspondent pas.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final result = await _authService.enablePassword(username, code);
      if (!mounted) return;
      if (result != CredentialChangeResult.success) {
        setState(() {
          _isSaving = false;
          _error = result == CredentialChangeResult.passwordAlreadyEnabled
              ? 'La protection est déjà activée.'
              : 'Identifiant ou code invalide.';
        });
        return;
      }
      setState(() {
        _isSaving = false;
        _passwordEnabled = true;
        _creatingPassword = false;
        _usernameController.clear();
        _passwordController.clear();
        _confirmController.clear();
      });
      AppSnack.success(context, 'Mot de passe quotidien activé');
      await widget.onPasswordChanged?.call();
      if (!mounted) return;
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = 'Activation impossible : $error';
      });
    }
  }

  Future<void> _disablePassword() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Désactiver le mot de passe'),
        content: TextField(
          controller: _disableCodeController,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Code actuel'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Désactiver'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      _disableCodeController.clear();
      return;
    }
    final code = _disableCodeController.text;
    _disableCodeController.clear();

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final result = await _authService.disablePassword(code);
      if (!mounted) return;
      if (result != CredentialChangeResult.success) {
        setState(() {
          _isSaving = false;
          _error = result == CredentialChangeResult.wrongCurrentPassword
              ? 'Le code actuel est incorrect.'
              : 'Impossible de désactiver la protection.';
        });
        return;
      }
      setState(() {
        _isSaving = false;
        _passwordEnabled = false;
        _creatingPassword = false;
        _disableCodeController.clear();
      });
      AppSnack.success(context, 'Mot de passe quotidien désactivé');
      await widget.onPasswordChanged?.call();
      if (!mounted) return;
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = 'Désactivation impossible : $error';
      });
    }
  }
}
