import 'package:drift/drift.dart';
import '../../../../core/database/app_database.dart';

class ReturnsRepositoryNew {
  final AppDatabase _db;

  ReturnsRepositoryNew(this._db);

  /// Watch all returns (real-time)
  Stream<List<Return>> watchAll() => _db.watchAllReturns();

  /// Get all returns
  Future<List<Return>> getAll() => _db.getAllReturns();

  /// Add return transaction with items
  Future<int> addWithItems({
    required int originalSaleId,
    required String invoiceBarcode,
    required double refundAmount,
    required List<ReturnItemData> items,
    int? userId,
  }) async {
    // Insert return
    final returnId = await _db.insertReturn(
      ReturnsCompanion.insert(
        date: DateTime.now(),
        originalSaleId: originalSaleId,
        invoiceBarcode: invoiceBarcode,
        refundAmount: refundAmount,
        userId: Value(userId),
      ),
    );

    // Insert return items
    final returnItems = items.map((item) {
      return ReturnItemsCompanion.insert(
        returnId: returnId,
        itemId: item.itemId,
        itemCode: item.code,
        itemName: item.name,
        qty: item.qty,
        price: item.price,
        lineTotal: item.qty * item.price,
      );
    }).toList();

    await _db.insertReturnItems(returnItems);

    return returnId;
  }

  /// Get next ID
  Future<int> nextId() async {
    final returns = await getAll();
    if (returns.isEmpty) return 1;
    return returns.map((e) => e.id).reduce((a, b) => a > b ? a : b) + 1;
  }
}

/// Helper class for return items data
class ReturnItemData {
  final int itemId;
  final String code;
  final String name;
  final int qty;
  final double price;

  ReturnItemData({
    required this.itemId,
    required this.code,
    required this.name,
    required this.qty,
    required this.price,
  });
}
