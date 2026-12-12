import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:amartaka/models/transaction.dart';
import 'package:amartaka/finance/portfolio.dart';
import 'package:amartaka/screens/home_screen.dart';
import 'package:amartaka/theme/app_theme.dart';
import 'package:amartaka/widgets/home_cards.dart';

void main() {
  testWidgets('Dashboard isolates months and returns to current month', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900,1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    final current = DateTime(now.year,now.month,1);
    final previous = DateTime(now.year,now.month-1,1);
    final next = DateTime(now.year,now.month+1,1);
    final data = LedgerOverview(portfolio:const Portfolio(holdings:[
      {'id':1,'kind':'cash','title':'Home','amount_minor':70000},
      {'id':2,'kind':'cash','title':'bKash','amount_minor':1127500},
      {'id':3,'kind':'bank','title':'IBBL','amount_minor':9150000},
    ]),transactions:[
      Txn(id:1,amountMinor:7000000,category:'Salary',note:'',date:previous,type:TxnType.income),
      Txn(id:2,amountMinor:2000000,category:'Salary',note:'',date:current,type:TxnType.income),
      Txn(id:3,amountMinor:2500000,category:'Bills',note:'',date:current,type:TxnType.expense),
      Txn(id:4,amountMinor:9000000,category:'Salary',note:'',date:next,type:TxnType.income),
    ]);
    await tester.pumpWidget(MaterialApp(theme:AppTheme.light,home:HomeScreen(loadData:(_) async => data)));
    await tester.pumpAndSettle();
    DashboardBalanceCard card() => tester.widget<DashboardBalanceCard>(find.byType(DashboardBalanceCard));
    expect(card().income,2000000);
    expect(card().expense,2500000);
    expect(card().balance,10347500);
    expect(card().income-card().expense,-500000);
    await tester.tap(find.byTooltip('আগের মাস'));
    await tester.pumpAndSettle();
    expect(card().balance,10347500);
    expect(card().income,7000000);
    await tester.tap(find.byTooltip('আগের মাস'));
    await tester.pumpAndSettle();
    expect(card().balance,10347500);
    expect(card().income,0);
    expect(card().expense,0);
    await tester.tap(find.text('চলতি মাস'));
    await tester.pumpAndSettle();
    expect(card().balance,10347500);
    expect(card().income-card().expense,-500000);
    expect(tester.takeException(),isNull);
  });
}
