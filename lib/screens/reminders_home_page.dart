import 'dart:async';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/app_colors.dart';
import '../core/app_enums.dart';
import '../data/reminders_database.dart';
import '../widgets/dashboard_folder_card.dart';
import '../widgets/deletable_folder_item.dart';
import '../widgets/dropdown_hover_option.dart';
import '../widgets/reminder_row.dart';
import '../widgets/tracker_bar_chart.dart';
import '../widgets/tracker_stat_card.dart';

class RemindersHomePage extends StatefulWidget {
  const RemindersHomePage({super.key});

  @override
  State<RemindersHomePage> createState() => _RemindersHomePageState();
}

class _RemindersHomePageState extends State<RemindersHomePage> {
  bool _isDark = true;
  bool _isSidebarOpen = false;
  bool _isFoldersExpanded = true;
  bool _isAddingFolder = false;

  FolderSort _currentSort = FolderSort.manual;

  String _activeFolderName = 'Root';

  bool _isTrashView = false;
  bool _isTrackerView = false;
  bool _isCalendarView = false;

  bool _showSubfoldersInReminders = false;
  bool _showPriorityFirstInReminders = false;
  bool _showPriorityOnlyInReminders = false;
  bool _showAwaitingOnlyInReminders = false;

  final Map<String, bool> _showPriorityFirstByFolder = {};
  final Map<String, bool> _showAwaitingOnlyByFolder = {};

  final LayerLink _filterLink = LayerLink();
  OverlayEntry? _filterEntry;

  final LayerLink _rootSortFilterLink = LayerLink();
  OverlayEntry? _rootSortFilterEntry;

  String _selectedChartFilter = 'count';

  final LayerLink _chartFilterLink = LayerLink();
  OverlayEntry? _chartFilterEntry;

  final Set<String> _selectedTrackerFolders = {'Reminders'};

  final List<String> _masterFolderList = ['Reminders', 'Completed'];

  final List<String> _pinnedFolders = ['Reminders', 'Completed'];

  final Map<String, Color> _folderColors = {
    'Reminders': customGrayBlue,
    'Completed': colorCompleted,
  };

  Color? _customStoredColor;

  final TextEditingController _newFolderController = TextEditingController();
  final FocusNode _folderFocusNode = FocusNode();

  final FocusNode _keyboardFocusNode = FocusNode();
  final ScrollController _calendarFrozenDaysScrollController =
      ScrollController();
  final ScrollController _calendarHorizontalScrollController =
      ScrollController();
  final ScrollController _calendarGridVerticalScrollController =
      ScrollController();
  Timer? _calendarRefreshTimer;
  final RemindersDatabase _database = RemindersDatabase();
  Timer? _databaseSaveDebounce;
  bool _databaseLoaded = false;
  bool _isApplyingDatabaseSnapshot = false;

  Map<String, dynamic>? _selectedTask;

  final List<Map<String, dynamic>> _deletedFolders = [];

  final Set<String> _expandedDeletedFolderIds = {};

  static const Color _priorityYellow = Color(0xFFF2C94C);
  static const double _calendarDayLabelWidth = 112;
  static const double _calendarHourColumnWidth = 76;
  static const double _calendarNoTimeColumnWidth = 76;
  static const double _calendarHeaderHeight = 50;
  static const double _calendarRowMinHeight = 50;
  static const double _calendarCountTileSize = 18;
  static const double _calendarCountTileSpacing = 4;
  static const double _calendarCountGridWidth =
      (_calendarCountTileSize * 3) + (_calendarCountTileSpacing * 2);
  static const double _calendarCountGridHeight =
      (_calendarCountTileSize * 2) + _calendarCountTileSpacing;

  List<Map<String, dynamic>> tasks = [
    {
      'title': 'Reminder 1',
      'description': '',
      'isDone': false,
      'dueDate': null,
      'dueTime': null,
      'repeat': 'none',
      'showDueDate': false,
      'showDueTime': false,
      'showRepeat': false,
      'isPriority': false,
      'completedDate': null,
      'createdDate': null,
      'folder': 'Reminders',
      'previousFolder': null,
      'deletedWithFolder': false,
      'deletedFolderId': null,
      'autoFocusTitle': false,

      // Animation flags.
      'animateRestore': false,

      // Repeat logic fields.
      'repeatAnchorDate': null,
      'lastCompletedOccurrenceDate': null,
      'missedRepeatCount': 0,

      // Repeat completion history.
      // Each entry:
      // {
      //   'id': String,
      //   'completedAt': DateTime,
      //   'occurrenceDate': DateTime,
      //   'previousDueDate': DateTime,
      //   'nextDueDate': DateTime,
      //   'folder': String,
      //   'isActive': bool,
      // }
      'repeatCompletionHistory': <Map<String, dynamic>>[],
    },
  ];
  String _getCalendarDayLabel(DateTime date) {
    return '${DateFormat('E').format(date)} ${DateFormat('MMM').format(date)} ${date.day}';
  }

  Color get bg {
    return _isDark ? const Color(0xFF161616) : const Color(0xFFFFFFFF);
  }

  Color get sidebarBg {
    return _isDark ? const Color(0xFF202020) : const Color(0xFFF9F9F9);
  }

  Color get border {
    return _isDark ? const Color(0xFF2E2E2E) : const Color(0xFFE5E5E5);
  }

  Color get text {
    return _isDark ? const Color(0xFFDBDBDB) : const Color(0xFF2E2E2E);
  }

  bool get _canCreateReminderFromBlankArea {
    return !_isTrashView &&
        !_isTrackerView &&
        !_isCalendarView &&
        _activeFolderName != 'Root' &&
        _activeFolderName != 'Completed';
  }

  bool get _canShowReminderFilters {
    return !_isTrashView &&
        !_isTrackerView &&
        !_isCalendarView &&
        _activeFolderName != 'Root' &&
        _activeFolderName != 'Completed';
  }

  bool _isPriorityFirstEnabledForActiveFolder() {
    if (_activeFolderName == 'Reminders') {
      return _showPriorityFirstInReminders;
    }

    if (_activeFolderName == 'Root' ||
        _activeFolderName == 'Completed' ||
        _isTrashView ||
        _isTrackerView ||
        _isCalendarView) {
      return false;
    }

    return _showPriorityFirstByFolder[_activeFolderName] ?? false;
  }

  void _togglePriorityFirstForActiveFolder() {
    if (_activeFolderName == 'Reminders') {
      _showPriorityFirstInReminders = !_showPriorityFirstInReminders;
      return;
    }

    final bool currentValue =
        _showPriorityFirstByFolder[_activeFolderName] ?? false;

    _showPriorityFirstByFolder[_activeFolderName] = !currentValue;
  }

  bool _isAwaitingOnlyEnabledForActiveFolder() {
    if (_activeFolderName == 'Reminders') {
      return _showAwaitingOnlyInReminders;
    }

    if (_activeFolderName == 'Root' ||
        _activeFolderName == 'Completed' ||
        _isTrashView ||
        _isTrackerView ||
        _isCalendarView) {
      return false;
    }

    return _showAwaitingOnlyByFolder[_activeFolderName] ?? false;
  }

  void _toggleAwaitingOnlyForActiveFolder() {
    if (_activeFolderName == 'Reminders') {
      _showAwaitingOnlyInReminders = !_showAwaitingOnlyInReminders;
      return;
    }

    final bool currentValue =
        _showAwaitingOnlyByFolder[_activeFolderName] ?? false;

    _showAwaitingOnlyByFolder[_activeFolderName] = !currentValue;
  }

  void _resetRemindersFiltersIfLeaving(String nextFolderName) {
    final bool isLeavingReminders =
        _activeFolderName == 'Reminders' && nextFolderName != 'Reminders';

    if (!isLeavingReminders) return;

    _showSubfoldersInReminders = false;
    _showPriorityFirstInReminders = false;
    _showPriorityOnlyInReminders = false;
    _showAwaitingOnlyInReminders = false;
  }

  @override
  void initState() {
    super.initState();

    _normalizeLoadedTasks();
    _loadDatabase();

    _folderFocusNode.addListener(() {
      if (!_folderFocusNode.hasFocus && _isAddingFolder) {
        _addNewFolder();
      }
    });

    _scheduleCalendarRefresh();
  }

  @override
  void dispose() {
    if (_databaseLoaded) {
      unawaited(_saveDatabaseNow());
    }

    _calendarRefreshTimer?.cancel();
    _databaseSaveDebounce?.cancel();
    _filterEntry?.remove();
    _rootSortFilterEntry?.remove();
    _chartFilterEntry?.remove();
    _newFolderController.dispose();
    _folderFocusNode.dispose();
    _keyboardFocusNode.dispose();
    _calendarFrozenDaysScrollController.dispose();
    _calendarHorizontalScrollController.dispose();
    _calendarGridVerticalScrollController.dispose();
    super.dispose();
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _scheduleDatabaseSave();
  }

  Future<void> _loadDatabase() async {
    final RemindersDatabaseSnapshot? snapshot = await _database.load();

    if (!mounted) return;

    if (snapshot == null) {
      _databaseLoaded = true;
      unawaited(_saveDatabaseNow());
      return;
    }

    _isApplyingDatabaseSnapshot = true;

    setState(() {
      tasks = snapshot.tasks;

      _masterFolderList
        ..clear()
        ..addAll(snapshot.masterFolderList);

      if (!_masterFolderList.contains('Reminders')) {
        _masterFolderList.insert(0, 'Reminders');
      }

      if (!_masterFolderList.contains('Completed')) {
        _masterFolderList.add('Completed');
      }

      _pinnedFolders
        ..clear()
        ..addAll(snapshot.pinnedFolders);

      if (!_pinnedFolders.contains('Reminders')) {
        _pinnedFolders.insert(0, 'Reminders');
      }

      if (!_pinnedFolders.contains('Completed')) {
        _pinnedFolders.add('Completed');
      }

      _folderColors
        ..clear()
        ..addAll(snapshot.folderColors);

      _folderColors['Reminders'] ??= customGrayBlue;
      _folderColors['Completed'] ??= colorCompleted;

      _deletedFolders
        ..clear()
        ..addAll(snapshot.deletedFolders);

      _selectedTrackerFolders
        ..clear()
        ..addAll(snapshot.selectedTrackerFolders);

      if (_selectedTrackerFolders.isEmpty) {
        _selectedTrackerFolders.add('Reminders');
      }

      _showPriorityFirstByFolder
        ..clear()
        ..addAll(snapshot.showPriorityFirstByFolder);

      _showAwaitingOnlyByFolder
        ..clear()
        ..addAll(snapshot.showAwaitingOnlyByFolder);

      _selectedTask = null;
      _normalizeLoadedTasks();
    });

    _isApplyingDatabaseSnapshot = false;
    _databaseLoaded = true;
  }

  void _normalizeLoadedTasks() {
    for (final task in tasks) {
      task['createdDate'] ??= DateTime.now();
      task['repeatCompletionHistory'] ??= <Map<String, dynamic>>[];
      task['animateRestore'] ??= false;
      task['deletedWithFolder'] ??= false;
      task.putIfAbsent('deletedFolderId', () => null);
      task.putIfAbsent('previousFolder', () => null);
      task['missedRepeatCount'] ??= 0;
    }
  }

