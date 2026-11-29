import 'dart:math';

import 'package:flutter/material.dart';

import 'package:savage_rehab_for_concussion/theme.dart';

class CognitiveScreen extends StatefulWidget {
  const CognitiveScreen({super.key});

  @override
  State<CognitiveScreen> createState() => _CognitiveScreenState();
}

/// What the user should match for the current round.
enum _Rule { matchShape, matchColor, matchSize, matchWord }

enum _CardSize { small, large }

class _CognitiveScreenState extends State<CognitiveScreen> {
  final _rng = Random();

  int _level = 1;
  int _streak = 0;
  int _mistakes = 0;

  _Rule _rule = _Rule.matchShape;
  _ShapeCard _card = const _ShapeCard(
    shape: _CardShape.circle,
    color: Colors.blue,
    size: _CardSize.large,
    word: 'Blue',
  );
  late List<_Choice> _choices;

  @override
  void initState() {
    super.initState();
    _nextRound();
  }

  void _nextRound() {
    final shapes = _CardShape.values;
    final palette = <Color>[Colors.blue, Colors.green, Colors.orange, Colors.purple, Colors.teal];

    // Progression is driven by number of attributes the user must monitor.
    // Level 1: shape only
    // Level 2-3: add color (and rule can switch)
    // Level 4-5: add size
    // Level 6+: add word (Stroop-style interference)
    final enabledRules = <_Rule>[
      _Rule.matchShape,
      if (_level >= 2) _Rule.matchColor,
      if (_level >= 4) _Rule.matchSize,
      if (_level >= 6) _Rule.matchWord,
    ];

    final shape = shapes[_rng.nextInt(shapes.length)];
    final color = (_level >= 2) ? palette[_rng.nextInt(palette.length)] : Colors.blue;
    final size = (_level >= 4) ? (_rng.nextBool() ? _CardSize.large : _CardSize.small) : _CardSize.large;

    // Word can intentionally conflict with ink color at higher levels.
    final wordColor = palette[_rng.nextInt(palette.length)];
    final word = (_level >= 6) ? _colorName(wordColor) : _colorName(color);

    final rule = enabledRules[_rng.nextInt(enabledRules.length)];

    _Choice correct;
    switch (rule) {
      case _Rule.matchShape:
        correct = _Choice(text: shape.label, shape: shape, color: null, size: null, word: null);
        break;
      case _Rule.matchColor:
        correct = _Choice(text: _colorName(color), shape: null, color: color, size: null, word: null);
        break;
      case _Rule.matchSize:
        correct = _Choice(text: size == _CardSize.large ? 'Large' : 'Small', shape: null, color: null, size: size, word: null);
        break;
      case _Rule.matchWord:
        correct = _Choice(text: word, shape: null, color: null, size: null, word: word);
        break;
    }

    // Wrong answers should include plausible distractors from *other* attributes too.
    final wrong = <_Choice>[];
    void addIfUnique(_Choice c) {
      if (c.text == correct.text) return;
      if (wrong.any((w) => w.text == c.text)) return;
      wrong.add(c);
    }

    // Always include at least one cross-attribute distractor.
    switch (rule) {
      case _Rule.matchColor:
        addIfUnique(_Choice(text: shape.label, shape: shape, color: null, size: null, word: null));
        break;
      case _Rule.matchShape:
        addIfUnique(_Choice(text: _colorName(color), shape: null, color: color, size: null, word: null));
        break;
      case _Rule.matchSize:
        addIfUnique(_Choice(text: shape.label, shape: shape, color: null, size: null, word: null));
        break;
      case _Rule.matchWord:
        addIfUnique(_Choice(text: _colorName(color), shape: null, color: color, size: null, word: null));
        break;
    }

    while (wrong.length < 2) {
      late final _Choice candidate;
      final pick = _rng.nextInt(4);
      if (pick == 0) {
        final s = shapes[_rng.nextInt(shapes.length)];
        candidate = _Choice(text: s.label, shape: s, color: null, size: null, word: null);
      } else if (pick == 1) {
        final c = palette[_rng.nextInt(palette.length)];
        candidate = _Choice(text: _colorName(c), shape: null, color: c, size: null, word: null);
      } else if (pick == 2) {
        final s = _rng.nextBool() ? _CardSize.large : _CardSize.small;
        candidate = _Choice(text: s == _CardSize.large ? 'Large' : 'Small', shape: null, color: null, size: s, word: null);
      } else {
        final c = palette[_rng.nextInt(palette.length)];
        final w = _colorName(c);
        candidate = _Choice(text: w, shape: null, color: null, size: null, word: w);
      }
      addIfUnique(candidate);
    }

    final all = [correct, ...wrong]..shuffle(_rng);

    setState(() {
      _rule = rule;
      _card = _ShapeCard(shape: shape, color: color, size: size, word: word);
      _choices = all;
    });
  }

