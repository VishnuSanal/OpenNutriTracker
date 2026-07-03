import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/url_const.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/widgets/ai_consent_dialog.dart';
import 'package:opennutritracker/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:url_launcher/url_launcher.dart';

/// Settings subscreen for the opt-in AI meal capture feature: enter/paste the
/// Google Gemini API key, choose the model, review and accept the privacy
/// disclosure, and revoke everything again. The capture entry point elsewhere
/// stays hidden until both a key is stored and consent has been given.
class AiMealCaptureSettingsScreen extends StatefulWidget {
  const AiMealCaptureSettingsScreen({super.key});

  @override
  State<AiMealCaptureSettingsScreen> createState() => _AiMealCaptureSettingsScreenState();
}

class _AiMealCaptureSettingsScreenState extends State<AiMealCaptureSettingsScreen> {
  late final SettingsBloc _settingsBloc;
  final _apiKeyController = TextEditingController();
  bool _obscureKey = true;

  // Gemini model options offered to the user. All are available on Google's
  // free API tier (subject to per-minute/day rate limits).
  static const _modelOptions = <String>['gemini-2.5-flash', 'gemini-2.5-flash-lite', 'gemini-2.5-pro'];

  @override
  void initState() {
    super.initState();
    _settingsBloc = locator<SettingsBloc>();
    _settingsBloc.add(LoadSettingsEvent());
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  String _modelLabel(BuildContext context, String model) {
    switch (model) {
      case 'gemini-2.5-flash-lite':
        return S.of(context).aiSettingsModelFlashLite;
      case 'gemini-2.5-pro':
        return S.of(context).aiSettingsModelPro;
      case 'gemini-2.5-flash':
      default:
        return S.of(context).aiSettingsModelFlash;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(S.of(context).settingsAiMealCaptureTitle)),
      body: BlocBuilder<SettingsBloc, SettingsState>(
        bloc: _settingsBloc,
        builder: (context, state) {
          if (state is! SettingsLoadedState) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Text(S.of(context).aiSettingsIntro, style: Theme.of(context).textTheme.bodyMedium),
              ),
              // Privacy consent
              SwitchListTile(
                secondary: const Icon(Icons.privacy_tip_outlined),
                title: Text(S.of(context).aiSettingsConsentSwitchTitle),
                subtitle: Text(
                  state.aiConsentGiven
                      ? S.of(context).aiSettingsConsentGivenLabel
                      : S.of(context).aiSettingsConsentNotGivenLabel,
                ),
                value: state.aiConsentGiven,
                onChanged: (value) => _onConsentToggled(context, value),
              ),
              const Divider(),
              // API key
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Semantics(
                  identifier: 'ai-settings-api-key-field',
                  child: TextField(
                    controller: _apiKeyController,
                    obscureText: _obscureKey,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: S.of(context).aiSettingsApiKeyLabel,
                      hintText: 'AIza...',
                      helperText: state.aiApiKeyPresent
                          ? S.of(context).aiSettingsApiKeySavedLabel
                          : S.of(context).aiSettingsApiKeyNotSetLabel,
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(S.of(context).aiSettingsApiKeyStoredNote, style: Theme.of(context).textTheme.bodySmall),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Semantics(
                      identifier: 'ai-settings-save-key',
                      child: FilledButton.icon(
                        onPressed: () => _onSaveKeyPressed(context),
                        icon: const Icon(Icons.save_outlined),
                        label: Text(S.of(context).aiSettingsSaveKeyButton),
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (state.aiApiKeyPresent)
                      Semantics(
                        identifier: 'ai-settings-clear-key',
                        child: OutlinedButton.icon(
                          onPressed: () => _onClearKeyPressed(context),
                          icon: const Icon(Icons.delete_outline),
                          label: Text(S.of(context).aiSettingsClearKeyButton),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(),
              // Model selector
              Semantics(
                identifier: 'ai-settings-model',
                child: ListTile(
                  leading: const Icon(Icons.memory_outlined),
                  title: Text(S.of(context).aiSettingsModelLabel),
                  subtitle: Text(_modelLabel(context, state.aiModel)),
                  onTap: () => _showModelDialog(context, state.aiModel),
                ),
              ),
              const Divider(),
              // Privacy policy link
              Semantics(
                identifier: 'ai-settings-privacy-link',
                child: ListTile(
                  leading: const Icon(Icons.open_in_new_outlined),
                  title: Text(S.of(context).aiSettingsPrivacyPolicyLink),
                  onTap: _openPrivacyPolicy,
                ),
              ),
              if (state.aiApiKeyPresent || state.aiConsentGiven)
                Semantics(
                  identifier: 'ai-settings-revoke',
                  child: ListTile(
                    leading: Icon(Icons.power_settings_new_outlined, color: Theme.of(context).colorScheme.error),
                    title: Text(
                      S.of(context).aiSettingsRevokeButton,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                    onTap: () => _onRevokePressed(context),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _onConsentToggled(BuildContext context, bool value) async {
    if (!value) {
      await _settingsBloc.setAiConsentGiven(false);
      return;
    }
    final accepted = await showAiConsentDialog(context);
    if (accepted == true) {
      await _settingsBloc.setAiConsentGiven(true);
    }
  }

  Future<void> _onSaveKeyPressed(BuildContext context) async {
    final key = _apiKeyController.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    final savedLabel = S.of(context).aiSettingsKeySavedSnack;
    if (key.isEmpty) return;
    await _settingsBloc.setAiApiKey(key);
    _apiKeyController.clear();
    messenger.showSnackBar(SnackBar(content: Text(savedLabel)));
  }

  Future<void> _onClearKeyPressed(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final clearedLabel = S.of(context).aiSettingsKeyClearedSnack;
    await _settingsBloc.revokeAiConsentAndKey();
    messenger.showSnackBar(SnackBar(content: Text(clearedLabel)));
  }

  Future<void> _onRevokePressed(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.of(dialogContext).aiSettingsRevokeConfirmTitle),
        content: Text(S.of(dialogContext).aiSettingsRevokeConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(S.of(dialogContext).dialogCancelLabel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(dialogContext).colorScheme.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(S.of(dialogContext).aiSettingsRevokeButton),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _settingsBloc.revokeAiConsentAndKey();
    }
  }

  Future<void> _showModelDialog(BuildContext context, String currentModel) async {
    String selectedModel = currentModel;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          contentPadding: EdgeInsets.zero,
          title: Text(S.of(dialogContext).aiSettingsModelLabel),
          content: StatefulBuilder(
            builder: (context, setState) {
              return RadioGroup<String>(
                groupValue: selectedModel,
                onChanged: (value) {
                  if (value != null) setState(() => selectedModel = value);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _modelOptions
                      .map((model) => RadioListTile<String>(value: model, title: Text(_modelLabel(context, model))))
                      .toList(),
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(S.of(dialogContext).dialogCancelLabel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(S.of(dialogContext).dialogOKLabel),
            ),
          ],
        );
      },
    );
    if (confirmed == true && selectedModel != currentModel) {
      await _settingsBloc.setAiModel(selectedModel);
    }
  }

  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.parse(URLConst.aiPrivacyPolicyURL);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
