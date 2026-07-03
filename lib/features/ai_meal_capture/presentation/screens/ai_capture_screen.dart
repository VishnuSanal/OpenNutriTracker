import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/bloc/ai_meal_capture_bloc.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/screens/ai_review_screen.dart';
import 'package:opennutritracker/features/ai_meal_capture/presentation/utils/ai_error_message.dart';
import 'package:opennutritracker/generated/l10n.dart';

class AiCaptureScreenArguments {
  final DateTime day;

  const AiCaptureScreenArguments(this.day);
}

/// First screen of the AI meal capture flow: take or pick a photo, preview it,
/// and analyze it. Shows a cancellable loading state while the vision API runs
/// and navigates to the review screen when an estimate is ready.
class AiCaptureScreen extends StatefulWidget {
  const AiCaptureScreen({super.key});

  @override
  State<AiCaptureScreen> createState() => _AiCaptureScreenState();
}

class _AiCaptureScreenState extends State<AiCaptureScreen> {
  final _bloc = locator<AiMealCaptureBloc>();
  final _picker = ImagePicker();
  late DateTime _day;
  bool _argsRead = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_argsRead) {
      final args = ModalRoute.of(context)?.settings.arguments as AiCaptureScreenArguments?;
      _day = args?.day ?? DateTime.now();
      _argsRead = true;
    }
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final file = await _picker.pickImage(source: source, imageQuality: 100);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    _bloc.add(AiImageSelected(bytes));
  }

  void _openReviewScreen(AiCaptureReview state) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: _bloc,
          child: AiReviewScreen(estimate: state.estimate, day: _day),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(S.of(context).aiCaptureTitle)),
      body: BlocConsumer<AiMealCaptureBloc, AiMealCaptureState>(
        bloc: _bloc,
        listenWhen: (prev, curr) => curr is AiCaptureReview || curr is AiCaptureError,
        listener: (context, state) {
          if (state is AiCaptureReview) {
            _openReviewScreen(state);
          } else if (state is AiCaptureError) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(aiErrorMessage(context, state.error))));
          }
        },
        builder: (context, state) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDisclaimerBanner(context),
                  const SizedBox(height: 16),
                  Expanded(child: _buildPreview(context, state)),
                  const SizedBox(height: 16),
                  ..._buildActions(context, state),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDisclaimerBanner(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: colorScheme.onSecondaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              S.of(context).aiCaptureDisclaimerBanner,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview(BuildContext context, AiMealCaptureState state) {
    Widget? image;
    if (state is AiCaptureImageReady) {
      image = Image.memory(state.imageBytes, fit: BoxFit.contain);
    } else if (state is AiCaptureAnalyzing) {
      image = Image.memory(state.imageBytes, fit: BoxFit.contain);
    } else if (state is AiCaptureError && state.imageBytes != null) {
      image = Image.memory(state.imageBytes!, fit: BoxFit.contain);
    }

    if (image == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.no_photography_outlined, size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              S.of(context).aiCaptureNoImageLabel,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: image),
        if (state is AiCaptureAnalyzing)
          Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(S.of(context).aiCaptureAnalyzing, style: const TextStyle(color: Colors.white)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _buildActions(BuildContext context, AiMealCaptureState state) {
    if (state is AiCaptureAnalyzing) {
      return [
        Semantics(
          identifier: 'ai-capture-cancel',
          child: OutlinedButton.icon(
            onPressed: () => _bloc.add(const AiAnalysisCancelled()),
            icon: const Icon(Icons.close),
            label: Text(S.of(context).aiCaptureCancel),
          ),
        ),
      ];
    }

    final hasImage = state is AiCaptureImageReady || (state is AiCaptureError && state.imageBytes != null);

    return [
      Row(
        children: [
          Expanded(
            child: Semantics(
              identifier: 'ai-capture-take-photo',
              child: OutlinedButton.icon(
                onPressed: () => _pickImage(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: Text(S.of(context).aiCaptureTakePhoto),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              identifier: 'ai-capture-choose-photo',
              child: OutlinedButton.icon(
                onPressed: () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(S.of(context).aiCaptureChoosePhoto),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Semantics(
        identifier: 'ai-capture-analyze',
        child: FilledButton.icon(
          onPressed: hasImage ? () => _bloc.add(const AiAnalyzeRequested()) : null,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: Text(S.of(context).aiCaptureAnalyze),
        ),
      ),
    ];
  }
}
