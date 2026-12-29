# Store Management App

A desktop Flutter app for managing clothing stores, featuring **clean architecture** and **offline-first** functionality with Hive database.

## Features

### 🏪 Inventory Management
- Add, edit, and delete inventory items  
- Each item has a **Code128 barcode** (scanned or manually entered)  
- Store details: name, category, price, cost, stock quantity, size  
- View items in a grid with barcode visualizations  

### 💳 Point-of-Sale (POS)
- Scan or manually enter barcodes to add items to the cart  
- Auto-calculate totals for each transaction  
- Add optional customer name  
- On finalize, generate and **print a PDF invoice** with all line items and totals  

### 🎨 Modern UI
- Material 3 design with a calm teal color scheme  
- Desktop-optimized layouts  
- Clean navigation between Inventory and POS screens  

### 📦 Offline Storage
- All data stored locally using **Hive**  
- No internet connection required  
- Fast, persistent data access  

## Architecture

The project follows **clean architecture** principles:

```
lib/
├── core/
│   ├── app_theme.dart      # Material 3 theme config
│   └── hive_setup.dart     # Hive initialization
├── features/
│   ├── inventory/
│   │   ├── data/
│   │   │   ├── models/
│   │   │   │   └── item.dart
│   │   │   └── repositories/
│   │   │       └── item_repository.dart
│   │   └── presentation/
│   │       ├── cubit/
│   │       │   └── item_cubit.dart
│   │       ├── screens/
│   │       │   └── inventory_screen.dart
│   │       └── widgets/
│   │           └── item_card.dart
│   └── sales/
│       ├── data/
│       │   ├── models/
│       │   │   └── sale.dart
│       │   └── repositories/
│       │       └── sales_repository.dart
│       └── presentation/
│           ├── cubit/
│           │   └── pos_cubit.dart
│           ├── screens/
│           │   └── pos_screen.dart
│           └── widgets/
│               └── cart_line_tile.dart
└── main.dart
```

## Getting Started

### Prerequisites
- Flutter SDK 3.9.0 or later  
- Dart 3.9.0 or later  

### Installation

1. **Clone or navigate to the project**:
   ```bash
   cd w:\projects\managementapp
   ```

2. **Install dependencies**:
   ```bash
   flutter pub get
   ```

3. **Run the app**:
   ```bash
   flutter run -d windows
   ```

   Or for other platforms:
   ```bash
   flutter run -d macos    # macOS
   flutter run -d linux    # Linux
   ```

### Building for Production

**Windows**:
```bash
flutter build windows
```

**macOS**:
```bash
flutter build macos
```

**Linux**:
```bash
flutter build linux
```

The compiled executable will be in `build/windows/x64/runner/Release/`, `build/macos/Build/Products/Release/`, or `build/linux/x64/release/bundle/` respectively.

## Usage

1. **Inventory Screen**:  
   - Click **+ Add Item** to create new inventory.  
   - Enter name, barcode code, price, and quantity.  
   - Each item displays a **Code128 barcode** for scanning.  
   - Edit or delete items directly from the card.

2. **POS Screen**:  
   - Scan or type the **barcode code** in the input field and press Enter.  
   - Items are added to the cart with auto-calculated totals.  
   - Long-press on a line to remove it from the cart.  
   - Optionally add a customer name.  
   - Click **Finalize & Print Invoice** to save the sale and open the print dialog with a PDF receipt.

## Dependencies

Key packages used:
- `flutter_bloc` – State management with BLoC/Cubit  
- `hive` & `hive_flutter` – Offline NoSQL database  
- `barcode_widget` – Generate and display Code128 barcodes  
- `pdf` & `printing` – Create and print invoices  
- `intl` – Date and currency formatting  
- `equatable` – Value equality for BLoC states  

## Testing

Run the included widget test:
```bash
flutter test
```

## License

This project is private and intended for internal use only.

---

**Built with ❤️ using Flutter and clean architecture principles.**
