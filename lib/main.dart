import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const PixelServiceApp());

class ServiceRecord {
  ServiceRecord({
    required this.id, required this.customer, required this.phone,
    required this.product, required this.problem, required this.date,
    required this.amount, required this.paid, required this.status,
    this.beforePhoto = '', this.afterPhoto = '',
  });
  final String id, customer, phone, product, problem, date;
String status;
  final double amount, paid;
  final String beforePhoto, afterPhoto;
  double get due => (amount - paid).clamp(0, double.infinity);
  Map<String, dynamic> toJson() => {
    'id': id, 'customer': customer, 'phone': phone, 'product': product,
    'problem': problem, 'date': date, 'amount': amount, 'paid': paid,
    'status': status, 'beforePhoto': beforePhoto, 'afterPhoto': afterPhoto,
  };
  factory ServiceRecord.fromJson(Map<String, dynamic> j) => ServiceRecord(
    id: j['id'], customer: j['customer'], phone: j['phone'],
    product: j['product'], problem: j['problem'], date: j['date'],
    amount: (j['amount'] as num).toDouble(), paid: (j['paid'] as num).toDouble(),
    status: j['status'], beforePhoto: j['beforePhoto'] ?? '',
    afterPhoto: j['afterPhoto'] ?? '',
  );
}

