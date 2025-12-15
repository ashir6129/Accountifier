import 'package:flutter/material.dart';

/// Responsive breakpoints
class Breakpoints {
  static const double mobile = 600;
  static const double tablet = 900;
  static const double desktop = 1200;
}

/// Screen size categories
enum ScreenSize { mobile, tablet, desktop }

/// Get current screen size category
ScreenSize getScreenSize(BuildContext context) {
  final width = MediaQuery.of(context).size.width;
  if (width < Breakpoints.mobile) return ScreenSize.mobile;
  if (width < Breakpoints.tablet) return ScreenSize.tablet;
  return ScreenSize.desktop;
}

/// Responsive padding based on screen size
EdgeInsets getResponsivePadding(BuildContext context) {
  final screenSize = getScreenSize(context);
  switch (screenSize) {
    case ScreenSize.mobile:
      return const EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    case ScreenSize.tablet:
      return const EdgeInsets.symmetric(horizontal: 24, vertical: 16);
    case ScreenSize.desktop:
      return const EdgeInsets.symmetric(horizontal: 48, vertical: 24);
  }
}

/// Responsive horizontal padding only
double getHorizontalPadding(BuildContext context) {
  final screenSize = getScreenSize(context);
  switch (screenSize) {
    case ScreenSize.mobile:
      return 16;
    case ScreenSize.tablet:
      return 24;
    case ScreenSize.desktop:
      return 48;
  }
}

/// Get responsive grid column count
int getGridColumnCount(BuildContext context, {int mobileColumns = 1, int tabletColumns = 2, int desktopColumns = 3}) {
  final screenSize = getScreenSize(context);
  switch (screenSize) {
    case ScreenSize.mobile:
      return mobileColumns;
    case ScreenSize.tablet:
      return tabletColumns;
    case ScreenSize.desktop:
      return desktopColumns;
  }
}

/// Responsive builder widget
class ResponsiveBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, ScreenSize screenSize, BoxConstraints constraints) builder;
  
  const ResponsiveBuilder({
    super.key,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenSize = getScreenSize(context);
        return builder(context, screenSize, constraints);
      },
    );
  }
}

/// Responsive scaffold with max width constraint for desktop
class ResponsiveScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final Color? backgroundColor;
  final double maxContentWidth;

  const ResponsiveScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.backgroundColor,
    this.maxContentWidth = 1200,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxContentWidth),
            child: body,
          ),
        ),
      ),
    );
  }
}

/// Responsive row that becomes column on mobile
class ResponsiveRow extends StatelessWidget {
  final List<Widget> children;
  final MainAxisAlignment mainAxisAlignment;
  final CrossAxisAlignment crossAxisAlignment;
  final double spacing;

  const ResponsiveRow({
    super.key,
    required this.children,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.spacing = 16,
  });

  @override
  Widget build(BuildContext context) {
    final screenSize = getScreenSize(context);
    
    if (screenSize == ScreenSize.mobile) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _addSpacing(children, isVertical: true),
      );
    }
    
    return Row(
      mainAxisAlignment: mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment,
      children: _addSpacing(children, isVertical: false),
    );
  }

  List<Widget> _addSpacing(List<Widget> widgets, {required bool isVertical}) {
    if (widgets.isEmpty) return widgets;
    
    final result = <Widget>[];
    for (int i = 0; i < widgets.length; i++) {
      result.add(widgets[i]);
      if (i < widgets.length - 1) {
        result.add(isVertical ? SizedBox(height: spacing) : SizedBox(width: spacing));
      }
    }
    return result;
  }
}

/// Extension for responsive values
extension ResponsiveExtension on BuildContext {
  ScreenSize get screenSize => getScreenSize(this);
  bool get isMobile => screenSize == ScreenSize.mobile;
  bool get isTablet => screenSize == ScreenSize.tablet;
  bool get isDesktop => screenSize == ScreenSize.desktop;
  EdgeInsets get responsivePadding => getResponsivePadding(this);
  double get horizontalPadding => getHorizontalPadding(this);
}
