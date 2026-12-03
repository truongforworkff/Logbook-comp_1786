import '../data/event_info.dart';

String dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

const _accentGroups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final _accentFold = {
  for (final group in _accentGroups.entries)
    for (final letter in group.value.split('')) letter: group.key,
};
final _accentPattern = RegExp('[${_accentFold.keys.join()}\u0300-\u036f]');

String normalizeSearch(String value) => value
    .trim()
    .toLowerCase()
    .replaceAllMapped(_accentPattern, (match) => _accentFold[match[0]] ?? '');

List<EventInfo> findEvents(
  Iterable<EventInfo> events, {
  String query = '',
  DateTime? date,
  String month = '',
  String category = '',
  Set<String>? saved,
}) {
  final keyword = normalizeSearch(query);
  final selectedDay = date == null ? null : dateKey(date);
  final monthStart = month.isEmpty ? null : DateTime.tryParse('$month-01');
  final monthEnd = monthStart == null
      ? null
      : DateTime(monthStart.year, monthStart.month + 1, 0);
  final firstOfMonth = monthStart == null ? null : dateKey(monthStart);
  final lastOfMonth = monthEnd == null ? null : dateKey(monthEnd);

  final results = events.where((event) {
    if (saved != null && !saved.contains(event.id)) return false;
    if (category.isNotEmpty && event.categoryCode != category) return false;
    if (keyword.isNotEmpty && !normalizeSearch(event.name).contains(keyword)) {
      return false;
    }
    if (selectedDay == null && month.isEmpty) return true;
    final start = dateKey(event.date);
    final end = dateKey(event.lastDay);
    if (selectedDay != null &&
        (start.compareTo(selectedDay) > 0 || end.compareTo(selectedDay) < 0)) {
      return false;
    }
    return month.isEmpty ||
        (firstOfMonth != null &&
            lastOfMonth != null &&
            start.compareTo(lastOfMonth) <= 0 &&
            end.compareTo(firstOfMonth) >= 0);
  }).toList();
  results.sort((a, b) {
    final created = (b.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
      a.createdAt?.millisecondsSinceEpoch ?? 0,
    );
    if (created != 0) return created;
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  });
  return results;
}

List<String> eventMonths(Iterable<EventInfo> events) {
  final months = <String>{};
  for (final event in events) {
    var month = DateTime(event.date.year, event.date.month);
    final last = DateTime(event.lastDay.year, event.lastDay.month);
    while (!month.isAfter(last)) {
      months.add(dateKey(month).substring(0, 7));
      month = DateTime(month.year, month.month + 1);
    }
  }
  return months.toList()..sort((a, b) => b.compareTo(a));
}
