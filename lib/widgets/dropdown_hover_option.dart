import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DropdownHoverOption extends StatefulWidget {
  final String label;
  final VoidCallback onTap;

  const DropdownHoverOption({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  State<DropdownHoverOption> createState() => _DropdownHoverOptionState();
}

class _DropdownHoverOptionState extends State<DropdownHoverOption> {
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _isHovering
                ? Colors.white.withOpacity(0.1)
                : Colors.transparent,
          ),
          child: Text(
            widget.label,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}