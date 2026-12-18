import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../constants/app_colors.dart';
import '../../services/firebase_service.dart';
import '../../widgets/admin_ui.dart';

/// "03XXXXXXXXX" for a Pakistani mobile number written as 03…, 3…, 923… or
/// +923…, or null when it is not one.
String? normalizePkMobile(String input) {
  var digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('92')) digits = '0${digits.substring(2)}';
  if (digits.startsWith('3')) digits = '0$digits';
  return RegExp(r'^03\d{9}$').hasMatch(digits) ? digits : null;
}

/// A link to a specific page (not just a site's home page), or null.
String? normalizePageLink(String input) {
  final text = input.trim();
  if (text.isEmpty) return '';
  final uri = Uri.tryParse(text.startsWith('http') ? text : 'https://$text');
  if (uri == null || uri.host.isEmpty || !uri.host.contains('.')) return null;
  if (uri.path.replaceAll('/', '').isEmpty) return null;
  return uri.toString();
}

/// The six networks shown on the website and app, in display order.
const socialNetworkNames = {
  'tiktok': 'TikTok',
  'instagram': 'Instagram',
  'snapchat': 'Snapchat',
  'youtube': 'YouTube',
  'x': 'X (Twitter)',
  'facebook': 'Facebook',
};

/// Fee bands used when nothing is saved yet (the app has the same defaults).
const defaultFeeBands = [
  {'maxPrice': 50000, 'fee': 200},
  {'maxPrice': 200000, 'fee': 500},
  {'maxPrice': 1000000, 'fee': 1000},
  {'maxPrice': 999999999, 'fee': 2000},
];

Widget _heading(String title, String subtitle) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: GoogleFonts.inter(
                fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 2),
        Text(subtitle,
            style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary)),
        const SizedBox(height: 14),
      ],
    );

/// Loads settings/general once, then lets [builder] edit a copy.
class _SettingsLoader extends StatelessWidget {
  final Widget Function(Map<String, dynamic> data) builder;

  const _SettingsLoader({required this.builder});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: context.read<FirebaseService>().getGeneralSettings().first,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const AppCard(
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final data = (snapshot.data?.data() as Map<String, dynamic>?) ?? {};
        return builder(data);
      },
    );
  }
}

/// Paid ads: who to pay, how many ads are free and what extra ads cost.
class PaidAdsCard extends StatelessWidget {
  const PaidAdsCard({super.key});

  @override
  Widget build(BuildContext context) =>
      _SettingsLoader(builder: (data) => _PaidAdsForm(data: data));
}

class _PaidAdsForm extends StatefulWidget {
  final Map<String, dynamic> data;

  const _PaidAdsForm({required this.data});

  @override
  State<_PaidAdsForm> createState() => _PaidAdsFormState();
}

class _PaidAdsFormState extends State<_PaidAdsForm> {
  late final _whatsApp = TextEditingController(text: '${widget.data['adminWhatsApp'] ?? ''}');
  late final _link = TextEditingController(text: '${widget.data['paymentLink'] ?? ''}');
  late final _free = TextEditingController(
      text: '${widget.data['adFreeLimit'] is num ? (widget.data['adFreeLimit'] as num).toInt() : 4}');
  late final List<(TextEditingController, TextEditingController)> _bands = [
    for (final band in _savedBands())
      (
        TextEditingController(text: '${(band['maxPrice'] as num).toInt()}'),
        TextEditingController(text: '${(band['fee'] as num).toInt()}'),
      ),
  ];
  bool _saving = false;

  List<Map> _savedBands() {
    final saved = widget.data['adPricingTiers'];
    if (saved is List && saved.whereType<Map>().length == saved.length && saved.isNotEmpty) {
      return saved.cast<Map>();
    }
    return defaultFeeBands;
  }

