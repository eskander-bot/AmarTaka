import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../services/category_service.dart';
import '../utils/formatters.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});
  @override State<CategoriesScreen> createState()=>_CategoriesScreenState();
}
class _CategoriesScreenState extends State<CategoriesScreen> {
  List<Map<String,Object?>> _rows=[];
  String _type='expense';bool _busy=false;
  @override void initState(){super.initState();_run(_load);}
  Future<void> _load() async {
    final rows=await (await DbHelper.instance.db).query('categories',orderBy:'id');
    if(mounted)setState(()=>_rows=rows);
  }
  Future<void> _run(Future<void> Function() f) async {
    if(_busy)return;setState(()=>_busy=true);
    try{await f();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e is FormatException?e.message:'কাজটি হয়নি। আবার চেষ্টা করুন।')));}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _rename(Map<String,Object?> r) async {
    final c=TextEditingController(text:categoryLabel(r['name'] as String));
    final name=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('ক্যাটাগরি সম্পাদনা'),content:TextField(controller:c,maxLength:60,decoration:const InputDecoration(labelText:'নাম')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('বাদ দিন')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text),child:const Text('সংরক্ষণ'))]));
    if(name==null)return;
    await CategoryService(await DbHelper.instance.db).rename(r['id'] as int,name);await _load();
  }
  Future<void> _remove(Map<String,Object?> r) async {
    final choices=_rows.where((x)=>x['type']==r['type']&&x['id']!=r['id']).toList();
    if(choices.isEmpty)throw const FormatException('শেষ ক্যাটাগরি মোছা যাবে না। আগে আরেকটি যোগ করুন।');
    int target=choices.first['id'] as int;
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('ক্যাটাগরি মুছবেন?'),content:Column(mainAxisSize:MainAxisSize.min,children:[const Text('লেনদেন মুছবে না। পুরোনো হিসাব, শর্টকাট ও মাসিক নিয়ম নিচের ক্যাটাগরিতে যাবে। একই মাসের ক্যাটাগরি বাজেট যোগ হবে।'),DropdownButtonFormField<int>(initialValue:target,isExpanded:true,items:choices.map((x)=>DropdownMenuItem(value:x['id'] as int,child:Text(categoryLabel(x['name'] as String)))).toList(),onChanged:(v){if(v!=null)target=v;})]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('বাদ দিন')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('মুছুন'))]));
    if(yes!=true)return;
    await CategoryService(await DbHelper.instance.db).remove(r['id'] as int,replacementId:target);await _load();
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('ক্যাটাগরি পরিচালনা')),body:ListView(padding:const EdgeInsets.all(18),children:[
    if(_busy)const LinearProgressIndicator(),
    SegmentedButton<String>(segments:const [ButtonSegment(value:'expense',label:Text('ব্যয়')),ButtonSegment(value:'income',label:Text('আয়'))],selected:{_type},onSelectionChanged:_busy?null:(v)=>setState(()=>_type=v.first)),
    const SizedBox(height:12),const Text('নাম বদলালে আগের হিসাবেও নতুন নাম দেখাবে।'),
    ..._rows.where((r)=>r['type']==_type).map((r)=>Card(child:ListTile(title:Text(categoryLabel(r['name'] as String)),trailing:Wrap(children:[IconButton(tooltip:'সম্পাদনা',onPressed:_busy?null:()=>_run(()=>_rename(r)),icon:const Icon(Icons.edit_outlined)),IconButton(tooltip:'মুছুন',onPressed:_busy?null:()=>_run(()=>_remove(r)),icon:const Icon(Icons.delete_outline))])))),
  ]));
}
