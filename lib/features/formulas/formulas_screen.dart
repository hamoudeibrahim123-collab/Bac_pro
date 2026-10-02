import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'formulas_repository.dart';

class FormulasScreen extends ConsumerWidget {
  const FormulasScreen({super.key});
  Future<void> _edit(BuildContext context,WidgetRef ref,{int? id,String? name,String? expression,String? description}) async{
    final n=TextEditingController(text:name??''),e=TextEditingController(text:expression??''),d=TextEditingController(text:description??'');
    final ok=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(title:Text(id==null?'قانون جديد':'تعديل القانون'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:n,decoration:const InputDecoration(labelText:'اسم القانون')),
        TextField(controller:e,decoration:const InputDecoration(labelText:'الصيغة')),
        TextField(controller:d,decoration:const InputDecoration(labelText:'شرح مختصر'))]),
      actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('حفظ'))]));
    final nameV=n.text.trim(),expr=e.text.trim(),desc=d.text.trim();n.dispose();e.dispose();d.dispose();if(ok!=true)return;
    try{await ref.read(formulasRepositoryProvider).save(id:id,name:nameV,expression:expr,description:desc.isEmpty?null:desc);}
    catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حفظ القانون: $e')));}
  }
  @override Widget build(BuildContext context,WidgetRef ref){
    final formulas=ref.watch(formulasProvider);
    return Scaffold(appBar:AppBar(title:const Text('القوانين والصيغ')),
      floatingActionButton:FloatingActionButton.extended(onPressed:()=>_edit(context,ref),icon:const Icon(Icons.add),label:const Text('قانون')),
      body:formulas.when(loading:()=>const Center(child:CircularProgressIndicator()),error:(e,_)=>Center(child:Text('تعذر تحميل القوانين: $e')),
        data:(items)=>items.isEmpty?const Center(child:Text('لا توجد قوانين بعد.')):ListView.separated(
          padding:const EdgeInsets.all(16),itemCount:items.length,separatorBuilder:(_,__)=>const SizedBox(height:8),
          itemBuilder:(_,i){final f=items[i];return Card(child:ListTile(title:Text(f.name),
            subtitle:Text(f.expression+(f.description==null?'':'\n'+f.description!)),
            onTap:()=>_edit(context,ref,id:f.id,name:f.name,expression:f.expression,description:f.description),
            trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:() async { try { await ref.read(formulasRepositoryProvider).delete(f.id); } catch(e) { if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حذف القانون: $e'))); } })));})));
  }
}
