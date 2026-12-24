import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/contact.dart';
import '../services/database_helper.dart';
import '../theme/motion.dart';
import '../utils/app_text.dart';
import '../widgets/shapes.dart';

/// Adds a contact, or edits [existing]. Resolves to true once saved.
Future<bool> showContactEditorSheet(
  BuildContext context, {
  Contact? existing,
  required int suggestedStyle,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) =>
        _ContactEditorSheet(existing: existing, suggestedStyle: suggestedStyle),
  );
  return saved ?? false;
}

class _ContactEditorSheet extends StatefulWidget {
  const _ContactEditorSheet({
    required this.existing,
    required this.suggestedStyle,
  });

  final Contact? existing;
  final int suggestedStyle;

  @override
  State<_ContactEditorSheet> createState() => _ContactEditorSheetState();
}

class _ContactEditorSheetState extends State<_ContactEditorSheet> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late bool _showNote = _note.text.isNotEmpty;
  late int _style = widget.existing == null
      ? widget.suggestedStyle
      : AvatarStyle.indexFor(widget.existing!.id, widget.existing!.colorIndex);
  int _spins = 0;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final note = _note.text.trim();
    final colorIndex = AvatarStyle.storedIndex(_style);
    final existing = widget.existing;
    if (existing == null) {
      await DatabaseHelper.instance.insertContact(
        Contact(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: name,
          transactions: [],
          note: note.isEmpty ? null : note,
          colorIndex: colorIndex,
        ),
      );
    } else {
      await DatabaseHelper.instance.updateContact(
        existing.copyWith(
          name: name,
          note: note.isEmpty ? null : note,
          clearNote: note.isEmpty,
          colorIndex: colorIndex,
        ),
      );
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final brightness = Theme.of(context).brightness;
    final style = AvatarStyle.all[_style];
    final tones = style.tones(brightness);
    final initials = Contact(
      id: '',
      name: _name.text,
      transactions: const [],
    ).avatarInitials;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpringValue(
              from: 0,
              value: 1,
              spring: Springs.expressiveDefaultSpatial,
              builder: (context, t, _) => Transform.scale(
                scale: 0.4 + 0.6 * t,
                child: SpringValue(
                  value: _spins.toDouble(),
                  spring: Springs.expressiveSlowSpatial,
                  builder: (context, spin, _) => MorphShape(
                    shape: style.shape,
                    color: tones.primaryContainer,
                    size: 112,
                    turns: spin * 0.5,
                    child: Text(
                      initials,
                      style: text.displaySmallEmphasized?.copyWith(
                        color: tones.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              widget.existing == null
                  ? AppText.t(context, 'افزودن مخاطب جدید', 'Add New Contact')
                  : AppText.t(context, 'ویرایش مخاطب', 'Edit Contact'),
              textAlign: TextAlign.center,
              style: text.headlineSmallEmphasized,
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _name,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: AppText.t(context, 'نام مخاطب', 'Contact name'),
              ),
            ),
            const SizedBox(height: 10),
            if (_showNote)
              Entrance(
                offset: -24,
                child: TextField(
                  controller: _note,
                  decoration: InputDecoration(
                    hintText: AppText.t(
                      context,
                      'یادداشت اختیاری (مثلاً همکار، هم‌اتاقی...)',
                      'Optional note (e.g. roommate, friend...)',
                    ),
                  ),
                ),
              )
            else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => setState(() => _showNote = true),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    AppText.t(
                      context,
                      'افزودن یادداشت اختیاری',
                      'Add optional note',
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                AppText.t(context, 'شکل و رنگ آواتار', 'Avatar style'),
                style: text.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < AvatarStyle.all.length; i++)
                  Flexible(child: _buildSwatch(i, brightness)),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      sizeVariant: ButtonSizeVariant.medium,
                    ),
                    onPressed: () => Navigator.pop(context, false),
                    child: FittedBox(
                      child: Text(AppText.t(context, 'انصراف', 'Cancel')),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      sizeVariant: ButtonSizeVariant.medium,
                    ),
                    onPressed: _name.text.trim().isEmpty ? null : _save,
                    child: Text(AppText.t(context, 'تایید', 'Confirm')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwatch(int index, Brightness brightness) {
    final style = AvatarStyle.all[index];
    final tones = style.tones(brightness);
    final selected = index == _style;
    return Semantics(
      button: true,
      selected: selected,
      label: AppText.t(context, 'آواتار ${index + 1}', 'Avatar ${index + 1}'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _style = index;
            _spins++;
          });
        },
        child: SizedBox(
          height: 48,
          child: Center(
            child: SpringValue(
              value: selected ? 1 : 0,
              builder: (context, t, _) => Transform.scale(
                scale: 0.84 + 0.2 * t,
                child: MorphShape(
                  shape: selected ? style.shape : MaterialShapes.circle,
                  color: Color.lerp(
                    tones.primaryContainer,
                    tones.primary,
                    t.clamp(0.0, 1.0),
                  )!,
                  size: 38,
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: tones.onPrimary,
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
