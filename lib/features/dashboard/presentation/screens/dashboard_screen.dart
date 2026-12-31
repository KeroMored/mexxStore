import 'package:flutter/material.dart';
import '../../../../core/design/app_tokens.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';

class DashboardScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const DashboardScreen({
    Key? key,
    required this.database,
    required this.currentUser,
  }) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<DashboardData> _dashboardData;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  void _loadDashboard() {
    setState(() {
      _dashboardData = _fetchDashboardData();
    });
  }

  Future<DashboardData> _fetchDashboardData() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final weekStart = today.subtract(Duration(days: now.weekday - 1));
    final monthStart = DateTime(now.year, now.month, 1);

    // Today's sales
    final todaySales = await widget.database.getSalesByDateRange(today, tomorrow);
    final todayTotal = todaySales.fold(0.0, (sum, sale) => sum + sale.total);

    // This week's sales
    final weekSales = await widget.database.getSalesByDateRange(weekStart, tomorrow);
    final weekTotal = weekSales.fold(0.0, (sum, sale) => sum + sale.total);

    // This month's sales
    final monthSales = await widget.database.getSalesByDateRange(monthStart, tomorrow);
    final monthTotal = monthSales.fold(0.0, (sum, sale) => sum + sale.total);

    // Low stock items
    final allItems = await widget.database.getAllItems();
    final lowStockItems = allItems.where((item) => item.stockQty <= 10).toList();

    // Total items
    final totalItems = allItems.length;
    final totalStock = allItems.fold(0, (sum, item) => sum + item.stockQty);

    // Top selling items (from today's sales)
    final Map<int, SaleItemSummary> itemSales = {};
    for (var sale in todaySales) {
      final items = await widget.database.getSaleItems(sale.id);
      for (var item in items) {
        if (itemSales.containsKey(item.itemId)) {
          itemSales[item.itemId]!.qty += item.qty;
          itemSales[item.itemId]!.total += item.lineTotal;
        } else {
          itemSales[item.itemId] = SaleItemSummary(
            itemId: item.itemId,
            name: item.itemName,
            qty: item.qty,
            total: item.lineTotal,
          );
        }
      }
    }
    
    final topItems = itemSales.values.toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    return DashboardData(
      todaySales: todayTotal,
      todayCount: todaySales.length,
      weekSales: weekTotal,
      weekCount: weekSales.length,
      monthSales: monthTotal,
      monthCount: monthSales.length,
      lowStockItems: lowStockItems,
      totalItems: totalItems,
      totalStock: totalStock,
      topSellingItems: topItems.take(5).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة التحكم'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboard,
            tooltip: 'تحديث',
          ),
        ],
      ),
      body: FutureBuilder<DashboardData>(
        future: _dashboardData,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text('خطأ: ${snapshot.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadDashboard,
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            );
          }

          final data = snapshot.data!;
          final currencyFormat = NumberFormat.currency(symbol: 'ج.م', decimalDigits: 2);

          return RefreshIndicator(
            onRefresh: () async => _loadDashboard(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Welcome message
                Card(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.waving_hand,
                          size: 32,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'مرحباً، ${widget.currentUser.fullName}',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                DateFormat('EEEE، d MMMM yyyy', 'ar').format(DateTime.now()),
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Sales summary
                Text(
                  'ملخص المبيعات',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'اليوم',
                        value: currencyFormat.format(data.todaySales),
                        subtitle: '${data.todayCount} فاتورة',
                        icon: Icons.today,
                        color: AppPalette.brand,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'الأسبوع',
                        value: currencyFormat.format(data.weekSales),
                        subtitle: '${data.weekCount} فاتورة',
                        icon: Icons.calendar_view_week,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                _buildStatCard(
                  context,
                  title: 'الشهر',
                  value: currencyFormat.format(data.monthSales),
                  subtitle: '${data.monthCount} فاتورة',
                  icon: Icons.calendar_month,
                  color: Colors.purple,
                ),

                const SizedBox(height: 24),

                // Inventory summary
                Text(
                  'ملخص المخزون',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'إجمالي الأصناف',
                        value: '${data.totalItems}',
                        subtitle: 'صنف',
                        icon: Icons.inventory_2,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildStatCard(
                        context,
                        title: 'إجمالي الكمية',
                        value: '${data.totalStock}',
                        subtitle: 'قطعة',
                        icon: Icons.warehouse,
                        color: Colors.teal,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Low stock alert
                if (data.lowStockItems.isNotEmpty) ...[
                  Card(
                    color: Colors.red.shade50,
                    child: InkWell(
                      onTap: () => _showLowStockDialog(context, data.lowStockItems),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 40,
                              color: Colors.red.shade700,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'تنبيه: مخزون منخفض!',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red.shade700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${data.lowStockItems.length} صنف يحتاج إعادة تموين',
                                    style: TextStyle(
                                      color: Colors.red.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios,
                              color: Colors.red.shade700,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                const SizedBox(height: 24),

                // Top selling items
                if (data.topSellingItems.isNotEmpty) ...[
                  Text(
                    'الأكثر مبيعاً اليوم',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: data.topSellingItems.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = data.topSellingItems[index];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(item.name),
                          subtitle: Text('الكمية: ${item.qty}'),
                          trailing: Text(
                            currencyFormat.format(item.total),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  void _showLowStockDialog(BuildContext context, List<Item> lowStockItems) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('مخزون منخفض'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: lowStockItems.length,
            itemBuilder: (context, index) {
              final item = lowStockItems[index];
              return ListTile(
                leading: Icon(
                  Icons.inventory_2,
                  color: item.stockQty == 0 ? Colors.red : Colors.orange,
                ),
                title: Text(item.name),
                subtitle: Text('الكود: ${item.code}'),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: item.stockQty == 0
                        ? Colors.red.shade100
                        : Colors.orange.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${item.stockQty}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: item.stockQty == 0
                          ? Colors.red.shade700
                          : Colors.orange.shade700,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }
}

class DashboardData {
  final double todaySales;
  final int todayCount;
  final double weekSales;
  final int weekCount;
  final double monthSales;
  final int monthCount;
  final List<Item> lowStockItems;
  final int totalItems;
  final int totalStock;
  final List<SaleItemSummary> topSellingItems;

  DashboardData({
    required this.todaySales,
    required this.todayCount,
    required this.weekSales,
    required this.weekCount,
    required this.monthSales,
    required this.monthCount,
    required this.lowStockItems,
    required this.totalItems,
    required this.totalStock,
    required this.topSellingItems,
  });
}

class SaleItemSummary {
  final int itemId;
  final String name;
  int qty;
  double total;

  SaleItemSummary({
    required this.itemId,
    required this.name,
    required this.qty,
    required this.total,
  });
}
