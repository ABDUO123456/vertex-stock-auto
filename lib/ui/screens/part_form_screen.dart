import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_strings.dart';
import '../../models/part.dart';
import '../../services/photo_service.dart';
import '../../state/inventory_provider.dart';

class PartFormScreen extends StatefulWidget {
  const PartFormScreen({super.key, this.part});

  final Part? part;

  @override
  State<PartFormScreen> createState() => _PartFormScreenState();
}

class _PartFormScreenState extends State<PartFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _photoService = PhotoService();
  late final TextEditingController _name;
  late final TextEditingController _category;
  late final TextEditingController _brand;
  late final TextEditingController _model;
  late final TextEditingController _years;
  late final TextEditingController _oem;
  late final TextEditingController _vinNotes;
  late final TextEditingController _zone;
  late final TextEditingController _technician;
  late List<String> _photos;
  late PartCondition _condition;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final part = widget.part;
    _name = TextEditingController(text: part?.name ?? '');
    _category = TextEditingController(text: part?.category ?? '');
    _brand = TextEditingController(text: part?.carBrand ?? '');
    _model = TextEditingController(text: part?.carModel ?? '');
    _years = TextEditingController(text: part?.yearRange ?? '');
    _oem = TextEditingController(text: part?.oemCode ?? '');
    _vinNotes = TextEditingController(text: part?.vinNotes ?? '');
    _zone = TextEditingController(text: part?.storageZone ?? '');
    _technician = TextEditingController();
    _photos = List.of(part?.photos ?? const []);
    _condition = part?.condition ?? PartCondition.salvageOriginal;
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _brand.dispose();
    _model.dispose();
    _years.dispose();
    _oem.dispose();
    _vinNotes.dispose();
    _zone.dispose();
    _technician.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<InventoryProvider>().language);
    final isEditing = widget.part != null;
    return Scaffold(
      appBar: AppBar(title: Text(strings.text(isEditing ? 'edit' : 'add_part'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _field(_name, strings.text('name'), required: true),
            const SizedBox(height: 12),
            _field(_category, strings.text('category'), required: true),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _field(_brand, strings.text('car_brand'))),
                const SizedBox(width: 10),
                Expanded(child: _field(_model, strings.text('car_model'))),
              ],
            ),
            const SizedBox(height: 12),
            _field(_years, strings.text('year_range')),
            const SizedBox(height: 12),
            _field(_oem, strings.text('oem_code')),
            const SizedBox(height: 12),
            _field(
              _vinNotes,
              strings.text('vin_notes'),
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            _field(_zone, strings.text('storage_zone'), required: true),
            const SizedBox(height: 12),
            DropdownButtonFormField<PartCondition>(
              value: _condition,
              decoration: InputDecoration(labelText: strings.text('condition')),
              items: PartCondition.values
                  .map(
                    (condition) => DropdownMenuItem(
                      value: condition,
                      child: Text(strings.text(condition.storageValue)),
                    ),
                  )
                  .toList(),
              onChanged: (condition) {
                if (condition != null) setState(() => _condition = condition);
              },
            ),
            const SizedBox(height: 20),
            Text(
              strings.text('photos'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final photoPath in _photos)
                  _PhotoPreview(
                    path: photoPath,
                    onRemove: () => setState(() => _photos.remove(photoPath)),
                    removeLabel: strings.text('remove_photo'),
                  ),
                _PhotoAction(
                  icon: Icons.camera_alt_outlined,
                  label: strings.text('camera'),
                  onPressed: () => _addPhoto(context, fromCamera: true),
                ),
                _PhotoAction(
                  icon: Icons.photo_library_outlined,
                  label: strings.text('gallery'),
                  onPressed: () => _addPhoto(context, fromCamera: false),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _field(
              _technician,
              strings.text('technician'),
              required: true,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : () => _save(context),
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(strings.text('save')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) =>
      TextFormField(
        controller: controller,
        maxLines: maxLines,
        textCapitalization: textCapitalization,
        decoration: InputDecoration(labelText: label),
        validator: required
            ? (value) => value == null || value.trim().isEmpty
                ? AppStrings(context.read<InventoryProvider>().language)
                    .text('required')
                : null
            : null,
      );

  Future<void> _addPhoto(
    BuildContext context, {
    required bool fromCamera,
  }) async {
    try {
      final path = fromCamera
          ? await _photoService.capture()
          : await _photoService.chooseFromGallery();
      if (path != null && mounted) setState(() => _photos.add(path));
    } catch (error) {
      if (mounted) {
        _showMessage('${AppStrings(context.read<InventoryProvider>().language).text('photo_permission')} $error');
      }
    }
  }

  Future<void> _save(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    final original = widget.part;
    final part = Part(
      id: original?.id ?? 'part-${now.microsecondsSinceEpoch}',
      name: _name.text.trim(),
      category: _category.text.trim(),
      carBrand: _brand.text.trim(),
      carModel: _model.text.trim(),
      yearRange: _years.text.trim(),
      oemCode: _oem.text.trim(),
      vinNotes: _vinNotes.text.trim(),
      storageZone: _zone.text.trim(),
      condition: _condition,
      status: original?.status ?? PartStatus.inStock,
      photos: List.unmodifiable(_photos),
      createdAt: original?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      await context.read<InventoryProvider>().savePart(
            part,
            technicianName: _technician.text.trim(),
          );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({
    required this.path,
    required this.onRemove,
    required this.removeLabel,
  });

  final String path;
  final VoidCallback onRemove;
  final String removeLabel;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 92,
        height: 92,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: Color(0xFF202C39),
                  child: Icon(Icons.broken_image_outlined),
                ),
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: IconButton.filledTonal(
                tooltip: removeLabel,
                visualDensity: VisualDensity.compact,
                onPressed: onRemove,
                icon: const Icon(Icons.close, size: 16),
              ),
            ),
          ],
        ),
      );
}

class _PhotoAction extends StatelessWidget {
  const _PhotoAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      );
}
