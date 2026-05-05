import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import 'advanced_color_picker.dart';

class DashboardFolderCard extends StatefulWidget {
  final String name;
  final int taskCount;
  final bool isSystem;
  final bool isPinned;
  final bool isManualMode;
  final Color color;
  final Color? customColorSlot;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onPin;
  final Function(int) onMove;
  final Function(String) onRename;
  final Function(Color, bool) onColorChange;
  final Color borderColor;
  final Color textColor;
  final Color bg;

  const DashboardFolderCard({
    super.key,
    required this.name,
    required this.taskCount,
    required this.onTap,
    required this.onDelete,
    required this.onRename,
    required this.onPin,
    required this.onMove,
    required this.color,
    required this.onColorChange,
    this.customColorSlot,
    this.isSystem = false,
    this.isPinned = false,
    this.isManualMode = true,
    required this.borderColor,
    required this.textColor,
    required this.bg,
  });

  @override
  State<DashboardFolderCard> createState() => _DashboardFolderCardState();
}

class _DashboardFolderCardState extends State<DashboardFolderCard> {
  bool _isHovering = false;

  final LayerLink _paletteLink = LayerLink();
  OverlayEntry? _paletteEntry;

  void _closePalette() {
    _paletteEntry?.remove();
    _paletteEntry = null;
  }

  void _showPalette() {
    if (_paletteEntry != null) return;

    _paletteEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _closePalette,
                child: Container(color: Colors.transparent),
              ),
            ),
            Positioned(
              child: CompositedTransformFollower(
                link: _paletteLink,
                offset: const Offset(20, -10),
                showWhenUnlinked: false,
                child: Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: widget.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: widget.borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ...domainPalette.map(
                          (color) => GestureDetector(
                            onTap: () {
                              widget.onColorChange(color, false);
                              _closePalette();
                            },
                            child: Container(
                              margin: const EdgeInsets.only(right: 6),
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                              child: widget.color.value == color.value
                                  ? const Icon(
                                      CupertinoIcons.checkmark,
                                      size: 10,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            _closePalette();

                            showCupertinoDialog(
                              context: context,
                              builder: (context) {
                                return AdvancedColorPicker(
                                  initialColor: widget.color,
                                  onSave: (color) {
                                    widget.onColorChange(color, true);
                                  },
                                  bg: widget.bg,
                                  border: widget.borderColor,
                                );
                              },
                            );
                          },
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              border: Border.all(color: customGrayBlue),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              CupertinoIcons.add,
                              size: 10,
                              color: customGrayBlue,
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
    );

    Overlay.of(context).insert(_paletteEntry!);
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: 160,
          height: 100,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: widget.color.withOpacity(0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: widget.color.withOpacity(0.3)),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                child: GestureDetector(
                  onTap: widget.onPin,
                  child: Icon(
                    widget.isPinned
                        ? CupertinoIcons.pin_fill
                        : CupertinoIcons.pin,
                    size: 14,
                    color: widget.color,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Text(
                  widget.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!widget.isSystem)
                Positioned(
                  top: 0,
                  right: 0,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _isHovering ? 1.0 : 0.0,
                    child: GestureDetector(
                      onTap: widget.onDelete,
                      child: const Icon(
                        CupertinoIcons.xmark,
                        size: 12,
                        color: pastelRed,
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: 0,
                left: 0,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: widget.isManualMode
                      ? (_isHovering ? 1.0 : 0.0)
                      : 0.0,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => widget.onMove(-1),
                        child: Icon(
                          CupertinoIcons.chevron_left,
                          size: 14,
                          color: widget.color,
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => widget.onMove(1),
                        child: Icon(
                          CupertinoIcons.chevron_right,
                          size: 14,
                          color: widget.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '# ${widget.taskCount}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    CompositedTransformTarget(
                      link: _paletteLink,
                      child: GestureDetector(
                        onTap: _showPalette,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: widget.color,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: Colors.black12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}