import 'package:flutter/services.dart';

class SmartDateFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue newVal,
  ) {
    if (old.text.length > newVal.text.length) return newVal;

    final clean = newVal.text.replaceAll(RegExp(r'[^0-9]'), '');
    String out = '';

    for (int i = 0; i < clean.length; i++) {
      out += clean[i];

      if ((i == 1 || i == 3) && i != clean.length - 1) {
        out += '/';
      }

      if (out.length >= 10) break;
    }

    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

class SmartTimeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue newVal,
  ) {
    if (old.text.length > newVal.text.length) return newVal;

    final clean = newVal.text.replaceAll(RegExp(r'[^0-9]'), '');
    String out = '';

    for (int i = 0; i < clean.length; i++) {
      if (i == 0 && int.parse(clean[i]) > 2) {
        out += '0${clean[i]}:';
      } else if (i == 1) {
        out += '${clean[i]}:';
      } else if (i == 2 && int.parse(clean[i]) > 5) {
        out += '0${clean[i]}';
      } else {
        out += clean[i];
      }

      if (out.length >= 5) break;
    }

    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}