class PixelServiceApp extends StatefulWidget {
  const PixelServiceApp({super.key});
  @override State<PixelServiceApp> createState() => _PixelServiceAppState();
}
class _PixelServiceAppState extends State<PixelServiceApp> {
  bool gu = true;
  final List<ServiceRecord> records = [];
  bool loaded = false;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('pixel_records');
    if (raw != null) {
      records.addAll((jsonDecode(raw) as List).map((e) => ServiceRecord.fromJson(e)));
    }
    if (mounted) setState(() => loaded = true);
  }
  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('pixel_records', jsonEncode(records.map((e) => e.toJson()).toList()));
  }
  String t(String gujarati, String english) => gu ? gujarati : english;
  @override Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Pixel Service',
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff174ea6)), useMaterial3: true),
    home: loaded ? HomePage(
      records: records, save: _save, tr: t,
      toggleLanguage: () => setState(() => gu = !gu),
    ) : const Scaffold(body: Center(child: CircularProgressIndicator())),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.records, required this.save, required this.tr, required this.toggleLanguage});
  final List<ServiceRecord> records;
  final Future<void> Function() save;
  final String Function(String, String) tr;
  final VoidCallback toggleLanguage;
  @override State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  int tab = 0;
  String tr(String a, String b) => widget.tr(a,b);
  @override Widget build(BuildContext context) {
    final pending = widget.records.where((r) => r.status != 'Completed').length;
    final due = widget.records.fold<double>(0, (s,r) => s + r.due);
    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('PIXEL SERVICE', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
          Text('PIXEL INFOTECH • SERVICE MANAGEMENT', style: TextStyle(fontSize: 10)),
        ]),
        actions: [TextButton(onPressed: widget.toggleLanguage, child: Text(tr('ગુજરાતી','ENGLISH')))],
      ),
      body: IndexedStack(index: tab, children: [
        _dashboard(pending, due),
        _serviceList(),
        _payments(due),
        _reports(),
      ]),
      floatingActionButton: tab == 0 || tab == 1 ? FloatingActionButton.extended(
        onPressed: _newService, icon: const Icon(Icons.add), label: Text(tr('નવી સર્વિસ','New Service')),
      ) : null,
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (v)=>setState(()=>tab=v), destinations: [
        NavigationDestination(icon: const Icon(Icons.dashboard_outlined), label: tr('ડેશબોર્ડ','Home')),
        NavigationDestination(icon: const Icon(Icons.assignment_outlined), label: tr('સર્વિસ','Services')),
        NavigationDestination(icon: const Icon(Icons.payments_outlined), label: tr('પેમેન્ટ','Payments')),
        NavigationDestination(icon: const Icon(Icons.bar_chart), label: tr('રિપોર્ટ','Reports')),
      ]),
    );
  }
  Widget _dashboard(int pending, double due) => ListView(padding: const EdgeInsets.all(16), children: [
    Text(tr('નમસ્તે!','Welcome!'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
    Text(tr('તમારી સર્વિસનું સંચાલન અહીંથી કરો','Manage your service work from here')),
    const SizedBox(height: 18),
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 1.55, crossAxisSpacing: 12, mainAxisSpacing: 12, children: [
      _stat(tr('કુલ સર્વિસ','Total Services'), '${widget.records.length}', Icons.assignment, Colors.blue),
      _stat(tr('પેન્ડિંગ','Pending'), '$pending', Icons.pending_actions, Colors.orange),
      _stat(tr('પૂર્ણ થયેલી','Completed'), '${widget.records.where((r)=>r.status=='Completed').length}', Icons.task_alt, Colors.green),
      _stat(tr('બાકી રકમ','Total Due'), '₹${due.toStringAsFixed(0)}', Icons.account_balance_wallet, Colors.red),
    ]),
    const SizedBox(height: 20),
    Text(tr('તાજેતરની સર્વિસ','Recent Services'), style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 8),
    if (widget.records.isEmpty) _empty(tr('હજુ કોઈ સર્વિસ નોંધાઈ નથી','No service records yet')),
    ...widget.records.reversed.take(5).map(_recordTile),
  ]);
  Widget _stat(String title, String value, IconData icon, Color color) => Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
    Icon(icon, color: color), Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)), Text(title, style: const TextStyle(fontSize: 12)),
  ])));
  Widget _serviceList() => ListView(padding: const EdgeInsets.all(16), children: [
    Text(tr('બધી સર્વિસ','All Service Records'), style: Theme.of(context).textTheme.headlineSmall),
    const SizedBox(height: 8),
    if (widget.records.isEmpty) _empty(tr('નવી સર્વિસ ઉમેરવા + દબાવો','Tap + to add your first service')),
    ...widget.records.reversed.map(_recordTile),
  ]);
  Widget _recordTile(ServiceRecord r) => Card(child: ListTile(
    leading: CircleAvatar(child: Icon(r.status=='Completed'?Icons.check:Icons.build)),
    title: Text(r.customer, style: const TextStyle(fontWeight: FontWeight.bold)),
    subtitle: Text('${r.product} • ${r.problem}\n${r.date} • ${r.status}'),
    isThreeLine: true, trailing: Text('₹${r.due.toStringAsFixed(0)}\n${tr('બાકી','Due')}', textAlign: TextAlign.end),
    onTap: ()=>_detail(r),
  ));
  Widget _payments(double due) => ListView(padding: const EdgeInsets.all(16), children: [
    Text(tr('પેમેન્ટ અને બાકી','Payments & Dues'), style: Theme.of(context).textTheme.headlineSmall),
    Card(child: ListTile(title: Text(tr('કુલ બાકી રકમ','Total Outstanding')), titleTextStyle: const TextStyle(fontWeight: FontWeight.bold), trailing: Text('₹${due.toStringAsFixed(2)}', style: const TextStyle(fontSize: 20, color: Colors.red, fontWeight: FontWeight.bold)))),
    ...widget.records.where((r)=>r.due>0).map((r)=>ListTile(title: Text(r.customer), subtitle: Text(r.phone), trailing: Text('₹${r.due.toStringAsFixed(0)}'))),
    if (widget.records.every((r)=>r.due==0)) _empty(tr('કોઈ બાકી પેમેન્ટ નથી','No pending payments')),
  ]);
  Widget _reports() {
    final total = widget.records.fold<double>(0,(s,r)=>s+r.amount);
    final received = widget.records.fold<double>(0,(s,r)=>s+r.paid);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(tr('સર્વિસ રિપોર્ટ','Service Reports'), style: Theme.of(context).textTheme.headlineSmall),
      _reportCard(tr('કુલ સર્વિસ','Total Services'), '${widget.records.length}'),
      _reportCard(tr('કુલ બિલિંગ','Total Billing'), '₹${total.toStringAsFixed(2)}'),
      _reportCard(tr('મળેલી રકમ','Amount Received'), '₹${received.toStringAsFixed(2)}'),
      _reportCard(tr('બાકી રકમ','Outstanding Due'), '₹${(total-received).toStringAsFixed(2)}'),
    ]);
  }
  Widget _reportCard(String a,String b)=>Card(child:ListTile(title:Text(a),trailing:Text(b,style:const TextStyle(fontWeight:FontWeight.bold))));
  Widget _empty(String s)=>Padding(padding: const EdgeInsets.all(28), child: Center(child: Text(s, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey))));
  Future<void> _newService() async {
    final result = await Navigator.push<ServiceRecord>(context, MaterialPageRoute(builder: (_)=>ServiceForm(tr: tr)));
    if (result != null) { setState(()=>widget.records.add(result)); await widget.save(); }
  }
  void _detail(ServiceRecord r) => showModalBottomSheet(context: context, isScrollControlled: true, builder: (ctx)=>Padding(
    padding: const EdgeInsets.all(20), child: Wrap(spacing: 8, runSpacing: 8, children: [
      Text(r.customer, style: Theme.of(context).textTheme.headlineSmall),
      Text('${r.phone}\n${r.product}\n${r.problem}\n${r.date}\n${tr('સ્થિતિ','Status')}: ${r.status}\n${tr('બિલ','Bill')}: ₹${r.amount}\n${tr('મળ્યા','Paid')}: ₹${r.paid}\n${tr('બાકી','Due')}: ₹${r.due}'),
      if (r.beforePhoto.isNotEmpty) Text('${tr('પહેલાનો ફોટો','Before photo')}: ${r.beforePhoto}'),
      if (r.afterPhoto.isNotEmpty) Text('${tr('પછીનો ફોટો','After photo')}: ${r.afterPhoto}'),
      FilledButton.icon(onPressed: ()=>_whatsapp(r), icon: const Icon(Icons.chat), label: Text(tr('WhatsApp મેસેજ','WhatsApp message'))),
      OutlinedButton(onPressed: () async {
        setState(()=>r.status='Completed'); await widget.save(); if(ctx.mounted) Navigator.pop(ctx);
      }, child: Text(tr('પૂર્ણ કરો','Mark Completed'))),
    ]),
  ));
  Future<void> _whatsapp(ServiceRecord r) async {
    final msg = Uri.encodeComponent('નમસ્તે ${r.customer}, Pixel Infotech તરફથી તમારી ${r.product} સર્વિસનો સ્ટેટસ: ${r.status}. બાકી રકમ: ₹${r.due}.');
    final phone = r.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse('https://wa.me/$phone?text=$msg');
    if (await canLaunchUrl(uri)) { await launchUrl(uri, mode: LaunchMode.externalApplication); }
  }
}

