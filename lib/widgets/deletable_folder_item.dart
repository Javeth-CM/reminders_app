import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/app_colors.dart';

class DeletableFolderItem extends StatefulWidget {
  final String name;
  final bool isActive;
  final bool isPinned;
  final bool isSystem;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onPin;
  final Function(String)? onRename;

  const DeletableFolderItem({
    super.key,
    required this.name,
    required this.isActive,
    required this.color,
    required this.isPinned,
    required this.onTap,
    this.onDelete,
    this.onPin,
    this.onRename,
    this.isSystem = false,
    required this.textColor,
  });

  @override
  State<DeletableFolderItem> createState() => _DeletableFolderItemState();
}

class _DeletableFolderItemState extends State<DeletableFolderItem> {
  bool _isHovering = false;
  bool _isEditing = false;

  late TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();

    _controller = TextEditingController(text: widget.name);

    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && _isEditing) {
        _submitRename();
      }
    });
  }

  void _submitRename() {
    setState(() => _isEditing = false);
    widget.onRename?.call(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onDoubleTap: () {
          if (!widget.isSystem) {
            setState(() => _isEditing = true);
          }
        },
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(left: 12, top: 1, bottom: 1),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          decoration: BoxDecoration(
            color: widget.isActive
                ? widget.color.withOpacity(0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: widget.onPin,
                child: Icon(
                  widget.isPinned ? CupertinoIcons.pin_fill : CupertinoIcons.pin,
                  size: 12,
                  color: widget.isPinned
                      ? widget.color
                      : widget.textColor.withOpacity(0.2),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                CupertinoIcons.folder,
                size: 16,
                color: widget.isActive
                    ? widget.color
                    : widget.textColor.withOpacity(0.4),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _isEditing
                    ? CupertinoTextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        autofocus: true,
                        decoration: null,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: widget.textColor,
                        ),
                      )
                    : Text(
                        widget.name,
                        style: TextStyle(
                          color: widget.isActive
                              ? widget.color
                              : widget.textColor,
                          fontWeight: widget.isActive
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              if (!widget.isSystem) ...[
                const SizedBox(width: 8),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: _isHovering ? 1.0 : 0.0,
                  child: GestureDetector(
                    onTap: widget.onDelete,
                    child: const Icon(
                      CupertinoIcons.xmark_circle_fill,
                      size: 16,
                      color: pastelRed,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}