import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const PixelServiceApp());

String _today() {
  final d = DateTime.now();
  return '\${d.day}/\${d.month}/\${d.year}';
}

double _number(dynamic value) => value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
int _integer(dynamic value) => value is num ? value.toInt() : int.tryParse('$value') ?? 0;

class ServiceRecord {
  ServiceRecord({
    required this.id, required this.customer, required this.phone,
    required this.product, required this.problem, required this.date,
    required this.amount, required this.paid, required this.status,
    this.beforePhoto = '', this.afterPhoto = '',
  });
  final String id;
  String customer, phone, product, problem, date, status;
  double amount, paid;
  String beforePhoto, afterPhoto;
  double get due => (amount - paid).clamp(0, double.infinity).toDouble();

  Map<String, dynamic> toJson() => {
    'id': id, 'customer': customer, 'phone': phone, 'product': product,
    'problem': problem, 'date': date, 'amount': amount, 'paid': paid,
    'status': status, 'beforePhoto': beforePhoto, 'afterPhoto': afterPhoto,
  };

  factory ServiceRecord.fromJson(Map<String, dynamic> j) => ServiceRecord(
    id: '\${j['id']}', customer: '\${j['customer']}', phone: '\${j['phone']}',
    product: '\${j['product']}', problem: '\${j['problem']}', date: '\${j['date']}',
    amount: _number(j['amount']), paid: _number(j['paid']),
    status: '\${j['status'] ?? 'New'}', beforePhoto: '\${j['beforePhoto'] ?? ''}',
    afterPhoto: '\${j['afterPhoto'] ?? ''}',
  );
}

class ProductRecord {
  ProductRecord({
    required this.id, required this.name, required this.category,
    required this.purchasePrice, required this.sellingPrice,
    required this.stockQty, required this.minStock, required this.gstRate,
  });
  final String id;
  String name, category;
  double purchasePrice, sellingPrice, gstRate;
  int stockQty, minStock;

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'category': category,
    'purchasePrice': purchasePrice, 'sellingPrice': sellingPrice,
    'stockQty': stockQty, 'minStock': minStock, 'gstRate': gstRate,
  };

  factory ProductRecord.fromJson(Map<String, dynamic> j) => ProductRecord(
    id: '\${j['id']}', name: '\${j['name']}', category: '\${j['category']}',
    purchasePrice: _number(j['purchasePrice']), sellingPrice: _number(j['sellingPrice']),
    stockQty: _integer(j['stockQty']), minStock: _integer(j['minStock']),
    gstRate: _number(j['gstRate']),
  );
}

class EstimateItem {
  EstimateItem({
    required this.productId, required this.productName, required this.category,
    required this.quantity, required this.purchasePrice, required this.sellingPrice,
    required this.gstRate,
  });
  final String productId, productName, category;
  final int quantity;
  final double purchasePrice, sellingPrice, gstRate;
  double get subtotal => sellingPrice * quantity;
  double get tax => subtotal * gstRate / 100;
  double get total => subtotal + tax;
  double get grossProfit => (sellingPrice - purchasePrice) * quantity;

  Map<String, dynamic> toJson() => {
    'productId': productId, 'productName': productName, 'category': category,
    'quantity': quantity, 'purchasePrice': purchasePrice,
    'sellingPrice': sellingPrice, 'gstRate': gstRate,
  };

  factory EstimateItem.fromJson(Map<String, dynamic> j) => EstimateItem(
    productId: '\${j['productId']}', productName: '\${j['productName']}',
    category: '\${j['category']}', quantity: _integer(j['quantity']),
    purchasePrice: _number(j['purchasePrice']), sellingPrice: _number(j['sellingPrice']),
    gstRate: _number(j['gstRate']),
  );
}

class EstimateRecord {
  EstimateRecord({
    required this.id, required this.customer, required this.phone,
    required this.date, required this.items, required this.discount,
    required this.status, this.notes = '',
  });
  final String id;
  String customer, phone, date, status, notes;
  List<EstimateItem> items;
  double discount;
  double get subtotal => items.fold(0, (sum, item) => sum + item.subtotal);
  double get tax => items.fold(0, (sum, item) => sum + item.tax);
  double get total => (subtotal + tax - discount).clamp(0, double.infinity).toDouble();
  double get purchaseTotal => items.fold(0, (sum, item) => sum + item.purchasePrice * item.quantity);
  double get estimatedProfit => subtotal - purchaseTotal - discount;

  Map<String, dynamic> toJson() => {
    'id': id, 'customer': customer, 'phone': phone, 'date': date,
    'items': items.map((e) => e.toJson()).toList(),
    'discount': discount, 'status': status, 'notes': notes,
  };

  factory EstimateRecord.fromJson(Map<String, dynamic> j) => EstimateRecord(
    id: '\${j['id']}', customer: '\${j['customer']}', phone: '\${j['phone']}',
    date: '\${j['date']}', items: ((j['items'] ?? []) as List)
      .map((e) => EstimateItem.fromJson(Map<String, dynamic>.from(e))).toList(),
    discount: _number(j['discount']), status: '\${j['status'] ?? 'Draft'}',
    notes: '\${j['notes'] ?? ''}',
  );
}

class PixelServiceApp extends StatefulWidget {
  const PixelServiceApp({super.key});
  @override State<PixelServiceApp> createState() => _PixelServiceAppState();
}

class _PixelServiceAppState extends State<PixelServiceApp> {
  bool gu = true;
  bool loaded = false;
  final List<ServiceRecord> records = [];
  final List<ProductRecord> products = [];
  final List<EstimateRecord> estimates = [];

