import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

void main() => runApp(const GTProfitApp());

const bg = Color(0xFF0B1020);
const panel = Color(0xFF151D31);
const accent = Color(0xFF7C9CFF);
const green = Color(0xFF42D6A4);
const red = Color(0xFFFF7185);

String fmt(int wl) {
  final bgl = wl ~/ 10000, dl = (wl % 10000) ~/ 100, rem = wl % 100;
  return '${bgl > 0 ? "$bgl BGL " : ""}${dl > 0 ? "$dl DL " : ""}${rem > 0 || wl == 0 ? "$rem WL" : ""}'.trim();
}
int parseMoney(String s) => int.tryParse(s.trim()) ?? 0;
String dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

class Item {
  String id, name;
  int qty, unitCost, marketPrice;
  Item(this.id, this.name, this.qty, this.unitCost, this.marketPrice);
  int get cost => qty * unitCost;
  int get value => qty * marketPrice;
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'qty':qty,'unitCost':unitCost,'marketPrice':marketPrice};
  factory Item.fromJson(Map<String,dynamic> j)=>Item(j['id'],j['name'],j['qty'],j['unitCost'],j['marketPrice']);
}
class Tx {
  String id, item, type, note;
  int qty, unitPrice, profit;
  DateTime date;
  Tx(this.id,this.item,this.type,this.qty,this.unitPrice,this.profit,this.note,this.date);
  Map<String,dynamic> toJson()=>{'id':id,'item':item,'type':type,'qty':qty,'unitPrice':unitPrice,'profit':profit,'note':note,'date':date.toIso8601String()};
  factory Tx.fromJson(Map<String,dynamic> j)=>Tx(j['id'],j['item'],j['type'],j['qty'],j['unitPrice'],j['profit'],j['note'],DateTime.parse(j['date']));
}

class Store extends ChangeNotifier {
  int wallet = 0;
  final List<Item> items = [];
  final List<Tx> txs = [];
  bool ready = false;
  Future<void> load() async {
    final p=await SharedPreferences.getInstance();
    wallet=p.getInt('wallet')??0;
    for(final x in (jsonDecode(p.getString('items')??'[]') as List)) items.add(Item.fromJson(x));
    for(final x in (jsonDecode(p.getString('txs')??'[]') as List)) txs.add(Tx.fromJson(x));
    ready=true; notifyListeners();
  }
  Future<void> save() async {
    final p=await SharedPreferences.getInstance();
    await p.setInt('wallet',wallet);
    await p.setString('items',jsonEncode(items.map((e)=>e.toJson()).toList()));
    await p.setString('txs',jsonEncode(txs.map((e)=>e.toJson()).toList()));
    notifyListeners();
  }
  int get assetValue=>wallet+items.fold(0,(a,b)=>a+b.value);
  int get inventoryCost=>items.fold(0,(a,b)=>a+b.cost);
  int get realizedProfit=>txs.fold(0,(a,b)=>a+b.profit);
  int get unrealizedProfit=>items.fold(0,(a,b)=>a+b.value-b.cost);
  int get totalProfit=>realizedProfit+unrealizedProfit;
  void addWallet(int amount){wallet=amount<0?0:amount; save();}
  void addItem(String name,int qty,int cost,int market){
    final id=DateTime.now().microsecondsSinceEpoch.toString();
    items.add(Item(id,name,qty,cost,market)); save();
  }
  void updateMarket(Item i,int v){i.marketPrice=v;save();}
  void removeItem(Item i){items.remove(i);save();}
  String buy(String name,int qty,int price,String note){
    final total=qty*price;
    if(total>wallet) return 'Saldo tidak cukup. Perlu ${fmt(total)}, saldo ${fmt(wallet)}.';
    wallet-=total;
    final found=items.where((e)=>e.name.toLowerCase()==name.toLowerCase()).firstOrNull;
    if(found==null) items.add(Item(DateTime.now().microsecondsSinceEpoch.toString(),name,qty,price,price));
    else {
      final newQty=found.qty+qty;
      found.unitCost=((found.qty*found.unitCost+total)~/newQty);
      found.qty=newQty;
    }
    txs.insert(0,Tx(DateTime.now().microsecondsSinceEpoch.toString(),name,'Beli',qty,price,0,note,DateTime.now()));
    save(); return '';
  }
  String sell(String name,int qty,int price,String note){
    final found=items.where((e)=>e.name.toLowerCase()==name.toLowerCase()).firstOrNull;
    if(found==null||found.qty<qty) return 'Stok item tidak mencukupi.';
    final profit=(price-found.unitCost)*qty;
    found.qty-=qty; wallet+=qty*price;
    if(found.qty==0) items.remove(found);
    txs.insert(0,Tx(DateTime.now().microsecondsSinceEpoch.toString(),name,'Jual',qty,price,profit,note,DateTime.now()));
    save(); return '';
  }
  int profitFor(DateTime start,DateTime end)=>txs.where((t)=>!t.date.isBefore(start)&&t.date.isBefore(end)).fold(0,(a,b)=>a+b.profit);
}

