import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/local/app_database.dart';
import 'data/repositories/inventory_repository.dart';
import 'state/inventory_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = InventoryRepository(AppDatabase.instance);
  runApp(
    ChangeNotifierProvider(
      create: (_) => InventoryProvider(repository)..refresh(),
      child: const VertexStockApp(),
    ),
  );
}
