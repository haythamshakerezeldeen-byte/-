import 'package:flutter/material.dart';
import 'db.dart';

typedef Row_ = Map<String, Object?>;
String day(DateTime d) => d.toIso8601String().substring(0, 10);
Future<DateTime?> pickDate(BuildContext c) => showDatePicker(context: c, initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));

const clientFields = {'name': 'الاسم الكامل', 'nationalId': 'الرقم القومي', 'phone': 'الهاتف', 'address': 'العنوان', 'poa': 'بيانات التوكيل'};
const caseFields = {'caseNo': 'رقم الدعوى', 'year': 'السنة القضائية', 'fileNo': 'رقم الملف', 'category': 'نوع القضية', 'court': 'المحكمة', 'circuit': 'الدائرة', 'opponent': 'الخصم', 'subject': 'الموضوع', 'status': 'الحالة'};

class Form_ extends StatefulWidget {
  final String title, table, required;
  final Map<String, String> fields;
  final Row_? row;
  final Row_ extra;
  const Form_(this.title, this.table, this.required, this.fields, {super.key, this.row, this.extra = const {}});
  @override State<Form_> createState() => _Form();
}
class _Form extends State<Form_> {
  late final c = {for (final k in widget.fields.keys) k: TextEditingController(text: '${widget.row?[k] ?? ''}')};
  Future<void> save() async {
    if (c[widget.required]!.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${widget.fields[widget.required]} مطلوب')));
      return;
    }
    final v = <String, Object?>{for (final e in c.entries) e.key: e.value.text.trim(), ...widget.extra};
    final d = await db();
    widget.row == null ? await d.insert(widget.table, v) : await d.update(widget.table, v, where: 'id=?', whereArgs: [widget.row!['id']]);
    if (mounted) Navigator.pop(context);
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      for (final f in widget.fields.entries) TextField(controller: c[f.key], decoration: InputDecoration(labelText: f.value)),
      const SizedBox(height: 16),
      FilledButton(onPressed: save, child: const Text('حفظ')),
    ]));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override State<Home> createState() => _Home();
}
class _Home extends State<Home> {
  int tab = 0;
  String q = '';
  Future<List<Row_>> load() async {
    final d = await db();
    if (tab == 2) return d.query('clients', orderBy: 'name');
    if (tab == 1) return d.rawQuery('SELECT cases.*, clients.name AS client FROM cases JOIN clients ON clients.id=client_id ORDER BY cases.id DESC');
    return d.rawQuery('SELECT hearings.id AS hid, hearings.date, hearings.decision, cases.*, clients.name AS client FROM hearings JOIN cases ON cases.id=case_id JOIN clients ON clients.id=client_id WHERE date>=? ORDER BY date, court, circuit', [day(DateTime.now())]);
  }
  Future<void> open(Widget w) async { await Navigator.push(context, MaterialPageRoute(builder: (_) => w)); setState(() {}); }

  Future<void> addCase() async {
    final clients = await (await db()).query('clients', orderBy: 'name');
    if (!mounted) return;
    if (clients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أضف موكلاً أولاً')));
      return;
    }
    final id = await showDialog<Object>(context: context, builder: (c) => SimpleDialog(title: const Text('اختر الموكل'), children: [
      for (final x in clients) SimpleDialogOption(onPressed: () => Navigator.pop(c, x['id']), child: Text('${x['name']}'))]));
    if (id != null) open(Form_('قضية جديدة', 'cases', 'caseNo', caseFields, extra: {'client_id': id}));
  }

  Widget tile(Row_ r) {
    if (tab == 2) return ListTile(title: Text('${r['name']}'), subtitle: Text('${r['phone']}'),
      onTap: () => open(Form_('بيانات الموكل', 'clients', 'name', clientFields, row: r)));
    return ListTile(
      title: Text('${r['caseNo']} لسنة ${r['year']} - ${r['client']}'),
      subtitle: Text([if (tab == 0) r['date'], r['court'], r['circuit'], if (tab == 0) r['decision']].where((v) => v != null && v != '').join(' | ')),
      onTap: () => open(CaseFile(r)));
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(['رول الجلسات', 'القضايا', 'الموكلون'][tab])),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(8), child: TextField(onChanged: (v) => setState(() => q = v), decoration: const InputDecoration(hintText: 'بحث', prefixIcon: Icon(Icons.search)))),
      Expanded(child: FutureBuilder<List<Row_>>(key: ValueKey(tab), future: load(), builder: (_, s) {
        if (s.hasError) return Center(child: Text('تعذر فتح البيانات: ${s.error}'));
        final rows = (s.data ?? []).where((r) => r.values.join(' ').contains(q)).toList();
        if (rows.isEmpty) return const Center(child: Text('لا توجد سجلات'));
        return ListView(children: [for (final r in rows) Card(child: tile(r))]);
      })),
    ]),
    floatingActionButton: tab == 0 ? null : FloatingActionButton(
      onPressed: () => tab == 1 ? addCase() : open(const Form_('موكل جديد', 'clients', 'name', clientFields)),
      child: const Icon(Icons.add)),
    bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i), destinations: const [
      NavigationDestination(icon: Icon(Icons.gavel), label: 'الجلسات'),
      NavigationDestination(icon: Icon(Icons.folder), label: 'القضايا'),
      NavigationDestination(icon: Icon(Icons.people), label: 'الموكلون'),
    ]));
}

class CaseFile extends StatefulWidget {
  final Row_ row;
  const CaseFile(this.row, {super.key});
  @override State<CaseFile> createState() => _CaseFile();
}
class _CaseFile extends State<CaseFile> {
  late final id = widget.row['id'];
  Future<List<Row_>> load() async => (await db()).query('hearings', where: 'case_id=?', whereArgs: [id], orderBy: 'date');

  Future<void> add() async {
    final d = await pickDate(context);
    if (d == null) return;
    await (await db()).insert('hearings', {'case_id': id, 'date': day(d)});
    setState(() {});
  }
  Future<void> decide(Row_ h) async {
    var text = '${h['decision'] ?? ''}';
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('قرار الجلسة'),
      content: TextFormField(initialValue: text, onChanged: (v) => text = v, maxLines: 3),
      actions: [TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ'))]));
    if (ok != true || !mounted) return;
    final next = await showDatePicker(context: context, helpText: 'الجلسة القادمة (إلغاء إن لم توجد)', initialDate: DateTime.now(), firstDate: DateTime(2000), lastDate: DateTime(2100));
    await (await db()).transaction((t) async {
      await t.update('hearings', {'decision': text}, where: 'id=?', whereArgs: [h['id']]);
      if (next != null) await t.insert('hearings', {'case_id': id, 'date': day(next)});
    });
    setState(() {});
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('ملف الدعوى ${widget.row['caseNo']}')),
    floatingActionButton: FloatingActionButton.extended(onPressed: add, label: const Text('جلسة'), icon: const Icon(Icons.add)),
    body: FutureBuilder<List<Row_>>(future: load(), builder: (_, s) => ListView(padding: const EdgeInsets.all(12), children: [
      for (final f in caseFields.entries) Text('${f.value}: ${widget.row[f.key] ?? ''}'),
      const Divider(),
      for (final h in s.data ?? <Row_>[]) Card(child: ListTile(title: Text('${h['date']}'), subtitle: Text('${h['decision'] ?? 'لم يُسجل قرار'}'), onTap: () => decide(h))),
    ])));
}
