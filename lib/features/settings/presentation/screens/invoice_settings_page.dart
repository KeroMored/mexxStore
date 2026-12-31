import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/app_theme.dart';

class InvoiceSettingsPage extends StatefulWidget {
  const InvoiceSettingsPage({super.key});

  @override
  State<InvoiceSettingsPage> createState() => _InvoiceSettingsPageState();
}

class _InvoiceSettingsPageState extends State<InvoiceSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  
  // Controllers
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _taxController = TextEditingController();
  final List<TextEditingController> _additionalPhoneControllers = [];
  
  bool _isLoading = true;

  /// ✅ إظهار رقم الفاتورة في الفاتورة المطبوعة (مقفول افتراضيًا)
  bool _showInvoiceNumber = false;

  /// ✅ إظهار السعر على لابل الباركود (مفتوح افتراضيًا)
  bool _showPriceOnLabel = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _taxController.dispose();
    for (var controller in _additionalPhoneControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Load additional phones
    final additionalPhonesJson = prefs.getStringList('store_phones_additional') ?? [];
    _additionalPhoneControllers.clear();
    for (var phone in additionalPhonesJson) {
      _additionalPhoneControllers.add(TextEditingController(text: phone));
    }
    
    setState(() {
      _nameController.text = prefs.getString('store_name') ?? '';
      _addressController.text = prefs.getString('store_address') ?? '';
      _phoneController.text = prefs.getString('store_phone') ?? '';
      _taxController.text = (prefs.getDouble('tax_rate') ?? 0.0).toString();
      _showInvoiceNumber = prefs.getBool('show_invoice_number_on_receipt') ?? false;
      _showPriceOnLabel = prefs.getBool('show_price_on_label') ?? true;
      _isLoading = false;
    });
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('store_name', _nameController.text);
    await prefs.setString('store_address', _addressController.text);
    await prefs.setString('store_phone', _phoneController.text);
    
    // Save additional phones
    final additionalPhones = _additionalPhoneControllers
        .map((c) => c.text.trim())
        .where((phone) => phone.isNotEmpty)
        .toList();
    await prefs.setStringList('store_phones_additional', additionalPhones);
    
    // Save tax
    final taxRate = double.tryParse(_taxController.text) ?? 0.0;
    await prefs.setDouble('tax_rate', taxRate);

    // ✅ إظهار رقم الفاتورة في الفاتورة المطبوعة
    await prefs.setBool('show_invoice_number_on_receipt', _showInvoiceNumber);

    // ✅ إظهار السعر على لابل الباركود
    await prefs.setBool('show_price_on_label', _showPriceOnLabel);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ الإعدادات بنجاح'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    }
  }

  void _addPhoneField() {
    setState(() {
      _additionalPhoneControllers.add(TextEditingController());
    });
  }

  void _removePhoneField(int index) {
    setState(() {
      _additionalPhoneControllers[index].dispose();
      _additionalPhoneControllers.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.background,
      appBar: AppBar(
        title: const Text('إعدادات الفاتورة'),
        backgroundColor: isDark ? AppColors.appBarPrimary : AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Store Name
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'اسم المتجر',
                        hintText: 'أدخل اسم المتجر',
                        prefixIcon: Icon(Icons.store),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'اسم المتجر مطلوب';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Store Address
                    TextFormField(
                      controller: _addressController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'عنوان المتجر',
                        hintText: 'أدخل عنوان المتجر',
                        prefixIcon: Icon(Icons.location_on),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Primary Phone
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'رقم الهاتف الأساسي',
                        hintText: 'أدخل رقم هاتف المتجر',
                        prefixIcon: Icon(Icons.phone),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Additional Phones Section
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'أرقام هواتف إضافية',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            
                            // Additional phone fields
                            ..._additionalPhoneControllers.asMap().entries.map((entry) {
                              final index = entry.key;
                              final controller = entry.value;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: controller,
                                        keyboardType: TextInputType.phone,
                                        decoration: InputDecoration(
                                          labelText: 'رقم هاتف ${index + 1}',
                                          hintText: 'أدخل رقم هاتف إضافي',
                                          prefixIcon: const Icon(Icons.phone),
                                          border: const OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle),
                                      color: Colors.red,
                                      onPressed: () => _removePhoneField(index),
                                      tooltip: 'حذف',
                                    ),
                                  ],
                                ),
                              );
                            }),
                            
                            // Add phone button
                            OutlinedButton.icon(
                              onPressed: _addPhoneField,
                              icon: const Icon(Icons.add),
                              label: const Text('إضافة رقم هاتف آخر'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Tax Rate
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'أدخل نسبة الضريبة المطلوبة (اتركها 0 لعدم إضافة ضريبة)',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _taxController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'نسبة الضريبة',
                            hintText: '0.0',
                            prefixIcon: Icon(Icons.percent),
                            suffixText: '%',
                            helperText: 'مثال: 14 للضريبة 14%',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'نسبة الضريبة مطلوبة';
                            }
                            final rate = double.tryParse(value);
                            if (rate == null) {
                              return 'يرجى إدخال رقم صحيح';
                            }
                            if (rate < 0 || rate > 100) {
                              return 'نسبة الضريبة يجب أن تكون بين 0 و 100';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ✅ إظهار رقم الفاتورة في الفاتورة المطبوعة (مقفول افتراضيًا)
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SwitchListTile(
                        value: _showInvoiceNumber,
                        onChanged: (value) => setState(() => _showInvoiceNumber = value),
                        title: const Text('إظهار رقم الفاتورة في الفاتورة المطبوعة'),
                        subtitle: const Text(
                          'مقفول افتراضيًا. رقم الفاتورة موجود دايمًا جوه التطبيق وفي البحث.',
                        ),
                        secondary: const Icon(Icons.receipt_long),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // ✅ إعدادات الباركود (لابل المنتج)
                    Row(
                      children: [
                        Icon(Icons.qr_code_2, color: AppColors.primary),
                        const SizedBox(width: 8),
                        const Text(
                          'إعدادات الباركود',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SwitchListTile(
                        value: _showPriceOnLabel,
                        onChanged: (value) => setState(() => _showPriceOnLabel = value),
                        title: const Text('إظهار السعر على الباركود'),
                        subtitle: const Text(
                          'لما يتقفل، السعر مايظهرش في لابل الباركود خالص.',
                        ),
                        secondary: const Icon(Icons.sell_outlined),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _saveSettings,
                        icon: const Icon(Icons.save),
                        label: const Text(
                          'حفظ الإعدادات',
                          style: TextStyle(fontSize: 18),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
