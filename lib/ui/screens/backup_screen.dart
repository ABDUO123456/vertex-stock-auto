import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_strings.dart';
import '../../state/inventory_provider.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _working = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<InventoryProvider>().language);
    return Scaffold(
      appBar: AppBar(title: Text(strings.text('backups'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            strings.text('backup_export'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            strings.text('backup_description'),
            style: TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _working ? null : () => _export(asCsv: false, strings: strings),
            icon: const Icon(Icons.data_object),
            label: Text(strings.text('json_backup')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _working ? null : () => _export(asCsv: true, strings: strings),
            icon: const Icon(Icons.table_chart_outlined),
            label: Text(strings.text('csv_backup')),
          ),
          const SizedBox(height: 28),
          Text(
            strings.text('backup_import'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            strings.text('backup_warning'),
            style: const TextStyle(color: Color(0xFFFFC857)),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _working ? null : () => _confirmImport(strings),
            icon: const Icon(Icons.file_upload_outlined),
            label: Text(strings.text('select_backup')),
          ),
          if (_working) ...[
            const SizedBox(height: 20),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }

  Future<void> _export({
    required bool asCsv,
    required AppStrings strings,
  }) async {
    setState(() => _working = true);
    try {
      await context.read<InventoryProvider>().exportBackup(asCsv: asCsv);
      if (mounted) _message(strings.text('export_success'));
    } catch (error) {
      if (mounted) _message(error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _confirmImport(AppStrings strings) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.text('import_confirm')),
        content: Text(strings.text('backup_warning')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.text('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.text('import')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _working = true);
    try {
      final imported = await context.read<InventoryProvider>().importBackup();
      if (mounted && imported) _message(strings.text('import_success'));
    } catch (error) {
      if (mounted) _message(error.toString());
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
