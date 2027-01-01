import 'package:drift/drift.dart';
import '../utils/barcode_input.dart';
import 'connection/connection.dart' as impl;

part 'app_database.g.dart';

// ==================== ITEMS TABLE ====================
class Items extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().withLength(min: 1, max: 50)();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get color => text().nullable()(); // ✅ اللون - اختياري
  TextColumn get size => text().nullable()(); // ✅ المقاس - اختياري
  RealColumn get price => real()(); // سعر البيع (القطعة الواحدة)
  RealColumn get purchasePrice => real().nullable()(); // ✅ سعر الشراء (الجملة) - اختياري
  
  // ✅ Stock quantity with CHECK constraint to prevent invalid values
  IntColumn get stockQty => integer()
      .withDefault(const Constant(0))
      .check(const CustomExpression('stock_qty >= 0 AND stock_qty <= 999999999'))();
  
  // Bundle/Offer fields (العروض)
  TextColumn get bundleBarcode => text().nullable()(); // باركود العرض
  
  // ✅ Bundle quantity with CHECK constraint
  IntColumn get bundleQty => integer()
      .nullable()
      .check(const CustomExpression('bundle_qty IS NULL OR (bundle_qty >= 1 AND bundle_qty <= 1000)'))();
  
  RealColumn get bundlePrice => real().nullable()(); // سعر العرض الكامل (سعر البيع)
  RealColumn get bundlePurchasePrice => real().nullable()(); // ✅ سعر شراء العرض (الجملة) - اختياري
  
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
        {code}
      ];
}

