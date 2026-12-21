import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'loading.dart';
import 'theme.dart';
import 'widgets.dart';

const projectUrl = 'https://github.com/iotserver24/movie-box';
const donationUrl = 'https://ai.xibebase.in';

class DonateButton extends StatefulWidget {
  const DonateButton({super.key});

  @override
  State<DonateButton> createState() => _DonateButtonState();
}

class _DonateButtonState extends State<DonateButton> {
  bool opening = false;

  Future<void> donate() async {
    if (opening) return;
    setState(() => opening = true);
    try {
      final opened = await launchUrl(
        Uri.parse(donationUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw StateError('No browser available');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Could not open a browser. Copy the donation link instead.',
            ),
            action: SnackBarAction(
              label: 'Copy link',
              onPressed: () async {
                await Clipboard.setData(const ClipboardData(text: donationUrl));
              },
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    style: FilledButton.styleFrom(
      backgroundColor: AppColors.accentSoft,
      foregroundColor: AppColors.accentBright,
      side: const BorderSide(color: AppColors.borderAccent),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      shape: RoundedRectangleBorder(borderRadius: AppRadii.mdAll),
    ),
    onPressed: opening ? null : donate,
    icon: const Icon(Icons.favorite_outline_rounded, size: 18),
    label: Text(opening ? 'Opening donation page' : 'Donate'),
  );
}

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Credits and licenses')),
    body: SafeArea(
      child: AmbientGlowBackdrop(
        alignment: const Alignment(-0.8, -0.9),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          children: [
            GlassSurface(
              padding: const EdgeInsets.all(20),
              borderColor: AppColors.borderAccent,
              color: AppColors.surfaceElevated,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const MovieBoxWordmark(title: 'Movie Box'),
                  const SizedBox(height: 12),
                  Text(
                    'Movie Box by R3AP3R Editz',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Based on Movie Box by R3AP3R Editz · Modified UI edition (Cinematic UI Overhaul by shadowguarda)',
                    style: TextStyle(
                      color: AppColors.accentBright,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const SelectableText(
                    projectUrl,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Source-available, not OSI-approved open source. '
                    'Keep creator credit, never add advertising, and never sell '
                    'the software or charge for access. See the full license below.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassSurface(
              color: AppColors.surface,
              child: ListTile(
                leading: const Icon(
                  Icons.description_outlined,
                  color: AppColors.accentBright,
                ),
                title: const Text('Movie Box license'),
                subtitle: const Text(
                  'Full terms, available offline',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BundledNoticeScreen(
                      title: 'Movie Box license',
                      asset: 'assets/notices/LICENSE',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            GlassSurface(
              color: AppColors.surface,
              child: ListTile(
                leading: const Icon(
                  Icons.people_outline_rounded,
                  color: AppColors.accentBright,
                ),
                title: const Text('Project acknowledgments'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BundledNoticeScreen(
                      title: 'Project acknowledgments',
                      asset: 'assets/notices/CREDITS.md',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            GlassSurface(
              color: AppColors.surface,
              child: ListTile(
                leading: const Icon(
                  Icons.article_outlined,
                  color: AppColors.accentBright,
                ),
                title: const Text('Dependency licenses'),
                subtitle: const Text(
                  'Third-party packages retain their own terms',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Movie Box',
                  applicationLegalese: 'Movie Box by R3AP3R Editz',
                ),
              ),
            ),
            const Divider(height: 30),
            Text(
              'Optional donations',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            const Text(
              'Donations support the creator and do not unlock features or access. '
              'The external support page is XibeCode-branded and says donor names, '
              'avatars, amounts, and reviews will be public. Review its current '
              'notice before donating.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
            const SelectableText(
              donationUrl,
              style: TextStyle(
                color: AppColors.accentBright,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            const DonateButton(),
            const SizedBox(height: 6),
            TextButton.icon(
              icon: const Icon(Icons.copy_outlined, size: 18),
              label: const Text('Copy donation link'),
              onPressed: () async {
                await Clipboard.setData(const ClipboardData(text: donationUrl));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Donation link copied.')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class BundledNoticeScreen extends StatefulWidget {
  final String title;
  final String asset;
  const BundledNoticeScreen({
    super.key,
    required this.title,
    required this.asset,
  });

  @override
  State<BundledNoticeScreen> createState() => _BundledNoticeScreenState();
}

class _BundledNoticeScreenState extends State<BundledNoticeScreen> {
  late final Future<String> notice = rootBundle.loadString(widget.asset);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: SafeArea(
      child: FutureBuilder<String>(
        future: notice,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'This build is missing its notice. '
                'Get a complete build before redistributing it.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: MovieBoxLoader(label: 'Loading notice'),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: GlassSurface(
              padding: const EdgeInsets.all(18),
              color: AppColors.surface,
              child: SelectableText(
                snapshot.data!,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13.5,
                  height: 1.55,
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
