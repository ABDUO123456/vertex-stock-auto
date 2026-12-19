import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_strings.dart';
import '../../models/part.dart';
import '../../models/stock_movement.dart';
import '../../state/inventory_provider.dart';
import 'part_form_screen.dart';

class PartDetailScreen extends StatefulWidget {
  const PartDetailScreen({super.key, required this.partId});

  final String partId;

  @override
  State<PartDetailScreen> createState() => _PartDetailScreenState();
}

class _PartDetailScreenState extends State<PartDetailScreen> {
  late Future<Part?> _partFuture;
  late Future<List<StockMovement>> _movementsFuture;

  @override
  void initState() {
    super.initState();
    _partFuture = context.read<InventoryProvider>().getPart(widget.partId);
    _movementsFuture =
        context.read<InventoryProvider>().movementsFor(widget.partId);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<InventoryProvider>().language);
    return FutureBuilder<Part?>(
      future: _partFuture,
      builder: (context, snapshot) {
        final part = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(strings.text('details')),
            actions: [
              if (part != null)
                IconButton(
                  tooltip: strings.text('edit'),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () async {
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => PartFormScreen(part: part),
                      ),
                    );
                    if (mounted) {
                      setState(() {
                        _partFuture = context
                            .read<InventoryProvider>()
                            .getPart(widget.partId);
                        _movementsFuture = context
                            .read<InventoryProvider>()
                            .movementsFor(widget.partId);
                      });
                    }
                  },
                ),
            ],
          ),
          body: snapshot.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : snapshot.hasError
                  ? Center(child: Text(snapshot.error.toString()))
              : part == null
                  ? Center(child: Text(strings.text('no_results')))
                  : _detailBody(part, strings),
        );
      },
    );
  }

  Widget _detailBody(Part part, AppStrings strings) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (part.photos.isNotEmpty)
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: part.photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) => ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(
                  File(part.photos[index]),
                  width: 240,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    width: 240,
                    child: ColoredBox(
                      color: Color(0xFF202C39),
                      child: Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
              ),
            ),
          )
        else
          Container(
            height: 120,
            decoration: BoxDecoration(
              color: const Color(0xFF151F2B),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.photo_camera_back_outlined,
              size: 38,
              color: Colors.white38,
            ),
          ),
        const SizedBox(height: 16),
        Text(part.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Tag(text: _statusLabel(strings, part.status), color: _statusColor(part.status)),
            _Tag(
              text: strings.text(part.condition.storageValue),
              color: const Color(0xFF00D4FF),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _InfoCard(
          entries: [
            (strings.text('category'), part.category),
            (strings.text('car_brand'), part.carBrand),
            (strings.text('car_model'), part.carModel),
            (strings.text('year_range'), part.yearRange),
            (strings.text('oem_code'), part.oemCode),
            (strings.text('vin_notes'), part.vinNotes),
            (strings.text('storage_zone'), part.storageZone),
            (strings.text('created'), _formatDate(part.createdAt)),
            (strings.text('updated'), _formatDate(part.updatedAt)),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          strings.text('confirm_action'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (part.status == PartStatus.inStock)
              OutlinedButton.icon(
                onPressed: () => _startMovement(
                  context,
                  part,
                  MovementAction.reservation,
                  strings,
                ),
                icon: const Icon(Icons.bookmark_border),
                label: Text(strings.text('reserve')),
              ),
            if (part.status == PartStatus.inStock ||
                part.status == PartStatus.reserved)
              FilledButton.icon(
                onPressed: () => _startMovement(
                  context,
                  part,
                  MovementAction.checkOut,
                  strings,
                ),
                icon: const Icon(Icons.outbound_outlined),
                label: Text(strings.text('check_out')),
              ),
            if (part.status == PartStatus.checkedOut ||
                part.status == PartStatus.reserved)
              FilledButton.icon(
                onPressed: () => _startMovement(
                  context,
                  part,
                  MovementAction.returnToStock,
                  strings,
                ),
                icon: const Icon(Icons.assignment_return_outlined),
                label: Text(strings.text('check_in')),
              ),
            OutlinedButton.icon(
              onPressed: () => _startMovement(
                context,
                part,
                MovementAction.locationTransfer,
                strings,
              ),
              icon: const Icon(Icons.drive_file_move_outline),
              label: Text(strings.text('transfer')),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          strings.text('movement_history'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        FutureBuilder<List<StockMovement>>(
          future: _movementsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Text(
                snapshot.error.toString(),
                style: const TextStyle(color: Color(0xFFFF8B72)),
              );
            }
            final movements = snapshot.data ?? const <StockMovement>[];
            if (movements.isEmpty) return Text(strings.text('no_movements'));
            return Column(
              children: movements
                  .map((movement) => _MovementTile(
                        movement: movement,
                        strings: strings,
                      ))
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _startMovement(
    BuildContext context,
    Part part,
    MovementAction action,
    AppStrings strings,
  ) async {
    final input = await showModalBottomSheet<_MovementInput>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MovementSheet(action: action, strings: strings),
    );
    if (input == null || !context.mounted) return;
    try {
      await context.read<InventoryProvider>().movePart(
            partId: part.id,
            action: action,
            technicianName: input.technician,
            note: input.note,
            newLocation: input.location,
          );
      if (!mounted) return;
      setState(() {
        _partFuture = context.read<InventoryProvider>().getPart(part.id);
        _movementsFuture =
            context.read<InventoryProvider>().movementsFor(part.id);
      });
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }
}

class _MovementSheet extends StatefulWidget {
  const _MovementSheet({required this.action, required this.strings});

  final MovementAction action;
  final AppStrings strings;

  @override
  State<_MovementSheet> createState() => _MovementSheetState();
}

class _MovementSheetState extends State<_MovementSheet> {
  final _formKey = GlobalKey<FormState>();
  final _technician = TextEditingController();
  final _note = TextEditingController();
  final _location = TextEditingController();

  @override
  void dispose() {
    _technician.dispose();
    _note.dispose();
    _location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final isTransfer = widget.action == MovementAction.locationTransfer;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.text('confirm_action'),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                _input(_technician, strings.text('technician'), required: true),
                if (isTransfer) ...[
                  const SizedBox(height: 12),
                  _input(
                    _location,
                    strings.text('new_location'),
                    required: true,
                  ),
                ],
                const SizedBox(height: 12),
                _input(_note, strings.text('note'), maxLines: 3),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    if (!_formKey.currentState!.validate()) return;
                    Navigator.of(context).pop(
                      _MovementInput(
                        technician: _technician.text.trim(),
                        note: _note.text.trim(),
                        location: isTransfer ? _location.text.trim() : null,
                      ),
                    );
                  },
                  child: Text(_actionLabel(strings, widget.action)),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(strings.text('cancel')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _input(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
  }) =>
      TextFormField(
        controller: controller,
        maxLines: maxLines,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label),
        validator: required
            ? (value) => value == null || value.trim().isEmpty
                ? widget.strings.text('required')
                : null
            : null,
      );
}

class _MovementInput {
  const _MovementInput({
    required this.technician,
    required this.note,
    required this.location,
  });

  final String technician;
  final String note;
  final String? location;
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.movement, required this.strings});

  final StockMovement movement;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.history, color: Color(0xFF00D4FF), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _actionLabel(strings, movement.action),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      _formatDate(movement.occurredAt),
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${strings.text('technician')}: ${movement.technicianName}',
                  style: const TextStyle(color: Colors.white70),
                ),
                if (movement.previousStatus != null)
                  Text(
                    '${_statusLabel(strings, movement.previousStatus!)} → '
                    '${_statusLabel(strings, movement.newStatus)}',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                if (movement.previousLocation != movement.newLocation)
                  Text(
                    '${movement.previousLocation.isEmpty ? '—' : movement.previousLocation}'
                    ' → ${movement.newLocation}',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                if (movement.note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(movement.note),
                ],
              ],
            ),
          ),
        ),
      );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.entries});

  final List<(String, String)> entries;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: entries
                .where((entry) => entry.$2.isNotEmpty)
                .map(
                  (entry) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            entry.$1,
                            style: const TextStyle(color: Colors.white54),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            entry.$2,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      );
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color.withOpacity(0.13),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(text, style: TextStyle(color: color, fontSize: 12)),
        ),
      );
}

String _statusLabel(AppStrings strings, PartStatus status) => switch (status) {
      PartStatus.inStock => strings.text('in_stock'),
      PartStatus.reserved => strings.text('reserved'),
      PartStatus.checkedOut => strings.text('checked_out'),
    };

String _actionLabel(AppStrings strings, MovementAction action) => switch (action) {
      MovementAction.initialCheckIn => strings.text('initial_check_in'),
      MovementAction.reservation => strings.text('reservation'),
      MovementAction.checkOut => strings.text('check_out_action'),
      MovementAction.returnToStock => strings.text('return'),
      MovementAction.locationTransfer => strings.text('location_transfer'),
    };

Color _statusColor(PartStatus status) => switch (status) {
      PartStatus.inStock => const Color(0xFF50D890),
      PartStatus.reserved => const Color(0xFFFFC857),
      PartStatus.checkedOut => const Color(0xFFFF8B72),
    };

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}
