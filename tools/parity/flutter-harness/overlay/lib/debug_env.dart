import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

Map<String, String> aglDebugEnv = {};

Future<void> loadAglDebugEnv() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/aglift_debug.json');
    if (await f.exists()) {
      final raw = jsonDecode(await f.readAsString()) as Map;
      aglDebugEnv = raw.map((k, v) => MapEntry(k.toString(), v.toString()));
    }
  } catch (_) {}
}

void scheduleAglViewHooks() {
  final scrollEnd = double.tryParse(aglDebugEnv['AGLIFT_SCROLL_END'] ?? '');
  if (scrollEnd != null) {
    Timer(_aglSeconds(scrollEnd), _aglScrollToEnd);
    Timer(_aglSeconds(scrollEnd + 1.5), _aglScrollToEnd);
  }
  final focusLast = double.tryParse(aglDebugEnv['AGLIFT_FOCUS_LAST'] ?? '');
  if (focusLast != null) {
    Timer(_aglSeconds(focusLast), _aglFocusLast);
  }
  final scrollTo = (aglDebugEnv['AGLIFT_SCROLL_TO'] ?? '').split(':').map(double.tryParse).toList();
  if (scrollTo.length == 2 && scrollTo[0] != null && scrollTo[1] != null) {
    Timer(_aglSeconds(scrollTo[0]!), () => _aglScrollTo(scrollTo[1]!));
    Timer(_aglSeconds(scrollTo[0]! + 1.5), () => _aglScrollTo(scrollTo[1]!));
  }
}

void _aglScrollTo(double y) {
  _aglVisit((e) {
    if (e is! StatefulElement) return;
    final state = e.state;
    if (state is! ScrollableState) return;
    if (axisDirectionToAxis(state.axisDirection) != Axis.vertical) return;
    final p = state.position;
    if (p.hasContentDimensions && p.maxScrollExtent > 0) {
      p.jumpTo(y.clamp(p.minScrollExtent, p.maxScrollExtent));
    }
  });
}

Duration _aglSeconds(double s) => Duration(milliseconds: (s * 1000).round());

void _aglVisit(void Function(Element) action) {
  void walk(Element e) {
    if (_aglHidden(e.widget)) return;
    action(e);
    e.visitChildren(walk);
  }
  WidgetsBinding.instance.rootElement?.visitChildren(walk);
}

bool _aglHidden(Widget w) => (w is TickerMode && !w.enabled) || (w is Offstage && w.offstage);

void _aglScrollToEnd() {
  _aglVisit((e) {
    if (e is! StatefulElement) return;
    final state = e.state;
    if (state is! ScrollableState) return;
    if (axisDirectionToAxis(state.axisDirection) != Axis.vertical) return;
    final p = state.position;
    if (p.hasContentDimensions && p.maxScrollExtent > 0) {
      p.jumpTo(p.maxScrollExtent);
    }
  });
}

void _aglFocusLast() {
  EditableTextState? last;
  _aglVisit((e) {
    if (e is! StatefulElement) return;
    final state = e.state;
    if (state is! EditableTextState || state.widget.readOnly) return;
    if (_aglOnScreen(e)) last = state;
  });
  last?.requestKeyboard();
}

bool _aglOnScreen(Element e) {
  final r = e.findRenderObject();
  if (r is! RenderBox || !r.attached || !r.hasSize) return false;
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
  return screen.overlaps(MatrixUtils.transformRect(r.getTransformTo(null), Offset.zero & r.size));
}
