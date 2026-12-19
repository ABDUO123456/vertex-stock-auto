import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_strings.dart';
import '../../models/part.dart';
import '../../state/inventory_provider.dart';
import 'backup_screen.dart';
import 'part_detail_screen.dart';
import 'part_form_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    final strings = AppStrings(provider.language);
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('VertexStock Auto', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(
              'YARD INVENTORY',
              style: TextStyle(
                color: Color(0xFF00D4FF),
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<AppLanguage>(
            tooltip: 'Language',
            icon: const Icon(Icons.language),
            onSelected: context.read<InventoryProvider>().setLanguage,
            itemBuilder: (context) => AppLanguage.values
                .map(
                  (language) => PopupMenuItem(
                    value: language,
                    child: Text(language.label),
                  ),
                )
                .toList(),
          ),
          IconButton(
            tooltip: strings.text('backups'),
            icon: const Icon(Icons.backup_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _tabIndex,
          children: [
            _Dashboard(
              strings: strings,
              onBrowse: () => setState(() => _tabIndex = 1),
              onAddPart: _addPart,
            ),
            _InventoryList(
              strings: strings,
              searchController: _searchController,
              onAddPart: _addPart,
              onOpenPart: _openPart,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addPart,
        icon: const Icon(Icons.add),
        label: Text(strings.text('add_part')),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard),
            label: strings.text('dashboard'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.inventory_2_outlined),
            selectedIcon: const Icon(Icons.inventory_2),
            label: strings.text('inventory'),
          ),
        ],
      ),
    );
  }

  Future<void> _addPart() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PartFormScreen()),
    );
  }

  Future<void> _openPart(Part part) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PartDetailScreen(partId: part.id),
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({
    required this.strings,
    required this.onBrowse,
    required this.onAddPart,
  });

  final AppStrings strings;
  final VoidCallback onBrowse;
  final VoidCallback onAddPart;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    if (provider.loadError != null && provider.totalParts == 0) {
      return _LoadError(
        message: provider.loadError!,
        onRetry: () => context.read<InventoryProvider>().refresh(),
        strings: strings,
      );
    }
    return RefreshIndicator(
      onRefresh: () => context.read<InventoryProvider>().refresh(),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            strings.text('dashboard_subtitle'),
            style: const TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _CounterCard(
                title: strings.text('total_parts'),
                count: provider.totalParts,
                icon: Icons.inventory_2_outlined,
                accent: const Color(0xFF00D4FF),
              ),
              _CounterCard(
                title: strings.text('in_stock'),
                count: provider.inStockCount,
                icon: Icons.check_circle_outline,
                accent: const Color(0xFF50D890),
              ),
              _CounterCard(
                title: strings.text('reserved'),
                count: provider.reservedCount,
                icon: Icons.bookmark_border,
                accent: const Color(0xFFFFC857),
              ),
              _CounterCard(
                title: strings.text('checked_out'),
                count: provider.checkedOutCount,
                icon: Icons.outbound_outlined,
                accent: const Color(0xFFFF8B72),
              ),
              _CounterCard(
                title: strings.text('photo_alerts'),
                count: provider.photoAlertCount,
                icon: Icons.photo_camera_back_outlined,
                accent: const Color(0xFFB7A1FF),
              ),
            ],
          ),
          if (provider.totalParts == 0 && !provider.isLoading) ...[
            const SizedBox(height: 36),
            _EmptyInventory(strings: strings, onAddPart: onAddPart),
          ] else ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onBrowse,
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(strings.text('show_inventory')),
            ),
          ],
          if (provider.loadError != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                provider.loadError!,
                style: const TextStyle(color: Color(0xFFFF8B72)),
              ),
            ),
        ],
      ),
    );
  }
}

class _InventoryList extends StatelessWidget {
  const _InventoryList({
    required this.strings,
    required this.searchController,
    required this.onAddPart,
    required this.onOpenPart,
  });

