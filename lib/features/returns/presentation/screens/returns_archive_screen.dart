import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/design/app_components.dart';
import '../../../../core/design/app_tokens.dart';
import 'edit_return_screen.dart';

class ReturnsArchiveScreen extends StatefulWidget {
  final AppDatabase database;

  const ReturnsArchiveScreen({
    super.key,
    required this.database,
  });

  @override
  State<ReturnsArchiveScreen> createState() => _ReturnsArchiveScreenState();
}

class _ReturnsArchiveScreenState extends State<ReturnsArchiveScreen> {
  DateTime _selectedDate = DateTime.now();
  List<ReturnWithItems> _returns = [];
  bool _isLoading = false;
  double _totalRefunds = 0.0;

  @override
  void initState() {
    super.initState();
    _loadReturns();
  }

  Future<void> _loadReturns() async {
    setState(() => _isLoading = true);

    try {
      // Get first and last day of selected month
      final firstDay = DateTime(_selectedDate.year, _selectedDate.month, 1);
      final lastDay = DateTime(_selectedDate.year, _selectedDate.month + 1, 0, 23, 59, 59);

      // Get all returns for the month
      final returns = await widget.database.getReturnsByDateRange(firstDay, lastDay);
      
      // Get items for each return
      final returnsWithItems = <ReturnWithItems>[];
      double totalRefunds = 0.0;

      for (final returnRecord in returns) {
        final items = await widget.database.getReturnItems(returnRecord.id);
        returnsWithItems.add(ReturnWithItems(
          returnRecord: returnRecord,
          items: items,
        ));
        totalRefunds += returnRecord.refundAmount;
      }

      setState(() {
        _returns = returnsWithItems;
        _totalRefunds = totalRefunds;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في تحميل المرتجعات: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _previousMonth() {
    setState(() {
      _selectedDate = DateTime(_selectedDate.year, _selectedDate.month - 1);
    });
    _loadReturns();
  }

  void _nextMonth() {
    setState(() {
      _selectedDate = DateTime(_selectedDate.year, _selectedDate.month + 1);
    });
    _loadReturns();
  }

  String _getMonthYearText() {
    final months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
    ];
    return '${months[_selectedDate.month - 1]} ${_selectedDate.year}';
  }

  Future<void> _editReturn(ReturnWithItems returnData) async {
    // Navigate to edit screen
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditReturnScreen(
          database: widget.database,
          returnData: returnData,
        ),
      ),
    );

    // Reload if changes were made
    if (result == true) {
      _loadReturns();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سجل المرتجعات')),
      body: Column(
        children: [
          // ===== هيدر الشهر + ملخص =====
          Container(
            margin: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, 0),
            decoration: BoxDecoration(
              color: AppPalette.surface,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: AppPalette.border),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_right, size: 20, color: AppPalette.muted),
                        onPressed: _previousMonth,
                        tooltip: 'الشهر السابق',
                      ),
                      Expanded(
                        child: Text(
                          _getMonthYearText(),
                          textAlign: TextAlign.center,
                          style: AppText.section,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_left, size: 20, color: AppPalette.muted),
                        onPressed: _nextMonth,
                        tooltip: 'الشهر التالي',
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppPalette.border),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('عدد المرتجعات', style: AppText.muted),
                            const SizedBox(height: 2),
                            Text('${_returns.length}', style: AppText.number.copyWith(fontSize: 17)),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 32, color: AppPalette.border),
                      const SizedBox(width: AppSpace.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('إجمالي المبالغ المستردة', style: AppText.muted),
                            const SizedBox(height: 2),
                            Text(
                              '${_totalRefunds.toStringAsFixed(2)} ج.م',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.number.copyWith(fontSize: 17, color: AppPalette.danger),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ===== قايمة المرتجعات =====
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _returns.isEmpty
                    ? AppEmptyState(
                        icon: Icons.assignment_return_outlined,
                        title: 'لا توجد مرتجعات',
                        subtitle: 'مفيش مرتجعات في ${_getMonthYearText()}.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(AppSpace.lg),
                        itemCount: _returns.length,
                        itemBuilder: (context, index) => _buildReturnCard(_returns[index]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildReturnCard(ReturnWithItems returnData) {
    final returnRecord = returnData.returnRecord;
    final items = returnData.items;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppPalette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xs),
        childrenPadding: EdgeInsets.zero,
        leading: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppPalette.dangerTint,
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.assignment_return, size: 17, color: AppPalette.danger),
        ),
        title: Text(
          'مرتجع #${returnRecord.id}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.body.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            children: [
              const Icon(Icons.schedule, size: 13, color: AppPalette.muted),
              const SizedBox(width: 4),
              Text(
                DateFormat('yyyy-MM-dd HH:mm').format(returnRecord.date),
                style: AppText.muted,
              ),
              const SizedBox(width: AppSpace.md),
              const Icon(Icons.payments_outlined, size: 13, color: AppPalette.danger),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  'المبلغ المسترد: ${returnRecord.refundAmount.toStringAsFixed(2)} ج.م',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.muted.copyWith(fontWeight: FontWeight.w700, color: AppPalette.danger),
                ),
              ),
            ],
          ),
        ),
        trailing: TextButton.icon(
          onPressed: () => _editReturn(returnData),
          icon: const Icon(Icons.edit_outlined, size: 15),
          label: const Text('تعديل', style: TextStyle(fontSize: 12)),
          style: TextButton.styleFrom(
            foregroundColor: AppPalette.muted,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        children: [
          const Divider(height: 1, color: AppPalette.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('المنتجات المرتجعة', style: AppText.muted),
                const SizedBox(height: AppSpace.sm),
                ...items.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.sm),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.itemName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.body.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text('الكود: ${item.itemCode}', style: AppText.muted),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Text('${item.qty} ×', style: AppText.muted),
                          const SizedBox(width: AppSpace.sm),
                          SizedBox(
                            width: 92,
                            child: Text(
                              '${item.lineTotal.toStringAsFixed(2)} ج.م',
                              textAlign: TextAlign.end,
                              style: AppText.number.copyWith(color: AppPalette.danger),
                            ),
                          ),
                        ],
                      ),
                    )),
                const Divider(height: 1, color: AppPalette.border),
                const SizedBox(height: AppSpace.sm),
                Row(
                  children: [
                    const Text('الإجمالي', style: AppText.section),
                    const Spacer(),
                    Text(
                      '${returnRecord.refundAmount.toStringAsFixed(2)} ج.م',
                      style: AppText.number.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppPalette.danger,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Helper class to hold return with its items
class ReturnWithItems {
  final Return returnRecord;
  final List<ReturnItem> items;

  ReturnWithItems({
    required this.returnRecord,
    required this.items,
  });
}