class ServiceForm extends StatefulWidget {
  const ServiceForm({super.key, required this.tr});
  final String Function(String,String) tr;
  @override State<ServiceForm> createState()=>_ServiceFormState();
}
class _ServiceFormState extends State<ServiceForm> {
  final form=GlobalKey<FormState>();
  final name=TextEditingController(), phone=TextEditingController(), problem=TextEditingController(), amount=TextEditingController(), paid=TextEditingController();
  String product='CCTV', status='New', before='', after='';
  String tr(String a,String b)=>widget.tr(a,b);
  Future<void> photo(bool isBefore) async {
    final x=await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 75);
    if(x!=null) setState(()=>isBefore?before=x.path:after=x.path);
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar: AppBar(title:Text(tr('નવી સર્વિસ નોંધો','New Service Entry'))),
    body: Form(key:form, child:ListView(padding:const EdgeInsets.all(16), children:[
      _field(name,tr('ગ્રાહકનું નામ','Customer Name')),
      _field(phone,tr('મોબાઇલ નંબર','Mobile Number'),keyboard:TextInputType.phone),
      DropdownButtonFormField<String>(value:product,decoration:InputDecoration(labelText:tr('પ્રોડક્ટ','Product')),items:['CCTV','Computer','Laptop','Printer','Other'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>product=v!)),
      _field(problem,tr('સમસ્યા / સર્વિસ વિગતો','Problem / Service Details'),lines:3),
      _field(amount,tr('કુલ ચાર્જ (₹)','Total Charge (₹)'),keyboard:TextInputType.number),
      _field(paid,tr('મળેલી રકમ (₹)','Amount Received (₹)'),keyboard:TextInputType.number),
      DropdownButtonFormField<String>(value:status,decoration:InputDecoration(labelText:tr('સ્થિતિ','Status')),items:['New','Working','Completed'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>setState(()=>status=v!)),
      const SizedBox(height:12),
      Row(children:[
        Expanded(child:OutlinedButton.icon(onPressed:()=>photo(true),icon:const Icon(Icons.camera_alt),label:Text(tr('પહેલાનો ફોટો','Before Photo')))),
        const SizedBox(width:8),
        Expanded(child:OutlinedButton.icon(onPressed:()=>photo(false),icon:const Icon(Icons.add_a_photo),label:Text(tr('પછીનો ફોટો','After Photo')))),
      ]),
      if(before.isNotEmpty) Text('${tr('પહેલાનો ફોટો પસંદ થયો','Before photo selected')}: $before',maxLines:1,overflow:TextOverflow.ellipsis),
      if(after.isNotEmpty) Text('${tr('પછીનો ફોટો પસંદ થયો','After photo selected')}: $after',maxLines:1,overflow:TextOverflow.ellipsis),
      const SizedBox(height:20),
      FilledButton.icon(onPressed:(){
        if(!form.currentState!.validate()) return;
        final now=DateTime.now();
        Navigator.pop(context,ServiceRecord(
          id:'PS${now.millisecondsSinceEpoch}',customer:name.text.trim(),phone:phone.text.trim(),
          product:product,problem:problem.text.trim(),date:'${now.day}/${now.month}/${now.year}',
          amount:double.tryParse(amount.text)??0,paid:double.tryParse(paid.text)??0,
          status:status,beforePhoto:before,afterPhoto:after,
        ));
      },icon:const Icon(Icons.save),label:Text(tr('સર્વિસ સેવ કરો','Save Service'))),
    ])),
  );
  Widget _field(TextEditingController c,String label,{TextInputType? keyboard,int lines=1})=>Padding(
    padding:const EdgeInsets.only(bottom:12),child:TextFormField(controller:c,keyboardType:keyboard,maxLines:lines,decoration:InputDecoration(labelText:label,border:const OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?tr('આ વિગતો જરૂરી છે','This field is required'):null),
  );
}