extension FirstOrNull<E> on Iterable<E>{E? get firstOrNull=>isEmpty?null:first;}

class GTProfitApp extends StatefulWidget {const GTProfitApp({super.key}); @override State<GTProfitApp> createState()=>_GTProfitAppState();}
class _GTProfitAppState extends State<GTProfitApp>{
  final store=Store();
  @override void initState(){super.initState();store.load();}
  @override Widget build(BuildContext context)=>AnimatedBuilder(animation:store,builder:(context,_)=>
    MaterialApp(debugShowCheckedModeBanner:false,title:'GT Profit Tracker',theme:ThemeData.dark(useMaterial3:true).copyWith(
      scaffoldBackgroundColor:bg,colorScheme:const ColorScheme.dark(primary:accent,secondary:green,surface:panel),
      appBarTheme:const AppBarTheme(backgroundColor:bg,foregroundColor:Colors.white),
      cardTheme:CardThemeData(color:panel,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18))),
      inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:const Color(0xFF202A42),border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none),labelStyle:const TextStyle(color:Colors.white70)),
    ),home:store.ready?Home(store:store):const Scaffold(body:Center(child:CircularProgressIndicator()))));
}

class Home extends StatefulWidget{final Store store;const Home({super.key,required this.store});@override State<Home> createState()=>_HomeState();}
class _HomeState extends State<Home>{
  int tab=0;
  @override Widget build(BuildContext context){
    final pages=[Dashboard(store:widget.store,onGo:(v)=>setState(()=>tab=v)),Inventory(store:widget.store),Transactions(store:widget.store),Reports(store:widget.store)];
    return Scaffold(body:SafeArea(child:pages[tab]),bottomNavigationBar:NavigationBar(
      backgroundColor:panel,indicatorColor:accent.withOpacity(.2),selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),
      destinations:const [NavigationDestination(icon:Icon(Icons.dashboard_rounded),label:'Ringkasan'),NavigationDestination(icon:Icon(Icons.inventory_2_rounded),label:'Aset'),NavigationDestination(icon:Icon(Icons.swap_horiz_rounded),label:'Transaksi'),NavigationDestination(icon:Icon(Icons.bar_chart_rounded),label:'Laporan')]));
  }
}
class Dashboard extends StatelessWidget{
 final Store store;final ValueChanged<int> onGo;const Dashboard({super.key,required this.store,required this.onGo});
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
  const Text('GT PROFIT TRACKER',style:TextStyle(color:accent,fontWeight:FontWeight.bold,letterSpacing:1.4)),
  const SizedBox(height:6),const Text('Ringkasan kekayaanmu',style:TextStyle(fontSize:25,fontWeight:FontWeight.bold)),
  const SizedBox(height:16),Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('TOTAL ASET',style:TextStyle(color:Colors.white60,letterSpacing:1.2)),const SizedBox(height:8),
    Text(fmt(store.assetValue),style:const TextStyle(fontSize:30,fontWeight:FontWeight.bold,color:green)),
    const SizedBox(height:8),Text('Saldo + nilai inventaris',style:TextStyle(color:Colors.white.withOpacity(.55))),
  ]))),
  GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:1.55,crossAxisSpacing:10,mainAxisSpacing:10,children:[
    metric('Saldo wallet',fmt(store.wallet),Icons.account_balance_wallet,accent),
    metric('Modal inventaris',fmt(store.inventoryCost),Icons.inventory,Colors.orangeAccent),
    metric('Profit terealisasi',fmt(store.realizedProfit),Icons.trending_up,green),
    metric('Estimasi profit aset',fmt(store.unrealizedProfit),Icons.insights,store.unrealizedProfit>=0?green:red),
  ]),
  const SizedBox(height:14),Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Profit keseluruhan',style:TextStyle(color:Colors.white60)),const SizedBox(height:5),
    Text(fmt(store.totalProfit),style:TextStyle(fontSize:23,fontWeight:FontWeight.bold,color:store.totalProfit>=0?green:red)),
    const Text('Profit jual + estimasi perubahan nilai inventaris',style:TextStyle(fontSize:12,color:Colors.white54)),
  ]))),
  const SizedBox(height:12),Row(children:[Expanded(child:FilledButton.icon(onPressed:()=>onGo(2),icon:const Icon(Icons.add),label:const Text('Catat transaksi'))),const SizedBox(width:10),Expanded(child:OutlinedButton.icon(onPressed:()=>onGo(1),icon:const Icon(Icons.inventory_2),label:const Text('Lihat aset')))]),
  const SizedBox(height:18),const Text('Transaksi terbaru',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
  if(store.txs.isEmpty) const Padding(padding:EdgeInsets.all(18),child:Text('Belum ada transaksi. Mulai dengan mencatat pembelian item.')),
  ...store.txs.take(5).map((t)=>ListTile(contentPadding:EdgeInsets.zero,leading:CircleAvatar(backgroundColor:t.type=='Jual'?green.withOpacity(.15):accent.withOpacity(.15),child:Icon(t.type=='Jual'?Icons.north_east:Icons.south_west,color:t.type=='Jual'?green:accent)),title:Text('${t.type} • ${t.item}'),subtitle:Text('${t.qty} × ${fmt(t.unitPrice)}'),trailing:Text(t.type=='Jual'?'+${fmt(t.profit)}':'-${fmt(t.qty*t.unitPrice)}',style:TextStyle(color:t.type=='Jual'?green:red,fontWeight:FontWeight.bold)))),
 ]);
}
Widget metric(String title,String value,IconData icon,Color color)=>Card(child:Padding(padding:const EdgeInsets.all(13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Icon(icon,color:color),Text(value,style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold),maxLines:1,overflow:TextOverflow.ellipsis),Text(title,style:const TextStyle(fontSize:11,color:Colors.white60))])));

