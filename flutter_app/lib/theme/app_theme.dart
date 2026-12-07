import 'package:flutter/material.dart';
class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);
  static ThemeData _build(Brightness brightness){
    final dark=brightness==Brightness.dark;
    final scheme=ColorScheme.fromSeed(seedColor:const Color(0xFF318B64),brightness:brightness);
    return ThemeData(
      useMaterial3:true,brightness:brightness,colorScheme:scheme,
      scaffoldBackgroundColor:dark?const Color(0xFF101815):const Color(0xFFF5F8F5),
      appBarTheme:AppBarTheme(backgroundColor:dark?const Color(0xFF101815):const Color(0xFFF5F8F5),
        scrolledUnderElevation:0,centerTitle:false),
      cardTheme:CardThemeData(color:dark?const Color(0xFF1B2923):Colors.white,
        elevation:0,margin:const EdgeInsets.symmetric(vertical:7),
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22),
          side:BorderSide(color:dark?const Color(0xFF2D4035):const Color(0xFFE4ECE6)))),
      inputDecorationTheme:InputDecorationTheme(filled:true,
        fillColor:dark?const Color(0xFF1B2923):Colors.white,
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(15),borderSide:BorderSide.none),
        contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:16)),
      filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(
        padding:const EdgeInsets.symmetric(horizontal:20,vertical:15),
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15)))),
      outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(
        padding:const EdgeInsets.symmetric(horizontal:18,vertical:14),
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15)))),
      navigationBarTheme:NavigationBarThemeData(
        backgroundColor:dark?const Color(0xFF17221C):Colors.white,
        indicatorColor:dark?const Color(0xFF294C39):const Color(0xFFD9F1E2),
        labelTextStyle:WidgetStateProperty.all(const TextStyle(fontSize:11,fontWeight:FontWeight.w600))),
    );
  }
}
