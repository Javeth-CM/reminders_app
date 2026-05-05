import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/app_colors.dart';
import '../core/input_formatters.dart';

class ReminderRow extends StatefulWidget {
  final int taskId;
  final Map<String, dynamic> taskData;
  final Function(Map<String, dynamic>) onChanged;
  final Color textColor;
  final Color border;
  final Color activeBg;
  final Color mainBg;
  final Color? folderColor;
  final String activeFolder;
  final bool isSelected;
  final bool autofocusTitle;
  final VoidCallback? onSelect;
  final VoidCallback? onStartTextEditing;
  final VoidCallback? onTapOutside;
  final VoidCallback? onDeleteIfEmpty;
  final VoidCallback? onFinishEditing;
  final VoidCallback? onComplete;
  final VoidCallback? onUndoLastRepeatCompletion;
  final VoidCallback? onRestoreAnimationFinished;

  const ReminderRow({
    super.key,
    required this.taskId,
    required this.taskData,
    required this.onChanged,
    required this.textColor,
    required this.border,
    required this.activeBg,
    required this.mainBg,
    this.folderColor,
    required this.activeFolder,
    this.isSelected = false,
    this.autofocusTitle = false,
    this.onSelect,
    this.onStartTextEditing,
    this.onTapOutside,
    this.onDeleteIfEmpty,
    this.onFinishEditing,
    this.onComplete,
    this.onUndoLastRepeatCompletion,
    this.onRestoreAnimationFinished,
  });

  @override
  State<ReminderRow> createState() => _ReminderRowState();
}

class _ReminderRowState extends State<ReminderRow> {
  bool _isExpanded = false;
  bool _isFadingForCompletion = false;
  bool _isRestoring = false;

  late TextEditingController _titleController;
  late TextEditingController _dateController;
  late TextEditingController _timeController;

  late FocusNode _focusNode;

  final LayerLink _repeatLink = LayerLink();

  OverlayEntry? _overlayEntry;

  bool _isDateEnabled = false;
  bool _isTimeEnabled = false;
  bool _isRepeatEnabled = false;
  bool _isPriorityEnabled = false;

  static const Color _priorityYellow = Color(0xFFF2C94C);
  static const Duration _fadeDuration = Duration(milliseconds: 280);