  @override
  void dispose() {
    for (final c in [_whatsApp, _link, _free, for (final b in _bands) ...[b.$1, b.$2]]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger.showSnackBar(SnackBar(content: Text(text)));
    final phone = normalizePkMobile(_whatsApp.text);
    if (phone == null) return say('Enter a mobile number like 03XXXXXXXXX');
    final link = _link.text.trim();
    if (link.isNotEmpty && normalizePageLink(link) == null) {
      return say('The payment link must be a full web address, or leave it empty');
    }
    final free = int.tryParse(_free.text.trim());
    if (free == null || free < 0 || free > 1000) return say('Free ads must be a number from 0');
    final bands = <Map<String, int>>[];
    for (final (max, fee) in _bands) {
      final m = int.tryParse(max.text.trim());
      final f = int.tryParse(fee.text.trim());
      if (m == null || f == null || m <= 0 || f < 0) return say('Each fee band needs a price limit and a fee');
      bands.add({'maxPrice': m, 'fee': f});
    }
    for (var i = 1; i < bands.length; i++) {
      if (bands[i]['maxPrice']! <= bands[i - 1]['maxPrice']!) {
        return say('Price limits must go up from one band to the next');
      }
    }
    setState(() => _saving = true);
    try {
      final service = context.read<FirebaseService>();
      await service.updateGeneralSetting('adminWhatsApp', phone);
      await service.updateGeneralSetting('paymentLink', link.isEmpty ? '' : normalizePageLink(link));
      await service.updateGeneralSetting('adFreeLimit', free);
      await service.updateGeneralSetting('adPricingTiers', bands);
      _whatsApp.text = phone;
      say('Paid ad settings saved');
    } catch (e) {
      say('Could not save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < 700;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Paid ads',
              'After the free ads, sellers pay the admin and the ad waits for approval.'),
          TextField(
            controller: _whatsApp,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Admin WhatsApp number',
              hintText: '03XXXXXXXXX',
              helperText: 'Sellers message this number to pay',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _link,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Payment link (optional)',
              helperText: 'Leave empty to take payment over WhatsApp only',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _free,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Free ads per member',
              helperText: 'Rejected ads do not count',
            ),
          ),
          const SizedBox(height: 16),
          Text('Fee by item price (Rs)',
              style: GoogleFonts.inter(
                  fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          for (final (i, (max, fee)) in _bands.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: TextField(
                      controller: max,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: i == _bands.length - 1
                            ? 'Any price up to'
                            : (phone ? 'Price up to' : 'Item price up to'),
                        isDense: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: fee,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Fee', isDense: true),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save paid ad settings'),
            ),
          ),
        ],
      ),
    );
  }
}

/// PakSale's own social pages. An empty one opens the network's home page.
class SocialLinksCard extends StatelessWidget {
  const SocialLinksCard({super.key});

  @override
  Widget build(BuildContext context) =>
      _SettingsLoader(builder: (data) => _SocialForm(data: data));
}

class _SocialForm extends StatefulWidget {
  final Map<String, dynamic> data;

  const _SocialForm({required this.data});

  @override
  State<_SocialForm> createState() => _SocialFormState();
}

class _SocialFormState extends State<_SocialForm> {
  late final Map<String, TextEditingController> _links = {
    for (final key in socialNetworkNames.keys)
      key: TextEditingController(
        text: '${(widget.data['socialLinks'] is Map ? widget.data['socialLinks'][key] : null) ?? ''}',
      ),
  };
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _links.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final cleaned = <String, String>{};
    for (final entry in _links.entries) {
      final link = normalizePageLink(entry.value.text);
      if (link == null) {
        messenger.showSnackBar(SnackBar(
          content: Text('${socialNetworkNames[entry.key]}: paste the link to the PakSale page, '
              'not the site\'s home page'),
        ));
        return;
      }
      cleaned[entry.key] = link;
    }
    setState(() => _saving = true);
    try {
      await context.read<FirebaseService>().updateGeneralSetting('socialLinks', cleaned);
      messenger.showSnackBar(const SnackBar(content: Text('Social links saved')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Social links',
              'Links to PakSale\'s own pages. Until a link is added, its icon opens that site\'s home page.'),
          for (final entry in socialNetworkNames.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextField(
                controller: _links[entry.key],
                keyboardType: TextInputType.url,
                decoration: InputDecoration(labelText: entry.value, isDense: true),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save social links'),
            ),
          ),
        ],
      ),
    );
  }
}
