import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const appLocale = Locale('zh', 'CN');
const appSupportedLocales = <Locale>[appLocale];

const appLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  GlobalMaterialLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];
