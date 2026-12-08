import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../domain/geo_point.dart';

typedef MapCar = ({GeoPoint location, double heading});

/// Drawn map placeholder (no SDK or API key). Streets are anchored to real
/// coordinates, and the driver marker and camera animate between updates.
class MockMapView extends StatefulWidget {
  const MockMapView({
    super.key,
    this.pickup,
    this.dropoff,
    this.pickupLabel,
    this.dropoffLabel,
    this.driverLocation,
    this.driverHeading,
    this.driverStale = false,
    this.route = const [],
    this.nearbyCars = const [],
    this.fallbackCenter = const GeoPoint(24.8615, 67.0730),
  });

  final GeoPoint? pickup;
  final GeoPoint? dropoff;
  final String? pickupLabel;
  final String? dropoffLabel;
  final GeoPoint? driverLocation;
  final double? driverHeading;
  final bool driverStale;
  final List<GeoPoint> route;
  final List<MapCar> nearbyCars;
  final GeoPoint fallbackCenter;

  @override
  State<MockMapView> createState() => _MockMapViewState();
}

class _MockMapViewState extends State<MockMapView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late final Animation<double> _curve =
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut);

  GeoPoint? _driverFrom;
  GeoPoint? _driverTo;
  late _Bounds _boundsFrom;
  late _Bounds _boundsTo;

  @override
  void initState() {
    super.initState();
    _driverTo = widget.driverLocation;
    _boundsTo = _boundsFrom = _targetBounds();
  }

  @override
  void didUpdateWidget(MockMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bounds = _targetBounds();
    if (widget.driverLocation == _driverTo && bounds == _boundsTo) return;
    final t = _curve.value;
    _driverFrom = _driverAt(t);
    _boundsFrom = _boundsFrom.lerp(_boundsTo, t);
    _driverTo = widget.driverLocation;
    _boundsTo = bounds;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  GeoPoint? _driverAt(double t) {
    if (_driverTo == null) return null;
    if (_driverFrom == null) return _driverTo;
    return _driverFrom!.lerp(_driverTo!, t);
  }

  _Bounds _targetBounds() {
    final points = <GeoPoint>[
      ?widget.pickup,
      ?widget.dropoff,
      ?widget.driverLocation,
      ...widget.route,
    ];
    if (points.length < 2) {
      points.addAll(widget.nearbyCars.map((c) => c.location));
    }
    if (points.isEmpty) points.add(widget.fallbackCenter);
    return _Bounds.around(points);
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _MapPainter(
            bounds: _boundsFrom.lerp(_boundsTo, _curve.value),
            pickup: widget.pickup,
            dropoff: widget.dropoff,
            pickupLabel: widget.pickupLabel,
            dropoffLabel: widget.dropoffLabel,
            driver: _driverAt(_curve.value),
            driverHeading: widget.driverHeading ?? 0,
            driverStale: widget.driverStale,
            route: widget.route,
            nearbyCars: widget.nearbyCars,
            insets: EdgeInsets.fromLTRB(
              48, MediaQuery.paddingOf(context).top + 84, 48, 48,
            ),
          ),
        ),
      ),
    );
  }
}

class _Bounds {
  const _Bounds(this.minLat, this.maxLat, this.minLng, this.maxLng);

