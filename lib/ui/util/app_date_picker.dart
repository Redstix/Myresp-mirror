import 'package:flutter/material.dart';

import 'app_localizations.dart';

Future<DateTime?> showChineseDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  return showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    helpText: '选择日期',
    cancelText: '取消',
    confirmText: '确定',
    builder: (context, child) {
      if (child == null) return const SizedBox.shrink();
      return Localizations.override(
        context: context,
        locale: appLocale,
        delegates: appLocalizationsDelegates,
        child: child,
      );
    },
  );
}
