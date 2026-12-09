/// Generated Apply backup name: `YYYY-MM-DD h:mm AM/PM Warlock Equipped`.
///
/// Local time. Month, day, and minutes are zero-padded; hour is not.
String formatApplyBackupBuildName(DateTime localTime) {
  final y = localTime.year.toString().padLeft(4, '0');
  final mo = localTime.month.toString().padLeft(2, '0');
  final d = localTime.day.toString().padLeft(2, '0');
  final hour24 = localTime.hour;
  final isPm = hour24 >= 12;
  var hour12 = hour24 % 12;
  if (hour12 == 0) hour12 = 12;
  final minute = localTime.minute.toString().padLeft(2, '0');
  final period = isPm ? 'PM' : 'AM';
  return '$y-$mo-$d $hour12:$minute $period Warlock Equipped';
}
