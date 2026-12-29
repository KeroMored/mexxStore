import 'package:intl/intl.dart';
import '../../core/database/app_database.dart';

class ReportsService {
  final AppDatabase _db;

  ReportsService(this._db);

  // ==================== SALES REPORTS ====================

  /// Get daily sales report
  Future<DailySalesReport> getDailySales(DateTime date) async {
    final total = await _db.getDailySales(date);

    // Get sales count
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    final sales = await _db.getSalesByDateRange(start, end);

    return DailySalesReport(
      date: date,
      totalSales: total,
      transactionCount: sales.length,
      averageTransaction: sales.isEmpty ? 0 : total / sales.length,
    );
  }

  /// Get weekly sales report
  Future<WeeklySalesReport> getWeeklySales(DateTime weekStart) async {
    final reports = <DailySalesReport>[];
    double totalWeekSales = 0;

    for (int i = 0; i < 7; i++) {
      final date = weekStart.add(Duration(days: i));
      final daily = await getDailySales(date);
      reports.add(daily);
      totalWeekSales += daily.totalSales;
    }

    return WeeklySalesReport(
      weekStart: weekStart,
      dailyReports: reports,
      totalWeekSales: totalWeekSales,
    );
  }

  /// Get monthly sales report
  Future<MonthlySalesReport> getMonthlySales(int year, int month) async {
    final total = await _db.getMonthlySales(year, month);

    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    final sales = await _db.getSalesByDateRange(start, end);

    return MonthlySalesReport(
      year: year,
      month: month,
      totalSales: total,
      transactionCount: sales.length,
    );
  }

  /// Get yearly sales report
  Future<YearlySalesReport> getYearlySales(int year) async {
    final monthlyReports = <MonthlySalesReport>[];
    double totalYearSales = 0;

    for (int month = 1; month <= 12; month++) {
      final monthly = await getMonthlySales(year, month);
      monthlyReports.add(monthly);
      totalYearSales += monthly.totalSales;
    }

    return YearlySalesReport(
      year: year,
      monthlyReports: monthlyReports,
      totalYearSales: totalYearSales,
    );
  }

  /// Get sales by date range
  Future<SalesRangeReport> getSalesByRange({
    required DateTime from,
    required DateTime to,
  }) async {
    final sales = await _db.getSalesByDateRange(from, to);
    final total = sales.fold<double>(0, (sum, sale) => sum + sale.total);

    return SalesRangeReport(
      from: from,
      to: to,
      totalSales: total,
      transactionCount: sales.length,
      averageTransaction: sales.isEmpty ? 0 : total / sales.length,
    );
  }

  // ==================== PRODUCT REPORTS ====================

  /// Get top selling products
  Future<List<ProductReport>> getTopSellingProducts({
    int limit = 10,
    DateTime? from,
    DateTime? to,
  }) async {
    final results = await _db.getTopSellingProducts(
      limit: limit,
      from: from,
      to: to,
    );

    return results.map((data) {
      return ProductReport(
        itemId: data['itemId'] as int,
        itemName: data['itemName'] as String,
        totalQuantitySold: data['totalQty'] as int,
        totalRevenue: data['totalRevenue'] as double,
      );
    }).toList();
  }

  /// Get low stock items
  Future<List<Item>> getLowStockItems({int threshold = 10}) {
    return _db.getLowStockItems(threshold: threshold);
  }

  // ==================== INVENTORY REPORTS ====================

  /// Get inventory value report
  Future<InventoryValueReport> getInventoryValue() async {
    final items = await _db.getAllItems();

    double totalValue = 0;
    int totalItems = 0;
    int totalQuantity = 0;

    for (final item in items) {
      totalValue += item.price * item.stockQty;
      totalItems++;
      totalQuantity += item.stockQty;
    }

    return InventoryValueReport(
      totalValue: totalValue,
      totalItems: totalItems,
      totalQuantity: totalQuantity,
    );
  }

  // ==================== RETURNS REPORTS ====================

  /// Get returns report
  Future<ReturnsReport> getReturnsReport({
    DateTime? from,
    DateTime? to,
  }) async {
    var returns = await _db.getAllReturns();

    if (from != null && to != null) {
      returns = returns.where((r) {
        return r.date.isAfter(from) && r.date.isBefore(to);
      }).toList();
    }

    final totalRefunds = returns.fold<double>(
      0,
      (sum, r) => sum + r.refundAmount,
    );

    return ReturnsReport(
      from: from,
      to: to,
      totalReturns: returns.length,
      totalRefunds: totalRefunds,
      averageRefund: returns.isEmpty ? 0 : totalRefunds / returns.length,
    );
  }

