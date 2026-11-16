import 'package:flutter/material.dart';

import '../services/activation_generation_service.dart';
import '../services/history_service.dart';
import '../services/mnemonic_identity_service.dart';
import 'activation_generator_screen.dart';
import 'history_screen.dart';
import 'public_key_screen.dart';
import 'restore_phrase_screen.dart';
import 'seed_backup_screen.dart';

class KeygenHomeScreen extends StatefulWidget {
  const KeygenHomeScreen({
    super.key,
    required this.seed,
    required this.historyService,
    required this.generationService,
    required this.identityService,
    required this.historyRevision,
    required this.isDark,
    required this.onLock,
    required this.onHistoryChanged,
    required this.onThemeChanged,
    required this.onIdentityRestored,
  });

  final List<int> seed;
  final HistoryService historyService;
  final ActivationGenerationService generationService;
  final MnemonicIdentityService identityService;
  final int historyRevision;
  final bool isDark;
  final VoidCallback onLock;
  final VoidCallback onHistoryChanged;
  final ValueChanged<bool> onThemeChanged;
  final Future<void> Function() onIdentityRestored;

  @override
  State<KeygenHomeScreen> createState() => _KeygenHomeScreenState();
}

class _KeygenHomeScreenState extends State<KeygenHomeScreen> {
  int _selectedIndex = 0;

  Future<void> _openRestore() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => RestorePhraseScreen(
          service: widget.identityService,
          confirmReplace: true,
          onRestored: widget.onIdentityRestored,
        ),
      ),
    );
    if (!mounted) return;
  }

  Future<void> _openBackup() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => SeedBackupScreen(
          identityService: widget.identityService,
          onSeedChanged: widget.onIdentityRestored,
        ),
      ),
    );
    if (!mounted) return;
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      ActivationGeneratorScreen(
        service: widget.generationService,
        onGenerated: widget.onHistoryChanged,
      ),
      HistoryScreen(
        service: widget.historyService,
        revision: widget.historyRevision,
        onChanged: widget.onHistoryChanged,
      ),
      PublicKeyScreen(
        seed: widget.seed,
        onRestore: _openRestore,
        onBackup: _openBackup,
      ),
    ];
    const titles = ['Générer une clé', 'Historique', 'Ma clé publique'];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_selectedIndex]),
        actions: [
          IconButton(
            tooltip: widget.isDark ? 'Thème clair' : 'Thème sombre',
            onPressed: () => widget.onThemeChanged(!widget.isDark),
            icon: Icon(
              widget.isDark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            tooltip: 'Verrouiller',
            onPressed: widget.onLock,
            icon: const Icon(Icons.lock_outline),
          ),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.vpn_key_outlined),
            label: 'Générer',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Historique'),
          NavigationDestination(
            icon: Icon(Icons.key_outlined),
            label: 'Clé publique',
          ),
        ],
      ),
    );
  }
}
