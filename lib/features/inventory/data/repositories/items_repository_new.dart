import 'package:drift/drift.dart';
import '../../../../core/database/app_database.dart';

class ItemsRepository {
  final AppDatabase _db;

  ItemsRepository(this._db);

  /// Get all items
  Future<List<Item>> getAll() => _db.getAllItems();

  /// Watch all items (real-time updates)
  Stream<List<Item>> watchAll() => _db.watchAllItems();

  /// Get item by ID
  Future<Item?> getById(int id) => _db.getItemById(id);

  /// Get item by barcode
  Future<Item?> getByCode(String code) => _db.getItemByCode(code);

  /// Search items
  Future<List<Item>> search(String query) => _db.searchItems(query);

  /// Add new item
  Future<int> add(Item item) async {
    return await _db.insertItem(
      ItemsCompanion.insert(
        code: item.code,
        name: item.name,
        price: item.price,
        stockQty: Value(item.stockQty),
      ),
    );
  }

  /// Update item
  Future<bool> update(Item item) async {
    return await _db.updateItem(
      ItemsCompanion.insert(
        id: Value(item.id),
        code: item.code,
        name: item.name,
        price: item.price,
        stockQty: Value(item.stockQty),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Delete item
  Future<int> delete(int id) => _db.deleteItem(id);

  /// Generate next barcode
  String generateBarcode(int id) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return 'ITM${id.toString().padLeft(5, '0')}${timestamp.toString().substring(timestamp.toString().length - 6)}';
  }

  /// Get next ID
  Future<int> nextId() async {
    final items = await getAll();
    if (items.isEmpty) return 1;
    return items.map((e) => e.id).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Get low stock items
  Future<List<Item>> getLowStockItems({int threshold = 10}) {
    return _db.getLowStockItems(threshold: threshold);
  }
}
