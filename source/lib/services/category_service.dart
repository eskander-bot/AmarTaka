import 'package:sqflite/sqflite.dart';
import '../utils/formatters.dart';

class CategoryService {
  final Database db;
  CategoryService(this.db);
  Future<void> rename(int id,String name) async {
    name=name.trim();
    if(name.isEmpty || name.length>60)throw const FormatException('১–৬০ অক্ষরের নাম দিন।');
    await db.transaction((d)async{
      final rows=await d.query('categories',where:'id=?',whereArgs:[id]);
      if(rows.isEmpty)throw const FormatException('ক্যাটাগরি পাওয়া যায়নি।');
      final old=rows.first;
      if(old['name']==name)return;
      if((await d.query('categories',where:'name=? AND type=?',whereArgs:[name,old['type']])).isNotEmpty)throw const FormatException('এই নামের ক্যাটাগরি আছে। অন্য নাম দিন।');
      await _replace(d,old['name'] as String,name,old['type'] as String);
      await d.update('categories',{'name':name},where:'id=?',whereArgs:[id]);
    });
  }
  Future<void> remove(int id,{int? replacementId}) async {
    await db.transaction((d)async{
      final rows=await d.query('categories',where:'id=?',whereArgs:[id]);
      if(rows.isEmpty)throw const FormatException('ক্যাটাগরি পাওয়া যায়নি।');
      final old=rows.first;
      final replacements=await d.query('categories',where:'id=? AND type=? AND id<>?',whereArgs:[replacementId,old['type'],id]);
      if(replacements.isEmpty)throw const FormatException('একই ধরনের অন্য ক্যাটাগরি বাছুন। শেষ ক্যাটাগরি মোছা যাবে না।');
      await _replace(d,old['name'] as String,replacements.first['name'] as String,old['type'] as String);
      await d.delete('categories',where:'id=?',whereArgs:[id]);
    });
  }
  Future<void> _replace(DatabaseExecutor d,String old,String name,String type) async {
    for(final table in ['transactions','quick_entries','recurring']) {
      await d.update(table,{'category':name},where:'category=? AND type=?',whereArgs:[old,type]);
    }
    if(type!='expense')return;
    final budgets=await d.query('category_budgets',where:'category=?',whereArgs:[old]);
    for(final b in budgets) {
      final matches=await d.query('category_budgets',where:'category=? AND month=?',whereArgs:[name,b['month']]);
      if(matches.isEmpty){await d.update('category_budgets',{'category':name},where:'id=?',whereArgs:[b['id']]);}
      else {
        final total=(b['amount_minor'] as int)+(matches.first['amount_minor'] as int);
        if(total>maxMinor)throw const FormatException('একত্রিত বাজেট সীমা ছাড়িয়েছে। আগে বাজেট কমান।');
        await d.update('category_budgets',{'amount_minor':total},where:'id=?',whereArgs:[matches.first['id']]);
        await d.delete('category_budgets',where:'id=?',whereArgs:[b['id']]);
      }
    }
  }
}