  factory _Bounds.around(List<GeoPoint> points) {
    var minLat = points.first.latitude, maxLat = minLat;
    var minLng = points.first.longitude, maxLng = minLng;
    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }
    const minSpan = 0.012;
    final latPad = math.max(0.0, minSpan - (maxLat - minLat)) / 2;
    final lngPad = math.max(0.0, minSpan - (maxLng - minLng)) / 2;
    return _Bounds(minLat - latPad, maxLat + latPad, minLng - lngPad, maxLng + lngPad);
  }

  final double minLat, maxLat, minLng, maxLng;

  _Bounds lerp(_Bounds o, double t) => _Bounds(
        minLat + (o.minLat - minLat) * t,
        maxLat + (o.maxLat - maxLat) * t,
        minLng + (o.minLng - minLng) * t,
        maxLng + (o.maxLng - maxLng) * t,
      );

  @override
  bool operator ==(Object other) =>
      other is _Bounds &&
      other.minLat == minLat &&
      other.maxLat == maxLat &&
      other.minLng == minLng &&
      other.maxLng == maxLng;

  @override
  int get hashCode => Object.hash(minLat, maxLat, minLng, maxLng);
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.bounds,
    required this.pickup,
    required this.dropoff,
    required this.pickupLabel,
    required this.dropoffLabel,
    required this.driver,
    required this.driverHeading,
    required this.driverStale,
    required this.route,
    required this.nearbyCars,
    required this.insets,
  });

  final EdgeInsets insets;
  final _Bounds bounds;
  final GeoPoint? pickup;
  final GeoPoint? dropoff;
  final String? pickupLabel;
  final String? dropoffLabel;
  final GeoPoint? driver;
  final double driverHeading;
  final bool driverStale;
  final List<GeoPoint> route;
  final List<MapCar> nearbyCars;

  late double _scale, _kx, _left, _top;

  @override
  void paint(Canvas canvas, Size size) {
    _setupProjection(size);
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.mapBackground);
    _paintBlocks(canvas, size);
    _paintStreets(canvas, size);
    _paintRoute(canvas);
    for (final car in nearbyCars) {
      _paintIcon(canvas, Icons.local_taxi_rounded, _project(car.location), 20,
          AppColors.muted.withValues(alpha: 0.8));
    }
    if (pickup != null) _paintPickup(canvas, _project(pickup!));
    if (dropoff != null) _paintDropoff(canvas, _project(dropoff!));
    if (driver != null) _paintDriver(canvas, _project(driver!));
  }

  void _setupProjection(Size size) {
    final midLat = (bounds.minLat + bounds.maxLat) / 2;
    _kx = math.cos(midLat * math.pi / 180);
    final spanX = (bounds.maxLng - bounds.minLng) * _kx;
    final spanY = bounds.maxLat - bounds.minLat;
    final usableW = math.max(size.width - insets.horizontal, 40.0);
    final usableH = math.max(size.height - insets.vertical, 40.0);
    _scale = math.min(usableW / spanX, usableH / spanY);
    _left = bounds.minLng -
        (insets.left + (usableW - spanX * _scale) / 2) / (_kx * _scale);
    _top = bounds.maxLat + (insets.top + (usableH - spanY * _scale) / 2) / _scale;
  }

  double get _cell {
    var cell = 0.0015;
    while (cell * _kx * _scale < 34) {
      cell *= 2;
    }
    return cell;
  }

  Offset _project(GeoPoint p) => Offset(
        (p.longitude - _left) * _kx * _scale,
        (_top - p.latitude) * _scale,
      );

  double _x(double lng) => (lng - _left) * _kx * _scale;
  double _y(double lat) => (_top - lat) * _scale;

  void _paintBlocks(Canvas canvas, Size size) {
    final cell = _cell;
    final right = _left + size.width / (_kx * _scale);
    final bottom = _top - size.height / _scale;
    final block = Paint()..color = AppColors.mapBlock;
    final park = Paint()..color = AppColors.mapPark;
    for (var i = (_left / cell).floor(); i * cell < right; i++) {
      for (var j = (bottom / cell).floor(); j * cell < _top; j++) {
        final rect = Rect.fromLTRB(
          _x(i * cell), _y((j + 1) * cell), _x((i + 1) * cell), _y(j * cell),
        ).deflate(4);
        final hash = (i * 73856093) ^ (j * 19349663);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(6)),
          hash % 9 == 0 ? park : block,
        );
      }
    }
  }

  void _paintStreets(Canvas canvas, Size size) {
    final right = _left + size.width / (_kx * _scale);
    final bottom = _top - size.height / _scale;
    void grid(double step, double width) {
      final edge = Paint()
        ..color = AppColors.mapRoadEdge
        ..strokeWidth = width + 2;
      final road = Paint()
        ..color = AppColors.mapRoad
        ..strokeWidth = width;
      for (final paint in [edge, road]) {
        for (var i = (_left / step).floor(); i * step < right; i++) {
          final x = _x(i * step);
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        for (var j = (bottom / step).floor(); j * step < _top; j++) {
          final y = _y(j * step);
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      }
    }

    grid(_cell, 3);
    grid(_cell * 4, 7);
  }

  void _paintRoute(Canvas canvas) {
    if (route.length < 2) return;
    final path = Path()..moveTo(_project(route.first).dx, _project(route.first).dy);
    for (final p in route.skip(1)) {
      final o = _project(p);
      path.lineTo(o.dx, o.dy);
    }
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, stroke(Colors.white, 9));
    canvas.drawPath(path, stroke(AppColors.ink, 5));
  }

  void _paintPickup(Canvas canvas, Offset o) {
    canvas.drawCircle(o, 16, Paint()..color = AppColors.primary.withValues(alpha: 0.18));
    canvas.drawCircle(o, 9, Paint()..color = Colors.white);
    canvas.drawCircle(o, 6, Paint()..color = AppColors.primary);
    if (pickupLabel != null) _paintLabel(canvas, o, pickupLabel!);
  }

  void _paintDropoff(Canvas canvas, Offset o) {
    canvas.drawRect(Rect.fromCenter(center: o, width: 18, height: 18), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromCenter(center: o, width: 13, height: 13), Paint()..color = AppColors.ink);
    canvas.drawRect(Rect.fromCenter(center: o, width: 4, height: 4), Paint()..color = Colors.white);
    if (dropoffLabel != null) _paintLabel(canvas, o, dropoffLabel!);
  }

  void _paintDriver(Canvas canvas, Offset o) {
    final opacity = driverStale ? 0.45 : 1.0;
    canvas.drawCircle(
      o + const Offset(0, 2),
      19,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18 * opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(o, 18, Paint()..color = Colors.white.withValues(alpha: opacity));
    _paintIcon(canvas, Icons.navigation_rounded, o, 24,
        AppColors.primaryDark.withValues(alpha: opacity),
        rotationDegrees: driverHeading);
  }

  void _paintLabel(Canvas canvas, Offset anchor, String text) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 150);
    final rect = Rect.fromLTWH(
      anchor.dx - tp.width / 2 - 8,
      anchor.dy - 22 - tp.height - 8,
      tp.width + 16,
      tp.height + 8,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      Paint()..color = Colors.white,
    );
    tp.paint(canvas, rect.topLeft + const Offset(8, 4));
  }

  void _paintIcon(
    Canvas canvas,
    IconData icon,
    Offset center,
    double size,
    Color color, {
    double rotationDegrees = 0,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: size,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(rotationDegrees * math.pi / 180);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MapPainter old) => true;
}
