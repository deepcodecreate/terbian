import 'package:flutter/animation.dart';

class Motion {
  static Duration d(int ms) => Duration(milliseconds: ms > 120 ? 120 : ms);

  static const Curve curve = Curves.easeOut;
}
