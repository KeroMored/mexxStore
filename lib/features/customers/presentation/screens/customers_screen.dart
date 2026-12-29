import 'package:flutter/material.dart';
import 'package:drift/drift.dart' as drift;
import '../../../../core/database/app_database.dart';

class CustomersScreen extends StatefulWidget {
  final AppDatabase database;

  const CustomersScreen({Key? key, required this.database}) : super(key: key);

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Customer> _customers = [];
  bool _isLoading = true;
  bool _showOnlyWithBalance = false;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    setState(() => _isLoading = true);
    try {
      List<Customer> customers;
      if (_showOnlyWithBalance) {
        customers = await widget.database.getCustomersWithBalance();
      } else {
        customers = await widget.database.getAllCustomers();
      }
      setState(() {
        _customers = customers;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      _showError('فشل تحميل البيانات: $e');
    }
  }

  Future<void> _searchCustomers(String query) async {
    if (query.isEmpty) {
      _loadCustomers();
      return;
    }
    setState(() => _isLoading = true);
    final results = await widget.database.searchCustomers(query);
    setState(() {
      _customers = results;
      _isLoading = false;
    });
  }

  void _addCustomer() {
    _showCustomerDialog();
  }

  void _editCustomer(Customer customer) {
    _showCustomerDialog(customer: customer);
  }

  Future<void> _deleteCustomer(Customer customer) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل أنت متأكد من حذف "${customer.name}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await widget.database.deleteCustomer(customer.id);
        _showSuccess('تم حذف العميل بنجاح');
        _loadCustomers();
      } catch (e) {
        _showError('فشل الحذف: $e');
      }
    }
  }

  void _showCustomerDialog({Customer? customer}) {
    final nameController = TextEditingController(text: customer?.name ?? '');
    final phoneController = TextEditingController(text: customer?.phone ?? '');
    final addressController = TextEditingController(text: customer?.address ?? '');
    final balanceController = TextEditingController(
      text: customer?.balance.toStringAsFixed(2) ?? '0',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(customer == null ? 'إضافة عميل' : 'تعديل عميل'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'اسم العميل *',
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(
                  labelText: 'رقم الهاتف',
                  prefixIcon: Icon(Icons.phone),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addressController,
                decoration: const InputDecoration(
                  labelText: 'العنوان',
                  prefixIcon: Icon(Icons.location_on),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: balanceController,
                decoration: const InputDecoration(
                  labelText: 'الرصيد (المستحق)',
                  prefixIcon: Icon(Icons.attach_money),
                  suffixText: 'ج.م',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              if (name.isEmpty) {
                _showError('الرجاء إدخال اسم العميل');
                return;
              }

              final balance = double.tryParse(balanceController.text) ?? 0;

              try {
                if (customer == null) {
                  await widget.database.insertCustomer(
                    CustomersCompanion.insert(
                      name: name,
                      phone: drift.Value(phoneController.text.trim().isEmpty
                          ? null
                          : phoneController.text.trim()),
                      address: drift.Value(addressController.text.trim().isEmpty
                          ? null
                          : addressController.text.trim()),
                      balance: drift.Value(balance),
                    ),
                  );
                  _showSuccess('تم إضافة العميل بنجاح');
                } else {
                  await widget.database.updateCustomer(
                    CustomersCompanion(
                      id: drift.Value(customer.id),
                      name: drift.Value(name),
                      phone: drift.Value(phoneController.text.trim().isEmpty
                          ? null
                          : phoneController.text.trim()),
                      address: drift.Value(addressController.text.trim().isEmpty
                          ? null
                          : addressController.text.trim()),
                      balance: drift.Value(balance),
                      updatedAt: drift.Value(DateTime.now()),
                    ),
                  );
                  _showSuccess('تم تحديث بيانات العميل');
                }
                Navigator.pop(context);
                _loadCustomers();
              } catch (e) {
                _showError('فشل حفظ البيانات: $e');
              }
            },
            child: Text(customer == null ? 'إضافة' : 'حفظ'),
          ),
        ],
      ),
    ).then((_) {
      // Dispose controllers when dialog closes
      nameController.dispose();
      phoneController.dispose();
      addressController.dispose();
      balanceController.dispose();
    });
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalBalance = _customers.fold(0.0, (sum, c) => sum + c.balance);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة العملاء'),
        actions: [
          IconButton(
            icon: Icon(_showOnlyWithBalance
                ? Icons.filter_list
                : Icons.filter_list_off),
            onPressed: () {
              setState(() {
                _showOnlyWithBalance = !_showOnlyWithBalance;
              });
              _loadCustomers();
            },
            tooltip: _showOnlyWithBalance
                ? 'عرض الكل'
                : 'عرض ذوي الأرصدة فقط',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadCustomers,
            tooltip: 'تحديث',
          ),
        ],
      ),
      body: Column(
        children: [
          // Summary Card
          if (totalBalance != 0)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: totalBalance > 0
                    ? Colors.red.shade50
                    : Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: totalBalance > 0
                      ? Colors.red.shade200
                      : Colors.green.shade200,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إجمالي المستحقات',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${totalBalance.toStringAsFixed(2)} ج.م',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: totalBalance > 0
                              ? Colors.red.shade700
                              : Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                  Icon(
                    totalBalance > 0
                        ? Icons.trending_up
                        : Icons.trending_down,
                    size: 48,
                    color: totalBalance > 0
                        ? Colors.red.shade300
                        : Colors.green.shade300,
                  ),
                ],
              ),
            ),

          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'ابحث عن عميل...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _loadCustomers();
                        },
                      )
                    : null,
              ),
              onChanged: _searchCustomers,
            ),
          ),

          const SizedBox(height: 8),

          // Customers List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _customers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.people_outline,
                                size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 16),
                            Text(
                              'لا يوجد عملاء',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _customers.length,
                        itemBuilder: (context, index) {
                          final customer = _customers[index];
                          return _buildCustomerCard(customer);
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustomer,
        icon: const Icon(Icons.person_add),
        label: const Text('إضافة عميل'),
      ),
    );
  }

  Widget _buildCustomerCard(Customer customer) {
    final hasBalance = customer.balance != 0;
    
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: hasBalance
              ? Colors.red.shade100
              : Colors.green.shade100,
          child: Icon(
            Icons.person,
            color: hasBalance ? Colors.red.shade700 : Colors.green.shade700,
          ),
        ),
        title: Text(
          customer.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (customer.phone != null && customer.phone!.isNotEmpty)
              Text('📱 ${customer.phone}'),
            if (customer.address != null && customer.address!.isNotEmpty)
              Text('📍 ${customer.address}'),
            if (hasBalance)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: customer.balance > 0
                      ? Colors.red.shade50
                      : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'المستحق: ${customer.balance.toStringAsFixed(2)} ج.م',
                  style: TextStyle(
                    color: customer.balance > 0
                        ? Colors.red.shade700
                        : Colors.green.shade700,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        trailing: PopupMenuButton(
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit, size: 20),
                  SizedBox(width: 8),
                  Text('تعديل'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, size: 20, color: Colors.red),
                  SizedBox(width: 8),
                  Text('حذف', style: TextStyle(color: Colors.red)),
                ],
              ),
            ),
          ],
          onSelected: (value) {
            if (value == 'edit') _editCustomer(customer);
            if (value == 'delete') _deleteCustomer(customer);
          },
        ),
      ),
    );
  }
}