  void _scheduleDatabaseSave() {
    if (!_databaseLoaded || _isApplyingDatabaseSnapshot) return;

    _databaseSaveDebounce?.cancel();
    _databaseSaveDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_saveDatabaseNow());
    });
  }

  Future<void> _saveDatabaseNow() async {
    try {
      await _database.save(
        RemindersDatabaseSnapshot(
          tasks: tasks,
          masterFolderList: _masterFolderList,
          pinnedFolders: _pinnedFolders,
          folderColors: _folderColors,
          deletedFolders: _deletedFolders,
          selectedTrackerFolders: _selectedTrackerFolders,
          showPriorityFirstByFolder: _showPriorityFirstByFolder,
          showAwaitingOnlyByFolder: _showAwaitingOnlyByFolder,
        ),
      );
    } catch (error) {
      debugPrint('Failed to save reminders database: $error');
    }
  }

  void _scheduleCalendarRefresh() {
    _calendarRefreshTimer?.cancel();

    final DateTime now = DateTime.now();
    final DateTime nextDay = DateTime(now.year, now.month, now.day + 1);

    _calendarRefreshTimer = Timer(nextDay.difference(now), () {
      if (!mounted) return;

      setState(() {});
      _scheduleCalendarRefresh();
    });
  }

  Color _getIntensityColor(int count, bool isPassed) {
    if (isPassed) return sidebarBg;

    if (count == 0) {
      return _isDark
          ? const Color.fromARGB(255, 37, 37, 37)
          : const Color(0xFFF0F0F0);
    }

    if (count <= 2) return const Color(0xFF8AB4F8);
    if (count <= 4) return const Color(0xFF6598F6);
    if (count <= 6) return const Color(0xFF4285F4);
    if (count <= 8) return const Color(0xFF356AC3);
    if (count <= 10) return const Color(0xFF285092);

    return const Color(0xFF193A6F);
  }

  String _getWeekRange() {
    DateTime now = DateTime.now();
    DateTime monday = now.subtract(Duration(days: now.weekday - 1));
    DateTime sunday = monday.add(const Duration(days: 6));

    return '${monday.day}-${sunday.day}, ${DateFormat('MMMM').format(now)}, ${now.year}';
  }

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  void _markTaskForRestoreAnimation(Map<String, dynamic> task) {
    task['animateRestore'] = true;
  }

  void _clearRestoreAnimationFlag(Map<String, dynamic> task) {
    task['animateRestore'] = false;
  }

  int _daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  DateTime _getNextRepeatDate(DateTime date, String repeat) {
    final DateTime cleanDate = _dateOnly(date);
    final String normalizedRepeat = repeat.toLowerCase();

    switch (normalizedRepeat) {
      case 'daily':
        return cleanDate.add(const Duration(days: 1));

      case 'weekly':
        return cleanDate.add(const Duration(days: 7));

      case 'monthly':
        final DateTime nextMonth = DateTime(
          cleanDate.year,
          cleanDate.month + 1,
        );
        final int day = cleanDate.day
            .clamp(1, _daysInMonth(nextMonth.year, nextMonth.month))
            .toInt();

        return DateTime(nextMonth.year, nextMonth.month, day);

      case 'yearly':
        final int nextYear = cleanDate.year + 1;
        final int day = cleanDate.day
            .clamp(1, _daysInMonth(nextYear, cleanDate.month))
            .toInt();

        return DateTime(nextYear, cleanDate.month, day);

      default:
        return cleanDate;
    }
  }

  bool _isRepeatTask(Map<String, dynamic> task) {
    final bool showRepeat = task['showRepeat'] == true;
    final String repeat = (task['repeat'] ?? 'none').toString().toLowerCase();

    return showRepeat && repeat != 'none';
  }

  void _normalizeRepeatTask(Map<String, dynamic> task) {
    task['animateRestore'] ??= false;
    task['createdDate'] ??= DateTime.now();
    task['repeatCompletionHistory'] ??= <Map<String, dynamic>>[];

    if (!_isRepeatTask(task)) {
      task['missedRepeatCount'] = 0;
      return;
    }

    final DateTime today = _dateOnly(DateTime.now());

    if (task['dueDate'] == null || task['dueDate'] is! DateTime) {
      task['dueDate'] = today;
      task['showDueDate'] = true;
    }

    task['repeatAnchorDate'] ??= _dateOnly(task['dueDate'] as DateTime);
  }

  DateTime _getEffectiveRepeatDueDate(Map<String, dynamic> task) {
    _normalizeRepeatTask(task);

    final dynamic dueDate = task['dueDate'];

    if (dueDate is DateTime) {
      return _dateOnly(dueDate);
    }

    final DateTime today = _dateOnly(DateTime.now());

    task['dueDate'] = today;
    task['showDueDate'] = true;
    task['repeatAnchorDate'] ??= today;

    return today;
  }

  bool _isRepeatDueTodayOrOverdue(Map<String, dynamic> task) {
    if (!_isRepeatTask(task)) return false;
    if (task['isDone'] == true) return false;
    if (task['folder'] == 'Trash') return false;

    final DateTime today = _dateOnly(DateTime.now());
    final DateTime dueDate = _getEffectiveRepeatDueDate(task);

    return dueDate.isBefore(today) || dueDate.isAtSameMomentAs(today);
  }

  int _getMissedRepeatCount(Map<String, dynamic> task) {
    if (!_isRepeatTask(task)) return 0;

    final DateTime today = _dateOnly(DateTime.now());
    DateTime dueDate = _getEffectiveRepeatDueDate(task);
    final String repeat = (task['repeat'] ?? 'none').toString().toLowerCase();

    if (!dueDate.isBefore(today)) return 0;

    int missed = 0;
    DateTime cursor = dueDate;

    while (cursor.isBefore(today)) {
      missed++;
      cursor = _getNextRepeatDate(cursor, repeat);

      if (missed > 10000) break;
    }

    return missed;
  }

  DateTime _getNextFutureRepeatDate(Map<String, dynamic> task) {
    final DateTime today = _dateOnly(DateTime.now());
    DateTime nextDate = _getEffectiveRepeatDueDate(task);
    final String repeat = (task['repeat'] ?? 'none').toString().toLowerCase();

    while (!nextDate.isAfter(today)) {
      nextDate = _getNextRepeatDate(nextDate, repeat);
    }

    return nextDate;
  }

  bool _repeatTaskOccursOnDate(Map<String, dynamic> task, DateTime date) {
    if (!_isRepeatTask(task)) return false;
    if (task['isDone'] == true) return false;
    if (task['folder'] == 'Trash') return false;

    final DateTime targetDay = _dateOnly(date);
    final DateTime dueDate = _getEffectiveRepeatDueDate(task);
    final String repeat = (task['repeat'] ?? 'none').toString().toLowerCase();

    if (targetDay.isBefore(dueDate)) return false;

    if (repeat == 'daily') {
      return true;
    }

    if (repeat == 'weekly') {
      final int difference = targetDay.difference(dueDate).inDays;
      return difference % 7 == 0;
    }

    if (repeat == 'monthly') {
      final int monthDifference =
          (targetDay.year - dueDate.year) * 12 +
          targetDay.month -
          dueDate.month;
      final int targetMonthDueDay = dueDate.day
          .clamp(1, _daysInMonth(targetDay.year, targetDay.month))
          .toInt();

      return monthDifference >= 0 && targetDay.day == targetMonthDueDay;
    }

    if (repeat == 'yearly') {
      if (targetDay.year < dueDate.year || targetDay.month != dueDate.month) {
        return false;
      }

      final int targetYearDueDay = dueDate.day
          .clamp(1, _daysInMonth(targetDay.year, dueDate.month))
          .toInt();

      return targetDay.day == targetYearDueDay;
    }

    return false;
  }

  List<Map<String, dynamic>> _getRepeatCompletionHistory(
    Map<String, dynamic> task,
  ) {
    final dynamic rawHistory = task['repeatCompletionHistory'];

    if (rawHistory is List<Map<String, dynamic>>) {
      return rawHistory;
    }

    if (rawHistory is List) {
      final List<Map<String, dynamic>> normalizedHistory = rawHistory
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry))
          .toList();

      task['repeatCompletionHistory'] = normalizedHistory;

      return normalizedHistory;
    }

    task['repeatCompletionHistory'] = <Map<String, dynamic>>[];

    return task['repeatCompletionHistory'] as List<Map<String, dynamic>>;
  }

  List<Map<String, dynamic>> _getValidRepeatCompletionHistory(
    Map<String, dynamic> task,
  ) {
    return _getRepeatCompletionHistory(task).where((entry) {
      return entry['isActive'] != false &&
          entry['completedAt'] is DateTime &&
          entry['occurrenceDate'] is DateTime;
    }).toList();
  }

  DateTime? _getLastValidRepeatCompletedAt(Map<String, dynamic> task) {
    final List<Map<String, dynamic>> validHistory =
        _getValidRepeatCompletionHistory(task);

    if (validHistory.isEmpty) return null;

    validHistory.sort((a, b) {
      final DateTime aDate = a['completedAt'] as DateTime;
      final DateTime bDate = b['completedAt'] as DateTime;

      return aDate.compareTo(bDate);
    });

    return validHistory.last['completedAt'] as DateTime;
  }

  DateTime? _getLastValidRepeatOccurrenceDate(Map<String, dynamic> task) {
    final List<Map<String, dynamic>> validHistory =
        _getValidRepeatCompletionHistory(task);

    if (validHistory.isEmpty) return null;

    validHistory.sort((a, b) {
      final DateTime aDate = a['occurrenceDate'] as DateTime;
      final DateTime bDate = b['occurrenceDate'] as DateTime;

      return aDate.compareTo(bDate);
    });

    return validHistory.last['occurrenceDate'] as DateTime;
  }

  int _getRepeatCompletionCountForTask(Map<String, dynamic> task) {
    return _getValidRepeatCompletionHistory(task).length;
  }

  int _getGlobalCompletedCount() {
    int count = 0;

    for (final task in tasks) {
      if (task['folder'] == 'Trash') continue;

      if (_isRepeatTask(task)) {
        count += _getRepeatCompletionCountForTask(task);
        continue;
      }

      if (task['isDone'] == true) {
        count++;
      }
    }

    return count;
  }

  void _completeTask(Map<String, dynamic> task) {
    if (_isRepeatTask(task)) {
      final DateTime completedAt = DateTime.now();
      final DateTime occurrenceDate = _getEffectiveRepeatDueDate(task);
      final DateTime nextDate = _getNextFutureRepeatDate(task);

      final List<Map<String, dynamic>> history = _getRepeatCompletionHistory(
        task,
      );

      setState(() {
        history.add({
          'id': DateTime.now().microsecondsSinceEpoch.toString(),
          'completedAt': completedAt,
          'occurrenceDate': occurrenceDate,
          'previousDueDate': occurrenceDate,
          'nextDueDate': nextDate,
          'folder': task['folder'],
          'isActive': true,
        });

        task['repeatCompletionHistory'] = history;
        task['dueDate'] = nextDate;
        task['showDueDate'] = true;
        task['repeatAnchorDate'] ??= occurrenceDate;
        task['lastCompletedOccurrenceDate'] = occurrenceDate;
        task['completedDate'] = completedAt;
        task['isDone'] = false;
        task['missedRepeatCount'] = 0;
        task['autoFocusTitle'] = false;
        task['animateRestore'] = true;

        _selectedTask = null;
      });

      return;
    }

    setState(() {
      task['isDone'] = true;
      task['completedDate'] = DateTime.now();
      task['autoFocusTitle'] = false;
      task['animateRestore'] = false;
      _selectedTask = null;
    });
  }

  void _undoLastRepeatCompletion(Map<String, dynamic> task) {
    if (!_isRepeatTask(task)) return;

    final dynamic rawHistory = task['repeatCompletionHistory'];

    if (rawHistory is! List || rawHistory.isEmpty) return;

    int lastActiveIndex = -1;

    for (int i = rawHistory.length - 1; i >= 0; i--) {
      final dynamic entry = rawHistory[i];

      if (entry is Map && entry['isActive'] != false) {
        lastActiveIndex = i;
        break;
      }
    }

    if (lastActiveIndex == -1) return;

    final Map<String, dynamic> lastEntry = Map<String, dynamic>.from(
      rawHistory[lastActiveIndex] as Map,
    );

    final dynamic previousDueDate = lastEntry['previousDueDate'];

    setState(() {
      rawHistory[lastActiveIndex] = {
        ...lastEntry,
        'isActive': false,
        'undoneAt': DateTime.now(),
      };

      if (previousDueDate is DateTime) {
        task['dueDate'] = _dateOnly(previousDueDate);
        task['showDueDate'] = true;
      }

      task['repeatCompletionHistory'] = rawHistory;
      task['lastCompletedOccurrenceDate'] = _getLastValidRepeatOccurrenceDate(
        task,
      );
      task['completedDate'] = _getLastValidRepeatCompletedAt(task);
      task['isDone'] = false;
      task['missedRepeatCount'] = _getMissedRepeatCount(task);
      task['autoFocusTitle'] = false;
      task['animateRestore'] = true;

      _selectedTask = null;
    });
  }

  int _findRepeatHistoryEntryIndex(
    Map<String, dynamic> task,
    Map<String, dynamic> targetEntry,
  ) {
    final List<Map<String, dynamic>> history = _getRepeatCompletionHistory(
      task,
    );

    final dynamic targetId = targetEntry['id'];

    for (int i = history.length - 1; i >= 0; i--) {
      final Map<String, dynamic> entry = history[i];

      if (targetId != null && entry['id'] == targetId) {
        return i;
      }

      if (identical(entry, targetEntry)) {
        return i;
      }
    }

    return -1;
  }

  bool _isLatestActiveRepeatHistoryEntry(
    Map<String, dynamic> task,
    Map<String, dynamic> targetEntry,
  ) {
    final List<Map<String, dynamic>> history = _getRepeatCompletionHistory(
      task,
    );

    final int targetIndex = _findRepeatHistoryEntryIndex(task, targetEntry);

    if (targetIndex == -1) return false;

    for (int i = history.length - 1; i >= 0; i--) {
      final Map<String, dynamic> entry = history[i];

      if (entry['isActive'] != false) {
        return i == targetIndex;
      }
    }

    return false;
  }

  void _undoRepeatCompletionEntry(
    Map<String, dynamic> task,
    Map<String, dynamic> historyEntry,
  ) {
    if (!_isRepeatTask(task)) return;

    final List<Map<String, dynamic>> history = _getRepeatCompletionHistory(
      task,
    );

    final int entryIndex = _findRepeatHistoryEntryIndex(task, historyEntry);

    if (entryIndex == -1) return;

    final Map<String, dynamic> entry = history[entryIndex];

    if (entry['isActive'] == false) return;

    final bool isLatestActiveEntry = _isLatestActiveRepeatHistoryEntry(
      task,
      entry,
    );

    final dynamic previousDueDate = entry['previousDueDate'];

    setState(() {
      history[entryIndex] = {
        ...entry,
        'isActive': false,
        'undoneAt': DateTime.now(),
      };

      task['repeatCompletionHistory'] = history;

      if (isLatestActiveEntry && previousDueDate is DateTime) {
        task['dueDate'] = _dateOnly(previousDueDate);
        task['showDueDate'] = true;
        task['isDone'] = false;
        task['missedRepeatCount'] = _getMissedRepeatCount(task);
        task['animateRestore'] = true;
      }

      task['lastCompletedOccurrenceDate'] = _getLastValidRepeatOccurrenceDate(
        task,
      );
      task['completedDate'] = _getLastValidRepeatCompletedAt(task);
      task['autoFocusTitle'] = false;

      _selectedTask = null;
    });
  }

  List<Map<String, dynamic>> _getCompletedDisplayItems() {
    final List<Map<String, dynamic>> completedItems = [];

    for (final task in tasks) {
      if (task['folder'] == 'Trash') continue;

      if (_isRepeatTask(task)) {
        final List<Map<String, dynamic>> validHistory =
            _getValidRepeatCompletionHistory(task);

        for (final entry in validHistory) {
          completedItems.add({
            'type': 'repeat',
            'sourceTask': task,
            'historyEntry': entry,
            'completedAt': entry['completedAt'],
            'occurrenceDate': entry['occurrenceDate'],
            'folder': entry['folder'] ?? task['folder'],
            'title': task['title'],
          });
        }

        continue;
      }

      if (task['isDone'] == true) {
        completedItems.add({
          'type': 'normal',
          'task': task,
          'completedAt': task['completedDate'],
          'folder': task['folder'],
          'title': task['title'],
        });
      }
    }

    completedItems.sort((a, b) {
      final DateTime? aDate = a['completedAt'] is DateTime
          ? a['completedAt'] as DateTime
          : null;

      final DateTime? bDate = b['completedAt'] is DateTime
          ? b['completedAt'] as DateTime
          : null;

      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;

      return bDate.compareTo(aDate);
    });

    return completedItems;
  }

  int _getTasksForDate(DateTime date) {
    final DateTime targetDay = _dateOnly(date);

    int count = 0;

    for (final task in tasks) {
      if (task['isDone'] == true) continue;
      if (task['folder'] == 'Trash') continue;

      if (_isRepeatTask(task)) {
        if (_repeatTaskOccursOnDate(task, targetDay)) {
          count++;
        }

        continue;
      }

      final DateTime? dueDate = _safeTaskDueDate(task);

      if (dueDate == null) continue;

      final DateTime dueDay = _dateOnly(dueDate);

      if (dueDay.isAtSameMomentAs(targetDay)) {
        count++;
      }
    }

    return count;
  }

  int _getTasksForToday() {
    return _getTasksForDate(DateTime.now());
  }

  int _getPriorityTaskCount() {
    return tasks.where((task) {
      return task['isPriority'] == true &&
          task['isDone'] != true &&
          task['folder'] != 'Trash';
    }).length;
  }

  DateTime? _safeTaskDueDate(Map<String, dynamic> task) {
    if (_isRepeatTask(task)) {
      return _getEffectiveRepeatDueDate(task);
    }

    final bool showDueDate = task['showDueDate'] == true;
    final dynamic dueDate = task['dueDate'];

    if (!showDueDate || dueDate == null || dueDate is! DateTime) {
      return null;
    }

    return dueDate;
  }

  bool _isAwaitingCompletionTask(Map<String, dynamic> task) {
    if (task['isDone'] == true) return false;
    if (task['folder'] == 'Trash') return false;

    final DateTime? dueDate = _safeTaskDueDate(task);

    if (dueDate == null) return false;

    final DateTime today = _dateOnly(DateTime.now());
    final DateTime dueDay = _dateOnly(dueDate);

    return dueDay.isBefore(today);
  }

  int _getAwaitingCompletionTaskCount() {
    return tasks.where(_isAwaitingCompletionTask).length;
  }

  bool _taskHasDueTime(Map<String, dynamic> task) {
    final bool showDueTime = task['showDueTime'] == true;
    final String dueTime = (task['dueTime'] ?? '').toString().trim();

    return showDueTime && dueTime.isNotEmpty;
  }

  bool _taskHasRepeat(Map<String, dynamic> task) {
    final bool showRepeat = task['showRepeat'] == true;
    final String repeat = (task['repeat'] ?? 'none').toString().toLowerCase();

    return showRepeat && repeat != 'none';
  }

  bool _taskIsPriority(Map<String, dynamic> task) {
    return task['isPriority'] == true;
  }

  int _getReminderDefaultRank(Map<String, dynamic> task, DateTime now) {
    final DateTime today = _dateOnly(now);
    final DateTime? dueDate = _safeTaskDueDate(task);

    if (dueDate != null) {
      final DateTime dueDay = _dateOnly(dueDate);

      if (dueDay.isBefore(today)) {
        return 0;
      }

      if (dueDay.isAtSameMomentAs(today) ||
          dueDate.difference(now).inHours < 24) {
        return 1;
      }

      return 2;
    }

    if (_taskIsPriority(task)) {
      return 3;
    }

    if (_taskHasDueTime(task)) {
      return 4;
    }

    if (_taskHasRepeat(task)) {
      return 5;
    }

    return 6;
  }

  int _compareReminderDatesIfNeeded(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
    int rank,
  ) {
    if (rank != 0 && rank != 1 && rank != 2) {
      return 0;
    }

    final DateTime? aDate = _safeTaskDueDate(a);
    final DateTime? bDate = _safeTaskDueDate(b);

    if (aDate == null && bDate == null) return 0;
    if (aDate == null) return 1;
    if (bDate == null) return -1;

    return aDate.compareTo(bDate);
  }

  List<Map<String, dynamic>> _sortRemindersForDisplay(
    List<Map<String, dynamic>> filteredTasks,
  ) {
    final DateTime now = DateTime.now();
    final bool priorityFirstFilterEnabled =
        _isPriorityFirstEnabledForActiveFolder();

    final List<MapEntry<int, Map<String, dynamic>>> indexedTasks = filteredTasks
        .asMap()
        .entries
        .toList();

    indexedTasks.sort((a, b) {
      final Map<String, dynamic> taskA = a.value;
      final Map<String, dynamic> taskB = b.value;

      final bool aPriority = _taskIsPriority(taskA);
      final bool bPriority = _taskIsPriority(taskB);

      if (priorityFirstFilterEnabled && aPriority != bPriority) {
        return aPriority ? -1 : 1;
      }

      final int rankA = _getReminderDefaultRank(taskA, now);
      final int rankB = _getReminderDefaultRank(taskB, now);

      if (rankA != rankB) {
        return rankA.compareTo(rankB);
      }

      final int dateComparison = _compareReminderDatesIfNeeded(
        taskA,
        taskB,
        rankA,
      );

      if (dateComparison != 0) {
        return dateComparison;
      }

      return a.key.compareTo(b.key);
    });

    return indexedTasks.map((entry) => entry.value).toList();
  }

  bool _isTaskCompletelyEmpty(Map<String, dynamic> task) {
    final String title = (task['title'] ?? '').toString().trim();
    final String description = (task['description'] ?? '').toString().trim();

    return title.isEmpty && description.isEmpty;
  }

  void _removeEmptyUnselectedTasks() {
    tasks.removeWhere((task) {
      final bool isSelected = identical(_selectedTask, task);
      final bool isInTrash = task['folder'] == 'Trash';

      return !isSelected && !isInTrash && _isTaskCompletelyEmpty(task);
    });
  }

  void _deleteTaskIfEmpty(Map<String, dynamic> task) {
    if (!_isTaskCompletelyEmpty(task)) return;

    setState(() {
      if (identical(_selectedTask, task)) {
        _selectedTask = null;
      }

      tasks.remove(task);
    });

    _keyboardFocusNode.requestFocus();
  }

  void _addNewTask() {
    setState(() {
      _selectedTask = null;
      _removeEmptyUnselectedTasks();

      tasks.add({
        'title': '',
        'description': '',
        'isDone': false,
        'dueDate': null,
        'dueTime': null,
        'repeat': 'none',
        'showDueDate': false,
        'showDueTime': false,
        'showRepeat': false,
        'isPriority': false,
        'completedDate': null,
        'createdDate': DateTime.now(),
        'folder': _activeFolderName,
        'previousFolder': null,
        'deletedWithFolder': false,
        'deletedFolderId': null,
        'autoFocusTitle': true,

        // Animation flags.
        'animateRestore': false,

        // Repeat logic fields.
        'repeatAnchorDate': null,
        'lastCompletedOccurrenceDate': null,
        'missedRepeatCount': 0,

        // Repeat completion history.
        'repeatCompletionHistory': <Map<String, dynamic>>[],
      });
    });
  }

  void _createTaskFromBlankArea() {
    if (!_canCreateReminderFromBlankArea) return;

    FocusScope.of(context).unfocus();
    _clearSelectedTask();
    _addNewTask();
  }

  void _finishEditingReminder() {
    FocusScope.of(context).unfocus();

    setState(() {
      _selectedTask = null;
      _removeEmptyUnselectedTasks();

      for (var task in tasks) {
        task['autoFocusTitle'] = false;
      }
    });

    _keyboardFocusNode.requestFocus();
  }

  void _selectTask(Map<String, dynamic> task) {
    setState(() {
      _selectedTask = task;
    });

    _keyboardFocusNode.requestFocus();
  }

  void _clearSelectedTask() {
    setState(() {
      _selectedTask = null;
      _removeEmptyUnselectedTasks();
    });
  }

  void _startEditingTaskText() {
    if (_selectedTask == null) return;

    setState(() {
      _selectedTask = null;
    });
  }

  void _moveSelectedTaskToTrash() {
    final selectedTask = _selectedTask;

    if (selectedTask == null) return;
    if (selectedTask['folder'] == 'Trash') return;

    setState(() {
      selectedTask['previousFolder'] = selectedTask['folder'];
      selectedTask['folder'] = 'Trash';

      selectedTask['deletedWithFolder'] = false;
      selectedTask['deletedFolderId'] = null;
      selectedTask['autoFocusTitle'] = false;
      selectedTask['animateRestore'] = false;

      _selectedTask = null;
    });
  }

  String _safeRestoreFolder(String? previousFolder) {
    if (previousFolder != null && _masterFolderList.contains(previousFolder)) {
      return previousFolder;
    }

    return 'Reminders';
  }

  void _restoreIndividualTask(Map<String, dynamic> task) {
    if (task['folder'] != 'Trash') return;

    final String restoreFolder = _safeRestoreFolder(task['previousFolder']);

    setState(() {
      task['folder'] = restoreFolder;
      task['previousFolder'] = null;
      task['deletedWithFolder'] = false;
      task['deletedFolderId'] = null;
      task['autoFocusTitle'] = false;
      _markTaskForRestoreAnimation(task);
      _selectedTask = null;
    });
  }

  void _restoreTaskFromDeletedFolder(Map<String, dynamic> task) {
    if (task['folder'] != 'Trash') return;

    setState(() {
      task['folder'] = 'Reminders';
      task['previousFolder'] = null;
      task['deletedWithFolder'] = false;
      task['deletedFolderId'] = null;
      task['autoFocusTitle'] = false;
      _markTaskForRestoreAnimation(task);
      _selectedTask = null;
    });
  }

  void _restoreDeletedFolder(Map<String, dynamic> deletedFolder) {
    final String folderId = deletedFolder['id'];
    final String originalFolderName = deletedFolder['name'];
    final Color folderColor = deletedFolder['color'] ?? customGrayBlue;

    final String restoredFolderName = _resolveDuplicateName(
      originalFolderName,
      '',
    );

    setState(() {
      _masterFolderList.add(restoredFolderName);
      _folderColors[restoredFolderName] = folderColor;
      _showPriorityFirstByFolder[restoredFolderName] = false;
      _showAwaitingOnlyByFolder[restoredFolderName] = false;

      for (var task in tasks) {
        if (task['folder'] == 'Trash' &&
            task['deletedWithFolder'] == true &&
            task['deletedFolderId'] == folderId) {
          task['folder'] = restoredFolderName;
          task['previousFolder'] = null;
          task['deletedWithFolder'] = false;
          task['deletedFolderId'] = null;
          task['autoFocusTitle'] = false;
          _markTaskForRestoreAnimation(task);
        }
      }

      _deletedFolders.removeWhere((folder) => folder['id'] == folderId);
      _expandedDeletedFolderIds.remove(folderId);
      _selectedTask = null;
    });
  }

  void _handleKeyboardEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;

    final focusedWidget = FocusManager.instance.primaryFocus?.context?.widget;
    final bool isEditingText = focusedWidget is EditableText;

    if (isEditingText) return;

    final bool isDeleteKey =
        event.logicalKey == LogicalKeyboardKey.delete ||
        event.logicalKey == LogicalKeyboardKey.backspace;

    if (!isDeleteKey) return;

    _moveSelectedTaskToTrash();
  }

  int _getTaskCount(String folderName) {
    if (folderName == 'Completed') {
      return _getGlobalCompletedCount();
    }

    return tasks.where((task) {
      return task['folder'] == folderName &&
          task['folder'] != 'Trash' &&
          task['isDone'] != true;
    }).length;
  }

  void _moveFolder(String name, int offset) {
    if (_currentSort != FolderSort.manual) return;

    setState(() {
      List<String> sorted = _getSortedFolders();

      int oldIndex = sorted.indexOf(name);
      int newIndex = oldIndex + offset;

      if (newIndex < 0 || newIndex >= sorted.length) return;

      String neighbor = sorted[newIndex];

      int masterOldIndex = _masterFolderList.indexOf(name);
      int masterNewIndex = _masterFolderList.indexOf(neighbor);

      String temp = _masterFolderList[masterOldIndex];
      _masterFolderList[masterOldIndex] = _masterFolderList[masterNewIndex];
      _masterFolderList[masterNewIndex] = temp;
    });
  }

  void _addNewFolder() {
    String name = _newFolderController.text.trim();

    if (name.isEmpty) {
      setState(() => _isAddingFolder = false);
      return;
    }

    String finalName = _resolveDuplicateName(name, '');

    setState(() {
      _masterFolderList.add(finalName);
      _folderColors[finalName] = customGrayBlue;
      _showPriorityFirstByFolder[finalName] = false;
      _showAwaitingOnlyByFolder[finalName] = false;

      _newFolderController.clear();
      _isAddingFolder = false;
      _selectedTask = null;
      _removeEmptyUnselectedTasks();
    });
  }

  String _resolveDuplicateName(String input, String currentName) {
    if (input == currentName) return input;
    if (!_masterFolderList.contains(input)) return input;

    int counter = 1;
    String newName = '$input ($counter)';

    while (_masterFolderList.contains(newName)) {
      counter++;
      newName = '$input ($counter)';
    }

    return newName;
  }

  void _renameFolder(String oldName, String newName) {
    String cleaned = newName.trim();

    if (cleaned.isEmpty || cleaned == oldName) return;

    String finalName = _resolveDuplicateName(cleaned, oldName);

    setState(() {
      int index = _masterFolderList.indexOf(oldName);

      if (index == -1) return;

      _masterFolderList[index] = finalName;

      _folderColors[finalName] =
          _folderColors.remove(oldName) ?? customGrayBlue;

      if (_showPriorityFirstByFolder.containsKey(oldName)) {
        _showPriorityFirstByFolder[finalName] =
            _showPriorityFirstByFolder.remove(oldName) ?? false;
      }

      if (_showAwaitingOnlyByFolder.containsKey(oldName)) {
        _showAwaitingOnlyByFolder[finalName] =
            _showAwaitingOnlyByFolder.remove(oldName) ?? false;
      }

      if (_pinnedFolders.contains(oldName)) {
        _pinnedFolders[_pinnedFolders.indexOf(oldName)] = finalName;
      }

      for (var task in tasks) {
        if (task['folder'] == oldName) {
          task['folder'] = finalName;
        }

        if (task['previousFolder'] == oldName) {
          task['previousFolder'] = finalName;
        }

        final List<Map<String, dynamic>> history = _getRepeatCompletionHistory(
          task,
        );

        for (final entry in history) {
          if (entry['folder'] == oldName) {
            entry['folder'] = finalName;
          }
        }

        task['repeatCompletionHistory'] = history;
      }

      if (_activeFolderName == oldName) {
        _activeFolderName = finalName;
      }
    });
  }

  void _deleteFolder(String folderName) {
    showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: const Text('Delete Folder?'),
          content: Text(
            'Are you sure you want to delete "$folderName"? Its contents will move to Trash.',
          ),
          actions: [
            CupertinoDialogAction(
              child: const Text('Cancel'),
              onPressed: () => Navigator.pop(context),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              child: const Text('Accept'),
              onPressed: () {
                final String deletedFolderId = DateTime.now()
                    .microsecondsSinceEpoch
                    .toString();

                final Color deletedFolderColor =
                    _folderColors[folderName] ?? customGrayBlue;

                setState(() {
                  _deletedFolders.add({
                    'id': deletedFolderId,
                    'name': folderName,
                    'color': deletedFolderColor,
                    'deletedDate': DateTime.now(),
                  });

                  for (var task in tasks) {
                    if (task['folder'] == folderName) {
                      task['previousFolder'] = folderName;
                      task['folder'] = 'Trash';
                      task['deletedWithFolder'] = true;
                      task['deletedFolderId'] = deletedFolderId;
                      task['autoFocusTitle'] = false;
                      task['animateRestore'] = false;
                    }
                  }

                  _masterFolderList.remove(folderName);
                  _pinnedFolders.remove(folderName);
                  _folderColors.remove(folderName);
                  _showPriorityFirstByFolder.remove(folderName);
                  _showAwaitingOnlyByFolder.remove(folderName);

                  if (_selectedTrackerFolders.contains(folderName)) {
                    _selectedTrackerFolders.remove(folderName);
                  }

                  if (_activeFolderName == folderName) {
                    _resetRemindersFiltersIfLeaving('Root');
                    _activeFolderName = 'Root';
                  }

                  _selectedTask = null;
                  _removeEmptyUnselectedTasks();
                });

                Navigator.pop(context);
              },
            ),
          ],
        );
      },
    );
  }

  List<String> _getSortedFolders() {
    List<String> pinned = [];
    List<String> unpinned = [];

    for (var folder in _masterFolderList) {
      if (_pinnedFolders.contains(folder)) {
        pinned.add(folder);
      } else {
        unpinned.add(folder);
      }
    }

    pinned.sort((a, b) {
      return _masterFolderList
          .indexOf(a)
          .compareTo(_masterFolderList.indexOf(b));
    });

    if (_currentSort == FolderSort.aToZ) {
      unpinned.sort((a, b) {
        return a.toLowerCase().compareTo(b.toLowerCase());
      });
    } else if (_currentSort == FolderSort.zToA) {
      unpinned.sort((a, b) {
        return b.toLowerCase().compareTo(a.toLowerCase());
      });
    } else if (_currentSort == FolderSort.taskCountHighToLow) {
      unpinned.sort((a, b) {
        return _getTaskCount(b).compareTo(_getTaskCount(a));
      });
    } else if (_currentSort == FolderSort.taskCountLowToHigh) {
      unpinned.sort((a, b) {
        return _getTaskCount(a).compareTo(_getTaskCount(b));
      });
    }

    return [...pinned, ...unpinned];
  }

  String _getFolderSortLabel() {
    switch (_currentSort) {
      case FolderSort.aToZ:
        return 'A to Z';
      case FolderSort.zToA:
        return 'Z to A';
      case FolderSort.taskCountHighToLow:
        return '(+)# to (-)#';
      case FolderSort.taskCountLowToHigh:
        return '(-)# to (+)#';
      case FolderSort.manual:
        return 'Manual';
    }
  }

  void _toggleRootSortFilterDropdown() {
    if (_rootSortFilterEntry != null) {
      _rootSortFilterEntry!.remove();
      _rootSortFilterEntry = null;
      return;
    }

    final List<Map<String, dynamic>> sortOptions = [
      {'label': 'Manual', 'sort': FolderSort.manual},
      {'label': 'A to Z', 'sort': FolderSort.aToZ},
      {'label': 'Z to A', 'sort': FolderSort.zToA},
      {'label': '(+)# to (-)#', 'sort': FolderSort.taskCountHighToLow},
      {'label': '(-)# to (+)#', 'sort': FolderSort.taskCountLowToHigh},
    ];

    _rootSortFilterEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _toggleRootSortFilterDropdown,
                child: Container(color: Colors.transparent),
              ),
            ),
            Positioned(
              child: CompositedTransformFollower(
                link: _rootSortFilterLink,
                showWhenUnlinked: false,
                offset: const Offset(-110, 34),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Material(
                      elevation: 10,
                      color: const Color(0xFF2A2A2A).withOpacity(0.86),
                      child: Container(
                        width: 145,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                            width: 0.5,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: sortOptions.map((option) {
                            final String label = option['label'] as String;
                            final FolderSort sort =
                                option['sort'] as FolderSort;

                            final bool isSelected = _currentSort == sort;

                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  _currentSort = sort;
                                  _selectedTask = null;
                                  _removeEmptyUnselectedTasks();
                                });

                                _toggleRootSortFilterDropdown();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                color: Colors.transparent,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      label,
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        color: Colors.white,
                                      ),
                                    ),
                                    if (isSelected)
                                      const Icon(
                                        CupertinoIcons.checkmark,
                                        size: 12,
                                        color: customGrayBlue,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context).insert(_rootSortFilterEntry!);
  }

  void _toggleChartFilterDropdown() {
    if (_chartFilterEntry != null) {
      _chartFilterEntry!.remove();
      _chartFilterEntry = null;
      return;
    }

    _chartFilterEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _toggleChartFilterDropdown,
                child: Container(color: Colors.transparent),
              ),
            ),
            Positioned(
              child: CompositedTransformFollower(
                link: _chartFilterLink,
                showWhenUnlinked: false,
                offset: const Offset(0, 32),
                child: Material(
                  elevation: 12,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: Container(
                    width: 130,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: const BoxDecoration(color: Color(0xFF2A2A2A)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children:
                          ['count', 'daily', 'weekly', 'monthly', 'yearly'].map(
                            (filter) {
                              return DropdownHoverOption(
                                label: filter,
                                onTap: () {
                                  setState(() {
                                    _selectedChartFilter = filter;
                                  });

                                  _toggleChartFilterDropdown();
                                },
                              );
                            },
                          ).toList(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context).insert(_chartFilterEntry!);
  }

  void _toggleFilterDropdown() {
    if (_filterEntry != null) {
      _filterEntry!.remove();
      _filterEntry = null;
      return;
    }

    final bool isRemindersFolder = _activeFolderName == 'Reminders';

    _filterEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _toggleFilterDropdown,
                child: Container(color: Colors.transparent),
              ),
            ),
            Positioned(
              child: CompositedTransformFollower(
                link: _filterLink,
                showWhenUnlinked: false,
                offset: const Offset(-120, 35),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Material(
                      elevation: 10,
                      color: const Color(0xFF2A2A2A).withOpacity(0.8),
                      child: Container(
                        width: 145,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.white.withOpacity(0.1),
                            width: 0.5,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isRemindersFolder)
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _showSubfoldersInReminders =
                                        !_showSubfoldersInReminders;
                                  });

                                  _toggleFilterDropdown();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  color: Colors.transparent,
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Subfolders',
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: Colors.white,
                                        ),
                                      ),
                                      if (_showSubfoldersInReminders)
                                        const Icon(
                                          CupertinoIcons.checkmark,
                                          size: 12,
                                          color: customGrayBlue,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _togglePriorityFirstForActiveFolder();
                                });

                                _toggleFilterDropdown();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                color: Colors.transparent,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Priority first',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        color: Colors.white,
                                      ),
                                    ),
                                    if (_isPriorityFirstEnabledForActiveFolder())
                                      const Icon(
                                        CupertinoIcons.checkmark,
                                        size: 12,
                                        color: customGrayBlue,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _toggleAwaitingOnlyForActiveFolder();
                                });

                                _toggleFilterDropdown();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                color: Colors.transparent,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Awaiting',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        color: Colors.white,
                                      ),
                                    ),
                                    if (_isAwaitingOnlyEnabledForActiveFolder())
                                      const Icon(
                                        CupertinoIcons.checkmark,
                                        size: 12,
                                        color: customGrayBlue,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context).insert(_filterEntry!);
  }

  void _incrementStackedData(
    Map<String, Map<String, int>> stackedData,
    String xKey,
    String segmentKey,
  ) {
    if (!stackedData.containsKey(xKey)) return;

    stackedData[xKey]![segmentKey] = (stackedData[xKey]![segmentKey] ?? 0) + 1;
  }

  List<DateTime> _getCurrentWeekDates() {
    final DateTime now = DateTime.now();
    final DateTime monday = _dateOnly(
      now.subtract(Duration(days: now.weekday - 1)),
    );

    return List.generate(7, (index) => monday.add(Duration(days: index)));
  }

  String _getCalendarWeekRangeLabel() {
    final List<DateTime> weekDates = _getCurrentWeekDates();

    final DateTime start = weekDates.first;
    final DateTime end = weekDates.last;

    if (start.month == end.month) {
      return '${DateFormat('MMM d').format(start)}-${end.day}, ${end.year}';
    }

    return '${DateFormat('MMM d').format(start)} - ${DateFormat('MMM d').format(end)}, ${end.year}';
  }

  bool _taskBelongsToCalendarDate(Map<String, dynamic> task, DateTime date) {
    if (task['folder'] == 'Trash') return false;
    if (task['isDone'] == true) return false;

    final DateTime targetDay = _dateOnly(date);

    if (_isRepeatTask(task)) {
      return _repeatTaskOccursOnDate(task, targetDay);
    }

    final DateTime? dueDate = _safeTaskDueDate(task);

    if (dueDate == null) return false;

    final DateTime dueDay = _dateOnly(dueDate);

    return dueDay.isAtSameMomentAs(targetDay);
  }

  String _getCalendarHourKey(Map<String, dynamic> task) {
    final bool showDueTime = task['showDueTime'] == true;
    final String rawTime = (task['dueTime'] ?? '').toString().trim();

    if (!showDueTime || rawTime.isEmpty) {
      return 'No time';
    }

    try {
      final DateTime parsed = DateFormat('HH:mm').parseStrict(rawTime);
      return DateFormat('HH:00').format(parsed);
    } catch (_) {
      return rawTime;
    }
  }

  List<String> _getCalendarHourRows() {
    return [
      'No time',
      ...List.generate(24, (index) {
        return '${index.toString().padLeft(2, '0')}:00';
      }),
    ];
  }

  Map<String, int> _getCalendarFolderCountsForDateAndHour({
    required DateTime date,
    required String hourKey,
  }) {
    final Map<String, int> folderCounts = {};

    final List<Map<String, dynamic>> matchingTasks = tasks.where((task) {
      if (!_taskBelongsToCalendarDate(task, date)) return false;

      return _getCalendarHourKey(task) == hourKey;
    }).toList();

    for (final task in matchingTasks) {
      final String folderName = (task['folder'] ?? 'Reminders').toString();

      folderCounts[folderName] = (folderCounts[folderName] ?? 0) + 1;
    }

    return folderCounts;
  }

  Color _getCalendarContributionColor(int count) {
    return _getIntensityColor(count, false);
  }

  @override
  Widget build(BuildContext context) {
    final bool isRoot =
        _activeFolderName == 'Root' &&
        !_isTrashView &&
        !_isTrackerView &&
        !_isCalendarView;

    final List<Map<String, dynamic>> filteredTasks = tasks.where((task) {
      if (_isTrashView) {
        return task['folder'] == 'Trash' && task['deletedWithFolder'] != true;
      }

      if (_activeFolderName == 'Completed') {
        return task['isDone'] && task['folder'] != 'Trash';
      }

      if (_activeFolderName == 'Reminders') {
        if (_showSubfoldersInReminders) {
          return !task['isDone'] && task['folder'] != 'Trash';
        }

        return !task['isDone'] && task['folder'] == 'Reminders';
      }

      return !task['isDone'] && task['folder'] == _activeFolderName;
    }).toList();

    if (_showPriorityOnlyInReminders &&
        _activeFolderName == 'Reminders' &&
        !_isTrashView &&
        !_isTrackerView &&
        !_isCalendarView) {
      filteredTasks.removeWhere((task) {
        return task['isPriority'] != true;
      });
    }

    if (_isAwaitingOnlyEnabledForActiveFolder() &&
        !_isTrashView &&
        !_isTrackerView &&
        !_isCalendarView) {
      filteredTasks.removeWhere((task) {
        return !_isAwaitingCompletionTask(task);
      });
    }

    for (final task in filteredTasks) {
      if (_isRepeatTask(task)) {
        task['missedRepeatCount'] = _getMissedRepeatCount(task);
      }
    }

    final List<Map<String, dynamic>> displayTasks =
        (!_isTrashView && !_isTrackerView && !_isCalendarView && !isRoot)
        ? _sortRemindersForDisplay(filteredTasks)
        : filteredTasks;

    return CupertinoTheme(
      data: CupertinoThemeData(
        brightness: _isDark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: bg,
        primaryColor: customGrayBlue,
        textTheme: CupertinoTextThemeData(
          textStyle: GoogleFonts.inter(color: text, fontSize: 15),
          navActionTextStyle: GoogleFonts.inter(color: customGrayBlue),
          navTitleTextStyle: GoogleFonts.inter(
            color: text,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      child: KeyboardListener(
        focusNode: _keyboardFocusNode,
        autofocus: true,
        onKeyEvent: _handleKeyboardEvent,
        child: CupertinoPageScaffold(
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                width: _isSidebarOpen ? 280 : 0,
                clipBehavior: Clip.hardEdge,
                decoration: BoxDecoration(
                  color: sidebarBg,
                  border: Border(right: BorderSide(color: border)),
                ),
                child: OverflowBox(
                  minWidth: 280,
                  maxWidth: 280,
                  alignment: Alignment.topLeft,
                  child: SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Reminders',
                                style: GoogleFonts.inter(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: text,
                                ),
                              ),
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                minSize: 0,
                                onPressed: () {
                                  setState(() => _isSidebarOpen = false);
                                },
                                child: const Icon(
                                  CupertinoIcons.sidebar_left,
                                  color: customGrayBlue,
                                  size: 28,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            children: [
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _resetRemindersFiltersIfLeaving('Root');

                                    _isFoldersExpanded = !_isFoldersExpanded;
                                    _isTrashView = false;
                                    _isTrackerView = false;
                                    _isCalendarView = false;
                                    _selectedTask = null;
                                    _removeEmptyUnselectedTasks();
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isRoot
                                        ? customGrayBlue.withOpacity(0.1)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        'Folders',
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w600,
                                          color: text,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        _isFoldersExpanded
                                            ? CupertinoIcons.chevron_down
                                            : CupertinoIcons.chevron_right,
                                        size: 14,
                                        color: text,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              AnimatedCrossFade(
                                firstChild: const SizedBox.shrink(),
                                secondChild: Padding(
                                  padding: const EdgeInsets.only(left: 18),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border(
                                        left: BorderSide(
                                          color: border,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      children: _getSortedFolders().map((
                                        folder,
                                      ) {
                                        return DeletableFolderItem(
                                          key: ValueKey('side_$folder'),
                                          name: folder,
                                          isActive:
                                              _activeFolderName == folder &&
                                              !_isTrashView &&
                                              !_isTrackerView &&
                                              !_isCalendarView,
                                          color:
                                              _folderColors[folder] ??
                                              customGrayBlue,
                                          isPinned: _pinnedFolders.contains(
                                            folder,
                                          ),
                                          isSystem:
                                              folder == 'Reminders' ||
                                              folder == 'Completed',
                                          onTap: () {
                                            setState(() {
                                              _resetRemindersFiltersIfLeaving(
                                                folder,
                                              );

                                              _activeFolderName = folder;
                                              _isTrashView = false;
                                              _isTrackerView = false;
                                              _isCalendarView = false;
                                              _selectedTask = null;
                                              _removeEmptyUnselectedTasks();
                                              FocusScope.of(context).unfocus();
                                            });
                                          },
                                          onDelete: () => _deleteFolder(folder),
                                          onRename: (value) {
                                            _renameFolder(folder, value);
                                          },
                                          onPin: () {
                                            setState(() {
                                              if (_pinnedFolders.contains(
                                                folder,
                                              )) {
                                                _pinnedFolders.remove(folder);
                                              } else {
                                                _pinnedFolders.add(folder);
                                              }
                                            });
                                          },
                                          textColor: text,
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                                crossFadeState: _isFoldersExpanded
                                    ? CrossFadeState.showSecond
                                    : CrossFadeState.showFirst,
                                duration: const Duration(milliseconds: 200),
                              ),
                              if (_isFoldersExpanded && _isAddingFolder)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 20,
                                    top: 4,
                                  ),
                                  child: CupertinoTextField(
                                    controller: _newFolderController,
                                    focusNode: _folderFocusNode,
                                    autofocus: true,
                                    maxLength: 25,
                                    placeholder: 'New...',
                                    style: GoogleFonts.inter(fontSize: 14),
                                    decoration: BoxDecoration(
                                      color: bg,
                                      border: Border.all(color: border),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    onSubmitted: (_) => _addNewFolder(),
                                  ),
                                ),
                              if (_isFoldersExpanded)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: CupertinoButton(
                                    padding: const EdgeInsets.only(
                                      top: 8,
                                      bottom: 8,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _selectedTask = null;
                                        _removeEmptyUnselectedTasks();
                                        _isAddingFolder = true;
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: customGrayBlue,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        CupertinoIcons.add,
                                        size: 14,
                                        color: customGrayBlue,
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 10),
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _resetRemindersFiltersIfLeaving('Root');

                                    _isTrackerView = true;
                                    _isTrashView = false;
                                    _isCalendarView = false;
                                    _activeFolderName = 'Root';
                                    _selectedTask = null;
                                    _removeEmptyUnselectedTasks();
                                    FocusScope.of(context).unfocus();
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _isTrackerView
                                        ? customGrayBlue.withOpacity(0.1)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.chart_bar,
                                        size: 16,
                                        color: _isTrackerView
                                            ? customGrayBlue
                                            : text.withOpacity(0.6),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Tracker',
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w600,
                                          color: text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _resetRemindersFiltersIfLeaving('Root');

                                    _isCalendarView = true;
                                    _isTrackerView = false;
                                    _isTrashView = false;
                                    _activeFolderName = 'Root';
                                    _selectedTask = null;
                                    _removeEmptyUnselectedTasks();
                                    FocusScope.of(context).unfocus();
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _isCalendarView
                                        ? customGrayBlue.withOpacity(0.1)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.calendar,
                                        size: 16,
                                        color: _isCalendarView
                                            ? customGrayBlue
                                            : text.withOpacity(0.6),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Calendar',
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w600,
                                          color: text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _resetRemindersFiltersIfLeaving('Root');

                                    _isTrashView = true;
                                    _isTrackerView = false;
                                    _isCalendarView = false;
                                    _activeFolderName = 'Root';
                                    _selectedTask = null;
                                    _removeEmptyUnselectedTasks();
                                    FocusScope.of(context).unfocus();
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _isTrashView
                                        ? customGrayBlue.withOpacity(0.1)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.trash,
                                        size: 16,
                                        color: _isTrashView
                                            ? customGrayBlue
                                            : text.withOpacity(0.6),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Trash',
                                        style: GoogleFonts.inter(
                                          fontWeight: FontWeight.w600,
                                          color: text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                minSize: 0,
                                onPressed: () {
                                  setState(() => _isDark = !_isDark);
                                },
                                child: Icon(
                                  _isDark
                                      ? CupertinoIcons.sun_max_fill
                                      : CupertinoIcons.moon_fill,
                                  color: customGrayBlue,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  color: bg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.only(
                          top: 25,
                          left: 16,
                          right: 16,
                        ),
                        child: Row(
                          children: [
                            if (!_isSidebarOpen)
                              GestureDetector(
                                onTap: () {
                                  setState(() => _isSidebarOpen = true);
                                },
                                child: const Icon(
                                  CupertinoIcons.sidebar_left,
                                  color: customGrayBlue,
                                  size: 28,
                                ),
                              ),
                            if (!_isSidebarOpen) const SizedBox(width: 16),
                            Expanded(
                              child: Row(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _resetRemindersFiltersIfLeaving('Root');

                                        _isTrashView = false;
                                        _isTrackerView = false;
                                        _isCalendarView = false;
                                        _activeFolderName = 'Root';
                                        _selectedTask = null;
                                        _removeEmptyUnselectedTasks();
                                      });
                                    },
                                    child: Text(
                                      'Folders',
                                      style: GoogleFonts.inter(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: isRoot
                                            ? customGrayBlue
                                            : CupertinoColors.systemGrey,
                                        decoration: isRoot
                                            ? null
                                            : TextDecoration.underline,
                                        decorationColor: CupertinoColors
                                            .systemGrey
                                            .withOpacity(0.3),
                                      ),
                                    ),
                                  ),
                                  if (!isRoot) ...[
                                    const Text(
                                      ' > ',
                                      style: TextStyle(
                                        color: CupertinoColors.systemGrey,
                                      ),
                                    ),
                                    Text(
                                      _isTrackerView
                                          ? 'Tracker'
                                          : (_isCalendarView
                                                ? 'Calendar'
                                                : (_isTrashView
                                                      ? 'Trash'
                                                      : _activeFolderName)),
                                      style: GoogleFonts.inter(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: text,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (isRoot)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CupertinoButton(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    minSize: 0,
                                    onPressed: () {
                                      setState(() {
                                        _selectedTask = null;
                                        _removeEmptyUnselectedTasks();
                                        _isAddingFolder = true;
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: customGrayBlue.withOpacity(
                                            0.6,
                                          ),
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'New Folder',
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          color: customGrayBlue,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  CompositedTransformTarget(
                                    link: _rootSortFilterLink,
                                    child: CupertinoButton(
                                      padding: EdgeInsets.zero,
                                      minSize: 0,
                                      onPressed: _toggleRootSortFilterDropdown,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color:
                                                _currentSort ==
                                                    FolderSort.manual
                                                ? text.withOpacity(0.22)
                                                : customGrayBlue.withOpacity(
                                                    0.65,
                                                  ),
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          color:
                                              _currentSort == FolderSort.manual
                                              ? Colors.transparent
                                              : customGrayBlue.withOpacity(
                                                  0.08,
                                                ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              CupertinoIcons
                                                  .slider_horizontal_3,
                                              size: 15,
                                              color:
                                                  _currentSort ==
                                                      FolderSort.manual
                                                  ? text.withOpacity(0.5)
                                                  : customGrayBlue,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              _getFolderSortLabel(),
                                              style: GoogleFonts.inter(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    _currentSort ==
                                                        FolderSort.manual
                                                    ? text.withOpacity(0.55)
                                                    : customGrayBlue,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else if (!_isTrashView &&
                                !_isTrackerView &&
                                !_isCalendarView &&
                                _activeFolderName != 'Completed')
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                minSize: 0,
                                onPressed: _addNewTask,
                                child: const Icon(
                                  CupertinoIcons.add,
                                  color: customGrayBlue,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!isRoot && !_isTrackerView && !_isCalendarView)
                        Padding(
                          padding: const EdgeInsets.only(
                            left: 16,
                            right: 16,
                            top: 12,
                            bottom: 8,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _isTrashView ? 'Trash' : _activeFolderName,
                                style: GoogleFonts.inter(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: _isTrashView
                                      ? pastelRed
                                      : (_folderColors[_activeFolderName] ??
                                            text),
                                ),
                              ),
                              if (_canShowReminderFilters)
                                CompositedTransformTarget(
                                  link: _filterLink,
                                  child: CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    minSize: 0,
                                    onPressed: _toggleFilterDropdown,
                                    child: Icon(
                                      CupertinoIcons.slider_horizontal_3,
                                      color:
                                          (_isPriorityFirstEnabledForActiveFolder() ||
                                              _isAwaitingOnlyEnabledForActiveFolder() ||
                                              (_activeFolderName ==
                                                      'Reminders' &&
                                                  (_showSubfoldersInReminders ||
                                                      _showPriorityOnlyInReminders)))
                                          ? customGrayBlue
                                          : text.withOpacity(0.5),
                                      size: 20,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Expanded(
                        child: _isTrackerView
                            ? _buildTrackerView()
                            : (_isCalendarView
                                  ? _buildCalendarView()
                                  : (_isTrashView
                                        ? _buildTrashView(filteredTasks)
                                        : (isRoot
                                              ? _buildDashboardGrid()
                                              : (_activeFolderName ==
                                                        'Completed'
                                                    ? _buildCompletedView()
                                                    : _buildTasksList(
                                                        displayTasks,
                                                      ))))),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarView() {
    final List<DateTime> weekDates = _getCurrentWeekDates();
    final List<String> hourRows = _getCalendarHourRows();

    final double scrollableGridWidth =
        _calendarNoTimeColumnWidth + (_calendarHourColumnWidth * 24);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Calendar',
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: text,
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: sidebarBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: border),
                ),
                child: Text(
                  _getCalendarWeekRangeLabel(),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: text.withOpacity(0.7),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: sidebarBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              clipBehavior: Clip.antiAlias,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double bodyHeight =
                      constraints.maxHeight - _calendarHeaderHeight;
                  final double availableRowHeight = weekDates.isEmpty
                      ? _calendarRowMinHeight
                      : bodyHeight / weekDates.length;
                  final double calendarRowHeight =
                      availableRowHeight > _calendarRowMinHeight
                      ? availableRowHeight
                      : _calendarRowMinHeight;

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: _calendarDayLabelWidth,
                        child: Column(
                          children: [
                            _buildCalendarFrozenDayHeader(),
                            Expanded(
                              child: CupertinoScrollbar(
                                controller: _calendarFrozenDaysScrollController,
                                notificationPredicate: (notification) {
                                  return notification.metrics.axis ==
                                      Axis.vertical;
                                },
                                child: SingleChildScrollView(
                                  controller:
                                      _calendarFrozenDaysScrollController,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: weekDates.map((date) {
                                      return _buildCalendarFrozenDayCell(
                                        date,
                                        rowHeight: calendarRowHeight,
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: CupertinoScrollbar(
                          controller: _calendarHorizontalScrollController,
                          notificationPredicate: (notification) {
                            return notification.metrics.axis == Axis.horizontal;
                          },
                          child: SingleChildScrollView(
                            controller: _calendarHorizontalScrollController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: scrollableGridWidth,
                              child: Column(
                                children: [
                                  _buildCalendarScrollableHourHeader(hourRows),
                                  Expanded(
                                    child: CupertinoScrollbar(
                                      controller:
                                          _calendarGridVerticalScrollController,
                                      notificationPredicate: (notification) {
                                        return notification.metrics.axis ==
                                            Axis.vertical;
                                      },
                                      child: SingleChildScrollView(
                                        controller:
                                            _calendarGridVerticalScrollController,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: weekDates.map((date) {
                                            return _buildCalendarScrollableDayRow(
                                              date: date,
                                              hourRows: hourRows,
                                              rowHeight: calendarRowHeight,
                                            );
                                          }).toList(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildCalendarHeatmapLegend(),
        ],
      ),
    );
  }

  Widget _buildCalendarFrozenDayHeader() {
    return SizedBox(
      height: _calendarHeaderHeight,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sidebarBg,
          border: Border(
            right: BorderSide(color: border),
            bottom: BorderSide(color: border),
          ),
        ),
        child: Text(
          'Day',
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: text.withOpacity(0.58),
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarScrollableHourHeader(List<String> hourRows) {
    return SizedBox(
      height: _calendarHeaderHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: sidebarBg,
          border: Border(bottom: BorderSide(color: border)),
        ),
        child: Row(
          children: hourRows.map((hourKey) {
            final bool isNoTime = hourKey == 'No time';

            return SizedBox(
              width: isNoTime
                  ? _calendarNoTimeColumnWidth
                  : _calendarHourColumnWidth,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isNoTime
                      ? customGrayBlue.withOpacity(0.08)
                      : Colors.transparent,
                  border: Border(
                    right: BorderSide(color: border.withOpacity(0.8)),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isNoTime
                        ? customGrayBlue.withOpacity(0.12)
                        : bg.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isNoTime
                          ? customGrayBlue.withOpacity(0.45)
                          : border,
                    ),
                  ),
                  child: Text(
                    hourKey,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isNoTime ? customGrayBlue : text.withOpacity(0.72),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCalendarFrozenDayCell(
    DateTime date, {
    required double rowHeight,
  }) {
    final bool isToday = DateUtils.isSameDay(date, DateTime.now());

    return SizedBox(
      height: rowHeight,
      child: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isToday
              ? customGrayBlue.withOpacity(0.08)
              : bg.withOpacity(0.22),
          border: Border(
            right: BorderSide(color: border),
            bottom: BorderSide(color: border.withOpacity(0.75), width: 0.6),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: isToday
                ? customGrayBlue.withOpacity(0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isToday
                  ? customGrayBlue.withOpacity(0.45)
                  : Colors.transparent,
            ),
          ),
          child: Text(
            _getCalendarDayLabel(date),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: isToday ? customGrayBlue : text.withOpacity(0.72),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarScrollableDayRow({
    required DateTime date,
    required List<String> hourRows,
    required double rowHeight,
  }) {
    return Container(
      height: rowHeight,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: border.withOpacity(0.75), width: 0.6),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...hourRows.map((hourKey) {
            final bool isNoTime = hourKey == 'No time';

            return SizedBox(
              width: isNoTime
                  ? _calendarNoTimeColumnWidth
                  : _calendarHourColumnWidth,
              child: _buildCalendarCell(
                date: date,
                hourKey: hourKey,
                isLastColumn: hourKey == hourRows.last,
                rowHeight: rowHeight,
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCalendarCell({
    required DateTime date,
    required String hourKey,
    required bool isLastColumn,
    required double rowHeight,
  }) {
    final Map<String, int> folderCounts =
        _getCalendarFolderCountsForDateAndHour(date: date, hourKey: hourKey);

    final List<MapEntry<String, int>> entries = folderCounts.entries.toList();

    entries.sort((a, b) {
      if (a.value != b.value) {
        return b.value.compareTo(a.value);
      }

      return a.key.toLowerCase().compareTo(b.key.toLowerCase());
    });

    return Container(
      height: rowHeight,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: hourKey == 'No time'
            ? customGrayBlue.withOpacity(0.025)
            : Colors.transparent,
        border: Border(
          right: BorderSide(
            color: isLastColumn ? Colors.transparent : border.withOpacity(0.75),
            width: 0.6,
          ),
        ),
      ),
      child: entries.isEmpty
          ? const SizedBox(height: 30)
          : Align(
              alignment: Alignment.centerLeft,
              child: _buildCalendarCellCountGrid(entries),
            ),
    );
  }

  Widget _buildCalendarCellCountGrid(List<MapEntry<String, int>> entries) {
    final List<Widget> tiles = [
      ...entries.take(5).map((entry) {
        return _buildCalendarContributionTile(
          folderName: entry.key,
          count: entry.value,
        );
      }),
      if (entries.length > 5) _buildCalendarOverflowTile(entries.length - 5),
    ];

    return SizedBox(
      width: _calendarCountGridWidth,
      height: _calendarCountGridHeight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: _buildCalendarCountGridRow(tiles.take(3).toList()),
          ),
          if (tiles.length > 3) ...[
            const SizedBox(height: _calendarCountTileSpacing),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: _buildCalendarCountGridRow(tiles.skip(3).toList()),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildCalendarCountGridRow(List<Widget> tiles) {
    return [
      for (int index = 0; index < tiles.length; index++) ...[
        if (index > 0) const SizedBox(width: _calendarCountTileSpacing),
        tiles[index],
      ],
    ];
  }

  Widget _buildCalendarHeatmapLegend() {
    return Align(
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Less',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: text.withOpacity(0.58),
            ),
          ),
          const SizedBox(width: 8),
          ...List.generate(10, (index) {
            final int count = index + 1;

            return Padding(
              padding: EdgeInsets.only(right: index == 9 ? 0 : 4),
              child: Container(
                width: 16,
                height: 10,
                decoration: BoxDecoration(
                  color: _getFolderHeatColor(
                    folderColor: customGrayBlue,
                    count: count,
                  ),
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                    color: border.withOpacity(0.45),
                    width: 0.6,
                  ),
                ),
              ),
            );
          }),
          const SizedBox(width: 8),
          Text(
            'More',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: text.withOpacity(0.58),
            ),
          ),
        ],
      ),
    );
  }

  double _getCalendarContributionOpacity(int count) {
    if (count <= 1) return 0.28;
    if (count <= 2) return 0.38;
    if (count <= 4) return 0.52;
    if (count <= 6) return 0.66;
    if (count <= 8) return 0.80;
    if (count <= 10) return 0.92;

    return 1.0;
  }

  Color _getFolderHeatColor({required Color folderColor, required int count}) {
    final double opacity = _getCalendarContributionOpacity(count);

    return Color.lerp(sidebarBg, folderColor, opacity)!;
  }

  Color _getReadableTextColor(Color backgroundColor) {
    final double luminance = backgroundColor.computeLuminance();

    if (luminance > 0.45) {
      return const Color(0xFF1F1F1F);
    }

    return Colors.white;
  }

  Widget _buildCalendarContributionTile({
    required String folderName,
    required int count,
  }) {
    final Color folderColor = _folderColors[folderName] ?? customGrayBlue;

    final Color heatColor = _getFolderHeatColor(
      folderColor: folderColor,
      count: count,
    );

    final Color countTextColor = _getReadableTextColor(heatColor);

    return Semantics(
      label: '$folderName: $count reminder${count == 1 ? '' : 's'}',
      child: Container(
        width: _calendarCountTileSize,
        height: _calendarCountTileSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: heatColor,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: folderColor.withOpacity(0.70), width: 0.8),
        ),
        child: Text(
          count > 9 ? '9+' : '$count',
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: GoogleFonts.inter(
            fontSize: 8,
            fontWeight: FontWeight.w800,
            color: countTextColor,
            height: 1,
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarOverflowTile(int extraFolderCount) {
    return Semantics(
      label: '$extraFolderCount more folder${extraFolderCount == 1 ? '' : 's'}',
      child: Container(
        width: _calendarCountTileSize,
        height: _calendarCountTileSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: text.withOpacity(0.16),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: text.withOpacity(0.24), width: 0.8),
        ),
        child: Text(
          '+$extraFolderCount',
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: GoogleFonts.inter(
            fontSize: extraFolderCount > 9 ? 6.5 : 7,
            fontWeight: FontWeight.w900,
            color: text.withOpacity(0.72),
            height: 1,
          ),
        ),
      ),
    );
  }

  // ----

  Widget _buildTrackerView() {
    final int totalCompletedCount = _getGlobalCompletedCount();

    final int pendingFilteredCount = tasks.where((task) {
      return !task['isDone'] &&
          task['folder'] != 'Trash' &&
          _selectedTrackerFolders.contains(task['folder']);
    }).length;

    List<String> xAxisLabels = [];
    Map<String, Map<String, int>> stackedData = {};

    DateTime now = DateTime.now();

    bool isOnlyCompletedSelected =
        _selectedTrackerFolders.length == 1 &&
        _selectedTrackerFolders.contains('Completed');

    bool isCompletedIncludedWithOthers = _selectedTrackerFolders.contains(
      'Completed',
    );

    if (_selectedChartFilter == 'count') {
      if (isOnlyCompletedSelected) {
        xAxisLabels = tasks
            .where((task) {
              return task['isDone'] && task['folder'] != 'Trash';
            })
            .map((task) => task['folder'] as String)
            .toSet()
            .toList();

        for (final task in tasks.where(_isRepeatTask)) {
          final List<Map<String, dynamic>> validHistory =
              _getValidRepeatCompletionHistory(task);

          for (final entry in validHistory) {
            final String folderName =
                (entry['folder'] ?? task['folder'] ?? 'Reminders').toString();

            if (!xAxisLabels.contains(folderName)) {
              xAxisLabels.add(folderName);
            }
          }
        }

        if (xAxisLabels.isEmpty) {
          xAxisLabels = ['Completed'];
        }
      } else {
        xAxisLabels = _selectedTrackerFolders.toList();
      }
    } else {
      if (_selectedChartFilter == 'daily') {
        xAxisLabels = [DateFormat('EEEE').format(now)];
      } else if (_selectedChartFilter == 'weekly') {
        for (int i = 6; i >= 0; i--) {
          xAxisLabels.add(
            DateFormat('E').format(now.subtract(Duration(days: i))),
          );
        }
      } else if (_selectedChartFilter == 'monthly') {
        int lastDay = DateTime(now.year, now.month + 1, 0).day;

        for (int i = 1; i <= lastDay; i++) {
          xAxisLabels.add(i.toString());
        }
      } else if (_selectedChartFilter == 'yearly') {
        for (int i = 11; i >= 0; i--) {
          xAxisLabels.add(
            DateFormat('MMM').format(DateTime(now.year, now.month - i, 1)),
          );
        }
      }
    }

    for (var label in xAxisLabels) {
      stackedData[label] = {};
    }

    for (var task in tasks.where((task) => task['folder'] != 'Trash')) {
      String folderName = task['folder'];
      bool isDone = task['isDone'];

      String segmentKey = folderName;
      bool shouldInclude = false;

      if (isOnlyCompletedSelected) {
        if (isDone || _getValidRepeatCompletionHistory(task).isNotEmpty) {
          shouldInclude = true;
        }
      } else {
        if (!isDone && _selectedTrackerFolders.contains(folderName)) {
          shouldInclude = true;
        } else if (isCompletedIncludedWithOthers) {
          if (isDone || _getValidRepeatCompletionHistory(task).isNotEmpty) {
            shouldInclude = true;
            segmentKey = 'Completed';
          }
        }
      }

      if (!shouldInclude) continue;

      if (_selectedChartFilter == 'count') {
        if (_isRepeatTask(task)) {
          final List<Map<String, dynamic>> validHistory =
              _getValidRepeatCompletionHistory(task);

          for (final entry in validHistory) {
            final String entryFolder =
                (entry['folder'] ?? task['folder'] ?? 'Reminders').toString();

            final String xKey = isOnlyCompletedSelected
                ? entryFolder
                : (isCompletedIncludedWithOthers ? 'Completed' : entryFolder);

            _incrementStackedData(stackedData, xKey, segmentKey);
          }
        } else {
          final String xKey = isOnlyCompletedSelected
              ? folderName
              : ((isDone && isCompletedIncludedWithOthers)
                    ? 'Completed'
                    : folderName);

          _incrementStackedData(stackedData, xKey, segmentKey);
        }

        continue;
      }

      if (_isRepeatTask(task) && !isDone) {
        if (!isCompletedIncludedWithOthers) {
          for (final label in xAxisLabels) {
            DateTime? dateForLabel;

            if (_selectedChartFilter == 'daily') {
              dateForLabel = now;
            } else if (_selectedChartFilter == 'weekly') {
              final int dayIndex = xAxisLabels.indexOf(label);
              dateForLabel = now.subtract(
                Duration(days: xAxisLabels.length - 1 - dayIndex),
              );
            } else if (_selectedChartFilter == 'monthly') {
              final int? day = int.tryParse(label);
              if (day != null) {
                dateForLabel = DateTime(now.year, now.month, day);
              }
            } else if (_selectedChartFilter == 'yearly') {
              final int monthIndex = xAxisLabels.indexOf(label);
              dateForLabel = DateTime(now.year, now.month - 11 + monthIndex, 1);
            }

            if (dateForLabel != null &&
                _repeatTaskOccursOnDate(task, dateForLabel)) {
              _incrementStackedData(stackedData, label, segmentKey);
            }
          }
        }

        if (isCompletedIncludedWithOthers) {
          final List<Map<String, dynamic>> validHistory =
              _getValidRepeatCompletionHistory(task);

          for (final entry in validHistory) {
            final DateTime completedAt = entry['completedAt'] as DateTime;

            String xKey = '';

            if (_selectedChartFilter == 'weekly') {
              xKey = DateFormat('E').format(completedAt);
            } else if (_selectedChartFilter == 'monthly' &&
                completedAt.month == now.month &&
                completedAt.year == now.year) {
              xKey = completedAt.day.toString();
            } else if (_selectedChartFilter == 'yearly') {
              xKey = DateFormat('MMM').format(completedAt);
            } else if (_selectedChartFilter == 'daily') {
              xKey = DateFormat('EEEE').format(completedAt);
            }

            if (xKey.isNotEmpty) {
              _incrementStackedData(stackedData, xKey, segmentKey);
            }
          }
        }

        continue;
      }

      String xKey = '';

      DateTime dateToUse =
          task['completedDate'] ?? task['createdDate'] ?? DateTime.now();

      if (_selectedChartFilter == 'weekly') {
        xKey = DateFormat('E').format(dateToUse);
      } else if (_selectedChartFilter == 'monthly' &&
          dateToUse.month == now.month &&
          dateToUse.year == now.year) {
        xKey = dateToUse.day.toString();
      } else if (_selectedChartFilter == 'yearly') {
        xKey = DateFormat('MMM').format(dateToUse);
      } else if (_selectedChartFilter == 'daily') {
        xKey = DateFormat('EEEE').format(dateToUse);
      }

      if (xKey.isNotEmpty) {
        _incrementStackedData(stackedData, xKey, segmentKey);
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              TrackerStatCard(
                label: 'Global Completed',
                count: totalCompletedCount,
                color: colorCompleted,
                textColor: text,
                borderColor: border,
              ),
              TrackerStatCard(
                label: 'Pending (Selected)',
                count: pendingFilteredCount,
                color: customGrayBlue,
                textColor: text,
                borderColor: border,
                subLabel: 'subfolders: ${_selectedTrackerFolders.length}',
              ),
              Container(
                width: 200,
                height: 100,
                decoration: BoxDecoration(
                  color: sidebarBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: CupertinoScrollbar(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    children: _masterFolderList.map((folderName) {
                      bool isSelected = _selectedTrackerFolders.contains(
                        folderName,
                      );

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              _selectedTrackerFolders.remove(folderName);
                            } else {
                              _selectedTrackerFolders.add(folderName);
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          color: Colors.transparent,
                          child: Row(
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: isSelected ? customGrayBlue : border,
                                    width: 1.5,
                                  ),
                                  borderRadius: BorderRadius.circular(3),
                                  color: isSelected
                                      ? customGrayBlue
                                      : Colors.transparent,
                                ),
                                child: isSelected
                                    ? const Icon(
                                        CupertinoIcons.checkmark,
                                        size: 10,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  folderName,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: text,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color:
                                      _folderColors[folderName] ??
                                      customGrayBlue,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 30),
          LayoutBuilder(
            builder: (context, constraints) {
              return Container(
                width: constraints.maxWidth,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: sidebarBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Task Distribution',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: text,
                          ),
                        ),
                        CompositedTransformTarget(
                          link: _chartFilterLink,
                          child: Container(
                            width: 100,
                            height: 28,
                            decoration: BoxDecoration(
                              color: sidebarBg,
                              border: Border.all(color: border),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: CupertinoButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              onPressed: _toggleChartFilterDropdown,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _selectedChartFilter,
                                    style: TextStyle(fontSize: 12, color: text),
                                  ),
                                  Icon(
                                    CupertinoIcons.chevron_down,
                                    size: 10,
                                    color: text,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (_selectedTrackerFolders.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Text(
                            'no subfolders selected',
                            style: GoogleFonts.inter(
                              color: CupertinoColors.systemGrey,
                            ),
                          ),
                        ),
                      )
                    else
                      TrackerBarChart(
                        labels: xAxisLabels,
                        stackedData: stackedData,
                        colors: _folderColors,
                        textColor: text,
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityOverviewCard() {
    final int priorityCount = _getPriorityTaskCount();

    return GestureDetector(
      onTap: () {
        setState(() {
          _activeFolderName = 'Reminders';
          _isTrashView = false;
          _isTrackerView = false;
          _isCalendarView = false;

          _showSubfoldersInReminders = true;
          _showPriorityOnlyInReminders = true;
          _showPriorityFirstInReminders = true;
          _showAwaitingOnlyInReminders = false;

          _selectedTask = null;
          _removeEmptyUnselectedTasks();

          FocusScope.of(context).unfocus();
        });
      },
      child: Container(
        width: 155,
        height: 72,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: sidebarBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: priorityCount > 0
                ? _priorityYellow.withOpacity(0.45)
                : border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _priorityYellow.withOpacity(0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _priorityYellow.withOpacity(0.45)),
              ),
              child: Text(
                '!',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  color: _priorityYellow,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Priority',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$priorityCount reminders',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: text.withOpacity(0.55),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAwaitingOverviewCard() {
    final int awaitingCount = _getAwaitingCompletionTaskCount();

    return GestureDetector(
      onTap: () {
        setState(() {
          _activeFolderName = 'Reminders';
          _isTrashView = false;
          _isTrackerView = false;
          _isCalendarView = false;

          _showSubfoldersInReminders = true;
          _showPriorityOnlyInReminders = false;
          _showPriorityFirstInReminders = false;
          _showAwaitingOnlyInReminders = true;

          _selectedTask = null;
          _removeEmptyUnselectedTasks();

          FocusScope.of(context).unfocus();
        });
      },
      child: Container(
        width: 190,
        height: 72,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: sidebarBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: awaitingCount > 0 ? colorAwaiting.withOpacity(0.45) : border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colorAwaiting.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colorAwaiting.withOpacity(0.45)),
              ),
              child: Icon(
                CupertinoIcons.exclamationmark_triangle_fill,
                size: 16,
                color: colorAwaiting.withOpacity(0.95),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Awaiting completion',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: text,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$awaitingCount reminders',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: text.withOpacity(0.55),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardGrid() {
    List<String> sorted = _getSortedFolders();

    DateTime now = DateTime.now();

    DateTime monday = now.subtract(Duration(days: now.weekday - 1));
    monday = DateTime(monday.year, monday.month, monday.day);

    List<DateTime> weekDates = List.generate(
      7,
      (index) => monday.add(Duration(days: index)),
    );

    List<DateTime> upcoming = weekDates.where((date) {
      return date.isAfter(now) && !DateUtils.isSameDay(date, now);
    }).toList();

    List<DateTime> passed = weekDates.where((date) {
      return date.isBefore(DateTime(now.year, now.month, now.day));
    }).toList();

    List<DateTime> sortedDisplayDays = [...upcoming, ...passed];

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Overview',
                    style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: text,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: sidebarBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: border),
                    ),
                    child: Text(
                      _getWeekRange(),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: text.withOpacity(0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 160,
                    height: 120,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _getIntensityColor(_getTasksForToday(), false),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.2)),
                    ),
                    child: Stack(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat('EEEE').format(now),
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              DateFormat('MMM d').format(now),
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          bottom: -5,
                          right: 0,
                          child: Text(
                            '${_getTasksForToday()}',
                            style: GoogleFonts.inter(
                              fontSize: 42,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          children: List.generate(3, (index) {
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: index == 2 ? 0 : 8,
                                ),
                                child: _buildSmallDaySquare(
                                  sortedDisplayDays[index],
                                  now,
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: List.generate(3, (index) {
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: index == 2 ? 0 : 8,
                                ),
                                child: _buildSmallDaySquare(
                                  sortedDisplayDays[index + 3],
                                  now,
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 24, right: 24, bottom: 18),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _buildPriorityOverviewCard(),
                _buildAwaitingOverviewCard(),
              ],
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: SizedBox(
              width: double.infinity,
              child: Align(
                alignment: Alignment.topLeft,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    ...sorted.map((folder) {
                      return DashboardFolderCard(
                        key: ValueKey('grid_$folder'),
                        name: folder,
                        taskCount: _getTaskCount(folder),
                        color: _folderColors[folder] ?? customGrayBlue,
                        isPinned: _pinnedFolders.contains(folder),
                        isSystem:
                            folder == 'Reminders' || folder == 'Completed',
                        isManualMode: _currentSort == FolderSort.manual,
                        customColorSlot: _customStoredColor,
                        onTap: () {
                          setState(() {
                            _resetRemindersFiltersIfLeaving(folder);

                            _activeFolderName = folder;
                            _isTrashView = false;
                            _isTrackerView = false;
                            _isCalendarView = false;
                            _selectedTask = null;
                            _removeEmptyUnselectedTasks();
                          });
                        },
                        onMove: (offset) => _moveFolder(folder, offset),
                        onRename: (name) => _renameFolder(folder, name),
                        onPin: () {
                          setState(() {
                            if (_pinnedFolders.contains(folder)) {
                              _pinnedFolders.remove(folder);
                            } else {
                              _pinnedFolders.add(folder);
                            }
                          });
                        },
                        onColorChange: (color, isCustomColor) {
                          setState(() {
                            _folderColors[folder] = color;

                            if (isCustomColor) {
                              _customStoredColor = color;
                            }
                          });
                        },
                        onDelete: () => _deleteFolder(folder),
                        borderColor: border,
                        textColor: text,
                        bg: bg,
                      );
                    }),
                    if (_isAddingFolder)
                      Container(
                        width: 160,
                        height: 100,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: sidebarBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: customGrayBlue),
                        ),
                        child: CupertinoTextField(
                          controller: _newFolderController,
                          focusNode: _folderFocusNode,
                          autofocus: true,
                          maxLength: 25,
                          placeholder: 'Name...',
                          style: GoogleFonts.inter(fontSize: 14),
                          decoration: null,
                          onSubmitted: (_) => _addNewFolder(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSmallDaySquare(DateTime date, DateTime today) {
    int count = _getTasksForDate(date);

    bool hasPassed = date.isBefore(
      DateTime(today.year, today.month, today.day),
    );

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: _getIntensityColor(count, hasPassed),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasPassed ? border : Colors.white.withOpacity(0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DateFormat('E').format(date).toUpperCase(),
                style: GoogleFonts.inter(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: hasPassed ? text.withOpacity(0.3) : Colors.white70,
                ),
              ),
              Text(
                '${date.day}',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: hasPassed ? text.withOpacity(0.4) : Colors.white,
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                '$count',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: hasPassed
                      ? text.withOpacity(0.2)
                      : Colors.white.withOpacity(0.9),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRestoreButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minSize: 0,
      onPressed: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: customGrayBlue.withOpacity(0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: customGrayBlue.withOpacity(0.35),
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: customGrayBlue,
          ),
        ),
      ),
    );
  }

  Widget _buildCompletedView() {
    final List<Map<String, dynamic>> completedItems =
        _getCompletedDisplayItems();

    if (completedItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Text(
            'No completed reminders yet',
            style: GoogleFonts.inter(color: CupertinoColors.systemGrey),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(top: 5, bottom: 20),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Column(
              children: completedItems.map<Widget>((item) {
                if (item['type'] == 'repeat') {
                  final Map<String, dynamic> sourceTask =
                      item['sourceTask'] as Map<String, dynamic>;

                  final Map<String, dynamic> historyEntry =
                      item['historyEntry'] as Map<String, dynamic>;

                  return _buildCompletedRepeatOccurrenceCard(
                    sourceTask: sourceTask,
                    historyEntry: historyEntry,
                  );
                }

                final Map<String, dynamic> task =
                    item['task'] as Map<String, dynamic>;

                return ReminderRow(
                  key: ValueKey('completed_${tasks.indexOf(task)}'),
                  taskId: tasks.indexOf(task) + 1,
                  taskData: task,
                  isSelected: identical(_selectedTask, task),
                  autofocusTitle: task['autoFocusTitle'] == true,
                  onSelect: () => _selectTask(task),
                  onStartTextEditing: _startEditingTaskText,
                  onTapOutside: _clearSelectedTask,
                  onDeleteIfEmpty: () => _deleteTaskIfEmpty(task),
                  onFinishEditing: _finishEditingReminder,
                  onComplete: () => _completeTask(task),
                  onUndoLastRepeatCompletion: () =>
                      _undoLastRepeatCompletion(task),
                  onChanged: (value) {
                    setState(() {
                      final bool wasDone = task['isDone'] == true;
                      task.addAll(value);

                      if (wasDone && task['isDone'] != true) {
                        task['completedDate'] = null;
                        _markTaskForRestoreAnimation(task);
                      }

                      _normalizeRepeatTask(task);
                    });
                  },
                  onRestoreAnimationFinished: () {
                    setState(() {
                      _clearRestoreAnimationFlag(task);
                    });
                  },
                  textColor: text,
                  border: border,
                  activeBg: sidebarBg,
                  mainBg: bg,
                  folderColor: _folderColors[task['folder']],
                  activeFolder: 'Completed',
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompletedRepeatOccurrenceCard({
    required Map<String, dynamic> sourceTask,
    required Map<String, dynamic> historyEntry,
  }) {
    final DateTime completedAt = historyEntry['completedAt'] is DateTime
        ? historyEntry['completedAt'] as DateTime
        : DateTime.now();

    final DateTime occurrenceDate = historyEntry['occurrenceDate'] is DateTime
        ? historyEntry['occurrenceDate'] as DateTime
        : completedAt;

    final String folderName =
        (historyEntry['folder'] ?? sourceTask['folder'] ?? 'Reminders')
            .toString();

    final String repeat = (sourceTask['repeat'] ?? 'none').toString();

    final Color folderColor = _folderColors[folderName] ?? customGrayBlue;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          bottom: BorderSide(color: border.withOpacity(0.75), width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: colorCompleted,
            ),
            child: const Icon(
              CupertinoIcons.checkmark,
              size: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (sourceTask['title'] ?? 'Untitled reminder').toString(),
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    color: CupertinoColors.systemGrey,
                    decoration: TextDecoration.lineThrough,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _completedInfoBadge(folderName, color: folderColor),
                    _completedInfoBadge(
                      'Repeats $repeat',
                      color: customGrayBlue,
                    ),
                    _completedInfoBadge(
                      'Occurrence: ${DateFormat('MM/dd/yyyy').format(occurrenceDate)}',
                    ),
                    _completedInfoBadge(
                      'Completed: ${DateFormat('MM/dd/yyyy HH:mm').format(completedAt)}',
                      color: colorCompleted,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minSize: 0,
            onPressed: () {
              _undoRepeatCompletionEntry(sourceTask, historyEntry);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: colorAwaiting.withOpacity(0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: colorAwaiting.withOpacity(0.35),
                  width: 0.8,
                ),
              ),
              child: Text(
                'Undo',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colorAwaiting,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _completedInfoBadge(String label, {Color? color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color?.withOpacity(0.06),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color?.withOpacity(0.5) ?? border),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 11,
          color: color ?? text.withOpacity(0.65),
        ),
      ),
    );
  }

  Widget _buildTrashView(List<Map<String, dynamic>> individuallyDeletedTasks) {
    final bool hasDeletedFolders = _deletedFolders.isNotEmpty;
    final bool hasDeletedReminders = individuallyDeletedTasks.isNotEmpty;

    if (!hasDeletedFolders && !hasDeletedReminders) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Text(
            'Trash is empty',
            style: GoogleFonts.inter(color: CupertinoColors.systemGrey),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(top: 5, bottom: 24),
      children: [
        if (hasDeletedReminders) ...[
          Padding(
            padding: const EdgeInsets.only(
              left: 28,
              right: 28,
              top: 8,
              bottom: 8,
            ),
            child: Text(
              'Deleted reminders',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: text.withOpacity(0.55),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: individuallyDeletedTasks.map((task) {
                final bool isTaskSelected = identical(_selectedTask, task);

                final Color selectedBg = _isDark
                    ? const Color(0xFF2A2A2A)
                    : const Color(0xFFEFEFEF);

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: isTaskSelected ? selectedBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        color: Colors.transparent,
                        padding: const EdgeInsets.only(
                          top: 8,
                          right: 14,
                          bottom: 2,
                        ),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _buildRestoreButton(
                            label: 'Restore',
                            onPressed: () => _restoreIndividualTask(task),
                          ),
                        ),
                      ),
                      ReminderRow(
                        key: ValueKey(task),
                        taskId: tasks.indexOf(task) + 1,
                        taskData: task,
                        isSelected: isTaskSelected,
                        autofocusTitle: task['autoFocusTitle'] == true,
                        onSelect: () => _selectTask(task),
                        onStartTextEditing: _startEditingTaskText,
                        onTapOutside: _clearSelectedTask,
                        onDeleteIfEmpty: () => _deleteTaskIfEmpty(task),
                        onFinishEditing: _finishEditingReminder,
                        onComplete: () => _completeTask(task),
                        onUndoLastRepeatCompletion: () =>
                            _undoLastRepeatCompletion(task),
                        onChanged: (value) {
                          setState(() {
                            task.addAll(value);
                            _normalizeRepeatTask(task);
                          });
                        },
                        onRestoreAnimationFinished: () {
                          setState(() {
                            _clearRestoreAnimationFlag(task);
                          });
                        },
                        textColor: text,
                        border: border,
                        activeBg: sidebarBg,
                        mainBg: isTaskSelected ? selectedBg : bg,
                        folderColor:
                            _folderColors[task['previousFolder']] ??
                            customGrayBlue,
                        activeFolder: 'Trash',
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        if (hasDeletedFolders) ...[
          Padding(
            padding: const EdgeInsets.only(
              left: 28,
              right: 28,
              top: 18,
              bottom: 8,
            ),
            child: Text(
              'Deleted folders',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: text.withOpacity(0.55),
              ),
            ),
          ),
          ..._deletedFolders.map(_buildDeletedFolderTrashCard),
        ],
      ],
    );
  }

  Widget _buildDeletedFolderTrashCard(Map<String, dynamic> deletedFolder) {
    final String folderId = deletedFolder['id'];
    final String folderName = deletedFolder['name'];
    final Color folderColor = deletedFolder['color'] ?? customGrayBlue;
    final DateTime? deletedDate = deletedFolder['deletedDate'];

    final bool isExpanded = _expandedDeletedFolderIds.contains(folderId);

    final List<Map<String, dynamic>> folderTasks = tasks.where((task) {
      return task['folder'] == 'Trash' &&
          task['deletedWithFolder'] == true &&
          task['deletedFolderId'] == folderId;
    }).toList();

    final Color folderCardBg = _isDark
        ? const Color(0xFF222222)
        : const Color(0xFFF4F4F4);

    final Color nestedTaskBg = _isDark
        ? const Color(0xFF2A2A2A)
        : const Color(0xFFEFEFEF);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        decoration: BoxDecoration(
          color: folderCardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
        ),
        child: Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  if (isExpanded) {
                    _expandedDeletedFolderIds.remove(folderId);
                  } else {
                    _expandedDeletedFolderIds.add(folderId);
                  }

                  _selectedTask = null;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      isExpanded
                          ? CupertinoIcons.chevron_down
                          : CupertinoIcons.chevron_right,
                      size: 14,
                      color: text.withOpacity(0.55),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: folderColor,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(CupertinoIcons.folder, size: 18, color: folderColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        folderName,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: text,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    _buildRestoreButton(
                      label: 'Restore folder',
                      onPressed: () => _restoreDeletedFolder(deletedFolder),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: border),
                      ),
                      child: Text(
                        '${folderTasks.length} reminders',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: text.withOpacity(0.6),
                        ),
                      ),
                    ),
                    if (deletedDate != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        DateFormat('MM/dd/yyyy').format(deletedDate),
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          color: text.withOpacity(0.35),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            AnimatedCrossFade(
              firstChild: const SizedBox.shrink(),
              secondChild: folderTasks.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'This deleted folder is empty',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: CupertinoColors.systemGrey,
                          ),
                        ),
                      ),
                    )
                  : Container(
                      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                      decoration: BoxDecoration(
                        color: nestedTaskBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        children: folderTasks.map((task) {
                          return Column(
                            children: [
                              Container(
                                color: nestedTaskBg,
                                padding: const EdgeInsets.only(
                                  top: 6,
                                  right: 14,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: _buildRestoreButton(
                                    label: 'Restore to Reminders',
                                    onPressed: () =>
                                        _restoreTaskFromDeletedFolder(task),
                                  ),
                                ),
                              ),
                              ReminderRow(
                                key: ValueKey(task),
                                taskId: tasks.indexOf(task) + 1,
                                taskData: task,
                                isSelected: identical(_selectedTask, task),
                                autofocusTitle: task['autoFocusTitle'] == true,
                                onSelect: () => _selectTask(task),
                                onStartTextEditing: _startEditingTaskText,
                                onTapOutside: _clearSelectedTask,
                                onDeleteIfEmpty: () => _deleteTaskIfEmpty(task),
                                onFinishEditing: _finishEditingReminder,
                                onComplete: () => _completeTask(task),
                                onUndoLastRepeatCompletion: () =>
                                    _undoLastRepeatCompletion(task),
                                onChanged: (value) {
                                  setState(() {
                                    task.addAll(value);
                                    _normalizeRepeatTask(task);
                                  });
                                },
                                onRestoreAnimationFinished: () {
                                  setState(() {
                                    _clearRestoreAnimationFlag(task);
                                  });
                                },
                                textColor: text,
                                border: border,
                                activeBg: nestedTaskBg,
                                mainBg: nestedTaskBg,
                                folderColor: folderColor,
                                activeFolder: 'Trash',
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
              crossFadeState: isExpanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 180),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTasksList(List<Map<String, dynamic>> filtered) {
    if (filtered.isEmpty) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _canCreateReminderFromBlankArea
            ? _createTaskFromBlankArea
            : null,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Text(
              'No items to show',
              style: GoogleFonts.inter(color: CupertinoColors.systemGrey),
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _canCreateReminderFromBlankArea ? _createTaskFromBlankArea : null,
      child: ListView(
        padding: const EdgeInsets.only(top: 5, bottom: 20),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(
                children: filtered.map<Widget>((task) {
                  return ReminderRow(
                    key: ValueKey(task),
                    taskId: tasks.indexOf(task) + 1,
                    taskData: task,
                    isSelected: identical(_selectedTask, task),
                    autofocusTitle: task['autoFocusTitle'] == true,
                    onSelect: () => _selectTask(task),
                    onStartTextEditing: _startEditingTaskText,
                    onTapOutside: _clearSelectedTask,
                    onDeleteIfEmpty: () => _deleteTaskIfEmpty(task),
                    onFinishEditing: _finishEditingReminder,
                    onComplete: () => _completeTask(task),
                    onUndoLastRepeatCompletion: () =>
                        _undoLastRepeatCompletion(task),
                    onChanged: (value) {
                      setState(() {
                        task.addAll(value);
                        _normalizeRepeatTask(task);
                      });
                    },
                    onRestoreAnimationFinished: () {
                      setState(() {
                        _clearRestoreAnimationFlag(task);
                      });
                    },
                    textColor: text,
                    border: border,
                    activeBg: sidebarBg,
                    mainBg: bg,
                    folderColor: _folderColors[task['folder']],
                    activeFolder: _activeFolderName,
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
