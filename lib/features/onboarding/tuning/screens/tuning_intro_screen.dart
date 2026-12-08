import 'package:flutter/material.dart';

class TuningIntroScreen extends StatelessWidget {
  const TuningIntroScreen({
    super.key,
    required this.onPreview,
    required this.onPlay,
  });

  final VoidCallback onPreview;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Choose your bedtime sound',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onPreview,
                child: const Text('Compare sounds'),
              ),
              TextButton(
                onPressed: onPlay,
                child: const Text('Play pink noise now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