  void _onChoice(_Choice choice) {
    final isCorrect = switch (_rule) {
      _Rule.matchShape => choice.shape == _card.shape,
      _Rule.matchColor => choice.color == _card.color,
      _Rule.matchSize => choice.size == _card.size,
      _Rule.matchWord => choice.word == _card.word,
    };

    if (isCorrect) {
      setState(() {
        _streak += 1;
        if (_streak % 5 == 0) _level = (_level + 1).clamp(1, 6);
      });
    } else {
      setState(() {
        _mistakes += 1;
        _streak = 0;
        if (_mistakes % 3 == 0) _level = (_level - 1).clamp(1, 6);
      });
    }

    _nextRound();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Cognitive')),
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
                ),
                child: Row(
                  children: [
                    Text('Level $_level', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const Spacer(),
                    Text(
                      _ruleLabel(_rule),
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 0.78,
                    child: _CognitiveCardView(card: _card, rule: _rule),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: _ChoiceButton(label: _choices[0].text, onTap: () => _onChoice(_choices[0]))),
                  const SizedBox(width: 12),
                  Expanded(child: _ChoiceButton(label: _choices[1].text, onTap: () => _onChoice(_choices[1]))),
                  const SizedBox(width: 12),
                  Expanded(child: _ChoiceButton(label: _choices[2].text, onTap: () => _onChoice(_choices[2]))),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Keep it light. If symptoms rise >4 points, stop and rest.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class _CognitiveCardView extends StatelessWidget {
  const _CognitiveCardView({required this.card, required this.rule});
  final _ShapeCard card;
  final _Rule rule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface;
    final outline = theme.colorScheme.outline.withValues(alpha: 0.16);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: outline),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: _ShapeIcon(
                shape: card.shape,
                color: card.color,
                size: card.size == _CardSize.large ? 124 : 78,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              children: [
                Text(
                  'RULE',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900, letterSpacing: 1.1, color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                Text(
                  switch (rule) {
                    _Rule.matchShape => 'SHAPE',
                    _Rule.matchColor => 'COLOR',
                    _Rule.matchSize => 'SIZE',
                    _Rule.matchWord => 'WORD',
                  },
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Word shown: ${card.word}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShapeIcon extends StatelessWidget {
  const _ShapeIcon({required this.shape, required this.color, required this.size});
  final _CardShape shape;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    switch (shape) {
      case _CardShape.circle:
        return Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
      case _CardShape.square:
        return Container(width: size, height: size, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)));
      case _CardShape.triangle:
        return CustomPaint(size: Size(size, size), painter: _TrianglePainter(color: color));
      case _CardShape.diamond:
        return Transform.rotate(
          angle: pi / 4,
          child: Container(width: size * 0.9, height: size * 0.9, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14))),
        );
    }
  }
}

class _TrianglePainter extends CustomPainter {
  const _TrianglePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) => oldDelegate.color != color;
}

enum _CardShape { circle, square, triangle, diamond }

extension on _CardShape {
  String get label {
    switch (this) {
      case _CardShape.circle:
        return 'Circle';
      case _CardShape.square:
        return 'Square';
      case _CardShape.triangle:
        return 'Triangle';
      case _CardShape.diamond:
        return 'Diamond';
    }
  }
}

class _ShapeCard {
  const _ShapeCard({required this.shape, required this.color, required this.size, required this.word});
  final _CardShape shape;
  final Color color;
  final _CardSize size;
  final String word;
}

class _Choice {
  const _Choice({required this.text, required this.shape, required this.color, required this.size, required this.word});
  final String text;
  final _CardShape? shape;
  final Color? color;
  final _CardSize? size;
  final String? word;
}

String _ruleLabel(_Rule r) {
  switch (r) {
    case _Rule.matchShape:
      return 'Match: shape';
    case _Rule.matchColor:
      return 'Match: color';
    case _Rule.matchSize:
      return 'Match: size';
    case _Rule.matchWord:
      return 'Match: word';
  }
}

String _colorName(Color c) {
  if (c == Colors.blue) return 'Blue';
  if (c == Colors.green) return 'Green';
  if (c == Colors.orange) return 'Orange';
  if (c == Colors.purple) return 'Purple';
  if (c == Colors.teal) return 'Teal';
  return 'Color';
}
