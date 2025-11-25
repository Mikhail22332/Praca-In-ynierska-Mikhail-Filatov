import 'dart:collection';
import 'dart:math';

import 'package:your_project_name/interfeces/base_algo.dart';
import 'package:your_project_name/models/delivery_assignment.dart';

/// Rarity-first per-item assignment:
/// - Unit propagation: finds items with only one delivery company
/// - The rest of items are sorted based on rarity (less delivery companies — more prioritized).
/// - For each item find a company, which has maximum weight of rare products
///   that are not yet covered from its coverage. Product weight = 1 / degree(product)^alpha.
///
/// Differs from classical Greedy-Approximation:
/// - Doesn't pick up globally best company.
/// - Firstly assigns rare items to firms.
class BasketSplitterFirstPhaseOptimized extends BaseAlgo {
  final double rarityExponent;

  BasketSplitterFirstPhaseOptimized({this.rarityExponent = 1.5});

  @override
  Map<String, DeliveryAssignment> createMinimalDeliverySet(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    final basketSet =
        basket.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
    if (basketSet.isEmpty) {
      return <String, DeliveryAssignment>{};
    }

    /// Inverted index: product -> companies
    final productToCompanies =
        _buildProductToCompaniesIndex(basketSet, companyProducts);

    for (final product in basketSet) {
      final providers = productToCompanies[product];
      if (providers == null || providers.isEmpty) {
        throw StateError(
            'Product "$product" cannot be delivered by any company.');
      }
    }

    /// Initial state
    final uncoveredItems = Set<String>.from(basketSet);
    final assignedPerCompany = <String, Set<String>>{};
    final companyCoverage =
        _buildCompanyCoverageRestrictedToBasket(basketSet, companyProducts);

    /// 1) Unit propagation: products with a single provider
    _applyUnitAssignments(
      uncoveredItems: uncoveredItems,
      productToCompanies: productToCompanies,
      assignedPerCompany: assignedPerCompany,
      companyCoverage: companyCoverage,
    );
    if (uncoveredItems.isEmpty) {
      return _materializeAssignments(assignedPerCompany);
    }

    /// 2) Rarity (degree) and product weights
    final degreeByProduct = <String, int>{
      for (final entry in productToCompanies.entries)
        entry.key: entry.value.length,
    };
    final weightByProduct =
        _computeProductWeightsFromDegrees(degreeByProduct, rarityExponent);

    /// 3) Traversal order: from rarest to most common
    final productsByRarity = uncoveredItems.toList()
      ..sort((a, b) {
        final da = degreeByProduct[a]!;
        final db = degreeByProduct[b]!;
        if (da != db) return da.compareTo(db);
        return a.compareTo(b);
      });

    /// 4) Iterate through products: local company selection by rarity utility
    for (final product in productsByRarity) {
      if (!uncoveredItems.contains(product)) {
        continue;
      }

      final providers = productToCompanies[product];
      if (providers == null || providers.isEmpty) {
        throw StateError(
            'Product "$product" lost providers before assignment.');
      }

      final bestCompany = _selectBestCompanyForProduct(
        product: product,
        providers: providers,
        uncoveredItems: uncoveredItems,
        companyCoverage: companyCoverage,
        weightByProduct: weightByProduct,
        assignedPerCompany: assignedPerCompany,
      );

      final coveredNow =
          companyCoverage[bestCompany]!.intersection(uncoveredItems);

      (assignedPerCompany[bestCompany] ??= <String>{}).addAll(coveredNow);
      uncoveredItems.removeAll(coveredNow);

      /// Incrementally update company coverages — remove assigned products
      if (coveredNow.isNotEmpty) {
        for (final entry in companyCoverage.entries) {
          if (entry.value.isNotEmpty) {
            entry.value.removeAll(coveredNow);
          }
        }
      }

      if (uncoveredItems.isEmpty) break;
    }

    if (uncoveredItems.isNotEmpty) {
      final missing = uncoveredItems.join(', ');
      throw StateError('Rarity-first phase could not cover: $missing');
    }

    return _materializeAssignments(assignedPerCompany);
  }

  Map<String, Set<String>> _buildCompanyCoverageRestrictedToBasket(
    Set<String> basketSet,
    Map<String, Set<String>> companyProducts,
  ) {
    final restricted = <String, Set<String>>{};
    for (final companyEntry in companyProducts.entries) {
      final companyName = companyEntry.key;
      final products = companyEntry.value;
      if (products.isEmpty) continue;
      final intersection = products.intersection(basketSet);
      if (intersection.isNotEmpty) {
        restricted[companyName] = intersection;
      }
    }
    return restricted;
  }

