import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:amartaka/database/db_helper.dart';
import 'package:amartaka/services/category_service.dart';
import 'package:amartaka/finance/portfolio.dart';
import 'account_movement_delete_test.dart' as fixtures;

void main() {
  sqfliteFfiInit();
  late Database db;
  late CategoryService categories;
  setUp(() async {
    db=await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await DbHelper.create(db,4);
    categories=CategoryService(db);
  });
  tearDown(() async => db.close());
  Future<int> id(String name,String type) async =>
      (await db.query('categories',where:'name=? AND type=?',whereArgs:[name,type])).single['id'] as int;
  Future<void> entry(String type) async {
    await db.insert('transactions',{'amount_minor':70000,'category':'Misc','type':type,'date':'2026-12-08','note':'keep'});
  }
  test('Rename updates linked categories but preserves other type and money',() async {
    await entry('expense');await entry('income');
    await db.insert('quick_entries',{'title':'q','amount_minor':70000,'category':'Misc','type':'expense','note':''});
    await db.insert('recurring',{'title':'r','amount_minor':70000,'category':'Misc','type':'expense','note':'','start':'2026-12-01','next_date':'2027-01-01','enabled':1});
    await db.insert('category_budgets',{'month':'2026-12','category':'Misc','amount_minor':100000});
    await categories.rename(await id('Misc','expense'),'অন্যান্য খরচ');
    final tx=await db.query('transactions',orderBy:'id');
    expect(tx.first['category'],'অন্যান্য খরচ');expect(tx.last['category'],'Misc');
    expect(tx.first['amount_minor'],70000);expect(tx.first['note'],'keep');
    for(final table in ['quick_entries','recurring','category_budgets']) {
      expect((await db.query(table)).single['category'],'অন্যান্য খরচ');
    }
  });
  test('Removal moves history and combines category budgets',() async {
    await entry('expense');
    await db.insert('category_budgets',{'month':'2026-12','category':'Misc','amount_minor':100000});
    await db.insert('category_budgets',{'month':'2026-12','category':'Bills','amount_minor':200000});
    await categories.remove(await id('Misc','expense'),replacementId:await id('Bills','expense'));
    expect((await db.query('transactions')).single['category'],'Bills');
    expect((await db.query('transactions')).single['amount_minor'],70000);
    expect((await db.query('category_budgets')).single['amount_minor'],300000);
  });
  test('Invalid replacement and duplicate rename do not change data',() async {
    await entry('expense');
    final old=await id('Misc','expense');
    await expectLater(categories.rename(old,'Bills'),throwsFormatException);
    await expectLater(categories.remove(old,replacementId:await id('Salary','income')),throwsFormatException);
    expect((await db.query('transactions')).single['category'],'Misc');
    expect(await id('Misc','expense'),old);
  });
  test('700 transfer debits bKash, credits Home, leaves gift income unchanged',() async {
    final store=PortfolioStore(db);
    final source=await store.save({...fixtures.account(0),'kind':'cash','title':'bKash'});
    final target=await store.save({...fixtures.account(0),'kind':'cash','title':'Home'});
    await db.insert('transactions',{'amount_minor':1127500,'category':'Gift','type':'income','date':'2026-12-08','account_id':source,'note':''});
    await store.move(fixtures.movement(source,'transfer',70000,target:target));
    var p=await store.read();
    expect(p.balance(p.holdings.firstWhere((a)=>a['id']==source)),1057500);
    expect(p.balance(p.holdings.firstWhere((a)=>a['id']==target)),70000);
    expect(p.total('cash'),1127500);
    expect(p.transactions.single['amount_minor'],1127500);
    await store.deleteMovement(number(p.movements.single,'id'));
    p=await store.read();
    expect(p.balance(p.holdings.firstWhere((a)=>a['id']==source)),1127500);
    expect(p.balance(p.holdings.firstWhere((a)=>a['id']==target)),0);
  });
}
