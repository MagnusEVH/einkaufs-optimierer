// app/lib/features/profile/profile_screen.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/models/user_preferences.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/supabase_service.dart';
import '../account/account_screen.dart';
import '../../core/services/household_service.dart';
import '../household/household_screen.dart' show showInviteCode;
import '../../core/services/app_version.dart';
import '../../core/services/telemetry.dart';
import '../../core/services/app_links.dart';
import '../stores_map/my_stores_screen.dart';
import '../../core/theme/app_theme.dart';
import '../export/export_sheet.dart';
import '../../core/widgets/legal_links.dart';
import 'legal_screen.dart';
import '../my_apps/my_apps_screen.dart';
import 'price_sharing_tile.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  double _costPerKm = 30.0;
  int _maxStops = 2;
  String _brandPreference = 'prefer_private_label';
  bool _preferBio = false;
  bool _pushEnabled = true;
  bool _quietHoursEnabled = true;

  // Category-specific store prioritization
  Map<String, String> _categoryStorePreferences = {
    'obst': 'netto',
    'gemuese': 'lidl',
    'fleisch': 'rewe',
    'molkerei': 'aldi_sued',
  };

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SupabaseService.fetchPreferences();
    setState(() {
      _costPerKm = prefs.costPerKmCents;
      _maxStops = prefs.maxStops;
      _brandPreference = prefs.brandPreference;
      _preferBio = prefs.bioPreference == 'prefer_bio';
      _categoryStorePreferences = Map<String, String>.from(prefs.categoryStorePreferences);
    });
  }

  Future<void> _savePreferences() async {
    final updated = UserPreferences(
      costPerKmCents: _costPerKm,
      maxStops: _maxStops,
      brandPreference: _brandPreference,
      bioPreference: _preferBio ? 'prefer_bio' : 'neutral',
      categoryStorePreferences: _categoryStorePreferences,
    );
    await SupabaseService.savePreferences(updated);
  }

  void _confirmDeleteAccount() {
    final signedIn = SupabaseService.isSignedIn;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(signedIn ? 'Konto löschen?' : 'Kein Konto angemeldet'),
        content: Text(
          signedIn
              ? 'Dein Konto und deine Mitgliedschaften werden sofort gelöscht (Art. 17 DSGVO). '
                  'Haushalte, in denen sonst niemand ist, gehen mit, ebenso dein persönliches Ausgabenbuch. '
                  'Einkäufe in Gruppen bleiben dort für die Abrechnung, mit deinem Namen als ehemaliges Mitglied. '
                  'Das lässt sich nicht rückgängig machen. Daten auf diesem Gerät bleiben.'
              : 'Es ist kein Konto angemeldet, auf dem Server liegt also nichts von dir. '
                  'Daten auf diesem Gerät löschst du über die Browser- bzw. App-Einstellungen.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(signedIn ? 'Abbrechen' : 'OK')),
          if (signedIn)
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () async {
                Navigator.pop(ctx);
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await SupabaseService.deleteAccount();
                  messenger.showSnackBar(const SnackBar(content: Text('Konto gelöscht.')));
                } on AccountException catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text(e.message)));
                }
                if (mounted) setState(() {});
              },
              child: const Text('Endgültig löschen'),
            ),
        ],
      ),
    );
  }

  Future<void> _openAccount() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen()));
    if (mounted) setState(() {});
  }

  /// Einladung in die App (keine Gruppe): eigener Link, eigene Liste.
  Future<void> _inviteToApp() async {
    try {
      final code = await const HouseholdApi().inviteToApp();
      Telemetry.track('invite_created', props: {'kind': 'app'});
      if (mounted) await showInviteCode(context, code: code);
    } on AccountException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Konto (nur, wenn der Build einen Server kennt)
          if (!SupabaseService.isDemoMode) ...[
            Card(
              child: ListTile(
                key: const Key('profile_account'),
                leading: const Icon(Icons.person_outline),
                title: Text(SupabaseService.isSignedIn ? (SupabaseService.currentUser?.email ?? 'Konto') : 'Anmelden'),
                subtitle: Text(SupabaseService.isSignedIn ? 'Angemeldet' : 'Für gemeinsame Listen im Haushalt'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openAccount,
              ),
            ),
            if (SupabaseService.isSignedIn) ...[
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  key: const Key('profile_invite_app'),
                  leading: const Icon(Icons.person_add_alt_1_outlined),
                  title: const Text('Leute in die App einladen'),
                  subtitle: const Text('Mit eigener Liste. In eine Gruppe lädst du im Tab Liste ein: oben auf den Namen tippen, dann aufs Zahnrad.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _inviteToApp,
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
          // ───────────────────────────────────────────────
          // Quick Actions Section
          // ───────────────────────────────────────────────
          const Row(
            children: [
                            Text(
                'Schnellzugriff',
                style: AppText.bodyStrong,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildQuickActionCard(
                  icon: Icons.receipt_long_rounded,
                  label: 'Bon einlesen',
                  color: AppColors.inkMuted,
                  onTap: AppLinks.openReceiptScan,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildQuickActionCard(
                  icon: Icons.storefront_rounded,
                  label: 'Meine Märkte',
                  color: AppColors.inkMuted,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyStoresScreen())),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildQuickActionCard(
                  icon: Icons.qr_code_2_rounded,
                  label: 'Meine Apps',
                  color: AppColors.inkMuted,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyAppsScreen())),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ───────────────────────────────────────────────
          // 1. Category Store Prioritization
          // ───────────────────────────────────────────────
          const Row(
            children: [
                            Text(
                'Kategorie-Lieblingsläden',
                style: AppText.bodyStrong,
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Lege fest, wo du bestimmte Lebensmittel bevorzugt kaufst.',
            style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.medium,
              side: const BorderSide(color: AppColors.line),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  _buildCategoryDropdown(
                    label: 'Obst & Früchte',
                    categoryKey: 'obst',
                    currentChain: _categoryStorePreferences['obst'] ?? 'netto',
                  ),
                  const Divider(height: 12),
                  _buildCategoryDropdown(
                    label: 'Gemüse & Salat',
                    categoryKey: 'gemuese',
                    currentChain: _categoryStorePreferences['gemuese'] ?? 'lidl',
                  ),
                  const Divider(height: 12),
                  _buildCategoryDropdown(
                    label: 'Fleisch & Fisch',
                    categoryKey: 'fleisch',
                    currentChain: _categoryStorePreferences['fleisch'] ?? 'rewe',
                  ),
                  const Divider(height: 12),
                  _buildCategoryDropdown(
                    label: 'Molkerei & Käse',
                    categoryKey: 'molkerei',
                    currentChain: _categoryStorePreferences['molkerei'] ?? 'aldi_sued',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ───────────────────────────────────────────────
          // 2. Brand & Private Label Preference
          // ───────────────────────────────────────────────
          const Row(
            children: [
                            Text(
                'Marken & Eigenmarken-Regel',
                style: AppText.bodyStrong,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.medium,
              side: const BorderSide(color: AppColors.line),
            ),
            child: Column(
              children: [
                RadioListTile<String>(
                  title: const Text('Eigenmarken bevorzugen'),
                  subtitle: const Text('ja!, Milbona, Milsani und Co.'),
                  value: 'prefer_private_label',
                  groupValue: _brandPreference,
                  activeColor: AppColors.primary,
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _brandPreference = val);
                      _savePreferences();
                    }
                  },
                ),
                const Divider(height: 1),
                RadioListTile<String>(
                  title: const Text('Markenartikel bevorzugen'),
                  subtitle: const Text('Barilla, Kerrygold, Ferrero und Co.'),
                  value: 'reject_private_label',
                  groupValue: _brandPreference,
                  activeColor: AppColors.primary,
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _brandPreference = val);
                      _savePreferences();
                    }
                  },
                ),
                const Divider(height: 1),
                RadioListTile<String>(
                  title: const Text('Nur nach Preis'),
                  subtitle: const Text('Das günstigste Angebot gewinnt, egal welche Marke'),
                  value: 'neutral',
                  groupValue: _brandPreference,
                  activeColor: AppColors.primary,
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _brandPreference = val);
                      _savePreferences();
                    }
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Bio-Produkte bevorzugen'),
                  subtitle: const Text('Wählt nach Möglichkeit Bio-Artikel aus'),
                  value: _preferBio,
                  activeColor: AppColors.primary,
                  onChanged: (val) {
                    setState(() => _preferBio = val);
                    _savePreferences();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ───────────────────────────────────────────────
          // 3. Routing & Cost Parameters
          // ───────────────────────────────────────────────
          const Row(
            children: [
                            Text(
                'Routen-Abwägung & Stopps',
                style: AppText.bodyStrong,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.medium,
              side: const BorderSide(color: AppColors.line),
            ),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Fahrtkosten je Kilometer'),
                  subtitle: Text('${euro(_costPerKm.round())} pro km'),
                ),
                Slider(
                  value: _costPerKm,
                  min: 0.0,
                  max: 100.0,
                  divisions: 20,
                  activeColor: AppColors.primary,
                  label: '${euro(_costPerKm.round())} pro km',
                  onChanged: (val) {
                    setState(() => _costPerKm = val);
                    _savePreferences();
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Maximale Stopps je Einkauf'),
                  subtitle: Text(_maxStops == 1 ? 'Nur eine Filiale' : 'Bis zu $_maxStops Filialen'),
                  trailing: DropdownButton<int>(
                    value: _maxStops,
                    items: [1, 2, 3, 4]
                        .map((e) => DropdownMenuItem(value: e, child: Text(counted(e, 'Stopp', 'Stopps'))))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _maxStops = val);
                        _savePreferences();
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ───────────────────────────────────────────────
          // 4. Intelligente Benachrichtigungen (Duolingo-Stil)
          // ───────────────────────────────────────────────
          const Row(
            children: [
                            Text(
                'Benachrichtigungen (Intelligent)',
                style: AppText.bodyStrong,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.medium),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  value: _pushEnabled,
                  onChanged: (val) {
                    setState(() => _pushEnabled = val);
                    NotificationService.setNotificationsEnabled(val);
                  },
                  title: const Text('Erinnerungen & Spartipps', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                  subtitle: const Text('Dezente Hinweise zu Wochenangeboten & ablaufenden Coupons (max. 1 / Tag).', style: TextStyle(fontSize: 12)),
                  activeColor: AppColors.primary,
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  value: _quietHoursEnabled,
                  onChanged: (val) {
                    setState(() => _quietHoursEnabled = val);
                    NotificationService.setQuietHoursEnabled(val);
                  },
                  title: const Text('Ruhezeiten beachten (21:00 – 08:00)', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                  subtitle: const Text('Keinerlei Töne oder Nachrichten in den Abend- und Nachtstunden.', style: TextStyle(fontSize: 12)),
                  activeColor: AppColors.primary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // ───────────────────────────────────────────────
          // 5. DSGVO & Privacy
          // ───────────────────────────────────────────────
          const Row(
            children: [
                            Text(
                'Datenschutz',
                style: AppText.bodyStrong,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.medium),
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.location_on_outlined, color: AppColors.inkMuted),
                  title: Text('Standortdaten'),
                  subtitle: Text(
                    'Deinen Standort nutzt die App nur, während sie offen ist. Zuhause und Arbeit speichert sie nur '
                    'auf diesem Gerät. Für die Arbeitsroute gehen Start und Ziel über unseren Server an openrouteservice.',
                  ),
                ),
                const Divider(),
                ListTile(
                  key: const Key('my_data'),
                  leading: const Icon(Icons.download_rounded, color: AppColors.inkMuted),
                  title: const Text('Meine Daten herunterladen'),
                  subtitle: const Text('Alles, was die App über dich gespeichert hat, als PDF oder Datei'),
                  onTap: () => showDataExportSheet(context),
                ),
                const Divider(),
                SwitchListTile.adaptive(
                  key: const Key('telemetry_toggle'),
                  secondary: const Icon(Icons.insights_outlined, color: AppColors.inkMuted),
                  value: Telemetry.enabled,
                  onChanged: (on) async {
                    await Telemetry.setEnabled(on);
                    if (mounted) setState(() {});
                  },
                  title: const Text('Nutzung mitzählen'),
                  subtitle: const Text(
                    'Welche Bildschirme und Schritte genutzt werden, ohne Artikelnamen, '
                    'nur auf unserem Server (Supabase, Irland). Freiwillig, aus heißt aus.',
                  ),
                ),
                const Divider(),
                // Gemeinschaftspreise (nur mit Konto, blendet sich sonst aus)
                const PriceSharingTile(),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.delete_forever, color: AppColors.danger),
                  title: const Text('Konto löschen', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w500)),
                  subtitle: const Text('Konto, Mitgliedschaften und eigene Haushalte auf dem Server'),
                  onTap: _confirmDeleteAccount,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.medium),
            child: ListTile(
              key: const Key('legal'),
              leading: const Icon(Icons.gavel_rounded, color: AppColors.inkMuted),
              title: const Text('Rechtliches & Lizenzen'),
              subtitle: const Text('Kartendaten, Luftbilder, Wege'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen())),
            ),
          ),
          const LegalLinks(),
          const SizedBox(height: 16),

          // App Version Footer, mit dem Wappen (Firmenlogo EVH, bleibt hier)
          Center(child: Image.asset('assets/branding/wappen.png', key: const Key('company_crest'), height: 88, semanticLabel: 'Wappen')),
          const SizedBox(height: 8),
          Center(
            child: Text(
              AppVersion.label,
              key: const Key('app_version'),
              style: const TextStyle(fontSize: 12, color: AppColors.inkSubtle),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildQuickActionCard({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.medium,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.medium,
          border: Border.all(color: AppColors.line),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.ink),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown({
    required String label,
    required String categoryKey,
    required String currentChain,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
        DropdownButton<String>(
          value: currentChain,
          underline: const SizedBox.shrink(),
          items: const [
            DropdownMenuItem(value: 'netto', child: Text('Netto')),
            DropdownMenuItem(value: 'lidl', child: Text('Lidl')),
            DropdownMenuItem(value: 'aldi_sued', child: Text('ALDI SÜD')),
            DropdownMenuItem(value: 'aldi_nord', child: Text('ALDI Nord')),
            DropdownMenuItem(value: 'rewe', child: Text('REWE')),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _categoryStorePreferences[categoryKey] = val;
              });
              _savePreferences();
            }
          },
        ),
      ],
    );
  }
}
