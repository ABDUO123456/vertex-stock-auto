import 'package:flutter/foundation.dart';

import '../core/localization/app_strings.dart';
import '../data/repositories/inventory_repository.dart';
import '../models/part.dart';
import '../models/stock_movement.dart';
import '../services/backup_service.dart';

class InventoryProvider extends ChangeNotifier {
  InventoryProvider(this._repository) : _backupService = BackupService(_repository);

  final InventoryRepository _repository;
  final BackupService _backupService;
  List<Part> parts = const [];
  int totalParts = 0;
  int inStockCount = 0;
  int reservedCount = 0;
  int checkedOutCount = 0;
  int photoAlertCount = 0;
  bool isLoading = true;
  String? loadError;
  String searchQuery = '';
  PartStatus? statusFilter;
  AppLanguage language = AppLanguage.english;
  int _requestGeneration = 0;

  Future<void> refresh({String? query, PartStatus? status}) async {
    if (query != null) searchQuery = query;
    if (status != null || statusFilter != null) statusFilter = status;
    final generation = ++_requestGeneration;
    isLoading = true;
    loadError = null;
    notifyListeners();
    try {
      final results = await _repository.search(
        query: searchQuery,
        status: statusFilter,
      );
      final allParts = await _repository.search();
      final counts = await _repository.statusCounts();
      if (generation != _requestGeneration) return;
      parts = results;
      inStockCount = counts[PartStatus.inStock] ?? 0;
      reservedCount = counts[PartStatus.reserved] ?? 0;
      checkedOutCount = counts[PartStatus.checkedOut] ?? 0;
      totalParts = inStockCount + reservedCount + checkedOutCount;
      photoAlertCount = allParts.where((part) => part.photos.length < 2).length;
    } catch (error) {
      if (generation == _requestGeneration) loadError = error.toString();
    } finally {
      if (generation == _requestGeneration) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  void setStatusFilter(PartStatus? status) {
    statusFilter = status;
    refresh();
  }

  void setLanguage(AppLanguage next) {
    language = next;
    notifyListeners();
  }

  Future<Part?> getPart(String id) => _repository.getPart(id);

  Future<List<StockMovement>> movementsFor(String id) =>
      _repository.movementsFor(id);

  Future<void> savePart(Part part, {required String technicianName}) async {
    if (await _repository.getPart(part.id) == null) {
      await _repository.createPart(part, technicianName: technicianName);
    } else {
      await _repository.updatePart(part, technicianName: technicianName);
    }
    await refresh();
  }

  Future<void> movePart({
    required String partId,
    required MovementAction action,
    required String technicianName,
    required String note,
    String? newLocation,
  }) async {
    await _repository.transition(
      partId: partId,
      action: action,
      technicianName: technicianName,
      note: note,
      newLocation: newLocation,
    );
    await refresh();
  }

  Future<void> exportBackup({required bool asCsv}) =>
      _backupService.exportAndShare(asCsv: asCsv);

  Future<bool> importBackup() async {
    final imported = await _backupService.chooseAndImport();
    if (imported) await refresh();
    return imported;
  }
}
