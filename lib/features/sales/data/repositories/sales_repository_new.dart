import 'package:drift/drift.dart';
import '../../../../core/database/app_database.dart';

class SalesRepositoryNew {
  final AppDatabase _db;

  SalesRepositoryNew(this._db);

  /// Watch all sales (real-time)
  Stream<List<Sale>> watchAll() => _db.watchAllSales();

  /// Get all sales
  Future<List<Sale>> getAll() => _db.getAllSales();

  /// Get sale by ID
  Future<Sale?> getById(int id) => _db.getSaleById(id);

  /// Get sale by barcode
  Future<Sale?> getByBarcode(String barcode) => _db.getSaleByBarcode(barcode);

  /// Get sales by date range with pagination
  Future<List<Sale>> getByDateRange(
    DateTime from,
    DateTime to, {
    int? limit,
    int? offset,
  }) {
    return _db.getSalesByDateRange(from, to, limit: limit, offset: offset);
  }

  /// Add new sale with items
  Future<int> addWithItems({
    required double subtotal,
    required double discount,
    required double total,
    required String barcode,
    required List<SaleItemData> items,
    String? customerName,
    int? userId,
  }) async {
    // Insert sale
    final saleId = await _db.insertSale(
      SalesCompanion.insert(
        date: DateTime.now(),
        subtotal: subtotal,
        discount: Value(discount),
        total: total,
        customerName: Value(customerName),
        barcode: barcode,
        userId: Value(userId),
      ),
    );

    // Insert sale items
    final saleItems = items.map((item) {
      return SaleItemsCompanion.insert(
        saleId: saleId,
        itemId: item.itemId,
        itemCode: item.code,
        itemName: item.name,
        qty: item.qty,
        price: item.price,
        lineTotal: item.qty * item.price,
      );
    }).toList();

    await _db.insertSaleItems(saleItems);

    return saleId;
  }

  /// Update sale
  Future<bool> update(Sale sale) async {
    return await _db.updateSale(
      SalesCompanion.insert(
        id: Value(sale.id),
        date: sale.date,
        subtotal: sale.subtotal,
        discount: Value(sale.discount),
        total: sale.total,
        customerName: Value(sale.customerName),
        barcode: sale.barcode,
        userId: Value(sale.userId),
      ),
    );
  }

  /// Delete sale
  Future<int> delete(int id) => _db.deleteSale(id);

  /// Get sale items
  Future<List<SaleItem>> getSaleItems(int saleId) => _db.getSaleItems(saleId);

  /// Generate next barcode
  String generateBarcode(int id) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return 'INV${id.toString().padLeft(5, '0')}${timestamp.toString().substring(timestamp.toString().length - 6)}';
  }

  /// Get next ID
  Future<int> nextId() async {
    final sales = await getAll();
    if (sales.isEmpty) return 1;
    return sales.map((e) => e.id).reduce((a, b) => a > b ? a : b) + 1;
  }
}

/// Helper class for sale items data
class SaleItemData {
  final int itemId;
  final String code;
  final String name;
  final int qty;
  final double price;

  SaleItemData({
    required this.itemId,
    required this.code,
    required this.name,
    required this.qty,
    required this.price,
  });
}
