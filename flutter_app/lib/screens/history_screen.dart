import 'package:flutter/material.dart';
import '../models/plant.dart';
class HistoryScreen extends StatelessWidget {
  final List<WaterEvent> events;
  const HistoryScreen({super.key,required this.events});
  @override Widget build(BuildContext context){
    final colors=Theme.of(context).colorScheme;
    return Scaffold(body:ListView(padding:const EdgeInsets.fromLTRB(20,14,20,24),children:[
      Text('Watering history',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:5),Text('${events.length} event(s) saved on the Raspberry Pi',style:TextStyle(color:colors.onSurfaceVariant)),
      const SizedBox(height:18),
      if(events.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(22),child:Column(children:[
        Icon(Icons.water_drop_outlined,size:42),SizedBox(height:10),Text('No watering events yet'),
        SizedBox(height:5),Text('Water a plant from the dashboard to create a record.')]))),
      for(final e in events)Card(child:ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:10),
        leading:CircleAvatar(backgroundColor:colors.primaryContainer,
          child:Icon(Icons.water_drop_outlined,color:colors.primary)),
        title:Text(e.plantName,style:const TextStyle(fontWeight:FontWeight.w800)),
        subtitle:Text('${e.source}\n${e.when.toLocal().toString().split('.').first}'),isThreeLine:true,
        trailing:Text(e.simulated?'Demo':'${e.amountMl} mL',style:TextStyle(fontWeight:FontWeight.bold,color:colors.primary)))),
    ]));
  }
}