  Map<String, Set<String>> _buildProductToCompaniesIndex(
    Set<String> basketSet,
    Map<String, Set<String>> companyProducts,
  ) {
    final index = <String, Set<String>>{
      for (final product in basketSet) product: <String>{},
    };
    for (final companyEntry in companyProducts.entries) {
      final companyName = companyEntry.key;
      final products = companyEntry.value;
      if (products.isEmpty) continue;
      for (final product in products) {
        if (!basketSet.contains(product)) continue;
        index[product]!.add(companyName);
      }
    }
    return index;
  }

  Map<String, double> _computeProductWeightsFromDegrees(
    Map<String, int> degreeByProduct,
    double alpha,
  ) {
    final weights = <String, double>{};
    for (final entry in degreeByProduct.entries) {
      final degree = entry.value;

      /// Fewer providers means higher weight, as the product is rarer
      final weight = 1.0 / pow(degree.toDouble(), alpha);
      weights[entry.key] = weight;
    }
    return weights;
  }

  void _applyUnitAssignments({
    required Set<String> uncoveredItems,
    required Map<String, Set<String>> productToCompanies,
    required Map<String, Set<String>> assignedPerCompany,
    required Map<String, Set<String>> companyCoverage,
  }) {
    final queue = Queue<String>();
    for (final product in uncoveredItems) {
      final providers = productToCompanies[product] ?? const <String>{};
      if (providers.isEmpty) {
        throw StateError(
            'Product "$product" cannot be delivered by any company.');
      }
      if (providers.length == 1) {
        queue.add(product);
      }
    }

    while (queue.isNotEmpty) {
      final product = queue.removeFirst();
      if (!uncoveredItems.contains(product)) continue;

      final providers = productToCompanies[product];
      if (providers == null || providers.isEmpty) {
        throw StateError(
            'Product "$product" lost all providers during unit propagation.');
      }
      if (providers.length != 1) continue;

      final soleCompany = providers.first;
      (assignedPerCompany[soleCompany] ??= <String>{}).add(product);
      uncoveredItems.remove(product);

      /// Remove assigned product from company coverages
      for (final entry in companyCoverage.entries) {
        if (entry.value.isNotEmpty) {
          entry.value.remove(product);
        }
      }
    }
  }

  String _selectBestCompanyForProduct({
    required String product,
    required Set<String> providers,
    required Set<String> uncoveredItems,
    required Map<String, Set<String>> companyCoverage,
    required Map<String, double> weightByProduct,
    required Map<String, Set<String>> assignedPerCompany,
  }) {
    String? bestCompany;
    double bestScore = double.negativeInfinity;

    for (final companyName in providers) {
      final coverage = companyCoverage[companyName];
      if (coverage == null || coverage.isEmpty) continue;

      /// Utility — sum of weights of rare uncovered products from company coverage
      double score = 0.0;
      for (final coveredProduct in coverage) {
        if (!uncoveredItems.contains(coveredProduct)) continue;
        score += weightByProduct[coveredProduct] ?? 0.0;
      }

      if (bestCompany == null) {
        bestCompany = companyName;
        bestScore = score;
        continue;
      }

      if (score > bestScore) {
        bestCompany = companyName;
        bestScore = score;
      } else if (score == bestScore) {
        /// If 1 company is in solution, don't add new company
        final bool isBestAlreadySelected =
            assignedPerCompany.containsKey(bestCompany);
        final bool isCurrentAlreadySelected =
            assignedPerCompany.containsKey(companyName);

        if (isCurrentAlreadySelected && !isBestAlreadySelected) {
          /// Current company already delivers something else, best doesn't. Choose current.
          bestCompany = companyName;
        } else if (isCurrentAlreadySelected == isBestAlreadySelected) {
          if (companyName.compareTo(bestCompany) < 0) {
            bestCompany = companyName;
          }
        }
      }


    }

    if (bestCompany == null) {
      throw StateError('No provider can be selected for product "$product".');
    }
    return bestCompany;
  }

  Map<String, DeliveryAssignment> _materializeAssignments(
    Map<String, Set<String>> assignedPerCompany,
  ) {
    return {
      for (final entry in assignedPerCompany.entries)
        entry.key: DeliveryAssignment(company: entry.key, products: entry.value)
    };
  }
}