class Inventory extends StatelessWidget{
 final Store store;const Inventory({super.key,required this.store});
 Future<void> add(BuildContext c)async{final n=TextEditingController(),q=TextEditingController(text:'1'),co=TextEditingController(text:'0'),ma=TextEditingController(text:'0');
 await showDialog(context:c,builder:(d)=>AlertDialog(title:const Text('Tambah aset'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[field(n,'Nama item'),field(q,'Jumlah',number:true),field(co,'Modal per item (WL)',number:true),field(ma,'Harga pasar per item (WL)',number:true)])),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Batal')),FilledButton(onPressed:(){if(n.text.trim().isNotEmpty){store.addItem(n.text.trim(),parseMoney(q.text),parseMoney(co.text),parseMoney(ma.text));Navigator.pop(d);}},child:const Text('Simpan'))]));}
 Future<void> simulate(BuildContext c, Item item) async {
  final price = TextEditingController(text: '${item.marketPrice}');
  final qty = TextEditingController(text: '${item.qty}');
  await showDialog(context: c, builder: (d) => StatefulBuilder(builder: (d, setD) {
    final q = parseMoney(qty.text);
    final p = parseMoney(price.text);
    final validQ = q > 0 && q <= item.qty;
    final estimate = validQ ? (p - item.unitCost) * q : 0;
    return AlertDialog(
      title: Text('Simulasi jual ${item.name}'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        field(qty, 'Jumlah yang ingin dijual', number: true),
        field(price, 'Harga jual per item (WL)', number: true),
        const SizedBox(height: 8),
        Container(width: double.infinity, padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFF202A42), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Modal untuk penjualan: ${fmt(item.unitCost * (validQ ? q : 0))}'),
            Text('Hasil penjualan: ${fmt(p * (validQ ? q : 0))}'),
            const SizedBox(height: 6),
            Text('Estimasi profit: ${validQ ? fmt(estimate) : "Jumlah tidak valid"}',
              style: TextStyle(fontWeight: FontWeight.bold, color: estimate >= 0 ? green : red)),
          ])),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Tutup')),
        FilledButton(onPressed: !validQ || p < 0 ? null : () {
          final err = store.sell(item.name, q, p, 'Simulasi dikonfirmasi sebagai penjualan');
          if (err.isNotEmpty) {
            ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(err)));
            return;
          }
          Navigator.pop(d);
        }, child: const Text('Catat penjualan')),
      ],
    );
  }));
 }
 @override Widget build(BuildContext context)=>ScaffoldLike(title:'Inventaris aset',action:IconButton(onPressed:()=>add(context),icon:const Icon(Icons.add_circle,color:accent)),child:ListView(padding:const EdgeInsets.all(16),children:[
  Card(child:Padding(padding:const EdgeInsets.all(16),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Nilai inventaris'),Text(fmt(store.items.fold(0,(a,b)=>a+b.value)),style:const TextStyle(color:green,fontWeight:FontWeight.bold,fontSize:18))]))),
  if(store.items.isEmpty)const Padding(padding:EdgeInsets.all(25),child:Text('Belum ada item. Tekan + untuk menambahkan aset.')),
  ...store.items.map((i)=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(i.name,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16))),IconButton(onPressed:()=>store.removeItem(i),icon:const Icon(Icons.delete_outline,color:red))]),
    Text('Stok ${i.qty} • Modal/unit ${fmt(i.unitCost)}',style:const TextStyle(color:Colors.white60,fontSize:12)),
    const SizedBox(height:8),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Nilai: ${fmt(i.value)}',style:const TextStyle(color:green)),Text('Modal: ${fmt(i.cost)}')]),
    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      TextButton(onPressed: () => simulate(context, i), child: const Text('Simulasi jual')),
      TextButton(onPressed:(){final x=TextEditingController(text:'${i.marketPrice}');showDialog(context:context,builder:(d)=>AlertDialog(title:Text('Ubah harga ${i.name}'),content:field(x,'Harga pasar/unit (WL)',number:true),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Batal')),FilledButton(onPressed:(){store.updateMarket(i,parseMoney(x.text));Navigator.pop(d);},child:const Text('Simpan'))]));},child:const Text('Ubah harga pasar')),
    ]),
  ])))),
 ]));
}
Widget field(TextEditingController c,String label,{bool number=false})=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:c,keyboardType:number?TextInputType.number:TextInputType.text,decoration:InputDecoration(labelText:label)));
class ScaffoldLike extends StatelessWidget{final String title;final Widget child;final Widget? action;const ScaffoldLike({super.key,required this.title,required this.child,this.action});@override Widget build(BuildContext c)=>Column(children:[Padding(padding:const EdgeInsets.fromLTRB(18,16,8,8),child:Row(children:[Expanded(child:Text(title,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold))),?action])),Expanded(child:child)]);}

