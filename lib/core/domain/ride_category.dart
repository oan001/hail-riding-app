enum RideCategory {
  bike('bike', 'Bike', 'Beat the traffic', 1),
  economy('economy', 'Go', 'Affordable everyday rides', 4),
  comfort('comfort', 'Comfort', 'Newer cars with extra legroom', 4),
  xl('xl', 'XL', 'Room for groups up to 6', 6),
  business('business', 'Business', 'Top-rated drivers, premium cars', 4);

  const RideCategory(this.wireName, this.label, this.description, this.seats);

  final String wireName;
  final String label;
  final String description;
  final int seats;

  static RideCategory fromWire(String value) => values.firstWhere(
        (c) => c.wireName == value,
        orElse: () => throw FormatException('Unknown ride category: $value'),
      );
}
