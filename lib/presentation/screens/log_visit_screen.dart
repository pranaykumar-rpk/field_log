import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/visit_outcome.dart';
import '../visits_controller.dart';

class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({super.key, required this.controller});
  final VisitsController controller;

  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _note = TextEditingController();
  final _picker = ImagePicker();
  VisitOutcome _outcome = VisitOutcome.orderPlaced;
  String? _photoPath;
  bool _saving = false;

  @override
  void dispose() {
    _shop.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final photo = await _picker.pickImage(
        source: source,
        imageQuality: 60,
        maxWidth: 800,
      );
      if (mounted && photo != null) setState(() => _photoPath = photo.path);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(source == ImageSource.camera
            ? 'Camera unavailable. Try choosing a photo from the gallery.'
            : 'Could not open the gallery. You can skip the photo.')),
      );
    }
  }

  Future<void> _choosePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null && mounted) await _pick(source);
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.controller.save(
        shopName: _shop.text,
        outcome: _outcome,
        note: _note.text,
        photoPath: _photoPath,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the visit. Please try again.')),
      );
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log a Visit')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Visit details', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            const Text('Saved on this device first.', style: TextStyle(color: Color(0xff52655c))),
            const SizedBox(height: 24),
            TextFormField(
              controller: _shop,
              decoration: const InputDecoration(labelText: 'Shop name', hintText: 'Enter shop name'),
              textCapitalization: TextCapitalization.words,
              validator: (value) => value == null || value.trim().isEmpty ? 'Shop name is required' : null,
            ),
            const SizedBox(height: 24),
            Text('Outcome', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final outcome in VisitOutcome.values)
                  ChoiceChip(
                    label: Text(outcome.label),
                    selected: _outcome == outcome,
                    onSelected: (_) => setState(() => _outcome = outcome),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)', alignLabelWithHint: true),
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 24),
            Text('Shop-front photo', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_photoPath != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(File(_photoPath!), height: 140, fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)),
              ),
              TextButton(onPressed: () => setState(() => _photoPath = null), child: const Text('Remove photo')),
            ] else
              OutlinedButton.icon(
                onPressed: _choosePhoto,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Add photo (optional)'),
              ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(_saving ? 'Saving…' : 'Save Visit'),
            ),
          ],
        ),
      ),
    );
  }
}