class Transactions extends StatefulWidget{final Store store;const Transactions({super.key,required this.store});@override State<Transactions> createState()=>_TransactionsState();}
class _TransactionsState extends State<Transactions>{
 String type='Beli';
 Future<void> add()async{final n=TextEditingController(),q=TextEditingController(text:'1'),p=TextEditingController(),note=TextEditingController();
 await showDialog(context:context,builder:(d)=>StatefulBuilder(builder:(d,setD)=>AlertDialog(title:const Text('Catat transaksi'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
  DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Jenis transaksi'),items:const [DropdownMenuItem(value:'Beli',child:Text('Beli item')),DropdownMenuItem(value:'Jual',child:Text('Jual item'))],onChanged:(v)=>setD(()=>type=v!)),
  field(n,'Nama item'),field(q,'Jumlah',number:true),field(p,'Harga per item (WL)',number:true),field(note,'Catatan (opsional)')
 ])),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Batal')),FilledButton(onPressed:(){final err=type=='Beli'?widget.store.buy(n.text.trim(),parseMoney(q.text),parseMoney(p.text),note.text):widget.store.sell(n.text.trim(),parseMoney(q.text),parseMoney(p.text),note.text);if(err.isNotEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(err)));return;}Navigator.pop(d);},child:const Text('Simpan'))])));}
 @override Widget build(BuildContext context)=>ScaffoldLike(title:'Transaksi',action:IconButton(onPressed:add,icon:const Icon(Icons.add_circle,color:accent)),child:ListView(padding:const EdgeInsets.all(14),children:[
  Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Saldo wallet saat ini',style:TextStyle(color:Colors.white60)),Text(fmt(widget.store.wallet),style:const TextStyle(fontSize:24,color:green,fontWeight:FontWeight.bold)),const SizedBox(height:8),OutlinedButton.icon(onPressed:()=>_wallet(),icon:const Icon(Icons.edit),label:const Text('Atur saldo awal / koreksi wallet'))]))),
  if(widget.store.txs.isEmpty)const Padding(padding:EdgeInsets.all(20),child:Text('Belum ada transaksi.')),
  ...widget.store.txs.map((t)=>Card(child:ListTile(title:Text('${t.type} • ${t.item}'),subtitle:Text('${DateFormat('dd MMM yyyy, HH:mm').format(t.date)} • ${t.qty} × ${fmt(t.unitPrice)}${t.type == 'Jual' ? '\nProfit: ${fmt(t.profit)}' : '\nTotal modal: ${fmt(t.qty*t.unitPrice)}'}${t.note.isEmpty?'':'\n${t.note}'}'),isThreeLine:t.note.isNotEmpty,trailing:Text(t.type=='Jual'?'+${fmt(t.qty*t.unitPrice)}':'-${fmt(t.qty*t.unitPrice)}',style:TextStyle(color:t.type=='Jual'?green:red,fontWeight:FontWeight.bold))))),
 ]));
 Future<void> _wallet()async{final x=TextEditingController(text:'${widget.store.wallet}');await showDialog(context:context,builder:(d)=>AlertDialog(title:const Text('Atur saldo wallet (WL)'),content:field(x,'Saldo dalam WL',number:true),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Batal')),FilledButton(onPressed:(){widget.store.addWallet(parseMoney(x.text));Navigator.pop(d);},child:const Text('Simpan'))]));}
}

class Reports extends StatefulWidget{final Store store;const Reports({super.key,required this.store});@override State<Reports> createState()=>_ReportsState();}
class _ReportsState extends State<Reports>{
 String range='Hari ini';
 @override Widget build(BuildContext context){
  final now=DateTime.now();DateTime start,end;
  if(range=='Hari ini'){start=DateTime(now.year,now.month,now.day);end=start.add(const Duration(days:1));}
  else if(range=='Minggu ini'){start=DateTime(now.year,now.month,now.day).subtract(Duration(days:now.weekday-1));end=start.add(const Duration(days:7));}
  else{start=DateTime(now.year,now.month,1);end=DateTime(now.year,now.month+1,1);}
  final profit=widget.store.profitFor(start,end);
  return ScaffoldLike(title:'Laporan profit',child:ListView(padding:const EdgeInsets.all(16),children:[
   SegmentedButton<String>(segments:const [ButtonSegment(value:'Hari ini',label:Text('Harian')),ButtonSegment(value:'Minggu ini',label:Text('Mingguan')),ButtonSegment(value:'Bulan ini',label:Text('Bulanan'))],selected:{range},onSelectionChanged:(v)=>setState(()=>range=v.first)),
   const SizedBox(height:14),Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('PROFIT $range'.toUpperCase(),style:const TextStyle(color:Colors.white60)),const SizedBox(height:8),Text(fmt(profit),style:TextStyle(fontSize:28,fontWeight:FontWeight.bold,color:profit>=0?green:red)),const Text('Berdasarkan transaksi jual pada periode terpilih.',style:TextStyle(color:Colors.white54,fontSize:12))]))),
   const SizedBox(height:10),metric('Profit terealisasi total',fmt(widget.store.realizedProfit),Icons.check_circle,green),metric('Estimasi profit inventaris',fmt(widget.store.unrealizedProfit),Icons.inventory,accent),metric('Total aset saat ini',fmt(widget.store.assetValue),Icons.account_balance,green),
   const SizedBox(height:12),const Text('Catatan: profit periode dihitung dari penjualan yang dicatat. Perubahan harga inventaris dihitung sebagai estimasi profit belum terealisasi, bukan pemasukan tunai.')
  ]));
 }
}
