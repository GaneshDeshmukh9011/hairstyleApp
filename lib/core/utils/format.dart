import 'package:intl/intl.dart';

final rupee = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final rupee2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final dateTimeFmt = DateFormat('EEE d MMM, h:mm a');
final dateFmt = DateFormat('EEE d MMM yyyy');
final timeFmt = DateFormat('h:mm a');

String money(double v) => v == v.roundToDouble() ? rupee.format(v) : rupee2.format(v);
