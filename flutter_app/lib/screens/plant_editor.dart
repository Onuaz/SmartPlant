import 'package:flutter/material.dart';
import '../models/plant.dart';

class PlantEditor extends StatefulWidget {
  final Plant? plant;
  const PlantEditor({super.key,this.plant});
  @override State<PlantEditor> createState()=>_PlantEditorState();
}
class _PlantEditorState extends State<PlantEditor> {
  final keyForm=GlobalKey<FormState>();
  late final TextEditingController name,threshold,amount,interval;
  bool autoEnabled = false;
  @override void initState(){
    super.initState();
    autoEnabled = widget.plant?.autoEnabled ?? false;
    name=TextEditingController(text:widget.plant?.name??'');
    threshold=TextEditingController(text:'${widget.plant?.threshold??35}');
    amount=TextEditingController(text:'${widget.plant?.waterMl??30}');
    interval=TextEditingController(text:'${widget.plant?.intervalDays??3}');
  }
  @override void dispose(){
    name.dispose();threshold.dispose();amount.dispose();interval.dispose();
    super.dispose();
  }
  String? validateNumber(String? value,int min,int max){
    final n=int.tryParse(value??'');
    return n==null||n<min||n>max?'Enter a number from $min to $max':null;
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.plant==null?'Add plant':'Edit plant')),
    body:Form(key:keyForm,child:ListView(padding:const EdgeInsets.all(20),children:[
      TextFormField(controller:name,decoration:const InputDecoration(
        labelText:'Plant name',border:OutlineInputBorder()),
        validator:(v)=>v==null||v.trim().isEmpty?'Enter a name':null),
      const SizedBox(height:16),
      TextFormField(controller:threshold,keyboardType:TextInputType.number,
        decoration:const InputDecoration(labelText:'Low moisture alert (%)',
          border:OutlineInputBorder()),validator:(v)=>validateNumber(v,0,100)),
      const SizedBox(height:16),
      TextFormField(controller:amount,keyboardType:TextInputType.number,
        decoration:const InputDecoration(labelText:'Water amount (mL)',
          border:OutlineInputBorder()),validator:(v)=>validateNumber(v,1,500)),
      const SizedBox(height:16),
      TextFormField(controller:interval,keyboardType:TextInputType.number,
        decoration:const InputDecoration(labelText:'Watering interval (days)',
          border:OutlineInputBorder()),validator:(v)=>validateNumber(v,1,60)),
      const SizedBox(height:12),
      SwitchListTile(
        title: const Text('Automatic watering'),
        subtitle: const Text('Checks the moisture threshold on the Raspberry Pi'),
        value: autoEnabled,
        onChanged: (value) => setState(() => autoEnabled = value),
      ),
      const SizedBox(height:20),
      FilledButton(onPressed:(){
        if(!keyForm.currentState!.validate())return;
        Navigator.of(context).pop(Plant(
          id:widget.plant?.id??DateTime.now().microsecondsSinceEpoch.toRadixString(36),
          name:name.text.trim(),threshold:int.parse(threshold.text),
          waterMl:int.parse(amount.text),intervalDays:int.parse(interval.text),
          moisture:widget.plant?.moisture??65,
          autoEnabled:autoEnabled,physical:widget.plant?.physical??false,
          lastWatered:widget.plant?.lastWatered));
      },child:const Text('Save plant')),
    ])),
  );
}