  @override void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = prefs.getString('pixel_records');
      if (raw != null) {
        records.addAll((jsonDecode(raw) as List)
          .map((e) => ServiceRecord.fromJson(Map<String, dynamic>.from(e))));
      }
      final productRaw = prefs.getString('pixel_products');
      if (productRaw != null) {
        products.addAll((jsonDecode(productRaw) as List)
          .map((e) => ProductRecord.fromJson(Map<String, dynamic>.from(e))));
      }
      final estimateRaw = prefs.getString('pixel_estimates');
      if (estimateRaw != null) {
        estimates.addAll((jsonDecode(estimateRaw) as List)
          .map((e) => EstimateRecord.fromJson(Map<String, dynamic>.from(e))));
      }
    } catch (_) {
      // Keep the app opening if an older or damaged local value cannot be decoded.
    }
    if (mounted) setState(() => loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pixel_records', jsonEncode(records.map((e) => e.toJson()).toList()));
    await prefs.setString('pixel_products', jsonEncode(products.map((e) => e.toJson()).toList()));
    await prefs.setString('pixel_estimates', jsonEncode(estimates.map((e) => e.toJson()).toList()));
  }

  String t(String gujarati, String english) => gu ? gujarati : english;

  @override Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Pixel Service',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff174ea6)),
      useMaterial3: true,
    ),
    home: loaded ? HomePage(
      records: records, products: products, estimates: estimates,
      save: _save, tr: t,
      toggleLanguage: () => setState(() => gu = !gu),
    ) : const Scaffold(body: Center(child: CircularProgressIndicator())),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key, required this.records, required this.products,
    required this.estimates, required this.save, required this.tr,
    required this.toggleLanguage,
  });
  final List<ServiceRecord> records;
  final List<ProductRecord> products;
  final List<EstimateRecord> estimates;
  final Future<void> Function() save;
  final String Function(String, String) tr;
  final VoidCallback toggleLanguage;
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  String serviceQuery = '';
  String serviceProductFilter = 'All';
  String serviceStatusFilter = 'All';
  String productQuery = '';
  String estimateQuery = '';

  String tr(String a, String b) => widget.tr(a, b);
  List<String> get serviceProducts => ['All', ...widget.records.map((r) => r.product).toSet()];
  List<ServiceRecord> get filteredServices => widget.records.reversed.where((r) {
    final q = serviceQuery.trim().toLowerCase();
    final matchesText = q.isEmpty || r.customer.toLowerCase().contains(q) || r.phone.toLowerCase().contains(q);
    final matchesProduct = serviceProductFilter == 'All' || r.product == serviceProductFilter;
    final matchesStatus = serviceStatusFilter == 'All' || r.status == serviceStatusFilter;
    return matchesText && matchesProduct && matchesStatus;
  }).toList();
  List<ProductRecord> get filteredProducts => widget.products.where((p) {
    final q = productQuery.trim().toLowerCase();
    return q.isEmpty || p.name.toLowerCase().contains(q) || p.category.toLowerCase().contains(q);
  }).toList();
  List<EstimateRecord> get filteredEstimates => widget.estimates.reversed.where((e) {
    final q = estimateQuery.trim().toLowerCase();
    return q.isEmpty || e.customer.toLowerCase().contains(q) || e.phone.toLowerCase().contains(q) || e.id.toLowerCase().contains(q);
  }).toList();

  @override Widget build(BuildContext context) {
    final pending = widget.records.where((r) => r.status != 'Completed').length;
    final due = widget.records.fold<double>(0, (sum, r) => sum + r.due);
    final completed = widget.records.where((r) => r.status == 'Completed').length;
    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('PIXEL SERVICE', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
          Text('PIXEL INFOTECH • SERVICE MANAGEMENT', style: TextStyle(fontSize: 10)),
        ]),
        actions: [
          TextButton(onPressed: widget.toggleLanguage, child: Text(tr('ગુજરાતી', 'ENGLISH'))),
        ],
      ),
      body: IndexedStack(index: tab, children: [
        _dashboard(pending, completed, due),
        _serviceList(),
        _productList(),
        _estimateList(),
        _moreMenu(),
      ]),
      floatingActionButton: tab >= 1 && tab <= 3 ? FloatingActionButton.extended(
        onPressed: tab == 1 ? _newService : tab == 2 ? _newProduct : _newEstimate,
        icon: const Icon(Icons.add),
        label: Text(tab == 1 ? tr('નવી સર્વિસ', 'New Service') : tab == 2 ? tr('નવો પ્રોડક્ટ', 'New Product') : tr('નવું Estimate', 'New Estimate')),
      ) : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.dashboard_outlined), label: tr('ડેશબોર્ડ', 'Home')),
          NavigationDestination(icon: const Icon(Icons.assignment_outlined), label: tr('સર્વિસ', 'Services')),
          NavigationDestination(icon: const Icon(Icons.inventory_2_outlined), label: tr('પ્રોડક્ટ', 'Products')),
          NavigationDestination(icon: const Icon(Icons.request_quote_outlined), label: tr('Estimate', 'Estimate')),
          NavigationDestination(icon: const Icon(Icons.more_horiz), label: tr('વધુ', 'More')),
        ],
      ),
    );
  }

  Widget _dashboard(int pending, int completed, double due) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(tr('નમસ્તે!', 'Welcome!'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
      Text(tr('તમારી સર્વિસ અને વેચાણનું સંચાલન અહીંથી કરો', 'Manage service and sales from here')),
      const SizedBox(height: 18),
      GridView.count(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2, childAspectRatio: 1.55,
        crossAxisSpacing: 12, mainAxisSpacing: 12,
        children: [
          _stat(tr('કુલ સર્વિસ', 'Total Services'), '\${widget.records.length}', Icons.assignment, Colors.blue),
          _stat(tr('પેન્ડિંગ', 'Pending'), '$pending', Icons.pending_actions, Colors.orange),
          _stat(tr('પૂર્ણ થયેલી', 'Completed'), '$completed', Icons.task_alt, Colors.green),
          _stat(tr('બાકી રકમ', 'Service Due'), '₹\${due.toStringAsFixed(0)}', Icons.account_balance_wallet, Colors.red),
          _stat(tr('પ્રોડક્ટ', 'Products'), '\${widget.products.length}', Icons.inventory_2, Colors.indigo),
          _stat(tr('Estimate', 'Estimates'), '\${widget.estimates.length}', Icons.request_quote, Colors.teal),
        ],
      ),
      const SizedBox(height: 20),
      Text(tr('તાજેતરની સર્વિસ', 'Recent Services'), style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      if (widget.records.isEmpty) _empty(tr('હજુ કોઈ સર્વિસ નોંધાઈ નથી', 'No service records yet')),
      ...widget.records.reversed.take(5).map(_recordTile),
      const SizedBox(height: 12),
      Text(tr('ઓછો સ્ટોક', 'Low Stock'), style: Theme.of(context).textTheme.titleLarge),
      ...widget.products.where((p) => p.stockQty <= p.minStock).take(5).map((p) => ListTile(
        dense: true, leading: const Icon(Icons.warning_amber, color: Colors.orange),
        title: Text(p.name), trailing: Text('$\{p.stockQty} $\{tr('બાકી', 'left')}'),
      )),
      if (widget.products.every((p) => p.stockQty > p.minStock)) _empty(tr('Low stock પ્રોડક્ટ નથી', 'No low-stock products')),
    ],
  );

  Widget _stat(String title, String value, IconData icon, Color color) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Icon(icon, color: color),
        Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(title, style: const TextStyle(fontSize: 12)),
      ]),
    ),
  );

  Widget _serviceList() => Column(children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('બધી સર્વિસ', 'All Service Records'), style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: tr('નામ અથવા મોબાઇલ નંબર શોધો', 'Search name or mobile number'),
            border: const OutlineInputBorder(),
          ),
          onChanged: (v) => setState(() => serviceQuery = v),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: DropdownButtonFormField<String>(
            value: serviceProductFilter, isExpanded: true,
            decoration: InputDecoration(labelText: tr('પ્રોડક્ટ', 'Product'), border: const OutlineInputBorder(), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
            items: serviceProducts.map((v) => DropdownMenuItem(value: v, child: Text(v == 'All' ? tr('બધા', 'All') : v, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (v) => setState(() => serviceProductFilter = v ?? 'All'),
          )),
          const SizedBox(width: 8),
          Expanded(child: DropdownButtonFormField<String>(
            value: serviceStatusFilter, isExpanded: true,
            decoration: InputDecoration(labelText: tr('સ્થિતિ', 'Status'), border: const OutlineInputBorder(), contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
            items: ['All', 'New', 'Working', 'Completed'].map((v) => DropdownMenuItem(value: v, child: Text(v == 'All' ? tr('બધી', 'All') : v))).toList(),
            onChanged: (v) => setState(() => serviceStatusFilter = v ?? 'All'),
          )),
        ]),
      ]),
    ),
    Expanded(child: filteredServices.isEmpty
      ? _empty(tr('આ ફિલ્ટરમાં સર્વિસ મળી નથી', 'No services match these filters'))
      : ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
        itemCount: filteredServices.length,
        itemBuilder: (context, index) => _recordTile(filteredServices[index]),
      )),
  ]);

  Widget _recordTile(ServiceRecord r) => Card(child: ListTile(
    leading: CircleAvatar(child: Icon(r.status == 'Completed' ? Icons.check : Icons.build)),
    title: Text(r.customer, style: const TextStyle(fontWeight: FontWeight.bold)),
    subtitle: Text('\${r.phone}\n\${r.product} • \${r.problem}\n\${r.date} • \${r.status}'),
    isThreeLine: true,
    trailing: Text('₹\${r.due.toStringAsFixed(0)}\n\${tr('બાકી', 'Due')}', textAlign: TextAlign.end),
    onTap: () => _detail(r),
  ));

  Widget _productList() => Column(children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('પ્રોડક્ટ મેનેજમેન્ટ', 'Product Management'), style: Theme.of(context).textTheme.headlineSmall),
        TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('પ્રોડક્ટ શોધો', 'Search products'), border: const OutlineInputBorder()),
          onChanged: (v) => setState(() => productQuery = v),
        ),
      ]),
    ),
    Expanded(child: filteredProducts.isEmpty
      ? _empty(tr('હજુ પ્રોડક્ટ ઉમેર્યો નથી. + દબાવો.', 'No products yet. Tap + to add one.'))
      : ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
        itemCount: filteredProducts.length,
        itemBuilder: (context, index) => _productTile(filteredProducts[index]),
      )),
  ]);

  Widget _productTile(ProductRecord p) => Card(
    child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.inventory_2_outlined)),
      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text('\${p.category}  •  \${tr('વેચાણ', 'Sale')}: ₹\${p.sellingPrice.toStringAsFixed(2)}\n\${tr('ખરીદ', 'Purchase')}: ₹\${p.purchasePrice.toStringAsFixed(2)}  •  GST \${p.gstRate}%'),
      isThreeLine: true,
      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('$\{p.stockQty}', style: TextStyle(fontWeight: FontWeight.bold, color: p.stockQty <= p.minStock ? Colors.red : null)),
        Text(tr('સ્ટોક', 'Stock'), style: const TextStyle(fontSize: 11)),
      ]),
      onTap: () => _productDetails(p),
    ),
  );

  Widget _estimateList() => Column(children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Estimate / Quotation', 'Estimate / Quotation'), style: Theme.of(context).textTheme.headlineSmall),
        TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('ગ્રાહક અથવા Estimate નંબર શોધો', 'Search customer or estimate number'), border: const OutlineInputBorder()),
          onChanged: (v) => setState(() => estimateQuery = v),
        ),
      ]),
    ),
    Expanded(child: filteredEstimates.isEmpty
      ? _empty(tr('હજુ Estimate બનાવ્યું નથી. + દબાવો.', 'No estimates yet. Tap + to create one.'))
      : ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
        itemCount: filteredEstimates.length,
        itemBuilder: (context, index) => _estimateTile(filteredEstimates[index]),
      )),
  ]);

  Widget _estimateTile(EstimateRecord e) => Card(child: ListTile(
    leading: const CircleAvatar(child: Icon(Icons.request_quote_outlined)),
    title: Text(e.customer, style: const TextStyle(fontWeight: FontWeight.bold)),
    subtitle: Text('\${e.id} • \${e.date}\n\${e.items.length} \${tr('આઇટમ', 'items')} • \${e.status}'),
    isThreeLine: true,
    trailing: Text('₹\${e.total.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold)),
    onTap: () => _estimateDetails(e),
  ));

  Widget _moreMenu() => ListView(padding: const EdgeInsets.all(16), children: [
    Text(tr('વધુ મેનેજમેન્ટ', 'More Management'), style: Theme.of(context).textTheme.headlineSmall),
    Card(child: ListTile(leading: const Icon(Icons.payments_outlined), title: Text(tr('પેમેન્ટ અને બાકી', 'Payments & Dues')), trailing: const Icon(Icons.chevron_right), onTap: () => _showFullPage(tr('પેમેન્ટ અને બાકી', 'Payments & Dues'), _paymentsPage()))),
    Card(child: ListTile(leading: const Icon(Icons.bar_chart), title: Text(tr('સર્વિસ રિપોર્ટ', 'Service Reports')), trailing: const Icon(Icons.chevron_right), onTap: () => _showFullPage(tr('સર્વિસ રિપોર્ટ', 'Service Reports'), _reportsPage()))),
    Card(child: ListTile(leading: const Icon(Icons.low_priority), title: Text(tr('ઓછા સ્ટોકની યાદી', 'Low Stock List')), trailing: const Icon(Icons.chevron_right), onTap: () => _showFullPage(tr('ઓછો સ્ટોક', 'Low Stock'), _lowStockPage()))),
  ]);

  void _showFullPage(String title, Widget body) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body)));
  }

  Widget _paymentsPage() {
    final due = widget.records.fold<double>(0, (s, r) => s + r.due);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(child: ListTile(
        title: Text(tr('કુલ બાકી સર્વિસ રકમ', 'Total Service Due')),
        trailing: Text('₹\${due.toStringAsFixed(2)}', style: const TextStyle(fontSize: 20, color: Colors.red, fontWeight: FontWeight.bold)),
      )),
      ...widget.records.where((r) => r.due > 0).map((r) => ListTile(
        title: Text(r.customer), subtitle: Text('\${r.phone} • \${r.product}'),
        trailing: Text('₹\${r.due.toStringAsFixed(0)}'),
      )),
      if (widget.records.every((r) => r.due == 0)) _empty(tr('કોઈ બાકી પેમેન્ટ નથી', 'No pending payments')),
    ]);
  }

  Widget _reportsPage() {
    final total = widget.records.fold<double>(0, (s, r) => s + r.amount);
    final received = widget.records.fold<double>(0, (s, r) => s + r.paid);
    final estimateValue = widget.estimates.where((e) => e.status != 'Cancelled').fold<double>(0, (s, e) => s + e.total);
    return ListView(padding: const EdgeInsets.all(16), children: [
      _reportCard(tr('કુલ સર્વિસ', 'Total Services'), '\${widget.records.length}'),
      _reportCard(tr('કુલ સર્વિસ બિલિંગ', 'Service Billing'), '₹\${total.toStringAsFixed(2)}'),
      _reportCard(tr('મળેલી સર્વિસ રકમ', 'Service Amount Received'), '₹\${received.toStringAsFixed(2)}'),
      _reportCard(tr('સર્વિસ બાકી રકમ', 'Service Outstanding'), '₹\${(total - received).toStringAsFixed(2)}'),
      _reportCard(tr('કુલ પ્રોડક્ટ', 'Products'), '\${widget.products.length}'),
      _reportCard(tr('Estimate Value', 'Estimate Value'), '₹\${estimateValue.toStringAsFixed(2)}'),
      _reportCard(tr('અંદાજિત Estimate નફો', 'Estimated Estimate Profit'), '₹\${widget.estimates.where((e) => e.status != 'Cancelled').fold<double>(0, (s, e) => s + e.estimatedProfit).toStringAsFixed(2)}'),
    ]);
  }

  Widget _lowStockPage() => ListView(
    padding: const EdgeInsets.all(16),
    children: widget.products.where((p) => p.stockQty <= p.minStock).map((p) => ListTile(
      leading: const Icon(Icons.warning_amber, color: Colors.orange),
      title: Text(p.name), subtitle: Text(p.category), trailing: Text('$\{p.stockQty}'),
    )).toList(),
  );

  Widget _reportCard(String title, String value) => Card(child: ListTile(
    title: Text(title), trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
  ));
  Widget _empty(String s) => Padding(
    padding: const EdgeInsets.all(28),
    child: Center(child: Text(s, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey))),
  );

  Future<void> _newService() async {
    final result = await Navigator.push<ServiceRecord>(context, MaterialPageRoute(builder: (_) => ServiceForm(tr: tr)));
    if (result != null) {
      setState(() => widget.records.add(result));
      await widget.save();
    }
  }

  Future<void> _editService(ServiceRecord record) async {
    final result = await Navigator.push<ServiceRecord>(context, MaterialPageRoute(builder: (_) => ServiceForm(tr: tr, initial: record)));
    if (result != null) {
      final index = widget.records.indexWhere((r) => r.id == record.id);
      if (index >= 0) setState(() => widget.records[index] = result);
      await widget.save();
    }
  }

  Future<void> _deleteService(ServiceRecord record) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('સર્વિસ ડિલીટ કરો?', 'Delete service?')),
      content: Text(tr('આ સર્વિસ કાયમ માટે દૂર થશે.', 'This service record will be permanently removed.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('રદ કરો', 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ડિલીટ', 'Delete'))),
      ],
    ));
    if (yes == true) {
      setState(() => widget.records.removeWhere((r) => r.id == record.id));
      await widget.save();
    }
  }

  void _detail(ServiceRecord r) => showModalBottomSheet(
    context: context, isScrollControlled: true,
    builder: (ctx) => SafeArea(child: Padding(
      padding: const EdgeInsets.all(20),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        Text(r.customer, style: Theme.of(context).textTheme.headlineSmall),
        Text('\${r.phone}\n\${r.product}\n\${r.problem}\n\${r.date}\n\${tr('સ્થિતિ', 'Status')}: \${r.status}\n\${tr('બિલ', 'Bill')}: ₹\${r.amount}\n\${tr('મળ્યા', 'Paid')}: ₹\${r.paid}\n\${tr('બાકી', 'Due')}: ₹\${r.due}'),
        if (r.beforePhoto.isNotEmpty) Text('\${tr('પહેલાનો ફોટો', 'Before photo')}: \${r.beforePhoto}'),
        if (r.afterPhoto.isNotEmpty) Text('\${tr('પછીનો ફોટો', 'After photo')}: \${r.afterPhoto}'),
        FilledButton.icon(onPressed: () => _whatsappService(r), icon: const Icon(Icons.chat), label: Text(tr('WhatsApp મેસેજ', 'WhatsApp message'))),
        OutlinedButton.icon(onPressed: () { Navigator.pop(ctx); _editService(r); }, icon: const Icon(Icons.edit), label: Text(tr('Edit', 'Edit'))),
        OutlinedButton.icon(onPressed: () { Navigator.pop(ctx); _deleteService(r); }, icon: const Icon(Icons.delete_outline), label: Text(tr('Delete', 'Delete'))),
        DropdownButtonFormField<String>(
          value: r.status,
          decoration: InputDecoration(labelText: tr('સ્થિતિ બદલો', 'Change status')),
          items: ['New', 'Working', 'Completed'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
          onChanged: (v) async {
            if (v != null) {
              setState(() => r.status = v);
              await widget.save();
              if (ctx.mounted) Navigator.pop(ctx);
            }
          },
        ),
      ]),
    )),
  );

  Future<void> _whatsappService(ServiceRecord r) async {
    final msg = Uri.encodeComponent('નમસ્તે \${r.customer}, Pixel Infotech તરફથી તમારી \${r.product} સર્વિસનો સ્ટેટસ: \${r.status}. બાકી રકમ: ₹\${r.due}.');
    final phone = r.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse('https://wa.me/$phone?text=$msg');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _newProduct() async {
    final result = await Navigator.push<ProductRecord>(context, MaterialPageRoute(builder: (_) => ProductForm(tr: tr)));
    if (result != null) {
      setState(() => widget.products.add(result));
      await widget.save();
    }
  }

  Future<void> _editProduct(ProductRecord p) async {
    final result = await Navigator.push<ProductRecord>(context, MaterialPageRoute(builder: (_) => ProductForm(tr: tr, initial: p)));
    if (result != null) {
      final index = widget.products.indexWhere((e) => e.id == p.id);
      if (index >= 0) setState(() => widget.products[index] = result);
      await widget.save();
    }
  }

  Future<void> _productDetails(ProductRecord p) async {
    await showModalBottomSheet(
      context: context, isScrollControlled: true,
      builder: (ctx) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          Text(p.name, style: Theme.of(context).textTheme.headlineSmall),
          Text('\${p.category}\n\${tr('ખરીદ ભાવ', 'Purchase price')}: ₹\${p.purchasePrice}\n\${tr('વેચાણ ભાવ', 'Selling price')}: ₹\${p.sellingPrice}\n\${tr('નફો પ્રતિ નંગ', 'Margin per unit')}: ₹\${(p.sellingPrice - p.purchasePrice).toStringAsFixed(2)}\nGST: \${p.gstRate}%\n\${tr('હાલનો સ્ટોક', 'Current stock')}: \${p.stockQty}\n\${tr('Minimum stock', 'Minimum stock')}: \${p.minStock}'),
          FilledButton.icon(onPressed: () { Navigator.pop(ctx); _editProduct(p); }, icon: const Icon(Icons.edit), label: Text(tr('Edit Product', 'Edit Product'))),
          OutlinedButton.icon(onPressed: () { Navigator.pop(ctx); _stockMovement(p, true); }, icon: const Icon(Icons.add_box), label: Text(tr('Stock In / ખરીદ ઉમેરો', 'Stock In / Purchase'))),
          OutlinedButton.icon(onPressed: () { Navigator.pop(ctx); _stockMovement(p, false); }, icon: const Icon(Icons.remove_circle_outline), label: Text(tr('Stock Out', 'Stock Out'))),
          TextButton.icon(onPressed: () { Navigator.pop(ctx); _deleteProduct(p); }, icon: const Icon(Icons.delete_outline), label: Text(tr('Delete Product', 'Delete Product'))),
        ]),
      )),
    );
  }

  Future<void> _deleteProduct(ProductRecord p) async {
    final linked = widget.estimates.any((e) => e.items.any((i) => i.productId == p.id && e.status != 'Cancelled'));
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('પ્રોડક્ટ ડિલીટ કરો?', 'Delete product?')),
      content: Text(linked
        ? tr('આ પ્રોડક્ટ Estimate માં વપરાયો છે. ડિલીટ કરવાથી જૂના Estimate માં તેની નોંધ રહેશે, પરંતુ નવી પસંદગી માટે ઉપલબ્ધ નહીં રહે. ચાલુ રાખવું?', 'This product appears in saved estimates. Old estimate snapshots remain, but it will no longer be selectable. Continue?')
        : tr('આ પ્રોડક્ટ ડિલીટ થશે.', 'This product will be deleted.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('રદ કરો', 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ડિલીટ', 'Delete'))),
      ],
    ));
    if (yes == true) {
      setState(() => widget.products.removeWhere((e) => e.id == p.id));
      await widget.save();
    }
  }

  Future<void> _stockMovement(ProductRecord p, bool stockIn) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final qty = await showDialog<int>(context: context, builder: (ctx) => AlertDialog(
      title: Text(stockIn ? tr('Stock In', 'Stock In') : tr('Stock Out', 'Stock Out')),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller, keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: tr('જથ્થો', 'Quantity')),
          validator: (v) {
            final n = int.tryParse(v ?? '');
            if (n == null || n <= 0) return tr('સાચો જથ્થો લખો', 'Enter a valid quantity');
            if (!stockIn && n > p.stockQty) return tr('સ્ટોક કરતાં વધારે છે', 'Quantity exceeds current stock');
            return null;
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('રદ કરો', 'Cancel'))),
        FilledButton(onPressed: () {
          if (formKey.currentState!.validate()) Navigator.pop(ctx, int.parse(controller.text));
        }, child: Text(tr('સેવ', 'Save'))),
      ],
    ));
    controller.dispose();
    if (qty != null) {
      setState(() => p.stockQty += stockIn ? qty : -qty);
      await widget.save();
    }
  }

  Future<void> _newEstimate() async {
    if (widget.products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('પહેલા Product ઉમેરો.', 'Add a product first.'))));
      setState(() => tab = 2);
      return;
    }
    final result = await Navigator.push<EstimateRecord>(context, MaterialPageRoute(
      builder: (_) => EstimateForm(tr: tr, products: widget.products),
    ));
    if (result != null) {
      setState(() => widget.estimates.add(result));
      await widget.save();
    }
  }

  Future<void> _confirmEstimate(EstimateRecord e) async {
    if (e.status != 'Draft') return;
    final missing = <String>[];
    for (final item in e.items) {
      final matches = widget.products.where((p) => p.id == item.productId);
      if (matches.isEmpty || matches.first.stockQty < item.quantity) missing.add(item.productName);
    }
    if (missing.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('સ્ટોક પૂરતો નથી: ', 'Insufficient stock: ') + missing.join(', '))));
      return;
    }
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('Estimate Confirm કરો?', 'Confirm estimate?')),
      content: Text(tr('Confirm થતાં દરેક આઇટમનો જથ્થો Stock માંથી ઘટશે.', 'Confirming this estimate will deduct item quantities from stock.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('પાછા', 'Back'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Confirm', 'Confirm'))),
      ],
    ));
    if (yes == true) {
      for (final item in e.items) {
        final matches = widget.products.where((p) => p.id == item.productId);
        if (matches.isNotEmpty) matches.first.stockQty -= item.quantity;
      }
      setState(() => e.status = 'Confirmed');
      await widget.save();
    }
  }

  Future<void> _cancelEstimate(EstimateRecord e) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(tr('Estimate Cancel કરો?', 'Cancel estimate?')),
      content: Text(e.status == 'Confirmed'
        ? tr('Confirm થયેલું Estimate Cancel કરતાં આઇટમનો જથ્થો પાછો Stock માં ઉમેરાશે.', 'Cancelling a confirmed estimate will return its quantities to stock.')
        : tr('આ Estimate Cancel થશે.', 'This estimate will be cancelled.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('ના', 'No'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('હા, Cancel', 'Yes, Cancel'))),
      ],
    ));
    if (yes == true && e.status != 'Cancelled') {
      if (e.status == 'Confirmed') {
        for (final item in e.items) {
          final matches = widget.products.where((p) => p.id == item.productId);
          if (matches.isNotEmpty) matches.first.stockQty += item.quantity;
        }
      }
      setState(() => e.status = 'Cancelled');
      await widget.save();
    }
  }

  void _estimateDetails(EstimateRecord e) => showModalBottomSheet(
    context: context, isScrollControlled: true,
    builder: (ctx) => SafeArea(child: Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Estimate \${e.id}', style: Theme.of(context).textTheme.titleLarge),
          Text('\${e.customer} • \${e.phone}\n\${e.date} • \${e.status}'),
          const Divider(),
          ...e.items.map((item) => ListTile(
            dense: true, contentPadding: EdgeInsets.zero,
            title: Text(item.productName),
            subtitle: Text('\${item.quantity} × ₹\${item.sellingPrice.toStringAsFixed(2)}  •  GST \${item.gstRate}%'),
            trailing: Text('₹\${item.total.toStringAsFixed(2)}'),
          )),
          const Divider(),
          _summaryRow(tr('Subtotal', 'Subtotal'), e.subtotal),
          _summaryRow(tr('GST', 'GST'), e.tax),
          _summaryRow(tr('Discount', 'Discount'), -e.discount),
          _summaryRow(tr('કુલ', 'Total'), e.total, bold: true),
          if (e.status == 'Draft')
            FilledButton.icon(onPressed: () { Navigator.pop(ctx); _confirmEstimate(e); }, icon: const Icon(Icons.check_circle), label: Text(tr('Confirm અને Stock ઘટાડો', 'Confirm & Deduct Stock'))),
          if (e.status != 'Cancelled')
            OutlinedButton.icon(onPressed: () { Navigator.pop(ctx); _whatsappEstimate(e); }, icon: const Icon(Icons.chat), label: Text(tr('Customer ને WhatsApp Estimate', 'WhatsApp estimate to customer'))),
          if (e.status != 'Cancelled')
            TextButton(onPressed: () { Navigator.pop(ctx); _cancelEstimate(e); }, child: Text(tr('Estimate Cancel કરો', 'Cancel estimate'))),
          if (e.status == 'Confirmed')
            Text(tr('ખરીદ ભાવ અને નફો માત્ર આંતરિક ઉપયોગ માટે: ', 'Internal only — purchase total / estimated profit: ') +
              '₹\${e.purchaseTotal.toStringAsFixed(2)} / ₹\${e.estimatedProfit.toStringAsFixed(2)}',
              style: const TextStyle(color: Colors.green)),
        ],
      )),
    )),
  );

  Widget _summaryRow(String label, double value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
      Text('₹\${value.toStringAsFixed(2)}', style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
    ]),
  );

  Future<void> _whatsappEstimate(EstimateRecord e) async {
    final lines = e.items.map((i) => '\${i.productName} - \${i.quantity} x ₹\${i.sellingPrice.toStringAsFixed(2)} = ₹\${i.subtotal.toStringAsFixed(2)}').join('\n');
    final message = 'PIXEL INFOTECH - ESTIMATE\nCustomer: \${e.customer}\nDate: \${e.date}\n$lines\nSubtotal: ₹\${e.subtotal.toStringAsFixed(2)}\nGST: ₹\${e.tax.toStringAsFixed(2)}\nDiscount: ₹\${e.discount.toStringAsFixed(2)}\nTOTAL: ₹\${e.total.toStringAsFixed(2)}\n\nThank you.';
    final phone = e.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse('https://wa.me/$phone?text=\${Uri.encodeComponent(message)}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class ServiceForm extends StatefulWidget {
  const ServiceForm({super.key, required this.tr, this.initial});
  final String Function(String, String) tr;
  final ServiceRecord? initial;
  @override State<ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<ServiceForm> {
  final form = GlobalKey<FormState>();
  late final TextEditingController name, phone, problem, amount, paid;
  late String product, status, before, after;
  String tr(String a, String b) => widget.tr(a, b);

  @override void initState() {
    super.initState();
    final r = widget.initial;
    name = TextEditingController(text: r?.customer ?? '');
    phone = TextEditingController(text: r?.phone ?? '');
    problem = TextEditingController(text: r?.problem ?? '');
    amount = TextEditingController(text: r?.amount.toString() ?? '');
    paid = TextEditingController(text: r?.paid.toString() ?? '');
    product = r?.product ?? 'CCTV';
    status = r?.status ?? 'New';
    before = r?.beforePhoto ?? '';
    after = r?.afterPhoto ?? '';
  }

  @override void dispose() {
    name.dispose(); phone.dispose(); problem.dispose(); amount.dispose(); paid.dispose();
    super.dispose();
  }

  Future<void> photo(bool isBefore) async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 75);
    if (x != null) setState(() => isBefore ? before = x.path : after = x.path);
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.initial == null ? tr('નવી સર્વિસ નોંધો', 'New Service Entry') : tr('સર્વિસ Edit કરો', 'Edit Service'))),
    body: Form(key: form, child: ListView(padding: const EdgeInsets.all(16), children: [
      _field(name, tr('ગ્રાહકનું નામ', 'Customer Name')),
      _field(phone, tr('મોબાઇલ નંબર', 'Mobile Number'), keyboard: TextInputType.phone),
      DropdownButtonFormField<String>(
        value: product, decoration: InputDecoration(labelText: tr('પ્રોડક્ટ', 'Product')),
        items: ['CCTV', 'Computer', 'Laptop', 'Printer', 'Other'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
        onChanged: (v) => setState(() => product = v!),
      ),
      _field(problem, tr('સમસ્યા / સર્વિસ વિગતો', 'Problem / Service Details'), lines: 3),
      _field(amount, tr('કુલ ચાર્જ (₹)', 'Total Charge (₹)'), keyboard: TextInputType.number),
      _field(paid, tr('મળેલી રકમ (₹)', 'Amount Received (₹)'), keyboard: TextInputType.number),
      DropdownButtonFormField<String>(
        value: status, decoration: InputDecoration(labelText: tr('સ્થિતિ', 'Status')),
        items: ['New', 'Working', 'Completed'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
        onChanged: (v) => setState(() => status = v!),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: () => photo(true), icon: const Icon(Icons.camera_alt), label: Text(tr('પહેલાનો ફોટો', 'Before Photo')))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton.icon(onPressed: () => photo(false), icon: const Icon(Icons.add_a_photo), label: Text(tr('પછીનો ફોટો', 'After Photo')))),
      ]),
      if (before.isNotEmpty) Text(tr('પહેલાનો ફોટો પસંદ થયો', 'Before photo selected')),
      if (after.isNotEmpty) Text(tr('પછીનો ફોટો પસંદ થયો', 'After photo selected')),
      const SizedBox(height: 20),
      FilledButton.icon(onPressed: () {
        if (!form.currentState!.validate()) return;
        final now = DateTime.now();
        Navigator.pop(context, ServiceRecord(
          id: widget.initial?.id ?? 'PS\${now.millisecondsSinceEpoch}',
          customer: name.text.trim(), phone: phone.text.trim(),
          product: product, problem: problem.text.trim(),
          date: widget.initial?.date ?? _today(),
          amount: double.tryParse(amount.text) ?? 0,
          paid: double.tryParse(paid.text) ?? 0,
          status: status, beforePhoto: before, afterPhoto: after,
        ));
      }, icon: const Icon(Icons.save), label: Text(tr('સર્વિસ સેવ કરો', 'Save Service'))),
    ])),
  );

  Widget _field(TextEditingController c, String label, {TextInputType? keyboard, int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c, keyboardType: keyboard, maxLines: lines,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      validator: (v) => v == null || v.trim().isEmpty ? tr('આ વિગતો જરૂરી છે', 'This field is required') : null,
    ),
  );
}

