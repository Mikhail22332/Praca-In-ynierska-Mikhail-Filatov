class DeliveryAssignment {
  final String company;
  final Set<String> products; // covered items only
  bool isMinConsidered;

  DeliveryAssignment({
    required this.company,
    required Set<String> products,
    this.isMinConsidered = false,
  }) : products = Set<String>.unmodifiable(products);

  int get productCount => products.length;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeliveryAssignment && company == other.company);

  @override
  int get hashCode => company.hashCode;
}

int compareAssignment(DeliveryAssignment a, DeliveryAssignment b) {
  final byCount = b.productCount.compareTo(a.productCount);
  return byCount != 0 ? byCount : a.company.compareTo(b.company);
}
