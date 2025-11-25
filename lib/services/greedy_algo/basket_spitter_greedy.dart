import 'package:your_project_name/interfeces/base_algo.dart';
import 'package:your_project_name/models/delivery_assignment.dart';

/// Classical Greedy-Approximation
class BasketSplitterGreedy extends BaseAlgo {
  @override
  Map<String, DeliveryAssignment> createMinimalDeliverySet(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    final uncovered = basket.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
    if (uncovered.isEmpty) return const {};

    final productToCompanies = _buildProductIndex(companyProducts);
    final picked = <String, Set<String>>{};

    while (uncovered.isNotEmpty) {
      final coverage = _countMarginalCoverage(uncovered, productToCompanies);
      final chosen = _pickArgmax(coverage);
      if (chosen == null) break;

      final canDeliver = companyProducts[chosen] ?? const <String>{};
      final take = uncovered.intersection(canDeliver);
      if (take.isEmpty) break;

      (picked[chosen] ??= <String>{}).addAll(take);
      uncovered.removeAll(take);
    }

    return {
      for (final e in picked.entries)
        e.key: DeliveryAssignment(company: e.key, products: e.value)
    };
  }
  @override
  Map<String, DeliveryAssignment> applyDisproportion(
      Map<String, DeliveryAssignment> minimalSetMap,
      Map<String, Set<String>> caps,
      ) {
    return super.applyDisproportion(minimalSetMap, caps);
  }

  Map<String, Set<String>> _buildProductIndex(
      Map<String, Set<String>> companyProducts,
      ) {
    final index = <String, Set<String>>{};
    companyProducts.forEach((companyName, products) {
      for (final product in products) {
        (index[product] ??= <String>{}).add(companyName);
      }
    });
    return index;
  }

  Map<String, int> _countMarginalCoverage(
      Set<String> uncovered,
      Map<String, Set<String>> productToCompanies,
      ) {
    final counts = <String, int>{};
    for (final p in uncovered) {
      final carriers = productToCompanies[p];
      if (carriers == null) continue;
      for (final company in carriers) {
        counts[company] = (counts[company] ?? 0) + 1;
      }
    }
    return counts;
  }

  String? _pickArgmax(Map<String, int> coverage) {
    String? bestCompany;
    var bestCount = 0;
    coverage.forEach((company, count) {
      final better = count > bestCount ||
          (count == bestCount && bestCompany != null && company.compareTo(bestCompany!) < 0);
      if (better) {
        bestCompany = company;
        bestCount = count;
      }
    });
    return (bestCompany != null && bestCount > 0) ? bestCompany : null;
  }
}