class ProductForm extends StatefulWidget {
  const ProductForm({super.key, required this.tr, this.initial});
  final String Function(String, String) tr;
  final ProductRecord? initial;
  @override State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  final form = GlobalKey<FormState>();
  late final TextEditingController name, purchase, selling, stock, minimum, gst;
  late String category;
  String tr(String a, String b) => widget.tr(a, b);

  @override void initState() {
    super.initState();
    final p = widget.initial;
    name = TextEditingController(text: p?.name ?? '');
    purchase = TextEditingController(text: p?.purchasePrice.toString() ?? '');
    selling = TextEditingController(text: p?.sellingPrice.toString() ?? '');
    stock = TextEditingController(text: p?.stockQty.toString() ?? '0');
    minimum = TextEditingController(text: p?.minStock.toString() ?? '2');
    gst = TextEditingController(text: p?.gstRate.toString() ?? '18');
    category = p?.category ?? 'CCTV';
  }

  @override void dispose() {
    name.dispose(); purchase.dispose(); selling.dispose(); stock.dispose(); minimum.dispose(); gst.dispose();
    super.dispose();
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.initial == null ? tr('નવો પ્રોડક્ટ ઉમેરો', 'Add Product') : tr('પ્રોડક્ટ Edit કરો', 'Edit Product'))),
    body: Form(key: form, child: ListView(padding: const EdgeInsets.all(16), children: [
      _field(name, tr('પ્રોડક્ટનું નામ', 'Product Name')),
      DropdownButtonFormField<String>(
        value: category,
        decoration: InputDecoration(labelText: tr('Category', 'Category')),
        items: ['CCTV', 'Computer', 'Laptop', 'Printer', 'Accessories', 'Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
        onChanged: (v) => setState(() => category = v ?? 'Other'),
      ),
      const SizedBox(height: 12),
      _field(purchase, tr('ખરીદ ભાવ (માત્ર તમને દેખાશે)', 'Purchase Price (internal only)'), number: true),
      _field(selling, tr('વેચાણ ભાવ', 'Selling Price'), number: true),
      _field(stock, tr('હાલનો Stock', 'Opening Stock'), number: false, integer: true),
      _field(minimum, tr('Minimum Stock Alert', 'Minimum Stock Alert'), number: false, integer: true),
      _field(gst, tr('GST %', 'GST %'), number: true),
      const SizedBox(height: 18),
      Card(child: ListTile(
        title: Text(tr('અંદાજિત નફો પ્રતિ નંગ', 'Estimated margin per unit')),
        trailing: Text('₹\${((_asDouble(selling.text) - _asDouble(purchase.text))).toStringAsFixed(2)}'),
      )),
      FilledButton.icon(onPressed: () {
        if (!form.currentState!.validate()) return;
        final now = DateTime.now();
        Navigator.pop(context, ProductRecord(
          id: widget.initial?.id ?? 'PR\${now.millisecondsSinceEpoch}',
          name: name.text.trim(), category: category,
          purchasePrice: double.parse(purchase.text),
          sellingPrice: double.parse(selling.text),
          stockQty: int.parse(stock.text), minStock: int.parse(minimum.text),
          gstRate: double.parse(gst.text),
        ));
      }, icon: const Icon(Icons.save), label: Text(tr('પ્રોડક્ટ સેવ કરો', 'Save Product'))),
    ])),
  );

  double _asDouble(String v) => double.tryParse(v) ?? 0;
  Widget _field(TextEditingController c, String label, {bool number = false, bool integer = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c, keyboardType: TextInputType.numberWithOptions(decimal: number),
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      validator: (v) {
        if (v == null || v.trim().isEmpty) return tr('આ વિગતો જરૂરી છે', 'This field is required');
        final n = number ? double.tryParse(v) : int.tryParse(v)?.toDouble();
        if (n == null || n < 0) return tr('સાચી રકમ લખો', 'Enter a valid non-negative number');
        return null;
      },
    ),
  );
}

