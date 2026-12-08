import 'package:flutter/widgets.dart';

/// Two-language strings without a code generator: the app ships English and Russian.
String tr(BuildContext context, String en, String ru) =>
    Localizations.localeOf(context).languageCode == 'ru' ? ru : en;
