import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' as drift;
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_tokens.dart';
import '../../../../core/utils/thermal_printer.dart' as thermal;
import '../../../inventory/presentation/screens/purchase_orders_screen.dart';

class FinancialArchiveScreen extends StatefulWidget {
  final AppDatabase database;
  final User currentUser;

  const FinancialArchiveScreen({
    super.key,
    required this.database,
    required this.currentUser,
  });

  @override
  State<FinancialArchiveScreen> createState() => _FinancialArchiveScreenState();
}

class _FinancialArchiveScreenState extends State<FinancialArchiveScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this, initialIndex: 0); // ✅ تغيير من 2 إلى 3
    
    // Listen to tab changes and reset date to today
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _selectedDate = DateTime.now();
        });
      }
    });
  }
  
  @override
  void activate() {
    super.activate();
    // Reset to today's date when returning to this screen
    setState(() {
      _selectedDate = DateTime.now();
      _tabController.index = 0; // Always start with daily tab
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('السجل المالي'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'يومي', icon: Icon(Icons.today)),
            Tab(text: 'شهري', icon: Icon(Icons.calendar_month)),
            Tab(text: 'الحصالة', icon: Icon(Icons.savings)), // ✅ تاب جديد
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDailyView(),
          _buildMonthlyView(),
          _buildPiggyBankView(), // ✅ View جديد
        ],
      ),
    );
  }

  // ==================== DAILY VIEW ====================
  Widget _buildDailyView() {
    final startOfDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return Column(
      children: [
        // Date Selector
        Container(
          padding: const EdgeInsets.all(16),
          color: Theme.of(context).primaryColor.withOpacity(0.1),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios),
                onPressed: () {
                  setState(() {
                    _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                  });
                },
              ),
              Text(
                DateFormat('EEEE، d MMMM yyyy', 'ar').format(_selectedDate),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.arrow_forward_ios),
                onPressed: () {
                  setState(() {
                    _selectedDate = _selectedDate.add(const Duration(days: 1));
                  });
                },
              ),
            ],
          ),
        ),

        // Financial Summary
        Expanded(
          child: StreamBuilder<List<Sale>>(
            stream: widget.database.watchAllSales(),
            builder: (context, salesSnapshot) {
              return StreamBuilder<List<Expense>>(
                stream: widget.database.watchExpensesByDateRange(startOfDay, endOfDay),
                builder: (context, expensesSnapshot) {
                  return StreamBuilder<List<Purchase>>(
                    stream: widget.database.watchPurchasesByDateRange(startOfDay, endOfDay),
                    builder: (context, purchasesSnapshot) {
                      // Calculate totals
                      final sales = salesSnapshot.data ?? [];
                      final daySales = sales.where((s) => 
                        s.date.isAfter(startOfDay) && s.date.isBefore(endOfDay)
                      ).toList();
                      
                      final revenue = daySales.fold(0.0, (sum, sale) => sum + sale.total);
                      
                      final expenses = expensesSnapshot.data ?? [];
                      final totalExpenses = expenses.fold(0.0, (sum, e) => sum + e.amount);
                      
                      final purchases = purchasesSnapshot.data ?? [];
                      final totalPurchases = purchases.fold(0.0, (sum, p) => sum + p.totalAmount);
                      
                      final totalCosts = totalExpenses + totalPurchases;
                      final netProfit = revenue - totalCosts;

                      // ✅ Calculate Actual Profit asynchronously
                      return FutureBuilder<double>(
                        future: widget.database.getDailyActualProfit(_selectedDate),
                        builder: (context, actualProfitSnapshot) {
                          final actualProfit = actualProfitSnapshot.data ?? 0.0;

                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          // Summary Cards
                          _buildSummaryGrid([
                            _buildSummaryCard(
                              'الإيرادات',
                              revenue,
                              AppPalette.success,
                              Icons.attach_money,
                            ),
                            _buildSummaryCard(
                              'المصروفات',
                              totalExpenses,
                              AppPalette.danger,
                              Icons.money_off,
                            ),
                            _buildSummaryCard(
                              'المشتريات',
                              totalPurchases,
                              AppPalette.warning,
                              Icons.shopping_cart,
                            ),
                            _buildSummaryCard(
                              'صافي الربح',
                              netProfit,
                              netProfit >= 0 ? AppPalette.brand : AppPalette.danger,
                              Icons.account_balance_wallet,
                            ),
                            // ✅ NEW: Actual Profit Card
                            _buildSummaryCard(
                              'المكسب الفعلي',
                              actualProfit,
                              actualProfit >= 0 ? AppPalette.success : AppPalette.danger,
                              Icons.trending_up,
                            ),
                          ]),

                          const SizedBox(height: AppSpace.xl),
                          const Divider(),
                          
                          // Operations List
                          _buildSectionTitle('عمليات اليوم'),
                          const SizedBox(height: 12),
                          
                          _buildOperationItem(
                            'المبيعات',
                            '${daySales.length} فاتورة',
                            revenue,
                            Colors.green,
                            () => _showSalesDetails(daySales),
                            Icons.shopping_bag,
                          ),
                          
                          const SizedBox(height: 8),
                          const Divider(),
                          const Text(
                            'المصروفات',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          
                          _buildOperationItem(
                            'مصاريف عامة',
                            '${expenses.length} عملية',
                            totalExpenses,
                            Colors.orange,
                            () => _showExpensesDetails(expenses),
                            Icons.money_off,
                          ),
                          
                          // ✅ نفس زرار «الطلبيات» اللي في المخزن: نفس الشاشة ونفس السلوك
                          _buildOperationItem(
                            'الطلبيات',
                            '${purchases.length} ${purchases.length == 1 ? 'طلبية' : purchases.length == 2 ? 'طلبيتين' : 'طلبيات'}',
                            totalPurchases,
                            Colors.purple,
                            _openPurchaseOrders,
                            Icons.receipt_long,
                          ),
                          
                          const SizedBox(height: 24),
                          
                          // Action Buttons
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => _showAddExpenseDialog(),
                                  icon: const Icon(Icons.money_off),
                                  label: const Text('إضافة مصروف'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.orange,
                                    padding: const EdgeInsets.all(16),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => _showAddPurchaseDialog(),
                                  icon: const Icon(Icons.shopping_cart),
                                  label: const Text('إضافة مشتريات'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.purple,
                                    padding: const EdgeInsets.all(16),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                        },
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // ==================== MONTHLY VIEW ====================
  Widget _buildMonthlyView() {
    final startOfMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
    final endOfMonth = DateTime(_selectedDate.year, _selectedDate.month + 1, 1);

    return Column(
      children: [
        // Month Selector
        Container(
          padding: const EdgeInsets.all(16),
          color: Theme.of(context).primaryColor.withOpacity(0.1),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios),
                onPressed: () {
                  setState(() {
                    _selectedDate = DateTime(_selectedDate.year, _selectedDate.month - 1);
                  });
                },
              ),
              Text(
                DateFormat('MMMM yyyy', 'ar').format(_selectedDate),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.arrow_forward_ios),
                onPressed: () {
                  setState(() {
                    _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + 1);
                  });
                },
              ),
            ],
          ),
        ),

        // Monthly Summary
        Expanded(
          child: FutureBuilder<List<dynamic>>(
            future: Future.wait([
              _getMonthlyData(startOfMonth, endOfMonth),
              widget.database.getExpensesByDateRange(startOfMonth, endOfMonth),
              widget.database.getPurchasesByDateRange(startOfMonth, endOfMonth),
              widget.database.getMonthlyActualProfit(_selectedDate), // ✅ NEW
            ]),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final data = snapshot.data![0] as Map<String, double>;
              final expensesList = snapshot.data![1] as List<Expense>;
              final purchasesList = snapshot.data![2] as List<Purchase>;
              final actualProfit = snapshot.data![3] as double; // ✅ NEW
              
              final revenue = data['revenue'] ?? 0;
              final expenses = data['expenses'] ?? 0;
              final purchases = data['purchases'] ?? 0;
              final totalCosts = expenses + purchases;
              final netProfit = revenue - totalCosts;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildSummaryGrid([
                    _buildSummaryCard('إجمالي الإيرادات', revenue, AppPalette.success, Icons.attach_money),
                    _buildSummaryCard(
                      'إجمالي المصروفات',
                      expenses,
                      AppPalette.danger,
                      Icons.money_off,
                      onTap: () => _showExpensesDetails(expensesList), // ✅ Add onTap
                    ),
                    _buildSummaryCard(
                      'إجمالي المشتريات',
                      purchases,
                      AppPalette.warning,
                      Icons.shopping_cart,
                      onTap: () => _showPurchasesDetails(purchasesList), // ✅ Add onTap
                    ),
                    _buildSummaryCard(
                      'صافي الربح',
                      netProfit,
                      netProfit >= 0 ? AppPalette.brand : AppPalette.danger,
                      Icons.account_balance_wallet,
                    ),
                    // ✅ NEW: Monthly Actual Profit
                    _buildSummaryCard(
                      'المكسب الفعلي',
                      actualProfit,
                      actualProfit >= 0 ? AppPalette.success : AppPalette.danger,
                      Icons.trending_up,
                    ),
                  ]),

                  const SizedBox(height: AppSpace.xl),
                  const Divider(),
                  
                  _buildSectionTitle('تفاصيل الشهر'),
                  const SizedBox(height: 12),
                  
                  _buildDetailCard('مصروفات', expenses, Colors.orange),
                  _buildDetailCard('مشتريات', purchases, Colors.purple),
                  
                  const SizedBox(height: 24),
                  const Divider(),
                  
                  _buildSectionTitle('أكثر المنتجات مبيعاً'),
                  const SizedBox(height: 12),
                  
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: widget.database.getTopSellingProducts(
                      limit: 10,
                      from: startOfMonth,
                      to: endOfMonth,
                    ),
                    builder: (context, topProductsSnapshot) {
                      if (!topProductsSnapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      final topProducts = topProductsSnapshot.data!;
                      
                      if (topProducts.isEmpty) {
                        return const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(
                              child: Text('لا توجد مبيعات في هذا الشهر'),
                            ),
                          ),
                        );
                      }
                      
                      return Column(
                        children: topProducts.asMap().entries.map((entry) {
                          final index = entry.key;
                          final product = entry.value;
                          final rank = index + 1;
                          
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: rank <= 3 
                                    ? (rank == 1 ? Colors.amber : rank == 2 ? Colors.grey : Colors.brown)
                                    : Colors.blue.withOpacity(0.3),
                                child: Text(
                                  '$rank',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: rank <= 3 ? Colors.white : Colors.black,
                                  ),
                                ),
                              ),
                              title: Text(
                                product['itemName'] ?? 'غير معروف',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'الكمية: ${product['totalQty']} • الإيراد: ${(product['totalRevenue'] as double).toStringAsFixed(2)} ج.م',
                              ),
                              trailing: rank <= 3
                                  ? Icon(
                                      Icons.emoji_events,
                                      color: rank == 1 ? Colors.amber : rank == 2 ? Colors.grey : Colors.brown,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  // ==================== HELPER METHODS ====================
  
  Future<Map<String, double>> _getMonthlyData(DateTime start, DateTime end) async {
    final sales = await widget.database.getSalesByDateRange(start, end);
    final revenue = sales.fold(0.0, (sum, sale) => sum + sale.total);
    
    final totalExpenses = await widget.database.getTotalExpenses(start, end);
    final totalPurchases = await widget.database.getTotalPurchases(start, end);
    
    return {
      'revenue': revenue,
      'expenses': totalExpenses,
      'purchases': totalPurchases,
    };
  }

  /// ✅ بطاقة ملخص هادئة: أيقونة ملوّنة + وصف + رقم.
  Widget _buildSummaryCard(String title, double amount, Color color, IconData icon, {VoidCallback? onTap}) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppPalette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppPalette.muted),
                ),
                const SizedBox(height: 1),
                Text(
                  '${amount.toStringAsFixed(2)} ج.م',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color),
                ),
              ],
            ),
          ),
          if (onTap != null)
            const Icon(Icons.chevron_left, size: 18, color: AppPalette.muted),
        ],
      ),
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.mdAll,
      child: InkWell(
        borderRadius: AppRadius.mdAll,
        hoverColor: AppPalette.hover,
        onTap: onTap,
        child: content,
      ),
    );
  }

  /// ✅ شبكة بطاقات الملخص: عمودان على العرض العادي.
  Widget _buildSummaryGrid(List<Widget> cards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpace.md;
        final twoColumns = constraints.maxWidth >= 520;
        final width = twoColumns ? (constraints.maxWidth - gap) / 2 : constraints.maxWidth;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }

  Widget _buildOperationItem(
    String title,
    String subtitle,
    double amount,
    Color color,
    VoidCallback onTap,
    IconData icon,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.2),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: Text(
          '${amount.toStringAsFixed(2)} ج.م',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _buildDetailCard(String title, double amount, Color color) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(Icons.circle, color: color, size: 12),
        title: Text(title),
        trailing: Text(
          '${amount.toStringAsFixed(2)} ج.م',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: AppPalette.ink,
      ),
    );
  }

  // ==================== PIGGY BANK VIEW (الحصالة) ====================
  Widget _buildPiggyBankView() {
    return FutureBuilder<Map<String, double>>(
      future: _getAllTimeData(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data!;
        final revenue = data['revenue'] ?? 0;
        final expenses = data['expenses'] ?? 0;
        final purchases = data['purchases'] ?? 0;
        final totalCosts = expenses + purchases;
        final netProfit = revenue - totalCosts;
        
        // ✅ بيانات المخزون
        final inventoryValue = data['inventoryValue'] ?? 0; // بسعر البيع
        final inventoryPurchaseValue = data['inventoryPurchaseValue'] ?? 0; // بسعر الشراء
        final totalItems = data['totalItems']?.toInt() ?? 0;
        final totalQuantity = data['totalQuantity']?.toInt() ?? 0;
        
        // ✅ NEW: Actual Profit
        final actualProfit = data['actualProfit'] ?? 0;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Card(
                color: Colors.amber.shade100,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.savings, size: 64, color: Colors.amber),
                      const SizedBox(height: 12),
                      const Text(
                        'الحصالة',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'إجمالي تراكمي من بداية العمل',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Net Profit - BIG Card
              Card(
                elevation: 8,
                child: Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(
                      colors: netProfit >= 0 
                          ? [Colors.green.shade400, Colors.green.shade700]
                          : [Colors.red.shade400, Colors.red.shade700],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'صافي الربح الإجمالي',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${netProfit.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        netProfit >= 0 ? '🎉 ممتاز!' : '⚠️ انتبه',
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Revenue Card
              _buildPiggyBankCard(
                'إجمالي الإيرادات',
                revenue,
                Colors.green,
                Icons.trending_up,
                '💰 كل المبيعات من بداية المحل',
              ),
              
              const SizedBox(height: 16),
              
              // Expenses Card
              _buildPiggyBankCard(
                'إجمالي المصروفات',
                expenses,
                Colors.orange,
                Icons.money_off,
                '📝 كل المصاريف العامة',
              ),
              
              const SizedBox(height: 16),
              
              // Purchases Card
              _buildPiggyBankCard(
                'إجمالي الشراء',
                purchases,
                Colors.purple,
                Icons.shopping_cart,
                '🛒 كل مشتريات البضاعة',
              ),
              
              const SizedBox(height: 16),
              
              // ✅ NEW: Actual Profit Card
              _buildPiggyBankCard(
                'المكسب الفعلي الإجمالي',
                actualProfit,
                Colors.teal,
                Icons.show_chart,
                '💎 الربح الحقيقي من فرق البيع والشراء',
              ),
              
              const SizedBox(height: 16),
              
              // ✅ Inventory Value Cards (two cards)
              _buildPiggyBankCard(
                'قيمة المخزون بسعر البيع',
                inventoryValue,
                AppPalette.brand,
                Icons.sell,
                '📦 $totalItems منتج • $totalQuantity قطعة',
              ),
              
              const SizedBox(height: 12),
              
              _buildPiggyBankCard(
                'قيمة المخزون بسعر الشراء',
                inventoryPurchaseValue,
                Colors.green,
                Icons.shopping_cart,
                '💰 قيمة رأس المال في المخزون',
              ),
              
              const SizedBox(height: 24),
              
              // Formula Card
              Card(
                color: AppPalette.brandTint,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.calculate, color: AppPalette.brand),
                          SizedBox(width: 8),
                          Text(
                            'المعادلة',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppPalette.brand,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'الربح = الإيرادات - المصروفات - الشراء',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${netProfit.toStringAsFixed(2)} = ${revenue.toStringAsFixed(2)} - ${expenses.toStringAsFixed(2)} - ${purchases.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppPalette.brand,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Info Card
              Card(
                color: Colors.grey.shade100,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.grey),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'هذه الحصالة تراكمية من أول يوم فتحت فيه المحل وتستمر في التحديث يومياً',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPiggyBankCard(
    String title,
    double amount,
    Color color,
    IconData icon,
    String description,
  ) {
    return Card(
      elevation: 3,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3), width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '${amount.toStringAsFixed(2)} ج.م',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<Map<String, double>> _getAllTimeData() async {
    // Get all sales from the beginning of time
    final sales = await widget.database.getAllSales();
    final revenue = sales.fold(0.0, (sum, sale) => sum + sale.total);
    
    // Get all expenses
    final expenses = await widget.database.getAllExpenses();
    final totalExpenses = expenses.fold(0.0, (sum, e) => sum + e.amount);
    
    // Get all purchases
    final purchases = await widget.database.getAllPurchases();
    final totalPurchases = purchases.fold(0.0, (sum, p) => sum + p.totalAmount);
    
    // ✅ Get inventory values (both purchase and selling price)
    final inventoryValue = await widget.database.getCurrentInventoryValue(); // بسعر البيع
    final inventoryPurchaseValue = await widget.database.getCurrentInventoryPurchaseValue(); // بسعر الشراء
    
    final items = await widget.database.getAllItems();
    final totalItems = items.length;
    final totalQuantity = items.fold(0, (sum, item) => sum + item.stockQty);
    
    // ✅ NEW: Get total actual profit
    final actualProfit = await widget.database.getTotalActualProfit();
    
    return {
      'revenue': revenue,
      'expenses': totalExpenses,
      'purchases': totalPurchases,
      'inventoryValue': inventoryValue, // ✅ قيمة المخزون بسعر البيع
      'inventoryPurchaseValue': inventoryPurchaseValue, // ✅ قيمة المخزون بسعر الشراء
      'totalItems': totalItems.toDouble(), // ✅
      'totalQuantity': totalQuantity.toDouble(), // ✅
      'actualProfit': actualProfit, // ✅ NEW
    };
  }

  // ==================== DIALOGS ====================

  void _showAddExpenseDialog() {
    final descController = TextEditingController();
    final amountController = TextEditingController();
    final categoryController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة مصروف'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: descController,
                  decoration: const InputDecoration(
                    labelText: 'الوصف *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: amountController,
                  decoration: const InputDecoration(
                    labelText: 'المبلغ *',
                    border: OutlineInputBorder(),
                    suffixText: 'ج.م',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                  validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: categoryController,
                  decoration: const InputDecoration(
                    labelText: 'التصنيف',
                    border: OutlineInputBorder(),
                    hintText: 'مثال: إيجار، كهرباء، رواتب',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              
              try {
                await widget.database.insertExpense(
                  ExpensesCompanion.insert(
                    description: descController.text.trim(),
                    amount: double.parse(amountController.text),
                    category: drift.Value(categoryController.text.trim().isEmpty 
                        ? null 
                        : categoryController.text.trim()),
                    userId: drift.Value(widget.currentUser.id),
                    date: _selectedDate,
                  ),
                );
                
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم إضافة المصروف بنجاح'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('حدث خطأ: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showAddPurchaseDialog() {
    final descriptionController = TextEditingController();
    final amountController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة مشتريات بضاعة'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'البيان *',
                    border: OutlineInputBorder(),
                    hintText: 'مثال: بضاعة، أدوات، منتجات',
                  ),
                  validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: amountController,
                  decoration: const InputDecoration(
                    labelText: 'المبلغ المدفوع *',
                    border: OutlineInputBorder(),
                    suffixText: 'ج.م',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                  validator: (v) => (v?.isEmpty ?? true) ? 'مطلوب' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              
              try {
                await widget.database.insertPurchase(
                  PurchasesCompanion.insert(
                    supplierName: descriptionController.text.trim(),
                    totalAmount: double.parse(amountController.text),
                    userId: drift.Value(widget.currentUser.id),
                    date: _selectedDate,
                  ),
                );
                
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم إضافة المشتريات بنجاح'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('حدث خطأ: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showSalesDetails(List<Sale> sales) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.shopping_bag, color: Colors.green),
            const SizedBox(width: 8),
            Text('المبيعات (${sales.length})'),
          ],
        ),
        // ✅ عرض محدود بدل ما الجدول يتمدد على الشاشة كلها
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 400),
          child: SizedBox(
            width: double.maxFinite,
            child: sales.isEmpty
                ? const Center(child: Text('لا توجد مبيعات'))
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: sales.length,
                    itemBuilder: (context, index) {
                      final sale = sales[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _showSaleItemsDetails(sale),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 17,
                                  backgroundColor: Colors.green.shade100,
                                  child: Text(
                                    '#${sale.id}',
                                    style: const TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'فاتورة #${sale.id}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                      ),
                                      Text(
                                        [
                                          'الوقت: ${DateFormat('HH:mm').format(sale.date)}',
                                          if (sale.customerName != null) 'العميل: ${sale.customerName}',
                                        ].join('  •  '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11.5, color: Colors.grey[600]),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 104,
                                  child: Text(
                                    '${sale.total.toStringAsFixed(2)} ج.م',
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.chevron_right, size: 18),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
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

  // ✅ دالة جديدة لعرض تفاصيل الفاتورة (المنتجات)
  Future<void> _showSaleItemsDetails(Sale sale) async {
    final saleItems = await widget.database.getSaleItems(sale.id);
    
    if (!mounted) return;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.receipt_long, color: AppPalette.brand),
            const SizedBox(width: 8),
            Expanded(child: Text('تفاصيل فاتورة #${sale.id}')),
          ],
        ),
        // ✅ عرض محدود بدل ما الجدول يتمدد على الشاشة كلها
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
          child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // معلومات الفاتورة
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppPalette.brandTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('التاريخ: ${DateFormat('yyyy-MM-dd HH:mm').format(sale.date)}'),
                        Text('الباركود: ${sale.barcode}', style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                    if (sale.customerName != null) ...[
                      const SizedBox(height: 4),
                      Text('العميل: ${sale.customerName}'),
                    ],
                  ],
                ),
              ),
              
              const SizedBox(height: 16),
              const Text(
                'المنتجات:',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              
              // قائمة المنتجات
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: saleItems.length,
                  itemBuilder: (context, index) {
                    final item = saleItems[index];
                    // ✅ سطر مضغوط: الاسم والكود، وجنبه خلية واحدة فيها الكمية × السعر، ثم الإجمالي
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Row(
                          children: [
                            Flexible(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.itemName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  Text(
                                    'الكود: ${item.itemCode}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppPalette.canvas,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppPalette.border),
                              ),
                              child: Text(
                                '${item.qty} × ${item.price.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppPalette.inkSoft,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 96,
                              child: Text(
                                '${item.lineTotal.toStringAsFixed(2)} ج.م',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              
              const Divider(),
              
              // الحسابات
              Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('المجموع الفرعي:'),
                      Text('${sale.subtotal.toStringAsFixed(2)} ج.م'),
                    ],
                  ),
                  if (sale.discount > 0) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('الخصم:'),
                        Text(
                          '-${sale.discount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ],
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'الإجمالي:',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${sale.total.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
          ElevatedButton.icon(
            onPressed: () => _printInvoice(sale, saleItems),
            icon: const Icon(Icons.print),
            label: const Text('طباعة الفاتورة'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // ✅ دالة طباعة الفاتورة من الأرشيف
  Future<void> _printInvoice(Sale sale, List<SaleItem> saleItems) async {
    try {
      // طباعة الفاتورة باستخدام نفس method الموجود في POS
      await thermal.ThermalPrinter.printThermalInvoice(
        context,
        sale,
        saleItems,
        widget.database,
      );
      
      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إرسال الفاتورة للطابعة'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('خطأ في الطباعة: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ✅ يفتح صفحة الطلبيات نفسها اللي زرار «الطلبيات» في المخزن بيفتحها
  Future<void> _openPurchaseOrders() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => PurchaseOrdersScreen(
          database: widget.database,
          currentUser: widget.currentUser,
        ),
      ),
    );
  }

  void _showExpensesDetails(List<Expense> expenses) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.money_off, color: Colors.red),
            const SizedBox(width: 8),
            Text('المصروفات (${expenses.length})'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: expenses.isEmpty
              ? const Center(child: Text('لا توجد مصروفات'))
              : ListView.builder(
                  itemCount: expenses.length,
                  itemBuilder: (context, index) {
                    final expense = expenses[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.red.shade100,
                          child: const Icon(Icons.receipt_long, color: Colors.red, size: 20),
                        ),
                        title: Text(
                          expense.description,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('التصنيف: ${expense.category ?? "غير مصنف"}'),
                            Text(
                              'التاريخ: ${DateFormat('yyyy-MM-dd').format(expense.date)}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                            Text(
                              'الوقت: ${DateFormat('HH:mm').format(expense.date)}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                        trailing: Text(
                          '${expense.amount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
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

  void _showPurchasesDetails(List<Purchase> purchases) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.shopping_cart, color: Colors.purple),
            const SizedBox(width: 8),
            Text('مشتريات البضاعة (${purchases.length})'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: purchases.isEmpty
              ? const Center(child: Text('لا توجد مشتريات'))
              : ListView.builder(
                  itemCount: purchases.length,
                  itemBuilder: (context, index) {
                    final purchase = purchases[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.purple.shade100,
                          child: const Icon(Icons.local_shipping, color: Colors.purple, size: 20),
                        ),
                        title: Text(
                          purchase.supplierName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (purchase.notes != null && purchase.notes!.isNotEmpty)
                              Text('ملاحظات: ${purchase.notes}'),
                            Text(
                              'التاريخ: ${DateFormat('yyyy-MM-dd').format(purchase.date)}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                            Text(
                              'الوقت: ${DateFormat('HH:mm').format(purchase.date)}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                        trailing: Text(
                          '${purchase.totalAmount.toStringAsFixed(2)} ج.م',
                          style: const TextStyle(
                            color: Colors.purple,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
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
