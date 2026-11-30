import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

class DragScrollRow extends StatefulWidget {
  final List<Widget> children;
  final double spacing;

  const DragScrollRow({
    super.key,
    required this.children,
    this.spacing = 8,
  });

  @override
  State<DragScrollRow> createState() => _DragScrollRowState();
}

class _DragScrollRowState extends State<DragScrollRow> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];

    for (var i = 0; i < widget.children.length; i++) {
      if (i > 0) {
        items.add(SizedBox(width: widget.spacing));
      }
      items.add(widget.children[i]);
    }

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
        },
      ),
      child: Scrollbar(
        controller: _controller,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(children: items),
        ),
      ),
    );
  }
}