  @override
  void initState() {
    super.initState();

    _isRestoring = widget.taskData['animateRestore'] == true;

    if (_isRestoring) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _isRestoring = false);
      });
    }

    _titleController = TextEditingController(
      text: widget.taskData['title'] ?? '',
    );

    _focusNode = FocusNode(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }

        final bool isEnterKey =
            event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter;

        if (isEnterKey) {
          _sync();

          if (_isExpanded) {
            setState(() => _isExpanded = false);
          }

          widget.onFinishEditing?.call();
          return KeyEventResult.handled;
        }

        final bool isDeleteKey =
            event.logicalKey == LogicalKeyboardKey.delete ||
                event.logicalKey == LogicalKeyboardKey.backspace;

        if (!isDeleteKey) {
          return KeyEventResult.ignored;
        }

        final String titleText = _titleController.text.trim();

        final String descriptionText =
            (widget.taskData['description'] ?? '').toString().trim();

        final bool isCompletelyEmpty =
            titleText.isEmpty && descriptionText.isEmpty;

        if (!isCompletelyEmpty) {
          return KeyEventResult.ignored;
        }

        widget.onDeleteIfEmpty?.call();

        return KeyEventResult.handled;
      },
    );

    _isDateEnabled =
        widget.taskData['showDueDate'] ?? (widget.taskData['dueDate'] != null);

    _isTimeEnabled =
        widget.taskData['showDueTime'] ?? (widget.taskData['dueTime'] != null);

    _isRepeatEnabled = widget.taskData['showRepeat'] ??
        (widget.taskData['repeat'] != 'none' &&
            widget.taskData['repeat'] != null);

    _isPriorityEnabled = widget.taskData['isPriority'] ?? false;

    _dateController = TextEditingController(
      text: widget.taskData['dueDate'] != null
          ? DateFormat('MM/dd/yyyy').format(widget.taskData['dueDate'])
          : '',
    );

    _timeController = TextEditingController(
      text: widget.taskData['dueTime'] ?? '',
    );

    _focusNode.addListener(() {
      if (_focusNode.hasFocus) {
        widget.onStartTextEditing?.call();

        if (!_isExpanded) {
          setState(() => _isExpanded = true);
        }
      }
    });

    if (widget.autofocusTitle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        _focusNode.requestFocus();

        _titleController.selection = TextSelection.collapsed(
          offset: _titleController.text.length,
        );

        widget.taskData['autoFocusTitle'] = false;
      });
    }
  }

  @override
  void didUpdateWidget(covariant ReminderRow oldWidget) {
    super.didUpdateWidget(oldWidget);

    final bool shouldRunRestoreAnimation =
        widget.taskData['animateRestore'] == true &&
            oldWidget.taskData['animateRestore'] != true;

    if (shouldRunRestoreAnimation) {
      _isRestoring = true;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _isRestoring = false);
      });
    }

    final String newTitle = (widget.taskData['title'] ?? '').toString();

    if (!_focusNode.hasFocus && _titleController.text != newTitle) {
      _titleController.text = newTitle;
    }

    final bool updatedPriority = widget.taskData['isPriority'] ?? false;

    if (_isPriorityEnabled != updatedPriority) {
      _isPriorityEnabled = updatedPriority;
    }

    final bool updatedDateEnabled =
        widget.taskData['showDueDate'] ?? (widget.taskData['dueDate'] != null);

    if (_isDateEnabled != updatedDateEnabled) {
      _isDateEnabled = updatedDateEnabled;
    }

    final bool updatedTimeEnabled =
        widget.taskData['showDueTime'] ?? (widget.taskData['dueTime'] != null);

    if (_isTimeEnabled != updatedTimeEnabled) {
      _isTimeEnabled = updatedTimeEnabled;
    }

    final bool updatedRepeatEnabled = widget.taskData['showRepeat'] ??
        (widget.taskData['repeat'] != 'none' &&
            widget.taskData['repeat'] != null);

    if (_isRepeatEnabled != updatedRepeatEnabled) {
      _isRepeatEnabled = updatedRepeatEnabled;
    }

    final dynamic updatedDueDate = widget.taskData['dueDate'];

    final String updatedDateText = updatedDueDate is DateTime
        ? DateFormat('MM/dd/yyyy').format(updatedDueDate)
        : '';

    if (!_focusNode.hasFocus && _dateController.text != updatedDateText) {
      _dateController.text = updatedDateText;
    }

    final String updatedTimeText = (widget.taskData['dueTime'] ?? '').toString();

    if (!_focusNode.hasFocus && _timeController.text != updatedTimeText) {
      _timeController.text = updatedTimeText;
    }

    if (widget.autofocusTitle && !oldWidget.autofocusTitle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        _focusNode.requestFocus();

        _titleController.selection = TextSelection.collapsed(
          offset: _titleController.text.length,
        );

        widget.taskData['autoFocusTitle'] = false;
      });
    }
  }

  bool _isRepeatTask() {
    final bool showRepeat = widget.taskData['showRepeat'] == true;
    final String repeat = (widget.taskData['repeat'] ?? 'none').toString();

    return showRepeat && repeat != 'none';
  }

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  void _ensureRepeatHasDate() {
    if (!_isRepeatTask()) return;

    final dynamic dueDate = widget.taskData['dueDate'];

    if (dueDate is DateTime) return;

    final DateTime today = _dateOnly(DateTime.now());

    widget.taskData['dueDate'] = today;
    widget.taskData['showDueDate'] = true;
    widget.taskData['repeatAnchorDate'] ??= today;

    _isDateEnabled = true;
    _dateController.text = DateFormat('MM/dd/yyyy').format(today);
  }

  int _missedRepeatCount() {
    final dynamic value = widget.taskData['missedRepeatCount'];

    if (value is int) return value;

    return 0;
  }

  String _repeatLabel() {
    final String repeat = (widget.taskData['repeat'] ?? 'none').toString();

    if (repeat == 'none') return '';

    return 'Repeats $repeat';
  }

  void _sync() {
    _ensureRepeatHasDate();

    widget.onChanged({
      'title': _titleController.text,
      'description': widget.taskData['description'] ?? '',
      'isDone': widget.taskData['isDone'],
      'dueDate': widget.taskData['dueDate'],
      'dueTime': _timeController.text,
      'repeat': widget.taskData['repeat'] ?? 'none',
      'showDueDate': _isDateEnabled,
      'showDueTime': _isTimeEnabled,
      'showRepeat': _isRepeatEnabled,
      'isPriority': _isPriorityEnabled,
      'completedDate': widget.taskData['completedDate'],
      'createdDate': widget.taskData['createdDate'],
      'folder': widget.taskData['folder'],
      'previousFolder': widget.taskData['previousFolder'],
      'deletedWithFolder': widget.taskData['deletedWithFolder'] ?? false,
      'deletedFolderId': widget.taskData['deletedFolderId'],
      'autoFocusTitle': widget.taskData['autoFocusTitle'] ?? false,
      'animateRestore': widget.taskData['animateRestore'] ?? false,
      'repeatAnchorDate': widget.taskData['repeatAnchorDate'],
      'lastCompletedOccurrenceDate':
          widget.taskData['lastCompletedOccurrenceDate'],
      'missedRepeatCount': widget.taskData['missedRepeatCount'] ?? 0,
      'repeatCompletionHistory':
          widget.taskData['repeatCompletionHistory'] ?? <Map<String, dynamic>>[],
    });
  }

  void _closeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _animateCompletionThenCall() {
    if (_isFadingForCompletion) return;

    setState(() {
      _isFadingForCompletion = true;
      _isExpanded = false;
    });

    Future.delayed(_fadeDuration, () {
      if (!mounted) return;

      widget.onComplete?.call();

      if (!mounted) return;

      setState(() {
        _isFadingForCompletion = false;
      });
    });
  }

  void _showCalendar() {
    if (!_isDateEnabled) return;

    _closeOverlay();

    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final Offset rowOffset = renderBox.localToGlobal(Offset.zero);
    final Size screenSize = MediaQuery.of(context).size;

    const double calendarScale = 0.78;

    const double originalCalendarWidth = 300;
    const double originalCalendarHeight = 280;

    const double horizontalPadding = 6;
    const double verticalPadding = 6;

    const double popupWidth =
        (originalCalendarWidth * calendarScale) + (horizontalPadding * 2);

    const double popupHeight =
        (originalCalendarHeight * calendarScale) + (verticalPadding * 2);

    double left = rowOffset.dx + 16;
    double top = rowOffset.dy + 118;

    if (left + popupWidth > screenSize.width - 12) {
      left = screenSize.width - popupWidth - 12;
    }

    if (top + popupHeight > screenSize.height - 12) {
      top = rowOffset.dy - popupHeight - 8;
    }

    if (top < 12) {
      top = 12;
    }

    _overlayEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeOverlay,
                child: Container(color: Colors.transparent),
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: popupWidth,
              height: popupHeight,
              child: Material(
                elevation: 8,
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: popupWidth,
                  height: popupHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: verticalPadding,
                  ),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: widget.mainBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: widget.border.withOpacity(0.85),
                      width: 1,
                    ),
                  ),
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minWidth: originalCalendarWidth,
                    maxWidth: originalCalendarWidth,
                    minHeight: originalCalendarHeight,
                    maxHeight: originalCalendarHeight,
                    child: Transform.scale(
                      scale: calendarScale,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: originalCalendarWidth,
                        height: originalCalendarHeight,
                        child: Theme(
                          data: ThemeData.dark().copyWith(
                            colorScheme: const ColorScheme.dark(
                              primary: customGrayBlue,
                            ),
                          ),
                          child: CalendarDatePicker(
                            initialDate:
                                widget.taskData['dueDate'] ?? DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                            onDateChanged: (date) {
                              setState(() {
                                widget.taskData['dueDate'] = date;
                                widget.taskData['showDueDate'] = true;
                                _isDateEnabled = true;

                                if (_isRepeatTask()) {
                                  widget.taskData['repeatAnchorDate'] = date;
                                }

                                _dateController.text =
                                    DateFormat('MM/dd/yyyy').format(date);
                              });

                              _sync();
                              _closeOverlay();
                            },
                          ),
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

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _showRepeatMenu() {
    if (!_isRepeatEnabled) return;

    _closeOverlay();

    final options = [
      'none',
      'daily',
      'weekly',
      'monthly',
      'yearly',
    ];

    _overlayEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeOverlay,
                child: Container(color: Colors.transparent),
              ),
            ),
            CompositedTransformFollower(
              link: _repeatLink,
              showWhenUnlinked: false,
              offset: const Offset(0, 36),
              child: Material(
                elevation: 8,
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 120,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: widget.mainBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: widget.border,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: options.map((option) {
                      return CupertinoButton(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minSize: 0,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          option,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: widget.textColor,
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            widget.taskData['repeat'] = option;

                            if (option == 'none') {
                              _isRepeatEnabled = false;
                              widget.taskData['showRepeat'] = false;
                              widget.taskData['repeatAnchorDate'] = null;
                              widget.taskData['lastCompletedOccurrenceDate'] =
                                  null;
                              widget.taskData['missedRepeatCount'] = 0;
                            } else {
                              _isRepeatEnabled = true;
                              widget.taskData['showRepeat'] = true;
                              _ensureRepeatHasDate();
                            }
                          });

                          _sync();
                          _closeOverlay();
                        },
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  @override
  void dispose() {
    _closeOverlay();
    _titleController.dispose();
    _dateController.dispose();
    _timeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isDone = widget.taskData['isDone'] == true;

    DateTime? displayDue = _isDateEnabled ? widget.taskData['dueDate'] : null;

    final bool isRepeat = _isRepeatTask();
    final int missedCount = _missedRepeatCount();

    Widget? statusTag;

    if (!isDone && displayDue != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final dueDay = DateTime(displayDue.year, displayDue.month, displayDue.day);

      if (dueDay.isBefore(today)) {
        statusTag = _buildStatusBadge(
          'AWAITING COMPLETION',
          colorAwaiting,
        );
      } else if (dueDay.isAtSameMomentAs(today) ||
          displayDue.difference(now).inHours < 24) {
        statusTag = _buildStatusBadge(
          'SOON TO BE DONE',
          colorSoon,
        );
      }
    }

    final Color rowBackgroundColor = widget.isSelected
        ? widget.activeBg.withOpacity(0.55)
        : (isDone ? widget.activeBg : widget.mainBg);

    final Color rowBorderColor = widget.isSelected
        ? widget.border.withOpacity(0.85)
        : widget.border.withOpacity(0.75);

    final double rowOpacity =
        (_isFadingForCompletion || _isRestoring) ? 0.16 : 1.0;

    final double rowScale =
        _isFadingForCompletion ? 0.985 : 1.0;

    return AnimatedOpacity(
      duration: _fadeDuration,
      curve: Curves.easeOut,
      opacity: rowOpacity,
      onEnd: () {
        if (!_isRestoring &&
            !_isFadingForCompletion &&
            widget.taskData['animateRestore'] == true) {
          widget.onRestoreAnimationFinished?.call();
        }
      },
      child: AnimatedScale(
        duration: _fadeDuration,
        curve: Curves.easeOut,
        scale: rowScale,
        child: TapRegion(
          onTapOutside: (_) {
            widget.onTapOutside?.call();

            if (_overlayEntry == null) {
              setState(() => _isExpanded = false);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            margin: EdgeInsets.only(
              left: widget.isSelected ? 8 : 0,
              right: widget.isSelected ? 8 : 0,
              bottom: widget.isSelected ? 8 : 0,
            ),
            decoration: BoxDecoration(
              color: rowBackgroundColor,
              borderRadius: widget.isSelected
                  ? BorderRadius.circular(14)
                  : BorderRadius.zero,
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: widget.isSelected
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: rowBorderColor,
                                width: 1,
                              ),
                            ),
                          )
                        : Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              height: 0.5,
                              color: rowBorderColor,
                            ),
                          ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    widget.onSelect?.call();
                  },
                  child: Column(
                    children: [
                      CupertinoListTile(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        leading: GestureDetector(
                          onTap: () {
                            if (_isFadingForCompletion) return;

                            if (isDone) {
                              setState(() {
                                widget.taskData['isDone'] = false;
                                widget.taskData['completedDate'] = null;
                                widget.taskData['animateRestore'] = true;
                                _isExpanded = false;
                              });

                              _sync();
                              return;
                            }

                            _animateCompletionThenCall();
                          },
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDone ? customGrayBlue : widget.border,
                                width: 2,
                              ),
                              color:
                                  isDone ? customGrayBlue : Colors.transparent,
                            ),
                            child: isDone
                                ? const Icon(
                                    CupertinoIcons.checkmark,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ),
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (statusTag != null) statusTag,
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: widget.activeBg,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: widget.border),
                                  ),
                                  child: Text(
                                    '#${widget.taskId}',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      color: CupertinoColors.systemGrey,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: CupertinoTextField(
                                    controller: _titleController,
                                    focusNode: _focusNode,
                                    placeholder: 'Reminder Title',
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) {
                                      _sync();

                                      if (_isExpanded) {
                                        setState(() => _isExpanded = false);
                                      }

                                      widget.onFinishEditing?.call();
                                    },
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      color: isDone
                                          ? CupertinoColors.systemGrey
                                          : widget.textColor,
                                      decoration: isDone
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                    decoration: null,
                                    onTap: () {
                                      widget.onStartTextEditing?.call();
                                    },
                                    onChanged: (_) => _sync(),
                                  ),
                                ),
                                if (!isDone) ...[
                                  if (_isPriorityEnabled) _priorityBadge(),
                                  if (widget.activeFolder == 'Reminders' &&
                                      widget.taskData['folder'] != 'Reminders')
                                    _infoBadge(
                                      widget.taskData['folder'] ?? 'Reminders',
                                      color:
                                          widget.folderColor ?? customGrayBlue,
                                    ),
                                  if (displayDue != null)
                                    _infoBadge(
                                      DateFormat('MM/dd/yyyy')
                                          .format(displayDue),
                                    ),
                                  if (_isTimeEnabled &&
                                      _timeController.text.isNotEmpty)
                                    _infoBadge(_timeController.text),
                                  if (isRepeat)
                                    _infoBadge(
                                      _repeatLabel(),
                                      color: customGrayBlue,
                                    ),
                                  if (missedCount > 0)
                                    _infoBadge(
                                      'Missed $missedCount',
                                      color: colorAwaiting,
                                    ),
                                ] else ...[
                                  if (_isPriorityEnabled) _priorityBadge(),
                                  if (widget.activeFolder == 'Completed')
                                    _infoBadge(
                                      widget.taskData['folder'] ?? 'Reminders',
                                      color:
                                          widget.folderColor ?? customGrayBlue,
                                    ),
                                  _infoBadge(
                                    'Completed: ${DateFormat('MM/dd/yyyy').format(widget.taskData['completedDate'] ?? DateTime.now())}',
                                    color: colorCompleted,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_isExpanded && !isDone)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Row(
                            children: [
                              _buildInputSection(
                                'Due Date',
                                _isDateEnabled,
                                (value) => _isDateEnabled = value,
                                _dateController,
                                'mm/dd/yyyy',
                                SmartDateFormatter(),
                                onIconTap: _showCalendar,
                                icon: CupertinoIcons.calendar,
                              ),
                              const SizedBox(width: 12),
                              _buildInputSection(
                                'Time',
                                _isTimeEnabled,
                                (value) => _isTimeEnabled = value,
                                _timeController,
                                '13:00',
                                SmartTimeFormatter(),
                              ),
                              const SizedBox(width: 12),
                              _buildRepeatSelector(),
                              const SizedBox(width: 12),
                              _buildPrioritySelector(),
                            ],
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
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _priorityBadge() {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: _priorityYellow.withOpacity(0.10),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: _priorityYellow.withOpacity(0.55),
          width: 1,
        ),
      ),
      child: Text(
        '!',
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w900,
          height: 1,
          color: _priorityYellow,
        ),
      ),
    );
  }

  Widget _infoBadge(String text, {Color? color}) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(
          color: color?.withOpacity(0.5) ?? widget.border,
        ),
        borderRadius: BorderRadius.circular(4),
        color: color?.withOpacity(0.05),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 11,
          color: color ?? widget.textColor.withOpacity(0.7),
        ),
      ),
    );
  }

  Widget _buildInputSection(
    String label,
    bool active,
    Function(bool) toggle,
    TextEditingController controller,
    String placeholder,
    TextInputFormatter formatter, {
    VoidCallback? onIconTap,
    IconData? icon,
  }) {
    void activateField({bool openIconAction = false}) {
      if (!active) {
        setState(() {
          toggle(true);
        });

        _sync();
      }

      widget.onStartTextEditing?.call();

      if (openIconAction) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          onIconTap?.call();
        });
      }
    }

    Widget field = CupertinoTextField(
      controller: controller,
      enabled: true,
      readOnly: !active,
      placeholder: placeholder,
      style: GoogleFonts.inter(
        fontSize: 12,
        color: active ? widget.textColor : widget.textColor.withOpacity(0.45),
      ),
      placeholderStyle: GoogleFonts.inter(
        fontSize: 12,
        color: widget.textColor.withOpacity(0.35),
      ),
      inputFormatters: [formatter],
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      padding: EdgeInsets.zero,
      cursorColor: customGrayBlue,
      onTap: () {
        activateField();
      },
      onChanged: (value) {
        if (label == 'Due Date' && value.length == 10) {
          try {
            final DateTime parsedDate = DateFormat('MM/dd/yyyy').parse(value);

            widget.taskData['dueDate'] = parsedDate;
            widget.taskData['showDueDate'] = true;

            if (_isRepeatTask()) {
              widget.taskData['repeatAnchorDate'] = parsedDate;
            }
          } catch (_) {}
        } else if (label == 'Time') {
          widget.taskData['dueTime'] = value;
        }

        _sync();
      },
      suffix: icon != null
          ? GestureDetector(
              onTap: () {
                activateField(openIconAction: true);
              },
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Icon(
                  icon,
                  size: 14,
                  color: active
                      ? customGrayBlue
                      : widget.textColor.withOpacity(0.5),
                ),
              ),
            )
          : null,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            setState(() {
              toggle(!active);

              if (label == 'Due Date' && active) {
                widget.taskData['dueDate'] = null;
                widget.taskData['showDueDate'] = false;
                _dateController.clear();

                if (_isRepeatTask()) {
                  _ensureRepeatHasDate();
                }
              }

              if (label == 'Time' && active) {
                widget.taskData['dueTime'] = null;
                widget.taskData['showDueTime'] = false;
                _timeController.clear();
              }
            });

            _sync();
          },
          child: Row(
            children: [
              Icon(
                active
                    ? CupertinoIcons.checkmark_square_fill
                    : CupertinoIcons.square,
                size: 14,
                color: active ? customGrayBlue : widget.border,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: widget.textColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: activateField,
          child: Container(
            width: label == 'Due Date' ? 120 : 80,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: active ? Colors.transparent : widget.activeBg,
              border: Border.all(color: widget.border),
              borderRadius: BorderRadius.circular(4),
            ),
            child: field,
          ),
        ),
      ],
    );
  }

  Widget _buildRepeatSelector() {
    void activateRepeatAndOpenMenu() {
      if (!_isRepeatEnabled) {
        setState(() {
          _isRepeatEnabled = true;
          widget.taskData['showRepeat'] = true;

          if ((widget.taskData['repeat'] ?? 'none') == 'none') {
            widget.taskData['repeat'] = 'daily';
          }

          _ensureRepeatHasDate();
        });

        _sync();

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _showRepeatMenu();
        });

        return;
      }

      _showRepeatMenu();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            setState(() {
              _isRepeatEnabled = !_isRepeatEnabled;
              widget.taskData['showRepeat'] = _isRepeatEnabled;

              if (_isRepeatEnabled) {
                if ((widget.taskData['repeat'] ?? 'none') == 'none') {
                  widget.taskData['repeat'] = 'daily';
                }

                _ensureRepeatHasDate();
              } else {
                widget.taskData['repeat'] = 'none';
                widget.taskData['repeatAnchorDate'] = null;
                widget.taskData['lastCompletedOccurrenceDate'] = null;
                widget.taskData['missedRepeatCount'] = 0;
              }
            });

            _sync();
          },
          child: Row(
            children: [
              Icon(
                _isRepeatEnabled
                    ? CupertinoIcons.checkmark_square_fill
                    : CupertinoIcons.square,
                size: 14,
                color: _isRepeatEnabled ? customGrayBlue : widget.border,
              ),
              const SizedBox(width: 4),
              Text(
                'Repeat',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: widget.textColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        CompositedTransformTarget(
          link: _repeatLink,
          child: Container(
            width: 100,
            height: 32,
            decoration: BoxDecoration(
              color: _isRepeatEnabled ? Colors.transparent : widget.activeBg,
              border: Border.all(color: widget.border),
              borderRadius: BorderRadius.circular(4),
            ),
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minSize: 0,
              onPressed: activateRepeatAndOpenMenu,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.taskData['repeat'] ?? 'none',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color:
                          _isRepeatEnabled ? widget.textColor : Colors.grey,
                    ),
                  ),
                  const Icon(
                    CupertinoIcons.chevron_down,
                    size: 10,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrioritySelector() {
    void togglePriority() {
      setState(() {
        _isPriorityEnabled = !_isPriorityEnabled;
        widget.taskData['isPriority'] = _isPriorityEnabled;
      });

      _sync();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: togglePriority,
          child: Row(
            children: [
              Icon(
                _isPriorityEnabled
                    ? CupertinoIcons.checkmark_square_fill
                    : CupertinoIcons.square,
                size: 14,
                color: _isPriorityEnabled ? _priorityYellow : widget.border,
              ),
              const SizedBox(width: 4),
              Text(
                'Priority',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: widget.textColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: togglePriority,
          child: Container(
            width: 80,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _isPriorityEnabled
                  ? _priorityYellow.withOpacity(0.08)
                  : widget.activeBg,
              border: Border.all(
                color: _isPriorityEnabled
                    ? _priorityYellow.withOpacity(0.65)
                    : widget.border,
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '!',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    color: _isPriorityEnabled
                        ? _priorityYellow
                        : widget.textColor.withOpacity(0.45),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _isPriorityEnabled ? 'on' : 'off',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _isPriorityEnabled
                        ? _priorityYellow
                        : widget.textColor.withOpacity(0.45),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}