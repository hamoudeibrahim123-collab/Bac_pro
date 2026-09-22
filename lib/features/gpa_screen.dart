import 'package:flutter/material.dart';

class GPAScreen extends StatefulWidget { const GPAScreen({super.key}); @override State<GPAScreen> createState()=>_GPAScreenState(); }
class _GPAScreenState extends State<GPAScreen> {
 final rows=<_RowData>[_RowData()];
 double? get average { final values=rows.map((r){final s=double.tryParse(r.score.text.replaceAll(',','.'));final m=double.tryParse(r.max.text.replaceAll(',','.'));if(s==null||m==null||m<=0)return null;return s/m*100;}).whereType<double>().toList(); if(values.isEmpty)return null;return values.reduce((a,b)=>a+b)/values.length; }
 @override void dispose(){for(final r in rows)r.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('حاسبة المعدل')),body:ListView(padding:const EdgeInsets.all(16),children:[
 const Text('الخانات الفارغة لا تدخل بالحساب.'),const SizedBox(height:12),
 ...rows.asMap().entries.map((e)=>Card(child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[Expanded(child:TextField(controller:e.value.name,decoration:const InputDecoration(labelText:'المادة'))),const SizedBox(width:8),SizedBox(width:75,child:TextField(controller:e.value.score,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'علامتي'))),const SizedBox(width:8),SizedBox(width:75,child:TextField(controller:e.value.max,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'العظمى')))]))),
 Row(children:[OutlinedButton.icon(onPressed:()=>setState(()=>rows.add(_RowData())),icon:const Icon(Icons.add),label:const Text('مادة')),const SizedBox(width:8),FilledButton(onPressed:()=>setState((){}),child:const Text('احسب'))]),
 const SizedBox(height:20),
 if(average!=null)Card(child:Padding(padding:const EdgeInsets.all(20),child:Text('المتوسط الحالي: \${average!.toStringAsFixed(2)}%',style:Theme.of(context).textTheme.headlineSmall)))
 ]));
}
class _RowData { final name=TextEditingController();final score=TextEditingController();final max=TextEditingController(text:'100');void dispose(){name.dispose();score.dispose();max.dispose();} }