  final AppStrings strings;
  final TextEditingController searchController;
  final VoidCallback onAddPart;
  final ValueChanged<Part> onOpenPart;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<InventoryProvider>();
    if (provider.loadError != null && provider.parts.isEmpty) {
      return _LoadError(
        message: provider.loadError!,
        onRetry: () => context.read<InventoryProvider>().refresh(),
        strings: strings,
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: TextField(
            controller: searchController,
            onChanged: (value) =>
                context.read<InventoryProvider>().refresh(query: value),
            decoration: InputDecoration(
              hintText: strings.text('search_hint'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: provider.searchQuery.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        searchController.clear();
                        context.read<InventoryProvider>().refresh(query: '');
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: DropdownButtonFormField<PartStatus?>(
            value: provider.statusFilter,
            decoration: InputDecoration(
              labelText: strings.text('status'),
              hintText: strings.text('all_statuses'),
              prefixIcon: const Icon(Icons.filter_list),
            ),
            items: [
              DropdownMenuItem<PartStatus?>(
                value: null,
                child: Text(strings.text('all_statuses')),
              ),
              ...PartStatus.values.map(
                (status) => DropdownMenuItem<PartStatus?>(
                  value: status,
                  child: Text(_statusLabel(strings, status)),
                ),
              ),
            ],
            onChanged: (status) =>
                context.read<InventoryProvider>().setStatusFilter(status),
          ),
        ),
        if (provider.isLoading)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: provider.parts.isEmpty
              ? provider.isLoading && provider.totalParts == 0
                  ? const Center(child: CircularProgressIndicator())
                  : provider.totalParts == 0 && provider.searchQuery.isEmpty
                      ? _EmptyInventory(strings: strings, onAddPart: onAddPart)
                      : Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(
                              strings.text('no_results'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white60),
                            ),
                          ),
                        )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: provider.parts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _PartCard(
                    part: provider.parts[index],
                    strings: strings,
                    onTap: () => onOpenPart(provider.parts[index]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _PartCard extends StatelessWidget {
  const _PartCard({
    required this.part,
    required this.strings,
    required this.onTap,
  });

  final Part part;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = part.photos.isEmpty ? null : File(part.photos.first);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: photo != null && photo.existsSync()
                      ? Image.file(photo, fit: BoxFit.cover)
                      : const ColoredBox(
                          color: Color(0xFF202C39),
                          child: Icon(Icons.settings_outlined, color: Colors.white54),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      part.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${part.carBrand} ${part.carModel} · ${part.oemCode}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${part.storageZone} · ${_statusLabel(strings, part.status)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF00D4FF),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: Colors.white.withOpacity(0.6)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({
    required this.title,
    required this.count,
    required this.icon,
    required this.accent,
  });

  final String title;
  final int count;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width - 52) / 2;
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: accent),
              const SizedBox(height: 15),
              Text(
                '$count',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyInventory extends StatelessWidget {
  const _EmptyInventory({
    required this.strings,
    required this.onAddPart,
  });

  final AppStrings strings;
  final VoidCallback onAddPart;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 52,
                color: Color(0xFF00D4FF),
              ),
              const SizedBox(height: 14),
              Text(
                strings.text('empty_title'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                strings.text('empty_body'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onAddPart,
                icon: const Icon(Icons.add),
                label: Text(strings.text('add_first')),
              ),
            ],
          ),
        ),
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError({
    required this.message,
    required this.onRetry,
    required this.strings,
  });

  final String message;
  final VoidCallback onRetry;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Color(0xFFFF8B72), size: 40),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onRetry,
                child: Text(strings.text('try_again')),
              ),
            ],
          ),
        ),
      );
}

String _statusLabel(AppStrings strings, PartStatus status) => switch (status) {
      PartStatus.inStock => strings.text('in_stock'),
      PartStatus.reserved => strings.text('reserved'),
      PartStatus.checkedOut => strings.text('checked_out'),
    };
