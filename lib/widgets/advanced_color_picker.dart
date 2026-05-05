import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class AdvancedColorPicker extends StatefulWidget {
  final Color initialColor;
  final ValueChanged<Color> onSave;
  final Color bg;
  final Color border;

  const AdvancedColorPicker({
    super.key,
    required this.initialColor,
    required this.onSave,
    required this.bg,
    required this.border,
  });

  @override
  State<AdvancedColorPicker> createState() => _AdvancedColorPickerState();
}

class _AdvancedColorPickerState extends State<AdvancedColorPicker> {
  late HSVColor h;
  final GlobalKey _sv = GlobalKey();

  @override
  void initState() {
    super.initState();
    h = HSVColor.fromColor(widget.initialColor);
  }

  void _updateColor(Offset localPosition, Size size) {
    setState(() {
      h = h.withSaturation((localPosition.dx / size.width).clamp(0, 1));
      h = h.withValue((1 - (localPosition.dy / size.height)).clamp(0, 1));
    });
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onPanUpdate: (details) {
              RenderBox box =
                  _sv.currentContext!.findRenderObject() as RenderBox;
              _updateColor(
                box.globalToLocal(details.globalPosition),
                box.size,
              );
            },
            child: Container(
              key: _sv,
              height: 120,
              width: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: LinearGradient(
                  colors: [
                    Colors.white,
                    HSVColor.fromAHSV(1, h.hue, 1, 1).toColor(),
                  ],
                ),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black,
                    ],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: h.saturation * 240 - 6,
                      top: (1 - h.value) * 120 - 6,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 2,
                          ),
                          color: h.toColor(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          CupertinoSlider(
            value: h.hue,
            min: 0,
            max: 360,
            onChanged: (v) {
              setState(() {
                h = h.withHue(v);
              });
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: h.toColor(),
                  shape: BoxShape.circle,
                  border: Border.all(color: widget.border),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(color: widget.border),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '#${h.toColor().value.toRadixString(16).substring(2).toUpperCase()}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        CupertinoDialogAction(
          child: const Text('Cancel'),
          onPressed: () => Navigator.pop(context),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          child: const Text('Save'),
          onPressed: () {
            widget.onSave(h.toColor());
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}