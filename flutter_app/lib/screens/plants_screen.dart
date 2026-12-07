import 'package:flutter/material.dart';
import '../models/plant.dart';
class PlantsScreen extends StatelessWidget {
  final List<Plant> plants;
  final VoidCallback onAdd;
  final ValueChanged<Plant> onEdit,onDelete;
  const PlantsScreen({super.key,required this.plants,required this.onAdd,required this.onEdit,required this.onDelete});
  @override Widget build(BuildContext context){
    final colors=Theme.of(context).colorScheme;
    return Scaffold(body:ListView(padding:const EdgeInsets.fromLTRB(20,14,20,24),children:[
      Text('My plants',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:5),Text('Keep your garden organized.',style:TextStyle(color:colors.onSurfaceVariant)),
      const SizedBox(height:18),FilledButton.icon(onPressed:onAdd,icon:const Icon(Icons.add),label:const Text('Add a plant')),
      const SizedBox(height:15),if(plants.isEmpty)const Card(child:ListTile(title:Text('No plants yet'))),
      for(final p in plants)Card(child:ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:10),
        leading:CircleAvatar(backgroundColor:colors.primaryContainer,child:Icon(Icons.spa,color:colors.primary)),
        title:Text(p.name,style:const TextStyle(fontWeight:FontWeight.w800)),
        subtitle:Padding(padding:const EdgeInsets.only(top:5),child:Text(
          '${p.waterMl} mL • Every ${p.intervalDays} day(s)\nMoisture alert: ${p.threshold}%')),
        isThreeLine:true,onTap:()=>onEdit(p),trailing:PopupMenuButton<String>(
          onSelected:(v){if(v=='edit')onEdit(p);if(v=='delete')onDelete(p);},
          itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit plant')),
            PopupMenuItem(value:'delete',child:Text('Delete plant'))]))),
      const SizedBox(height:12),Text('Historical watering records remain after a plant is removed.',
        style:TextStyle(fontSize:12,color:colors.onSurfaceVariant)),
    ]));
  }
}
