import 'package:flutter/material.dart';
import 'package:opennutritracker/core/utils/url_const.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:url_launcher/url_launcher.dart';

/// One-time privacy disclosure shown before the AI meal capture feature can be
/// used. Explains that the selected photo leaves the device and is sent to
/// Google's Gemini API, links to the privacy terms, and requires an explicit
/// "I understand" confirmation. Returns `true` when the user accepts.
Future<bool?> showAiConsentDialog(BuildContext context) {
  return showDialog<bool>(context: context, builder: (dialogContext) => const _AiConsentDialog());
}

class _AiConsentDialog extends StatelessWidget {
  const _AiConsentDialog();

  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.parse(URLConst.aiPrivacyPolicyURL);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(S.of(context).aiConsentTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(S.of(context).aiConsentBody),
            const SizedBox(height: 12),
            Semantics(
              identifier: 'ai-consent-privacy-link',
              child: TextButton(onPressed: _openPrivacyPolicy, child: Text(S.of(context).aiSettingsPrivacyPolicyLink)),
            ),
          ],
        ),
      ),
      actions: [
        Semantics(
          identifier: 'ai-consent-cancel',
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.of(context).dialogCancelLabel),
          ),
        ),
        Semantics(
          identifier: 'ai-consent-agree',
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.of(context).aiConsentAgreeButton),
          ),
        ),
      ],
    );
  }
}
