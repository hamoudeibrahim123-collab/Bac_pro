import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'notes_repository.dart';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});
  Future<void> _edit(BuildContext context, WidgetRef ref, {int? id, String? title, String? content}) async {
    final titleC=TextEditingController(text:title??''), contentC=TextEditingController(text:content??'');
    final ok=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(
      title:Text(id==null?'ملاحظة جديدة':'تعديل الملاحظة'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:titleC,decoration:const InputDecoration(labelText:'العنوان')),
        TextField(controller:contentC,minLines:4,maxLines:8,decoration:const InputDecoration(labelText:'المحتوى')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('إلغاء')),
        FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('حفظ'))]));
    final t=titleC.text.trim(), c=contentC.text.trim(); titleC.dispose(); contentC.dispose();
    if(ok!=true)return;
    try{await ref.read(notesRepositoryProvider).save(id:id,title:t,content:c);}
    catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حفظ الملاحظة: $e')));}
  }
  @override Widget build(BuildContext context,WidgetRef ref){
    final notes=ref.watch(notesProvider);
    return Scaffold(appBar:AppBar(title:const Text('ملاحظاتي')),
      floatingActionButton:FloatingActionButton.extended(onPressed:()=>_edit(context,ref),icon:const Icon(Icons.add),label:const Text('ملاحظة')),
      body:notes.when(loading:()=>const Center(child:CircularProgressIndicator()),error:(e,_)=>Center(child:Text('تعذر تحميل الملاحظات: $e')),
        data:(items)=>items.isEmpty?const Center(child:Text('لا توجد ملاحظات بعد.')):ListView.separated(
          padding:const EdgeInsets.all(16),itemCount:items.length,separatorBuilder:(_,__)=>const SizedBox(height:8),
          itemBuilder:(_,i){final n=items[i];return Card(child:ListTile(title:Text(n.title),subtitle:Text(n.content,maxLines:3,overflow:TextOverflow.ellipsis),
            onTap:()=>_edit(context,ref,id:n.id,title:n.title,content:n.content),
            trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:() async { try { await ref.read(notesRepositoryProvider).delete(n.id); } catch(e) { if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حذف الملاحظة: $e'))); } })));})));
  }
}