// ==================== AVAILABLE COLORS TABLE ====================
// قائمة الألوان المتاحة (للاختيار من dropdown)
class AvailableColors extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get colorName => text().withLength(min: 1, max: 50).unique()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== AVAILABLE SIZES TABLE ====================
// قائمة المقاسات المتاحة (للاختيار من dropdown)
class AvailableSizes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sizeName => text().withLength(min: 1, max: 50).unique()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== SALES TABLE ====================
class Sales extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  RealColumn get subtotal => real()();
  RealColumn get discount => real().withDefault(const Constant(0))();
  RealColumn get total => real()();
  TextColumn get customerName => text().nullable()();
  IntColumn get customerId => integer().nullable().references(Customers, #id)();
  TextColumn get barcode => text().withLength(min: 1, max: 50).unique()();
  IntColumn get userId => integer().nullable().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== SALE ITEMS TABLE ====================
class SaleItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get saleId => integer().references(Sales, #id, onDelete: KeyAction.cascade)();
  IntColumn get itemId => integer().references(Items, #id)();
  TextColumn get itemCode => text()();
  TextColumn get itemName => text()();
  
  // ✅ Quantity with CHECK constraint (allow negative for returns)
  IntColumn get qty => integer()
      .check(const CustomExpression('qty >= -999999999 AND qty <= 999999999'))();
  
  RealColumn get price => real()();
  RealColumn get lineTotal => real()();
}

// ==================== RETURNS TABLE ====================
class Returns extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get date => dateTime()();
  IntColumn get originalSaleId => integer().references(Sales, #id)();
  TextColumn get invoiceBarcode => text()();
  RealColumn get refundAmount => real()();
  IntColumn get userId => integer().nullable().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== RETURN ITEMS TABLE ====================
class ReturnItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get returnId => integer().references(Returns, #id, onDelete: KeyAction.cascade)();
  IntColumn get itemId => integer().references(Items, #id)();
  TextColumn get itemCode => text()();
  TextColumn get itemName => text()();
  
  // ✅ Quantity with CHECK constraint (positive only for returns)
  IntColumn get qty => integer()
      .check(const CustomExpression('qty >= 1 AND qty <= 999999999'))();
  
  RealColumn get price => real()();
  RealColumn get lineTotal => real()();
}

// ==================== USERS TABLE ====================
class Users extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get username => text().withLength(min: 3, max: 50).unique()();
  TextColumn get passwordHash => text()();
  TextColumn get fullName => text()();
  TextColumn get role => text()(); // 'admin', 'manager', 'cashier'
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get lastLogin => dateTime().nullable()();
}

// ==================== AUDIT LOG TABLE ====================
class AuditLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userId => integer().references(Users, #id)();
  TextColumn get action => text()(); // 'CREATE', 'UPDATE', 'DELETE'
  TextColumn get entityType => text()(); // 'sale', 'item', 'return'
  IntColumn get entityId => integer()();
  TextColumn get details => text().nullable()();
  DateTimeColumn get timestamp => dateTime().withDefault(currentDateAndTime)();
}

// ==================== CUSTOMERS TABLE ====================
class Customers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  RealColumn get balance => real().withDefault(const Constant(0))(); // Positive = they owe us, Negative = we owe them
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== SHIFTS TABLE ====================
class Shifts extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userId => integer().references(Users, #id)();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime().nullable()();
  RealColumn get openingCash => real()(); // Starting cash
  RealColumn get closingCash => real().nullable()(); // Ending cash
  RealColumn get expectedCash => real().nullable()(); // Based on sales
  RealColumn get difference => real().nullable()(); // Difference between expected and actual
  TextColumn get notes => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

// ==================== SUPPLIERS TABLE ====================
class Suppliers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  RealColumn get balance => real().withDefault(const Constant(0))(); // What we owe them
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== EXPENSES TABLE ====================
class Expenses extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get description => text()();
  RealColumn get amount => real()();
  TextColumn get category => text().nullable()(); // e.g., 'إيجار', 'كهرباء', 'رواتب', etc.
  IntColumn get userId => integer().nullable().references(Users, #id)();
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== PURCHASES TABLE ====================
class Purchases extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get supplierId => integer().nullable().references(Suppliers, #id)();
  TextColumn get supplierName => text()();
  RealColumn get totalAmount => real()();

  /// ✅ المدفوع للمورد في هذه الطلبية (الباقي = الإجمالي - المدفوع)
  RealColumn get paidAmount => real().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  IntColumn get userId => integer().nullable().references(Users, #id)();
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== PURCHASE ITEMS TABLE ====================
class PurchaseItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get purchaseId => integer().references(Purchases, #id, onDelete: KeyAction.cascade)();
  IntColumn get itemId => integer().nullable().references(Items, #id)();
  TextColumn get itemCode => text()();
  TextColumn get itemName => text()();
  // ✅ لقطة اللون والمقاس وقت وصول الطلبية (لا تتغير لو تغيّر الصنف بعد ذلك)
  TextColumn get color => text().nullable()();
  TextColumn get size => text().nullable()();
  IntColumn get qty => integer()();
  RealColumn get costPrice => real()(); // سعر الشراء
  RealColumn get lineTotal => real()();
}

// ==================== SHOPS TABLE (المحلات) ====================
// ✅ محلاته الأخرى التي يتم التحويل بينها وبين هذا المحل
// التعطيل بدل الحذف حتى لا نفقد الحركات القديمة
class Shops extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100).unique()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== TRANSFERS TABLE (صادر / وارد) ====================
// kind: 'out' صادر (من محلنا للمحل الآخر)، 'in' وارد (من المحل الآخر لنا)
// ونترك المجال لمستقبلاً لنوع 'settlement' (تسديد) بدون تغيير الجداول
class Transfers extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get shopId => integer().references(Shops, #id)();
  TextColumn get kind => text().withLength(min: 2, max: 20)();
  DateTimeColumn get date => dateTime()();
  RealColumn get totalPurchaseValue => real().withDefault(const Constant(0))();
  RealColumn get totalSellingValue => real().withDefault(const Constant(0))();
  IntColumn get totalQty => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  IntColumn get userId => integer().nullable().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== TRANSFER ITEMS TABLE ====================
// لقطة لما تحرك: الاسم والكود واللون والمقاس والأسعار وقت الحركة
class TransferItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get transferId =>
      integer().references(Transfers, #id, onDelete: KeyAction.cascade)();
  IntColumn get itemId => integer().nullable().references(Items, #id)();
  TextColumn get itemCode => text()();
  TextColumn get itemName => text()();
  TextColumn get color => text().nullable()();
  TextColumn get size => text().nullable()();
  IntColumn get qty =>
      integer().check(const CustomExpression('qty > 0 AND qty <= 999999'))();
  RealColumn get purchasePrice => real().withDefault(const Constant(0))();
  RealColumn get sellingPrice => real().withDefault(const Constant(0))();
  RealColumn get linePurchaseTotal => real().withDefault(const Constant(0))();
  RealColumn get lineSellingTotal => real().withDefault(const Constant(0))();
}

// ==================== SUPPLIER PAYMENTS TABLE (سجل دفعات الموردين) ====================
// ✅ كل دفعة بتتسجل كسطر مستقل بتاريخها وقيمتها، عشان يبان «دفعت إمتى وكام».
// paidAmount في الطلبية بيفضل موجود كإجمالي سريع، والجدول ده هو السجل.
class SupplierPayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get supplierId => integer().nullable().references(Suppliers, #id)();
  IntColumn get purchaseId => integer().nullable().references(Purchases, #id)();
  RealColumn get amount => real()();
  DateTimeColumn get date => dateTime()();
  TextColumn get notes => text().nullable()();
  IntColumn get userId => integer().nullable().references(Users, #id)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ==================== DATABASE ====================
@DriftDatabase(tables: [
  Items,
  AvailableColors, // ✅ جدول الألوان
  AvailableSizes, // ✅ جدول المقاسات
  Sales,
  SaleItems,
  Returns,
  ReturnItems,
  Users,
  AuditLogs,
  Customers,
  Shifts,
  Suppliers,
  Expenses,
  Purchases,
  PurchaseItems,
  Shops,
  Transfers,
  TransferItems,
  SupplierPayments,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(impl.connect());

  /// ✅ للاختبارات: قاعدة بيانات على executor مخصص (مثل الذاكرة)
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 12; // ✅ Version 12 - سجل دفعات الموردين

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        
        // Create indexes for better performance with complex queries
        // Items indexes
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_items_code ON items(code);',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_items_name ON items(name COLLATE NOCASE);',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_items_stock_qty ON items(stock_qty);',
        );
        
        // Sales indexes
        await m.database.customStatement(
          'CREATE INDEX idx_sales_date ON sales(date DESC);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_sales_barcode ON sales(barcode);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_sales_user_id ON sales(user_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_sales_date_total ON sales(date DESC, total);',
        );
        
        // Sale Items indexes
        await m.database.customStatement(
          'CREATE INDEX idx_sale_items_sale_id ON sale_items(sale_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_sale_items_item_id ON sale_items(item_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_sale_items_item_code ON sale_items(item_code);',
        );
        
        // Returns indexes
        await m.database.customStatement(
          'CREATE INDEX idx_returns_date ON returns(date DESC);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_returns_sale_id ON returns(original_sale_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_returns_barcode ON returns(invoice_barcode);',
        );
        
        // Return Items indexes
        await m.database.customStatement(
          'CREATE INDEX idx_return_items_return_id ON return_items(return_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_return_items_item_id ON return_items(item_id);',
        );
        
        // Audit Logs indexes
        await m.database.customStatement(
          'CREATE INDEX idx_audit_logs_user_id ON audit_logs(user_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_audit_logs_timestamp ON audit_logs(timestamp DESC);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_audit_logs_entity ON audit_logs(entity_type, entity_id);',
        );
        
        // الصادر والوارد
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_transfers_shop_id ON transfers(shop_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_transfers_date ON transfers(date DESC);',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_transfer_items_transfer_id ON transfer_items(transfer_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_transfer_items_item_id ON transfer_items(item_id);',
        );
        
        // Purchase items indexes (طلبيات)
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_purchase_items_purchase_id ON purchase_items(purchase_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_purchases_date ON purchases(date DESC);',
        );
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_purchase_items_item_id ON purchase_items(item_id);',
        );
        
        // Customers indexes
        await m.database.customStatement(
          'CREATE INDEX idx_customers_name ON customers(name);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_customers_phone ON customers(phone);',
        );
        
        // Shifts indexes
        await m.database.customStatement(
          'CREATE INDEX idx_shifts_user_id ON shifts(user_id);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_shifts_start_time ON shifts(start_time DESC);',
        );
        await m.database.customStatement(
          'CREATE INDEX idx_shifts_is_active ON shifts(is_active);',
        );
        
        // Suppliers indexes
        await m.database.customStatement(
          'CREATE INDEX idx_suppliers_name ON suppliers(name);',
        );
        
        // Create default admin user (password: 2020)
        await into(users).insert(
          UsersCompanion.insert(
            username: 'admin',
            passwordHash: '73a2af8864fc500fa49048bf3003776c19938f360e56bd03663866fb3087884a', // 2020 hashed
            fullName: 'المدير',
            role: 'admin',
          ),
        );
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          // Migration from version 1 to 2: Add new tables
          await m.createTable(customers);
          await m.createTable(shifts);
          await m.createTable(suppliers);
          
          // Add customerId to Sales
          await m.addColumn(sales, sales.customerId);
          
          // Create indexes for new tables
          await m.database.customStatement('CREATE INDEX idx_customers_name ON customers(name);');
          await m.database.customStatement('CREATE INDEX idx_customers_phone ON customers(phone);');
          await m.database.customStatement('CREATE INDEX idx_shifts_user_id ON shifts(user_id);');
          await m.database.customStatement('CREATE INDEX idx_shifts_start_time ON shifts(start_time DESC);');
          await m.database.customStatement('CREATE INDEX idx_shifts_is_active ON shifts(is_active);');
          await m.database.customStatement('CREATE INDEX idx_suppliers_name ON suppliers(name);');
        }
        
        if (from < 3) {
          // Migration from version 2 to 3: Add expenses and purchases tables
          await m.createTable(expenses);
          await m.createTable(purchases);
          await m.createTable(purchaseItems);
          
          // Create indexes for new tables
          await m.database.customStatement('CREATE INDEX idx_expenses_date ON expenses(date DESC);');
          await m.database.customStatement('CREATE INDEX idx_expenses_user_id ON expenses(user_id);');
          await m.database.customStatement('CREATE INDEX idx_expenses_category ON expenses(category);');
          await m.database.customStatement('CREATE INDEX idx_purchases_date ON purchases(date DESC);');
          await m.database.customStatement('CREATE INDEX idx_purchases_supplier_id ON purchases(supplier_id);');
          await m.database.customStatement('CREATE INDEX idx_purchase_items_purchase_id ON purchase_items(purchase_id);');
        }
        
        if (from < 4) {
          // Migration from version 3 to 4: Add bundle/offer fields to items
          await m.addColumn(items, items.bundleBarcode);
          await m.addColumn(items, items.bundleQty);
          await m.addColumn(items, items.bundlePrice);
          
          // Create index for bundle barcode lookups
          await m.database.customStatement('CREATE INDEX idx_items_bundle_barcode ON items(bundle_barcode);');
        }
        
        if (from < 5) {
          // ✅ Migration from version 4 to 5: Add purchase price fields
          await m.addColumn(items, items.purchasePrice);
          await m.addColumn(items, items.bundlePurchasePrice);
        }
        
        if (from < 7) {
          // ✅ Migration from version 5/6 to 7: Add color and size fields
          await m.addColumn(items, items.color);
          await m.addColumn(items, items.size);
        }
        
        if (from < 11) {
          // ✅ Migration 10 -> 11: مدفوع الطلبية + سجل الموردين
          await m.addColumn(purchases, purchases.paidAmount);
          await migrateSupplierNamesToRegistry();
        }

        if (from < 12) {
          // ✅ Migration 11 -> 12: سجل دفعات الموردين
          await m.createTable(supplierPayments);

          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_supplier_payments_supplier_id '
            'ON supplier_payments(supplier_id);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_supplier_payments_purchase_id '
            'ON supplier_payments(purchase_id);',
          );

          // ✅ أي طلبية قديمة فيها مدفوع > 0 بتتسجل كدفعة واحدة بتاريخ الطلبية،
          // عشان السجل ما يبدأش فاضي والأرقام تفضل زي ما هي.
          final paidPurchases = await (select(purchases)
                ..where((p) => p.paidAmount.isBiggerThanValue(0)))
              .get();
          for (final purchase in paidPurchases) {
            await into(supplierPayments).insert(
              SupplierPaymentsCompanion.insert(
                supplierId: Value(purchase.supplierId),
                purchaseId: Value(purchase.id),
                amount: purchase.paidAmount,
                date: purchase.date,
                notes: const Value('دفعة مسجّلة قبل إضافة السجل'),
                userId: Value(purchase.userId),
              ),
            );
          }
        }

        if (from < 10) {
          // ✅ Migration 9 -> 10: جداول المحلات والصادر/الوارد
          await m.createTable(shops);
          await m.createTable(transfers);
          await m.createTable(transferItems);
          
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_transfers_shop_id ON transfers(shop_id);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_transfers_date ON transfers(date DESC);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_transfer_items_transfer_id ON transfer_items(transfer_id);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_transfer_items_item_id ON transfer_items(item_id);',
          );
        }
        
        if (from < 9) {
          // ✅ Migration from version 8 to 9: لون ومقاس الصنف داخل سطور الطلبية
          await m.addColumn(purchaseItems, purchaseItems.color);
          await m.addColumn(purchaseItems, purchaseItems.size);
          
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_purchase_items_purchase_id ON purchase_items(purchase_id);',
          );
          await m.database.customStatement(
            'CREATE INDEX IF NOT EXISTS idx_purchase_items_item_id ON purchase_items(item_id);',
          );
        }
        
        if (from < 8) {
          // ✅ Migration from version 7 to 8: Add available colors and sizes tables
          await m.createTable(availableColors);
          await m.createTable(availableSizes);
          
          // Add default colors
          final defaultColors = ['أسود', 'أبيض', 'بني', 'بيج', 'رمادي', 'أحمر', 'أزرق', 'أخضر'];
          for (final color in defaultColors) {
            await into(availableColors).insert(
              AvailableColorsCompanion.insert(colorName: color),
            );
          }
          
          // Add default sizes (shoe sizes)
          final defaultSizes = ['36', '37', '38', '39', '40', '41', '42', '43', '44', '45', 'صغير', 'متوسط', 'كبير', 'XL'];
          for (final size in defaultSizes) {
            await into(availableSizes).insert(
              AvailableSizesCompanion.insert(sizeName: size),
            );
          }
        }
      },
    );
  }

  // ==================== ITEMS QUERIES ====================
  Future<List<Item>> getAllItems() => select(items).get();
  
  // Paginated items query for large datasets
  Future<List<Item>> getItemsPaginated({
    int limit = 50,
    int offset = 0,
    String? searchQuery,
  }) {
    final query = select(items);
    
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final pattern = '%$searchQuery%';
      query.where((i) => i.name.like(pattern) | i.code.like(pattern));
    }
    
    query
      ..orderBy([(i) => OrderingTerm.asc(i.name)])
      ..limit(limit, offset: offset);
    
    return query.get();
  }
  
  // Paginated items query with sorting support
  Future<List<Item>> getItemsPaginatedSorted({
    int limit = 50,
    int offset = 0,
    String? searchQuery,
    String sortBy = 'name', // 'name', 'price', 'stockQty'
    bool ascending = true,
  }) {
    final query = select(items);
    
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final pattern = '%$searchQuery%';
      query.where((i) => i.name.like(pattern) | i.code.like(pattern));
    }
    
    // Apply sorting based on the sortBy parameter
    switch (sortBy) {
      case 'price':
        query.orderBy([(i) => ascending 
          ? OrderingTerm.asc(i.price) 
          : OrderingTerm.desc(i.price)]);
        break;
      case 'stockQty':
        query.orderBy([(i) => ascending 
          ? OrderingTerm.asc(i.stockQty) 
          : OrderingTerm.desc(i.stockQty)]);
        break;
      case 'name':
      default:
        query.orderBy([(i) => ascending 
          ? OrderingTerm.asc(i.name) 
          : OrderingTerm.desc(i.name)]);
        break;
    }
    
    query.limit(limit, offset: offset);
    
    return query.get();
  }
  
  // Get total count of items (for pagination)
  Future<int> getItemsCount({String? searchQuery}) async {
    final query = selectOnly(items)..addColumns([items.id.count()]);
    
    if (searchQuery != null && searchQuery.isNotEmpty) {
      final pattern = '%$searchQuery%';
      query.where(items.name.like(pattern) | items.code.like(pattern));
    }
    
    final result = await query.getSingle();
    return result.read(items.id.count()) ?? 0;
  }
  
  Stream<List<Item>> watchAllItems() => select(items).watch();
  
  Future<Item?> getItemById(int id) =>
      (select(items)..where((i) => i.id.equals(id))).getSingleOrNull();
  
  /// ✅ الباركود بيتنظّف قبل المطابقة، فأي أرقام عربية جاية من الكيبورد
  /// أو من الاسكانر بتتحوّل لإنجليزية وتلاقي الصنف الصح.
  Future<Item?> getItemByCode(String code) {
    final normalized = normalizeBarcode(code);
    return (select(items)..where((i) => i.code.equals(normalized))).getSingleOrNull();
  }
  
  // Search item by bundle barcode (للعروض)
  Future<Item?> getItemByBundleBarcode(String bundleBarcode) {
    final normalized = normalizeBarcode(bundleBarcode);
    return (select(items)..where((i) => i.bundleBarcode.equals(normalized))).getSingleOrNull();
  }
  
  /// ✅ أي باركود بيتكتب بيتخزن ASCII مهما كانت لغة الكيبورد
  Future<int> insertItem(ItemsCompanion item) =>
      into(items).insert(_cleanItemBarcode(item));

  Future<bool> updateItem(ItemsCompanion item) =>
      update(items).replace(_cleanItemBarcode(item));

  /// ✅ تنظيف الكود وباركود العرض قبل الحفظ
  ItemsCompanion _cleanItemBarcode(ItemsCompanion item) {
    var cleaned = item;

    if (item.code.present) {
      final code = normalizeBarcode(item.code.value);
      if (code != item.code.value) cleaned = cleaned.copyWith(code: Value(code));
    }

    final bundleBarcode = item.bundleBarcode;
    if (bundleBarcode.present && bundleBarcode.value != null) {
      final cleanedBarcode = normalizeBarcode(bundleBarcode.value!);
      if (cleanedBarcode != bundleBarcode.value) {
        cleaned = cleaned.copyWith(bundleBarcode: Value(cleanedBarcode));
      }
    }

    return cleaned;
  }
  
  Future<int> deleteItem(int id) =>
      (delete(items)..where((i) => i.id.equals(id))).go();

  /// ✅ توليد كود فريد للصنف (10001, 10002, ...)
  /// يعتمد على أكبر كود رقمي موجود + 1 بدل عدد الأصناف، حتى لا يتكرر الكود بعد حذف أصناف
  Future<String> generateUniqueItemCode() async {
    final result = await customSelect(
      "SELECT MAX(CAST(code AS INTEGER)) AS max_code FROM items WHERE code GLOB '[0-9]*'",
      readsFrom: {items},
    ).getSingle();

    final rawMax = result.data['max_code'];
    final maxCode = rawMax is int ? rawMax : int.tryParse('${rawMax ?? ''}');

    var next = (maxCode ?? 10000) + 1;
    if (next < 10001) next = 10001;

    // تأكيد إضافي: لا نُرجع كوداً موجوداً بالفعل
    while (true) {
      final code = next.toString();
      final existing = await getItemByCode(code);
      if (existing == null) return code;
      next++;
    }
  }

  /// ✅ تعديل كمية المخزون بأمان
  /// يقرأ صف الصنف كامل ثم يكتب الكمية فقط، فلا يفقد اللون أو المقاس أو سعر الشراء
  /// أو بيانات العروض أو تاريخ الإنشاء (بخلاف replace ببيانات ناقصة)
  Future<void> adjustStockQty(int itemId, int delta) async {
    final item = await getItemById(itemId);
    if (item == null) {
      throw Exception('الصنف غير موجود في المخزن');
    }

    final newQty = item.stockQty + delta;
    if (newQty < 0) {
      throw Exception('الكمية المتاحة في المخزن: ${item.stockQty}');
    }

    await updateItem(
      item.toCompanion(true).copyWith(
        stockQty: Value(newQty),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }
  
  // Search items by name or code with limit for POS
  Future<List<Item>> searchItems(String query, {int? limit}) {
    // ✅ البحث بالاسم العربي زي ما هو، بس بأرقام إنجليزية وبدون علامات اتجاه
    final pattern = '%${normalizeSearchQuery(query)}%';
    final q = select(items)
      ..where((i) => i.name.like(pattern) | i.code.like(pattern) | i.bundleBarcode.like(pattern))
      ..orderBy([(i) => OrderingTerm.asc(i.name)]);
    
    if (limit != null) {
      q.limit(limit);
    }
    
    return q.get();
  }

  /// ✅ عدد أسطر البيع التي يشير إليها الصنف
  /// يُستخدم لتوضيح أثر حذف صنف له مبيعات على التقارير والمرتجعات
  Future<int> countSaleItemsForItem(int itemId) async {
    final query = selectOnly(saleItems)..addColumns([saleItems.id.count()]);
    query.where(saleItems.itemId.equals(itemId));
    final row = await query.getSingle();
    return row.read(saleItems.id.count()) ?? 0;
  }

  // ==================== SALES QUERIES ====================
  Future<List<Sale>> getAllSales() =>
      (select(sales)..orderBy([(s) => OrderingTerm.desc(s.date)])).get();
  
  // Paginated sales query for performance
  Future<List<Sale>> getSalesPaginated({
    int limit = 50,
    int offset = 0,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    final query = select(sales);
    
    if (fromDate != null && toDate != null) {
      query.where((s) => s.date.isBetweenValues(fromDate, toDate));
    }
    
    query
      ..orderBy([(s) => OrderingTerm.desc(s.date)])
      ..limit(limit, offset: offset);
    
    return query.get();
  }
  
  // Get total count of sales (for pagination)
  Future<int> getSalesCount({DateTime? fromDate, DateTime? toDate}) async {
    final query = selectOnly(sales)..addColumns([sales.id.count()]);
    
    if (fromDate != null && toDate != null) {
      query.where(sales.date.isBetweenValues(fromDate, toDate));
    }
    
    final result = await query.getSingle();
    return result.read(sales.id.count()) ?? 0;
  }
  
  Stream<List<Sale>> watchAllSales() =>
      (select(sales)..orderBy([(s) => OrderingTerm.desc(s.date)])).watch();
  
  Future<Sale?> getSaleById(int id) =>
      (select(sales)..where((s) => s.id.equals(id))).getSingleOrNull();
  
  Future<Sale?> getSaleByBarcode(String barcode) {
    final normalized = normalizeBarcode(barcode);
    return (select(sales)..where((s) => s.barcode.equals(normalized))).getSingleOrNull();
  }
  
  // Get sales by date range with pagination
  Future<List<Sale>> getSalesByDateRange(
    DateTime from,
    DateTime to, {
    int? limit,
    int? offset,
  }) {
    final query = select(sales)
      ..where((s) => s.date.isBetweenValues(from, to))
      ..orderBy([(s) => OrderingTerm.desc(s.date)]);
    
    if (limit != null) query.limit(limit, offset: offset);
    
    return query.get();
  }
  
  Future<int> insertSale(SalesCompanion sale) => into(sales).insert(sale);
  
  // ✅ Get daily invoice number (reset to 1 every day)
  Future<int> getDailyInvoiceNumber(int saleId) async {
    // Get the sale by ID
    final sale = await (select(sales)..where((s) => s.id.equals(saleId))).getSingleOrNull();
    if (sale == null) return 1;
    
    // Get start and end of the day for this sale
    final saleDate = sale.date;
    final startOfDay = DateTime(saleDate.year, saleDate.month, saleDate.day, 0, 0, 0);
    final endOfDay = DateTime(saleDate.year, saleDate.month, saleDate.day, 23, 59, 59);
    
    // Count how many sales happened on this day up to and including this sale
    final count = await (select(sales)
      ..where((s) => s.date.isBetweenValues(startOfDay, endOfDay) & s.id.isSmallerOrEqualValue(saleId))
      ..orderBy([(s) => OrderingTerm.asc(s.id)]))
      .get();
    
    return count.length;
  }
  
  Future<bool> updateSale(SalesCompanion sale) => update(sales).replace(sale);
  
  Future<int> deleteSale(int id) =>
      (delete(sales)..where((s) => s.id.equals(id))).go();

  // ==================== SALE ITEMS QUERIES ====================
  Future<List<SaleItem>> getSaleItems(int saleId) =>
      (select(saleItems)..where((si) => si.saleId.equals(saleId))).get();
  
  Future<int> insertSaleItem(SaleItemsCompanion item) =>
      into(saleItems).insert(item);
  
  Future<void> insertSaleItems(List<SaleItemsCompanion> items) async {
    await batch((batch) {
      batch.insertAll(saleItems, items);
    });
  }

  // Delete sale items by sale ID (for editing sales/returns)
  Future<int> deleteSaleItemsBySaleId(int saleId) =>
      (delete(saleItems)..where((si) => si.saleId.equals(saleId))).go();

  // ==================== RETURNS QUERIES ====================
  Future<List<Return>> getAllReturns() =>
      (select(returns)..orderBy([(r) => OrderingTerm.desc(r.date)])).get();
  
  // Paginated returns query
  Future<List<Return>> getReturnsPaginated({
    int limit = 50,
    int offset = 0,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    final query = select(returns);
    
    if (fromDate != null && toDate != null) {
      query.where((r) => r.date.isBetweenValues(fromDate, toDate));
    }
    
    query
      ..orderBy([(r) => OrderingTerm.desc(r.date)])
      ..limit(limit, offset: offset);
    
    return query.get();
  }
  
  // Get total count of returns (for pagination)
  Future<int> getReturnsCount({DateTime? fromDate, DateTime? toDate}) async {
    final query = selectOnly(returns)..addColumns([returns.id.count()]);
    
    if (fromDate != null && toDate != null) {
      query.where(returns.date.isBetweenValues(fromDate, toDate));
    }
    
    final result = await query.getSingle();
    return result.read(returns.id.count()) ?? 0;
  }
  
  Stream<List<Return>> watchAllReturns() =>
      (select(returns)..orderBy([(r) => OrderingTerm.desc(r.date)])).watch();
  
  Future<Return?> getReturnBySaleId(int saleId) =>
      (select(returns)..where((r) => r.originalSaleId.equals(saleId)))
          .getSingleOrNull();
  
  Future<List<ReturnItem>> getReturnItems(int returnId) =>
      (select(returnItems)..where((ri) => ri.returnId.equals(returnId))).get();
  
  Future<int> insertReturn(ReturnsCompanion returnTx) =>
      into(returns).insert(returnTx);
  
  Future<void> insertReturnItems(List<ReturnItemsCompanion> items) async {
    await batch((batch) {
      batch.insertAll(returnItems, items);
    });
  }
  
  // Update return
  Future<bool> updateReturn(ReturnsCompanion returnTx) => 
      update(returns).replace(returnTx);
  
  // Delete return items by return ID (for editing returns)
  Future<int> deleteReturnItemsByReturnId(int returnId) =>
      (delete(returnItems)..where((ri) => ri.returnId.equals(returnId))).go();
  
  // Get returns by date range (for archive screen)
  Future<List<Return>> getReturnsByDateRange(DateTime from, DateTime to) {
    return (select(returns)
          ..where((r) => r.date.isBetweenValues(from, to))
          ..orderBy([(r) => OrderingTerm.desc(r.date)]))
        .get();
  }

  // ==================== USERS QUERIES ====================
  Future<User?> getUserByUsername(String username) =>
      (select(users)..where((u) => u.username.equals(username)))
          .getSingleOrNull();
  
  Future<User?> getUserById(int id) =>
      (select(users)..where((u) => u.id.equals(id))).getSingleOrNull();
  
  Future<List<User>> getAllActiveUsers() =>
      (select(users)..where((u) => u.isActive.equals(true))).get();
  
  Future<int> insertUser(UsersCompanion user) => into(users).insert(user);
  
  Future<bool> updateUser(UsersCompanion user) => update(users).replace(user);

  // ==================== AUDIT LOG QUERIES ====================
  Future<int> logAction({
    required int userId,
    required String action,
    required String entityType,
    required int entityId,
    String? details,
  }) {
    return into(auditLogs).insert(
      AuditLogsCompanion.insert(
        userId: userId,
        action: action,
        entityType: entityType,
        entityId: entityId,
        details: Value(details),
      ),
    );
  }
  
  Future<List<AuditLog>> getRecentLogs({int limit = 100}) =>
      (select(auditLogs)
            ..orderBy([(l) => OrderingTerm.desc(l.timestamp)])
            ..limit(limit))
          .get();
  
  Future<List<AuditLog>> getUserLogs(int userId, {int limit = 50}) =>
      (select(auditLogs)
            ..where((l) => l.userId.equals(userId))
            ..orderBy([(l) => OrderingTerm.desc(l.timestamp)])
            ..limit(limit))
          .get();

  // ==================== REPORTS QUERIES ====================
  
  // Daily sales report
  Future<double> getDailySales(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    
    final result = await (selectOnly(sales)
          ..addColumns([sales.total.sum()])
          ..where(sales.date.isBetweenValues(start, end)))
        .getSingle();
    
    return result.read(sales.total.sum()) ?? 0.0;
  }
  
  // Monthly sales report
  Future<double> getMonthlySales(int year, int month) async {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);
    
    final result = await (selectOnly(sales)
          ..addColumns([sales.total.sum()])
          ..where(sales.date.isBetweenValues(start, end)))
        .getSingle();
    
    return result.read(sales.total.sum()) ?? 0.0;
  }
  
  // Top selling products
  Future<List<Map<String, dynamic>>> getTopSellingProducts({
    int limit = 10,
    DateTime? from,
    DateTime? to,
  }) async {
    var query = selectOnly(saleItems)
      ..addColumns([
        saleItems.itemId,
        saleItems.itemName,
        saleItems.qty.sum(),
        saleItems.lineTotal.sum(),
      ])
      ..groupBy([saleItems.itemId, saleItems.itemName])
      ..orderBy([OrderingTerm.desc(saleItems.qty.sum())])
      ..limit(limit);
    
    if (from != null && to != null) {
      query.join([
        innerJoin(sales, sales.id.equalsExp(saleItems.saleId)),
      ]);
      query.where(sales.date.isBetweenValues(from, to));
    }
    
    final results = await query.get();
    
    return results.map((row) {
      return {
        'itemId': row.read(saleItems.itemId),
        'itemName': row.read(saleItems.itemName),
        'totalQty': row.read(saleItems.qty.sum()) ?? 0,
        'totalRevenue': row.read(saleItems.lineTotal.sum()) ?? 0.0,
      };
    }).toList();
  }
  
  // Low stock alert
  Future<List<Item>> getLowStockItems({int threshold = 10}) =>
      (select(items)
            ..where((i) => i.stockQty.isSmallerOrEqualValue(threshold))
            ..orderBy([(i) => OrderingTerm.asc(i.stockQty)]))
          .get();

  // ==================== CUSTOMERS QUERIES ====================
  Future<List<Customer>> getAllCustomers() => select(customers).get();
  
  Future<Customer?> getCustomerById(int id) =>
      (select(customers)..where((c) => c.id.equals(id))).getSingleOrNull();
  
  Future<List<Customer>> searchCustomers(String query) {
    final pattern = '%$query%';
    return (select(customers)
          ..where((c) => c.name.like(pattern) | c.phone.like(pattern)))
        .get();
  }
  
  Future<int> insertCustomer(CustomersCompanion customer) =>
      into(customers).insert(customer);
  
  Future<bool> updateCustomer(CustomersCompanion customer) =>
      update(customers).replace(customer);
  
  Future<int> deleteCustomer(int id) =>
      (delete(customers)..where((c) => c.id.equals(id))).go();
  
  // Get customers with outstanding balance
  Future<List<Customer>> getCustomersWithBalance() =>
      (select(customers)..where((c) => c.balance.isBiggerThanValue(0))).get();

  // ==================== SHIFTS QUERIES ====================
  Future<List<Shift>> getAllShifts() =>
      (select(shifts)..orderBy([(s) => OrderingTerm.desc(s.startTime)])).get();
  
  Future<Shift?> getActiveShift(int userId) =>
      (select(shifts)
            ..where((s) => s.userId.equals(userId) & s.isActive.equals(true)))
          .getSingleOrNull();
  
  Future<Shift?> getShiftById(int id) =>
      (select(shifts)..where((s) => s.id.equals(id))).getSingleOrNull();
  
  Future<int> insertShift(ShiftsCompanion shift) => into(shifts).insert(shift);
  
  Future<bool> updateShift(ShiftsCompanion shift) =>
      update(shifts).replace(shift);
  
  Future<int> closeShift(int shiftId, double closingCash, String? notes) async {
    final shift = await getShiftById(shiftId);
    if (shift == null) return 0;
    
    final difference = closingCash - (shift.expectedCash ?? 0);
    
    return (update(shifts)..where((s) => s.id.equals(shiftId))).write(
      ShiftsCompanion(
        endTime: Value(DateTime.now()),
        closingCash: Value(closingCash),
        difference: Value(difference),
        notes: Value(notes),
        isActive: const Value(false),
      ),
    );
  }

  // ==================== SUPPLIERS QUERIES ====================
  Future<List<Supplier>> getAllSuppliers() => select(suppliers).get();
  
  Future<Supplier?> getSupplierById(int id) =>
      (select(suppliers)..where((s) => s.id.equals(id))).getSingleOrNull();
  
  Future<List<Supplier>> searchSuppliers(String query) {
    final pattern = '%$query%';
    return (select(suppliers)
          ..where((s) => s.name.like(pattern) | s.phone.like(pattern)))
        .get();
  }
  
  Future<int> insertSupplier(SuppliersCompanion supplier) =>
      into(suppliers).insert(supplier);
  
  Future<bool> updateSupplier(SuppliersCompanion supplier) =>
      update(suppliers).replace(supplier);
  
  Future<int> deleteSupplier(int id) =>
      (delete(suppliers)..where((s) => s.id.equals(id))).go();

  // ==================== سجل الموردين + الآجل ====================

  /// ✅ يرجّع مورد موجود بنفس الاسم أو يعمل واحد جديد ويرجّع الـid
  /// (بيتستخدم وقت حفظ الطلبية: الاسم الجديد بيتحفظ تلقائي في السجل)
  Future<int?> ensureSupplier(String rawName, {String? phone}) async {
    final name = rawName.trim();
    if (name.isEmpty) return null;

    final found = await customSelect(
      'SELECT id FROM suppliers WHERE LOWER(TRIM(name)) = LOWER(?) LIMIT 1',
      variables: [Variable.withString(name)],
    ).getSingleOrNull();
    if (found != null) return found.data['id'] as int;

    return into(suppliers).insert(
      SuppliersCompanion.insert(
        name: name,
        phone: Value(phone == null || phone.trim().isEmpty ? null : phone.trim()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// ✅ ترحيل أسماء الموردين القديمة (الطلبيات اللي اتسجلت قبل سجل الموردين)
  /// مرة واحدة وقت الترقية. مايحذفش ولا يغيّر أي اسم، بس يوصّل الطلبية بالمورد.
  Future<void> migrateSupplierNamesToRegistry() async {
    try {
      final rows = await customSelect(
        "SELECT DISTINCT TRIM(supplier_name) AS name FROM purchases "
        "WHERE supplier_id IS NULL AND TRIM(COALESCE(supplier_name, '')) <> ''",
      ).get();

      for (final row in rows) {
        final name = (row.data['name'] as String?)?.trim() ?? '';
        if (name.isEmpty) continue;
        final id = await ensureSupplier(name);
        if (id == null) continue;
        await customStatement(
          'UPDATE purchases SET supplier_id = ? '
          'WHERE supplier_id IS NULL AND TRIM(supplier_name) = ?',
          [id, name],
        );
      }
    } catch (_) {
      // الترحيل مش حرج: أسماء الطلبيات نفسها ما بتتغيّرش، والربط يتم لاحقاً
    }
  }

  /// ✅ كل الموردين مع إجمالي الشراء والمدفوع والباقي (الأحدث تعاملاً الأول)
  Future<List<SupplierSummary>> getSupplierSummaries() async {
    final rows = await customSelect('''
      SELECT s.id AS id,
             s.name AS name,
             s.phone AS phone,
             COUNT(p.id) AS orders,
             COALESCE(SUM(p.total_amount), 0) AS total,
             COALESCE(SUM(p.paid_amount), 0) AS paid,
             MAX(p.date) AS last_date
      FROM suppliers s
      LEFT JOIN purchases p ON p.supplier_id = s.id
      GROUP BY s.id
      ORDER BY last_date DESC, s.name ASC
    ''').get();

    return rows.map((row) {
      final total = (row.data['total'] as num?)?.toDouble() ?? 0;
      final paid = (row.data['paid'] as num?)?.toDouble() ?? 0;
      return SupplierSummary(
        id: row.data['id'] as int,
        name: row.data['name'] as String,
        phone: row.data['phone'] as String?,
        orders: (row.data['orders'] as num?)?.toInt() ?? 0,
        total: total,
        paid: paid,
        lastDate: row.data['last_date'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
                ((row.data['last_date'] as num).toInt()) * 1000),
      );
    }).toList();
  }

  /// ✅ طلبيات مورد واحد (الأحدث أولاً)
  Future<List<Purchase>> getPurchasesBySupplier(int supplierId) =>
      (select(purchases)
            ..where((p) => p.supplierId.equals(supplierId))
            ..orderBy([(p) => OrderingTerm.desc(p.date)]))
          .get();

  /// ✅ تسجيل المدفوع في طلبية (الباقي بيتحسب = الإجمالي - المدفوع)
  Future<void> setPurchasePaid(int purchaseId, double paid) async {
    final row = await getPurchaseById(purchaseId);
    if (row == null) return;
    final value = paid < 0 ? 0.0 : (paid > row.totalAmount ? row.totalAmount : paid);
    await (update(purchases)..where((p) => p.id.equals(purchaseId))).write(
      PurchasesCompanion(paidAmount: Value(value)),
    );
  }

  // ==================== SUPPLIER PAYMENTS ====================

  /// ✅ كل دفعات مورد، الأحدث الأول
  Future<List<SupplierPayment>> getPaymentsBySupplier(int supplierId) =>
      (select(supplierPayments)
            ..where((p) => p.supplierId.equals(supplierId))
            ..orderBy([
              (p) => OrderingTerm.desc(p.date),
              (p) => OrderingTerm.desc(p.id),
            ]))
          .get();

  /// ✅ دفعات طلبية واحدة، الأحدث الأول
  Future<List<SupplierPayment>> getPaymentsByPurchase(int purchaseId) =>
      (select(supplierPayments)
            ..where((p) => p.purchaseId.equals(purchaseId))
            ..orderBy([
              (p) => OrderingTerm.desc(p.date),
              (p) => OrderingTerm.desc(p.id),
            ]))
          .get();

  /// ✅ تسجيل دفعة على طلبية: بيسجّل سطر في السجل **و** يزوّد المدفوع
  /// في الطلبية في نفس الـtransaction، فمستحيل الاتنين يختلفوا.
  /// بيرجّع القيمة اللي اتسجلت فعلاً (صفر لو الطلبية مسددة أصلاً).
  Future<double> recordSupplierPayment({
    required Purchase purchase,
    required double amount,
    DateTime? date,
    String? notes,
    int? userId,
  }) async {
    final remaining = purchase.totalAmount - purchase.paidAmount;
    if (amount <= 0 || remaining <= 0.005) return 0.0;

    final actual = amount > remaining ? remaining : amount;

    await transaction(() async {
      await into(supplierPayments).insert(
        SupplierPaymentsCompanion.insert(
          supplierId: Value(purchase.supplierId),
          purchaseId: Value(purchase.id),
          amount: actual,
          date: date ?? DateTime.now(),
          notes: Value(notes),
          userId: Value(userId ?? purchase.userId),
        ),
      );

      await (update(purchases)..where((p) => p.id.equals(purchase.id))).write(
        PurchasesCompanion(paidAmount: Value(purchase.paidAmount + actual)),
      );
    });

    return actual;
  }

  // ==================== EXPENSES QUERIES ====================
  Future<List<Expense>> getAllExpenses() =>
      (select(expenses)..orderBy([(e) => OrderingTerm.desc(e.date)])).get();
  
  Future<List<Expense>> getExpensesByDateRange(DateTime from, DateTime to) =>
      (select(expenses)
            ..where((e) => e.date.isBetweenValues(from, to))
            ..orderBy([(e) => OrderingTerm.desc(e.date)]))
          .get();
  
  Stream<List<Expense>> watchExpensesByDateRange(DateTime from, DateTime to) =>
      (select(expenses)
            ..where((e) => e.date.isBetweenValues(from, to))
            ..orderBy([(e) => OrderingTerm.desc(e.date)]))
          .watch();
  
  Future<double> getTotalExpenses(DateTime from, DateTime to) async {
    final result = await (selectOnly(expenses)
          ..addColumns([expenses.amount.sum()])
          ..where(expenses.date.isBetweenValues(from, to)))
        .getSingle();
    
    return result.read(expenses.amount.sum()) ?? 0.0;
  }
  
  Future<int> insertExpense(ExpensesCompanion expense) =>
      into(expenses).insert(expense);
  
  Future<bool> updateExpense(ExpensesCompanion expense) =>
      update(expenses).replace(expense);
  
  Future<int> deleteExpense(int id) =>
      (delete(expenses)..where((e) => e.id.equals(id))).go();

  // ==================== PURCHASES QUERIES ====================
  Future<List<Purchase>> getAllPurchases() =>
      (select(purchases)..orderBy([(p) => OrderingTerm.desc(p.date)])).get();
  
  Future<List<Purchase>> getPurchasesByDateRange(DateTime from, DateTime to) =>
      (select(purchases)
            ..where((p) => p.date.isBetweenValues(from, to))
            ..orderBy([(p) => OrderingTerm.desc(p.date)]))
          .get();
  
  Stream<List<Purchase>> watchPurchasesByDateRange(DateTime from, DateTime to) =>
      (select(purchases)
            ..where((p) => p.date.isBetweenValues(from, to))
            ..orderBy([(p) => OrderingTerm.desc(p.date)]))
          .watch();
  
  Future<double> getTotalPurchases(DateTime from, DateTime to) async {
    final result = await (selectOnly(purchases)
          ..addColumns([purchases.totalAmount.sum()])
          ..where(purchases.date.isBetweenValues(from, to)))
        .getSingle();
    
    return result.read(purchases.totalAmount.sum()) ?? 0.0;
  }
  
  Future<Purchase?> getPurchaseById(int id) =>
      (select(purchases)..where((p) => p.id.equals(id))).getSingleOrNull();
  
  Future<int> insertPurchase(PurchasesCompanion purchase) =>
      into(purchases).insert(purchase);
  
  Future<bool> updatePurchase(PurchasesCompanion purchase) =>
      update(purchases).replace(purchase);
  
  Future<int> deletePurchase(int id) =>
      (delete(purchases)..where((p) => p.id.equals(id))).go();
  
  // ==================== PURCHASE ITEMS QUERIES ====================
  Future<List<PurchaseItem>> getPurchaseItems(int purchaseId) =>
      (select(purchaseItems)..where((pi) => pi.purchaseId.equals(purchaseId))).get();

  /// ✅ تعديل سطر طلبية
  /// (المخزون يتحرك من شاشة الطلبية بفرق الكمية فقط)
  Future<bool> updatePurchaseItem(PurchaseItemsCompanion item) =>
      update(purchaseItems).replace(item);

  /// ✅ حذف سطر من طلبية
  Future<int> deletePurchaseItem(int id) =>
      (delete(purchaseItems)..where((pi) => pi.id.equals(id))).go();

  // ==================== PURCHASE ORDERS (الطلبيات) ====================

  /// ✅ قائمة الطلبيات مُصفّحة (الأحدث أولاً)
  Future<List<Purchase>> getPurchasesPaginated({int limit = 20, int offset = 0}) =>
      (select(purchases)
            // ✅ نعرض فقط الطلبيات التي بها أصناف
            ..where((p) => p.id.isInQuery(
                  selectOnly(purchaseItems)
                    ..addColumns([purchaseItems.purchaseId]),
                ))
            ..orderBy([
              (p) => OrderingTerm.desc(p.date),
              (p) => OrderingTerm.desc(p.id),
            ])
            ..limit(limit, offset: offset))
          .get();

  /// ✅ عدد الطلبيات (للترقيم)
  Future<int> getPurchasesCount() async {
    final query = selectOnly(purchases)..addColumns([purchases.id.count()]);
    query.where(purchases.id.isInQuery(
      selectOnly(purchaseItems)..addColumns([purchaseItems.purchaseId]),
    ));
    final result = await query.getSingle();
    return result.read(purchases.id.count()) ?? 0;
  }

  /// ✅ ملخص كل طلبية: عدد الأسطر وعدد القطع (استعلام واحد لقائمة الطلبيات)
  Future<Map<int, ({int lines, int qty})>> getPurchaseSummaries(
    List<int> purchaseIds,
  ) async {
    if (purchaseIds.isEmpty) return {};

    final query = selectOnly(purchaseItems)
      ..addColumns([
        purchaseItems.purchaseId,
        purchaseItems.id.count(),
        purchaseItems.qty.sum(),
      ])
      ..where(purchaseItems.purchaseId.isIn(purchaseIds))
      ..groupBy([purchaseItems.purchaseId]);

    final rows = await query.get();
    final result = <int, ({int lines, int qty})>{};
    for (final row in rows) {
      final id = row.read(purchaseItems.purchaseId);
      if (id == null) continue;
      result[id] = (
        lines: row.read(purchaseItems.id.count()) ?? 0,
        qty: row.read(purchaseItems.qty.sum()) ?? 0,
      );
    }
    return result;
  }

  /// ✅ الوحدات المبيعة من صنف بين تاريخين
  /// المرتجعات تُخصم تلقائياً لأن كميتها في سطور البيع سالبة
  Future<int> getSoldQtyForItem(
    int itemId,
    DateTime from, [
    DateTime? to,
  ]) async {
    final query = selectOnly(saleItems)..addColumns([saleItems.qty.sum()]);
    query.join([innerJoin(sales, sales.id.equalsExp(saleItems.saleId))]);
    query.where(saleItems.itemId.equals(itemId));
    query.where(sales.date.isBiggerOrEqualValue(from));
    if (to != null) {
      query.where(sales.date.isSmallerThanValue(to));
    }

    final row = await query.getSingle();
    return row.read(saleItems.qty.sum()) ?? 0;
  }

  /// ✅ تاريخ أول طلبية تالية تحتوي نفس الصنف
  /// بها نحدد نهاية فترة «ما تم بيعه من هذه الطلبية» حتى لا نعدّ نفس القطع مرتين
  Future<DateTime?> getNextPurchaseDateForItem(
    int itemId,
    DateTime after,
    int excludePurchaseId,
  ) async {
    final query = selectOnly(purchases)
      ..addColumns([purchases.date])
      ..join([
        innerJoin(
          purchaseItems,
          purchaseItems.purchaseId.equalsExp(purchases.id),
        )
      ])
      ..where(purchaseItems.itemId.equals(itemId))
      ..where(purchases.date.isBiggerThanValue(after))
      ..where(purchases.id.equals(excludePurchaseId).not())
      ..orderBy([OrderingTerm.asc(purchases.date)])
      ..limit(1);

    final row = await query.getSingleOrNull();
    return row?.read(purchases.date);
  }
  
  Future<int> insertPurchaseItem(PurchaseItemsCompanion item) =>
      into(purchaseItems).insert(item);
  
  Future<void> insertPurchaseItems(List<PurchaseItemsCompanion> items) async {
    await batch((batch) {
      batch.insertAll(purchaseItems, items);
    });
  }

  // ==================== DANGEROUS DELETE OPERATIONS ====================
  
  /// حذف جميع المنتجات فقط (باسورد 369963)
  Future<void> deleteAllItems() async {
    await delete(items).go();
  }
  
  /// حذف كل شيء في قاعدة البيانات ماعدا المستخدمين وبيانات التفعيل (باسورد 369963)
  ///
  /// ✅ الجداول اللي بتتحذف أولاً هي الأبناء (اللي فيها مفاتيح أجنبية)، وبعدين
  /// الآباء. وأي جدول جديد يتضاف للداتابيز بيتحذف تلقائياً حتى لو محدش
  /// افتكره، إلا لو اتسجل في [_preservedTables] عن قصد.
  Future<void> deleteEverything() async {
    await transaction(() async {
      final preserved = _preservedTables;
      final ordered = <TableInfo<Table, dynamic>>[
        // الأبناء الأول
        transferItems,
        purchaseItems,
        saleItems,
        returnItems,
        // ثم الآباء
        transfers,
        purchases,
        sales,
        returns,
        items,
        expenses,
        customers,
        suppliers,
        shifts,
        auditLogs,
        shops,
        availableColors,
        availableSizes,
      ];

      final handled = ordered.toSet();

      // ✅ أي جدول جديد مش في القائمة ومش محفوظ: يتحذف برضه
      final remaining = allTables
          .where((table) => !preserved.contains(table) && !handled.contains(table))
          .toList(growable: false);

      for (final table in [...ordered, ...remaining]) {
        if (preserved.contains(table)) continue;
        await delete(table).go();
      }
    });
  }

  /// ✅ الجداول اللي «حذف كل شيء» بيسيبها عن قصد:
  /// المستخدمين (عشان يقدر يدخل تاني) — التفعيل نفسه في SharedPreferences.
  Set<TableInfo<Table, dynamic>> get _preservedTables => {users};
  
  /// حساب قيمة المخزون الحالي (بسعر البيع: price × stockQty)
  Future<double> getCurrentInventoryValue() async {
    final allItems = await getAllItems();
    double totalValue = 0.0;
    for (var item in allItems) {
      totalValue += (item.price * item.stockQty);
    }
    return totalValue;
  }
  
  /// ✅ حساب قيمة المخزون بسعر الشراء (الجملة: purchasePrice × stockQty)
  Future<double> getCurrentInventoryPurchaseValue() async {
    final allItems = await getAllItems();
    double totalValue = 0.0;
    for (var item in allItems) {
      // إذا كان سعر الشراء موجود، استخدمه، وإلا استخدم سعر البيع
      final priceToUse = item.purchasePrice ?? item.price;
      totalValue += (priceToUse * item.stockQty);
    }
    return totalValue;
  }
  
  // ==================== ACTUAL PROFIT CALCULATIONS (المكسب الفعلي) ====================
  
  /// حساب المكسب الفعلي لفترة زمنية محددة
  /// المكسب الفعلي = مجموع [(سعر البيع - سعر الشراء) × الكمية]
  Future<double> getActualProfitByDateRange(DateTime from, DateTime to) async {
    // الحصول على جميع المبيعات في الفترة المحددة
    final salesInRange = await getSalesByDateRange(from, to);
    
    if (salesInRange.isEmpty) return 0.0;
    
    double totalProfit = 0.0;
    
    // لكل فاتورة بيع
    for (final sale in salesInRange) {
      // الحصول على منتجات الفاتورة
      final saleItemsList = await getSaleItems(sale.id);
      
      // لكل منتج في الفاتورة
      for (final saleItem in saleItemsList) {
        // الحصول على بيانات المنتج من المخزون
        final item = await getItemById(saleItem.itemId);
        
        if (item != null) {
          // سعر البيع الفعلي من الفاتورة
          final sellingPrice = saleItem.price;
          
          // سعر الشراء من المنتج (إذا لم يكن موجود نستخدم 0)
          final purchasePrice = item.purchasePrice ?? 0;
          
          // المكسب = (سعر البيع - سعر الشراء) × الكمية
          final profit = (sellingPrice - purchasePrice) * saleItem.qty;
          totalProfit += profit;
        }
      }
    }
    
    return totalProfit;
  }
  
  /// حساب المكسب الفعلي لليوم الحالي
  Future<double> getDailyActualProfit(DateTime date) async {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    return getActualProfitByDateRange(startOfDay, endOfDay);
  }
  
  /// حساب المكسب الفعلي للشهر
  Future<double> getMonthlyActualProfit(DateTime date) async {
    final startOfMonth = DateTime(date.year, date.month, 1);
    final endOfMonth = DateTime(date.year, date.month + 1, 1);
    return getActualProfitByDateRange(startOfMonth, endOfMonth);
  }
  
  /// حساب المكسب الفعلي الإجمالي (من بداية العمل)
  Future<double> getTotalActualProfit() async {
    // الحصول على جميع المبيعات
    final allSales = await getAllSales();
    
    if (allSales.isEmpty) return 0.0;
    
    double totalProfit = 0.0;
    
    // لكل فاتورة بيع
    for (final sale in allSales) {
      // الحصول على منتجات الفاتورة
      final saleItemsList = await getSaleItems(sale.id);
      
      // لكل منتج في الفاتورة
      for (final saleItem in saleItemsList) {
        // الحصول على بيانات المنتج من المخزون
        final item = await getItemById(saleItem.itemId);
        
        if (item != null) {
          // سعر البيع الفعلي من الفاتورة
          final sellingPrice = saleItem.price;
          
          // سعر الشراء من المنتج (إذا لم يكن موجود نستخدم 0)
          final purchasePrice = item.purchasePrice ?? 0;
          
          // المكسب = (سعر البيع - سعر الشراء) × الكمية
          final profit = (sellingPrice - purchasePrice) * saleItem.qty;
          totalProfit += profit;
        }
      }
    }
    
    return totalProfit;
  }

  // ==================== AVAILABLE COLORS QUERIES ====================
  Future<List<AvailableColor>> getAllColors() => 
      (select(availableColors)..orderBy([(c) => OrderingTerm.asc(c.colorName)])).get();
  
  Future<int> insertColor(String colorName) async {
    // Check if color already exists
    final existing = await (select(availableColors)..where((c) => c.colorName.equals(colorName))).getSingleOrNull();
    if (existing != null) {
      return existing.id; // Return existing ID
    }
    // Insert new color
    return into(availableColors).insert(AvailableColorsCompanion.insert(colorName: colorName));
  }
  
  Future<int> deleteColor(int id) =>
      (delete(availableColors)..where((c) => c.id.equals(id))).go();

  // ==================== AVAILABLE SIZES QUERIES ====================
  Future<List<AvailableSize>> getAllSizes() => 
      (select(availableSizes)..orderBy([(s) => OrderingTerm.asc(s.sizeName)])).get();
  
  Future<int> insertSize(String sizeName) async {
    // Check if size already exists
    final existing = await (select(availableSizes)..where((s) => s.sizeName.equals(sizeName))).getSingleOrNull();
    if (existing != null) {
      return existing.id; // Return existing ID
    }
    // Insert new size
    return into(availableSizes).insert(AvailableSizesCompanion.insert(sizeName: sizeName));
  }

  Future<int> deleteSize(int id) =>
      (delete(availableSizes)..where((s) => s.id.equals(id))).go();

  // ==================== SHOPS QUERIES (المحلات) ====================
  Future<List<Shop>> getAllShops({bool includeInactive = false}) {
    final query = select(shops)..orderBy([(s) => OrderingTerm.asc(s.name)]);
    if (!includeInactive) {
      query.where((s) => s.isActive.equals(true));
    }
    return query.get();
  }

  Future<Shop?> getShopById(int id) =>
      (select(shops)..where((s) => s.id.equals(id))).getSingleOrNull();

  Future<Shop?> getShopByName(String name) =>
      (select(shops)..where((s) => s.name.equals(name.trim()))).getSingleOrNull();

  Future<int> insertShop(ShopsCompanion shop) => into(shops).insert(shop);

  Future<bool> updateShop(ShopsCompanion shop) => update(shops).replace(shop);

  // ==================== TRANSFERS QUERIES (صادر ووارد) ====================
  Future<int> insertTransfer(TransfersCompanion transfer) =>
      into(transfers).insert(transfer);

  Future<void> insertTransferItems(List<TransferItemsCompanion> items) async {
    if (items.isEmpty) return;
    await batch((batch) {
      batch.insertAll(transferItems, items);
    });
  }

  Future<Transfer?> getTransferById(int id) =>
      (select(transfers)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<TransferItem>> getTransferItems(int transferId) =>
      (select(transferItems)..where((ti) => ti.transferId.equals(transferId))).get();

  Future<int> deleteTransferItemsByTransferId(int transferId) =>
      (delete(transferItems)..where((ti) => ti.transferId.equals(transferId))).go();

  Future<int> deleteTransfer(int id) =>
      (delete(transfers)..where((t) => t.id.equals(id))).go();

  /// ✅ حركات المحل (ممكن تُفلتر بالشهر)
  Future<List<Transfer>> getTransfers({
    int? shopId,
    DateTime? from,
    DateTime? to,
    int? limit,
  }) {
    final query = select(transfers)
      ..orderBy([
        (t) => OrderingTerm.desc(t.date),
        (t) => OrderingTerm.desc(t.id),
      ]);

    if (shopId != null) {
      query.where((t) => t.shopId.equals(shopId));
    }
    if (from != null) {
      query.where((t) => t.date.isBiggerOrEqualValue(from));
    }
    if (to != null) {
      query.where((t) => t.date.isSmallerThanValue(to));
    }
    if (limit != null) {
      query.limit(limit);
    }

    return query.get();
  }

  /// ✅ إجماليات الصادر والوارد (بسعر الشراء وبسعر البيع)
  Future<
      ({
        double outValue,
        double inValue,
        double outSelling,
        double inSelling,
        int qty,
      })> getTransfersTotals({
    int? shopId,
    DateTime? from,
    DateTime? to,
  }) async {
    final where = <String>[];
    final vars = <Variable<Object>>[];

    if (shopId != null) {
      where.add('shop_id = ?');
      vars.add(Variable<int>(shopId));
    }
    if (from != null) {
      where.add('date >= ?');
      vars.add(Variable<DateTime>(from));
    }
    if (to != null) {
      where.add('date < ?');
      vars.add(Variable<DateTime>(to));
    }

    final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';

    final row = await customSelect(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN kind = 'out' THEN total_purchase_value ELSE 0 END), 0) AS out_value,
        COALESCE(SUM(CASE WHEN kind = 'in' THEN total_purchase_value ELSE 0 END), 0) AS in_value,
        COALESCE(SUM(CASE WHEN kind = 'out' THEN total_selling_value ELSE 0 END), 0) AS out_selling,
        COALESCE(SUM(CASE WHEN kind = 'in' THEN total_selling_value ELSE 0 END), 0) AS in_selling,
        COALESCE(SUM(total_qty), 0) AS total_qty
      FROM transfers
      $whereSql
      ''',
      variables: vars,
      readsFrom: {transfers},
    ).getSingle();

    double asDouble(String key) {
      final value = row.data[key];
      if (value is num) return value.toDouble();
      return double.tryParse('${value ?? 0}') ?? 0;
    }

    int asInt(String key) {
      final value = row.data[key];
      if (value is int) return value;
      return int.tryParse('${value ?? 0}') ?? 0;
    }

    return (
      outValue: asDouble('out_value'),
      inValue: asDouble('in_value'),
      outSelling: asDouble('out_selling'),
      inSelling: asDouble('in_selling'),
      qty: asInt('total_qty'),
    );
  }

  /// ✅ عدد أسطر الحركات (لعدد الأصناف المتحركة)
  Future<int> getTransferLinesCount({
    int? shopId,
    DateTime? from,
    DateTime? to,
  }) async {
    final where = <String>[];
    final vars = <Variable<Object>>[];

    if (shopId != null) {
      where.add('t.shop_id = ?');
      vars.add(Variable<int>(shopId));
    }
    if (from != null) {
      where.add('t.date >= ?');
      vars.add(Variable<DateTime>(from));
    }
    if (to != null) {
      where.add('t.date < ?');
      vars.add(Variable<DateTime>(to));
    }

    final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';

    final row = await customSelect(
      '''
      SELECT COUNT(*) AS lines
      FROM transfer_items ti
      INNER JOIN transfers t ON t.id = ti.transfer_id
      $whereSql
      ''',
      variables: vars,
      readsFrom: {transfers, transferItems},
    ).getSingle();

    final value = row.data['lines'];
    if (value is int) return value;
    return int.tryParse('${value ?? 0}') ?? 0;
  }

  /// ✅ رصيد كل محل: موجب = المحل مديون لنا، سالب = نحن مديونون للمحل
  /// يحسب بسعر الشراء (الجملة)
  Future<Map<int, double>> getShopBalances() async {
    final rows = await customSelect(
      '''
      SELECT shop_id,
             COALESCE(SUM(CASE WHEN kind = 'out' THEN total_purchase_value
                               WHEN kind = 'in' THEN -total_purchase_value
                               ELSE 0 END), 0) AS balance
      FROM transfers
      GROUP BY shop_id
      ''',
      readsFrom: {transfers},
    ).get();

    final result = <int, double>{};
    for (final row in rows) {
      final shopId = row.data['shop_id'];
      final balance = row.data['balance'];
      final id = shopId is int ? shopId : int.tryParse('${shopId ?? ''}');
      if (id == null) continue;
      result[id] = balance is num ? balance.toDouble() : 0;
    }
    return result;
  }
}

/// ✅ سطر في صفحة الموردين: المورد وإجمالياته
class SupplierSummary {
  final int id;
  final String name;
  final String? phone;
  final int orders;
  final double total;
  final double paid;
  final DateTime? lastDate;

  const SupplierSummary({
    required this.id,
    required this.name,
    this.phone,
    required this.orders,
    required this.total,
    required this.paid,
    this.lastDate,
  });

  double get remaining => total - paid;
}
