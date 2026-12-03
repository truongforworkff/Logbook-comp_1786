import 'dart:async';

import 'package:flutter/material.dart';

import '../data/event_info.dart';
import '../logic/agenda_controller.dart';
import '../logic/event_search.dart';
import '../../../shared/ui/app_theme.dart';
import '../../../shared/ui/event_labels.dart';
import 'category_sheet.dart';
import 'event_card.dart';
import 'event_details_page.dart';

class BrowsePage extends StatefulWidget {
  const BrowsePage({
    super.key,
    required this.controller,
    required this.savedOnly,
  });
  final AgendaController controller;
  final bool savedOnly;

  @override
  State<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends State<BrowsePage> {
  final query = TextEditingController();
  DateTime? date;
  bool featuredOnly = false;
  Timer? _midnight;
  String month = '', category = '';

  @override
  void dispose() {
    _midnight?.cancel();
    query.dispose();
    super.dispose();
  }

  void _showFeatured(bool value) {
    if (featuredOnly == value) return;
    setState(() => featuredOnly = value);
    _midnight?.cancel();
    if (value) _refreshAtMidnight();
  }

  void _refreshAtMidnight() {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), () {
      setState(() {});
      _refreshAtMidnight();
    });
  }

  bool get filtered =>
      query.text.trim().isNotEmpty ||
      date != null ||
      month.isNotEmpty ||
      category.isNotEmpty;

  void _clearSearch() {
    FocusScope.of(context).unfocus();
    setState(query.clear);
  }

  void _clearFilters() {
    FocusScope.of(context).unfocus();
    setState(() {
      query.clear();
      date = null;
      month = category = '';
    });
  }

  void _selectMonth(String value) {
    FocusScope.of(context).unfocus();
    setState(() {
      month = value;
      date = null;
    });
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final today = DateUtils.dateOnly(DateTime.now());
    final initial =
        date ?? (month.isEmpty ? today : DateTime.parse('$month-01'));
    final result = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Choose a day to attend',
      confirmText: 'Show events',
      cancelText: 'Cancel',
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          datePickerTheme: DatePickerThemeData(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(26),
            ),
          ),
        ),
        child: child!,
      ),
    );
    if (mounted && result != null) {
      setState(() {
        date = result;
        month = '';
      });
    }
  }

  Future<void> _pickCategory() async {
    FocusScope.of(context).unfocus();
    final selected = await showCategorySheet(context, category);
    if (mounted && selected != null) setState(() => category = selected);
  }

  void _open(EventInfo event) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            EventDetailsPage(event: event, controller: widget.controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final noSaved = widget.savedOnly && controller.saved.isEmpty;
    final now = DateTime.now();
    final events = featuredOnly
        ? controller.events.where((event) => !event.hasEnded(now)).toList()
        : controller.events;
    final results = findEvents(
      events,
      query: query.text,
      date: date,
      month: month,
      category: category,
      saved: widget.savedOnly ? controller.saved : null,
    );
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _intro(context),
        if (!widget.savedOnly) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              _chip(
                'All',
                !featuredOnly,
                () => _showFeatured(false),
                key: const Key('browse-all'),
              ),
              _chip(
                'Featured',
                featuredOnly,
                () => _showFeatured(true),
                key: const Key('browse-featured'),
              ),
            ],
          ),
        ],
        if (!noSaved) ...[
          const SizedBox(height: 14),
          TextField(
            key: const Key('event-search'),
            controller: query,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            decoration: InputDecoration(
              hintText: widget.savedOnly
                  ? 'Search saved events…'
                  : 'Search events…',
              hintStyle: const TextStyle(fontSize: 13, color: AppColors.muted),
              filled: true,
              fillColor: const Color(0xFFE9ECF3),
              prefixIcon: const Icon(
                Icons.search,
                size: 21,
                color: AppColors.muted,
              ),
              suffixIcon: query.text.isEmpty
                  ? null
                  : IconButton(
                      key: const Key('clear-search'),
                      tooltip: 'Clear search',
                      onPressed: _clearSearch,
                      icon: const Icon(Icons.close, size: 19),
                    ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 11),
          _filters(events),
          if (filtered)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('clear-filters'),
                onPressed: _clearFilters,
                child: const Text('Clear filters'),
              ),
            ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                filtered
                    ? 'Search results'
                    : widget.savedOnly
                    ? 'Saved to favourites'
                    : featuredOnly
                    ? 'Featured events'
                    : 'All events',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                '${results.length} event${results.length == 1 ? '' : 's'}',
                key: const Key('results-count'),
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
      ],
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView.builder(
          key: PageStorageKey(
            widget.savedOnly ? 'saved-browse' : 'explore-browse',
          ),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
          itemCount: results.isEmpty ? 2 : results.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) return header;
            if (results.isEmpty) return _empty(noSaved);
            final event = results[index - 1];
            return Padding(
              padding: const EdgeInsets.only(bottom: 15),
              child: EventCard(
                event: event,
                controller: controller,
                onOpen: () => _open(event),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) => widget.savedOnly
      ? Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.blueSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.favorite_border, color: AppColors.blue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your favourites',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Text(
                    'Events you saved for later.',
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Explore events',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 7),
            const Text(
              'Find events and plan what to attend.',
              style: TextStyle(color: AppColors.muted),
            ),
          ],
        );

  Widget _filters(List<EventInfo> events) {
    final months = eventMonths(events);
    final localizations = MaterialLocalizations.of(context);
    String monthLabel(String value) =>
        localizations.formatMonthYear(DateTime.parse('$value-01'));
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _chip(
          category.isEmpty ? 'All topics' : categoryLabel(category),
          category.isNotEmpty,
          _pickCategory,
          icon: Icons.tune,
          key: const Key('category-filter'),
        ),
        _chip(
          date == null ? 'Choose date' : shortDate(date!),
          date != null,
          _pickDate,
          icon: Icons.calendar_today_outlined,
          key: const Key('date-filter'),
        ),
        if (months.isNotEmpty || month.isNotEmpty)
          PopupMenuButton<String>(
            key: const Key('month-filter'),
            tooltip: 'Filter by month',
            initialValue: month,
            onOpened: () => FocusScope.of(context).unfocus(),
            onSelected: _selectMonth,
            itemBuilder: (context) => [
              const PopupMenuItem(value: '', child: Text('All months')),
              for (final value in months)
                PopupMenuItem(value: value, child: Text(monthLabel(value))),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
              child: Text(month.isEmpty ? 'By month' : monthLabel(month)),
            ),
          ),
      ],
    );
  }

  Widget _chip(
    String label,
    bool selected,
    VoidCallback onTap, {
    IconData? icon,
    Key? key,
  }) => OutlinedButton(
    key: key,
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      backgroundColor: selected ? AppColors.blue : Colors.white,
      foregroundColor: selected ? Colors.white : AppColors.muted,
      side: BorderSide(color: selected ? AppColors.blue : AppColors.line),
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 15), const SizedBox(width: 6)],
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    ),
  );

  Widget _empty(bool noSaved) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 38),
    child: Column(
      children: [
        CircleAvatar(
          radius: 33,
          backgroundColor: AppColors.blueSoft,
          child: Icon(
            noSaved ? Icons.favorite_border : Icons.search,
            color: AppColors.blue,
            size: 28,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          noSaved
              ? 'No favourites yet'
              : featuredOnly && !filtered
              ? 'No featured events right now'
              : 'No matching events',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Text(
          noSaved
              ? 'Tap the heart on an event to save it here.'
              : featuredOnly && !filtered
              ? 'Select All to see the full event list.'
              : 'Try another search or clear the filters.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.muted,
            height: 1.7,
          ),
        ),
        const SizedBox(height: 22),
        OutlinedButton(
          onPressed: noSaved
              ? () => widget.controller.selectTab(AgendaTab.explore)
              : featuredOnly && !filtered
              ? () => _showFeatured(false)
              : _clearFilters,
          child: Text(
            noSaved
                ? 'Explore events'
                : featuredOnly && !filtered
                ? 'View all'
                : 'Reset search and filters',
          ),
        ),
      ],
    ),
  );
}