  // ==================== USER ACTIVITY REPORTS ====================

  /// Get user activity report
  Future<List<UserActivityReport>> getUserActivityReport({
    DateTime? from,
    DateTime? to,
  }) async {
    final users = await _db.getAllActiveUsers();
    final reports = <UserActivityReport>[];

    for (final user in users) {
      final logs = await _db.getUserLogs(user.id, limit: 1000);

      var userLogs = logs;
      if (from != null && to != null) {
        userLogs = logs.where((log) {
          return log.timestamp.isAfter(from) && log.timestamp.isBefore(to);
        }).toList();
      }

      reports.add(UserActivityReport(
        userId: user.id,
        username: user.username,
        fullName: user.fullName,
        totalActions: userLogs.length,
        lastActivity: logs.isEmpty ? null : logs.first.timestamp,
      ));
    }

    return reports;
  }

  // ==================== PROFIT CALCULATION ====================

  /// Calculate gross profit (simplified - needs cost data)
  /// This is a placeholder - you'd need to track item costs
  Future<ProfitReport> calculateProfit({
    required DateTime from,
    required DateTime to,
  }) async {
    final sales = await _db.getSalesByDateRange(from, to);
    final totalRevenue = sales.fold<double>(0, (sum, sale) => sum + sale.total);

    final returnsReport = await getReturnsReport(from: from, to: to);
    final netRevenue = totalRevenue - returnsReport.totalRefunds;

    return ProfitReport(
      from: from,
      to: to,
      totalRevenue: totalRevenue,
      totalReturns: returnsReport.totalRefunds,
      netRevenue: netRevenue,
    );
  }
}

// ==================== REPORT MODELS ====================

class DailySalesReport {
  final DateTime date;
  final double totalSales;
  final int transactionCount;
  final double averageTransaction;

  DailySalesReport({
    required this.date,
    required this.totalSales,
    required this.transactionCount,
    required this.averageTransaction,
  });

  String get dateFormatted => DateFormat('yyyy-MM-dd').format(date);
}

class WeeklySalesReport {
  final DateTime weekStart;
  final List<DailySalesReport> dailyReports;
  final double totalWeekSales;

  WeeklySalesReport({
    required this.weekStart,
    required this.dailyReports,
    required this.totalWeekSales,
  });
}

class MonthlySalesReport {
  final int year;
  final int month;
  final double totalSales;
  final int transactionCount;

  MonthlySalesReport({
    required this.year,
    required this.month,
    required this.totalSales,
    required this.transactionCount,
  });

  String get monthName => DateFormat('MMMM yyyy').format(DateTime(year, month));
}

class YearlySalesReport {
  final int year;
  final List<MonthlySalesReport> monthlyReports;
  final double totalYearSales;

  YearlySalesReport({
    required this.year,
    required this.monthlyReports,
    required this.totalYearSales,
  });
}

class SalesRangeReport {
  final DateTime from;
  final DateTime to;
  final double totalSales;
  final int transactionCount;
  final double averageTransaction;

  SalesRangeReport({
    required this.from,
    required this.to,
    required this.totalSales,
    required this.transactionCount,
    required this.averageTransaction,
  });
}

class ProductReport {
  final int itemId;
  final String itemName;
  final int totalQuantitySold;
  final double totalRevenue;

  ProductReport({
    required this.itemId,
    required this.itemName,
    required this.totalQuantitySold,
    required this.totalRevenue,
  });
}

class InventoryValueReport {
  final double totalValue;
  final int totalItems;
  final int totalQuantity;

  InventoryValueReport({
    required this.totalValue,
    required this.totalItems,
    required this.totalQuantity,
  });
}

class ReturnsReport {
  final DateTime? from;
  final DateTime? to;
  final int totalReturns;
  final double totalRefunds;
  final double averageRefund;

  ReturnsReport({
    this.from,
    this.to,
    required this.totalReturns,
    required this.totalRefunds,
    required this.averageRefund,
  });
}

class UserActivityReport {
  final int userId;
  final String username;
  final String fullName;
  final int totalActions;
  final DateTime? lastActivity;

  UserActivityReport({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.totalActions,
    this.lastActivity,
  });
}

class ProfitReport {
  final DateTime from;
  final DateTime to;
  final double totalRevenue;
  final double totalReturns;
  final double netRevenue;

  ProfitReport({
    required this.from,
    required this.to,
    required this.totalRevenue,
    required this.totalReturns,
    required this.netRevenue,
  });

  double get grossProfit => netRevenue; // Simplified
}