class EstimateForm extends StatefulWidget {
  const EstimateForm({super.key, required this.tr, required this.products});
  final String Function(String, String) tr;
  final List<ProductRecord> products;
  @override State<EstimateForm> createState() => _EstimateFormState();
}

class _EstimateFormState extends State<EstimateForm> {
  final form = GlobalKey<FormState>();
  final customer = TextEditingController();
  final phone = TextEditingController();
  final discount = TextEditingController(text: '0');
  final notes = TextEditingController();
  final List<EstimateItem> items = [];
  String tr(String a, String b) => widget.tr(a, b);
  double get subtotal => items.fold(0, (s, i) => s + i.subtotal);
  double get tax => items.fold(0, (s, i) => s + i.tax);
  double get total => (subtotal + tax - (_asDouble(discount.text))).clamp(0, double.infinity).toDouble();

  double _asDouble(String s) => double.tryParse(s) ?? 0;

  @override void dispose() {
    customer.dispose(); phone.dispose(); discount.dispose(); notes.dispose();
    super.dispose();
  }

  Future<void> _addItem() async {
    ProductRecord selected = widget.products.first;
    final qty = TextEditingController(text: '1');
    final rate = TextEditingController(text: selected.sellingPrice.toStringAsFixed(2));
    final item = await showDialog<EstimateItem>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        title: Text(tr('Product પસંદ કરો', 'Select Product')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<ProductRecord>(
            value: selected, isExpanded: true,
            decoration: InputDecoration(labelText: tr('Product', 'Product')),
            items: widget.products.map((p) => DropdownMenuItem(value: p, child: Text('\${p.name} (Stock \${p.stockQty})', overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (p) {
              if (p != null) refresh(() {
                selected = p;
                rate.text = p.sellingPrice.toStringAsFixed(2);
              });
            },
          ),
          TextField(controller: qty, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Quantity', 'Quantity'))),
          TextField(controller: rate, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: tr('વેચાણ ભાવ પ્રતિ નંગ', 'Selling price per unit'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('રદ કરો', 'Cancel'))),
          FilledButton(onPressed: () {
            final q = int.tryParse(qty.text) ?? 0;
            final price = double.tryParse(rate.text) ?? -1;
            if (q <= 0 || price < 0) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Quantity અને ભાવ ચકાસો', 'Check quantity and price'))));
              return;
            }
            if (q > selected.stockQty) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('હાલનો Stock પૂરતો નથી', 'Available stock is insufficient'))));
              return;
            }
            Navigator.pop(ctx, EstimateItem(
              productId: selected.id, productName: selected.name, category: selected.category,
              quantity: q, purchasePrice: selected.purchasePrice,
              sellingPrice: price, gstRate: selected.gstRate,
            ));
          }, child: Text(tr('ઉમેરો', 'Add'))),
        ],
      ),
    ));
    qty.dispose();
    rate.dispose();
    if (item != null) setState(() => items.add(item));
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('નવું Estimate', 'New Estimate'))),
    body: Form(key: form, child: ListView(padding: const EdgeInsets.all(16), children: [
      _field(customer, tr('ગ્રાહકનું નામ', 'Customer Name')),
      _field(phone, tr('મોબાઇલ નંબર', 'Mobile Number'), keyboard: TextInputType.phone),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(tr('Estimate Items', 'Estimate Items'), style: Theme.of(context).textTheme.titleLarge),
        TextButton.icon(onPressed: _addItem, icon: const Icon(Icons.add), label: Text(tr('Product ઉમેરો', 'Add Product'))),
      ]),
      if (items.isEmpty) _empty(tr('Estimate માં Product ઉમેરો', 'Add products to this estimate')),
      ...items.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        return Card(child: ListTile(
          title: Text(item.productName),
          subtitle: Text('\${item.quantity} × ₹\${item.sellingPrice.toStringAsFixed(2)} • GST \${item.gstRate}%\n\${tr('ખરીદ', 'Purchase')}: ₹\${item.purchasePrice.toStringAsFixed(2)} (માત્ર તમને)'),
          isThreeLine: true,
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('₹\${item.total.toStringAsFixed(2)}'),
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => items.removeAt(index))),
          ]),
        ));
      }),
      _field(discount, tr('Discount (₹)', 'Discount (₹)'), keyboard: const TextInputType.numberWithOptions(decimal: true)),
      _field(notes, tr('નોંધ (વૈકલ્પિક)', 'Notes (optional)'), required: false),
      const Divider(),
      _summary('Subtotal', subtotal),
      _summary('GST', tax),
      _summary('Discount', -_asDouble(discount.text)),
      _summary(tr('Estimate Total', 'Estimate Total'), total, bold: true),
      _summary(tr('ખરીદ કુલ (માત્ર તમને)', 'Purchase total (internal)'), items.fold(0, (s, i) => s + i.purchasePrice * i.quantity)),
      _summary(tr('અંદાજિત નફો (માત્ર તમને)', 'Estimated profit (internal)'), subtotal - items.fold(0, (s, i) => s + i.purchasePrice * i.quantity) - _asDouble(discount.text)),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: () {
        if (!form.currentState!.validate()) return;
        if (items.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('ઓછામાં ઓછો એક Product ઉમેરો', 'Add at least one product'))));
          return;
        }
        final now = DateTime.now();
        Navigator.pop(context, EstimateRecord(
          id: 'EST\${now.millisecondsSinceEpoch}',
          customer: customer.text.trim(), phone: phone.text.trim(),
          date: _today(), items: List.of(items),
          discount: _asDouble(discount.text), status: 'Draft', notes: notes.text.trim(),
        ));
      }, icon: const Icon(Icons.save), label: Text(tr('Estimate સેવ કરો', 'Save Estimate'))),
    ])),
  );

  Widget _field(TextEditingController c, String label, {TextInputType? keyboard, bool required = true}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c, keyboardType: keyboard,
      onChanged: (_) { if (c == discount && mounted) setState(() {}); },
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      validator: (v) => required && (v == null || v.trim().isEmpty) ? tr('આ વિગતો જરૂરી છે', 'This field is required') : null,
    ),
  );

  Widget _empty(String text) => Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(text, style: const TextStyle(color: Colors.grey))));
  Widget _summary(String label, double value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
      Text('₹\${value.toStringAsFixed(2)}', style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
    ]),
  );
}
