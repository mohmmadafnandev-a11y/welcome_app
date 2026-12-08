/// Width breakpoints for responsive layouts.
abstract final class Breakpoints {
  static const double compact = 360;
  static const double standard = 600;
  static const double large = 840;

  static bool isCompact(double width) => width < compact;
  static bool isExpanded(double width) => width >= large;
}
