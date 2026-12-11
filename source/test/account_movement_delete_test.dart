import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:amartaka/database/db_helper.dart';
import 'package:amartaka/finance/portfolio.dart';

Record account(int amount)=>{'kind':'bank','title':'IBBL','institution':'','reference':'','subtype':'','note':'','amount_minor':amount,'value_minor':0,'rate_bps':0,'months_paid':0,'active':1,'start':'2026-01-01T00:00:00.000','end':'2027-01-01T00:00:00.000'};
Record movement(int id,String type,int amount,{int? target})=>{'account_id':id,'target_id':target,'type':type,'amount_minor':amount,'date':'2026-11-08T00:00:00.000','note':'repayment'};
void main(){
  sqfliteFfiInit();
  late Database db;
  late PortfolioStore store;
  setUp(()async{db=await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);await DbHelper.create(db,4);store=PortfolioStore(db);});
  tearDown(()async=>db.close());
  test('Removing withdrawal restores 91500 without deleting income',()async{
    final id=await store.save(account(0));
    await db.insert('transactions',{'account_id':id,'amount_minor':9150000,'type':'income','category':'Freelance','note':'','date':'2026-11-05T00:00:00.000'});
    await store.move(movement(id,'withdraw',3000000));
    var p=await store.read();expect(p.total('bank'),6150000);
    await store.deleteMovement(number(p.movements.single,'id'));
    p=await store.read();expect(p.total('bank'),9150000);expect(p.transactions.length,1);
    await store.delete(id,detachTransactions:true);
    expect(await db.query('holdings'),isEmpty);
    final income=(await db.query('transactions')).single;
    expect(income['account_id'],isNull);expect(income['amount_minor'],9150000);
  });
  test('Unsafe deposit removal rolls back',()async{
    final id=await store.save(account(0));
    await store.move(movement(id,'deposit',10000));
    final deposit=number((await store.read()).movements.single,'id');
    await store.move(movement(id,'withdraw',8000));
    await expectLater(store.deleteMovement(deposit),throwsFormatException);
    final p=await store.read();expect(p.movements.length,2);expect(p.total('bank'),2000);
  });
  test('Transfer removal reverses both sides and keeps total',()async{
    final a=await store.save(account(10000)),b=await store.save(account(0));
    await store.move(movement(a,'transfer',3000,target:b));
    await store.deleteMovement(number((await store.read()).movements.single,'id'));
    final p=await store.read();expect(p.balance(p.holdings.firstWhere((r)=>r['id']==a)),10000);
    expect(p.balance(p.holdings.firstWhere((r)=>r['id']==b)),0);
    expect(p.total('bank'),10000);
  });
  test('Account deletion cannot silently erase remaining movements',()async{
    final id=await store.save(account(10000));await store.move(movement(id,'withdraw',2000));
    await expectLater(store.delete(id,detachTransactions:true),throwsFormatException);
    expect((await store.read()).holdings.length,1);
    expect((await store.read()).movements.length,1);
  });
}
