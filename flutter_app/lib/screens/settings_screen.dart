import 'package:flutter/material.dart';
import '../services/store.dart';
class SettingsScreen extends StatelessWidget {
  final PlantStore store;
  final VoidCallback onLogout;
  const SettingsScreen({super.key,required this.store,required this.onLogout});
  @override Widget build(BuildContext context){
    final colors=Theme.of(context).colorScheme;
    final dry=store.plants.where((p)=>p.isDry).length;
    final due=store.plants.where((p)=>p.due).length;
    return Scaffold(body:ListView(padding:const EdgeInsets.fromLTRB(20,14,20,24),children:[
      Text('Settings',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:6),Text('Make SmartPlant yours',style:TextStyle(color:colors.onSurfaceVariant)),
      const SizedBox(height:20),const _Section('ACCOUNT'),
      Card(child:Column(children:[
        ListTile(leading:const Icon(Icons.account_circle_outlined),title:Text(store.accountName),
          subtitle:const Text('Signed in to Raspberry Pi (token held in memory)'),trailing:const Icon(Icons.chevron_right),
          onTap:()async{
            final controller=TextEditingController(text:store.accountName);
            final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
              title:const Text('Account display name'),content:TextField(controller:controller),actions:[
                TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
                FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:const Text('Save'))]));
            controller.dispose();
            if(value!=null&&value.isNotEmpty){store.accountName=value;store.changed();}
          }),
        const Divider(height:1),ListTile(leading:const Icon(Icons.logout),title:const Text('Log out'),onTap:onLogout),
      ])),
      const SizedBox(height:18),const _Section('APPEARANCE'),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Row(children:[Icon(Icons.palette_outlined),SizedBox(width:10),Text('App theme',style:TextStyle(fontWeight:FontWeight.w700))]),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:SegmentedButton<String>(
          segments:const [ButtonSegment(value:'light',label:Text('Light'),icon:Icon(Icons.light_mode_outlined)),
            ButtonSegment(value:'dark',label:Text('Dark'),icon:Icon(Icons.dark_mode_outlined)),
            ButtonSegment(value:'system',label:Text('System'),icon:Icon(Icons.settings_brightness))],
          selected:{store.appearance},onSelectionChanged:(value){store.appearance=value.first;store.changed();})),
      ]))),
      const SizedBox(height:18),const _Section('NOTIFICATIONS'),
      Card(child:Column(children:[
        SwitchListTile(secondary:const Icon(Icons.notifications_outlined),title:const Text('Enable notifications'),
          subtitle:const Text('Saved preference; device alerts not yet implemented'),
          value:store.notifications,onChanged:(v){store.notifications=v;store.changed();}),
        const Divider(height:1),SwitchListTile(title:const Text('Low soil-moisture alerts'),
          subtitle:const Text('Uses each plant’s alert threshold'),value:store.lowMoistureAlerts,
          onChanged:store.notifications?(v){store.lowMoistureAlerts=v;store.changed();}:null),
        const Divider(height:1),SwitchListTile(title:const Text('Watering reminders'),
          subtitle:const Text('Uses each plant’s watering interval'),value:store.wateringReminders,
          onChanged:store.notifications?(v){store.wateringReminders=v;store.changed();}:null),
      ])),
      const SizedBox(height:18),const _Section('ALERT PREVIEW'),
      Card(child:ListTile(leading:const Icon(Icons.info_outline),
        title:Text(store.notifications?'${store.lowMoistureAlerts?dry:0} dry • ${store.wateringReminders?due:0} due':'Notifications disabled'),
        subtitle:const Text('Preview only. Real notifications will be added with IoT integration.'))),
    ]));
  }
}
class _Section extends StatelessWidget {
  final String label;
  const _Section(this.label);
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(left:4,bottom:5),
    child:Text(label,style:TextStyle(fontSize:12,letterSpacing:1.3,fontWeight:FontWeight.w800,
      color:Theme.of(context).colorScheme.primary)));
}
