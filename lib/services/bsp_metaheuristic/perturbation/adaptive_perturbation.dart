import '../tabu_solution.dart';
import '../../../models/delivery_assignment.dart';
import 'i_perturbation_strategy.dart';
import 'static_perturbation.dart' show RepairMode, RemovalSelectionMode;

class AdaptivePerturbation extends IPerturbationStrategy {
  final RepairMode repairMode;
  RemovalSelectionMode _removalMode;
  double _currentRemovalPercent;
  final double minRemovalPercent;
  final double maxRemovalPercent;
  final double increaseStep;
  int _iterationsWithoutImprovement = 0;
  final List<bool> _recentImprovements = [];
  static const int _improvementWindowSize = 3;

  AdaptivePerturbation({
    int? randomSeed,
    this.repairMode = RepairMode.greedy,
    RemovalSelectionMode initialRemovalMode = RemovalSelectionMode.smallest,
    double initialRemovalPercent = 0.1,
    this.minRemovalPercent = 0.05,
    this.maxRemovalPercent = 0.4,
    this.increaseStep = 0.05,
  })  : _currentRemovalPercent = initialRemovalPercent,
        _removalMode = initialRemovalMode,
        super(randomSeed: randomSeed);

  RemovalSelectionMode get removalMode => _removalMode;

  @override
  TabuSolution applyPerturbation({
    required TabuSolution solution,
    required double removalPercent,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
  }) {
    /// Overall asymptotic complexity of perturbation:
    /// - Company removal: O(n log n) for smallest, O(n) for random
    /// - Product removal: O(maxRemovalPercent * m) in worst case
    /// - Repair: O(m^2 * n) for greedy, O(m) for simple
    ///
    /// Dominant overall complexity:
    /// - smallest + greedy: O(m^2 * n) - dominated by greedy repair
    /// - random + greedy: O(m^2 * n) - dominated by greedy repair
    /// - smallest + simple: O(n log n) - dominated by company removal
    /// - random + simple: O(maxRemovalPercent * m) - dominated by product removal
    ///
    /// where n - number of companies, m - total number of products
    final companiesCount = solution.assignments.length;
    // Prefer external removalPercent if provided (>0); otherwise use adaptive value.
    final base = removalPercent > 0 ? removalPercent : _currentRemovalPercent;
    final actualRemovalPercent =
        base.clamp(minRemovalPercent, maxRemovalPercent);
    final removalCount = (companiesCount * actualRemovalPercent)
        .ceil()
        .clamp(1, companiesCount - 1);

    /// Company removal complexity:
    /// - smallest: O(n log n) - sorting companies by size
    /// - random: O(n) - shuffling the list
    final companiesToRemove = selectCompaniesForRemoval(
      solution: solution,
      count: removalCount,
    );

    final modeStr = _removalMode == RemovalSelectionMode.smallest ? 'smallest' : 'random';
    print('  Initial removal %: ${(actualRemovalPercent * 100).toStringAsFixed(1)}% '
        '($removalCount companies, mode=$modeStr, current=${(_currentRemovalPercent * 100).toStringAsFixed(1)}%)');
    print('  Removing: ${companiesToRemove.take(5).join(", ")}'
        '${removalCount > 5 ? "..." : ""}');

    final newAssignments = Map<String, DeliveryAssignment>.from(
      solution.assignments,
    );
    final productsToRedistribute = <String>{};

    /// Product removal complexity: O(removalCount * avg_products_per_company)
    /// In worst case: O(maxRemovalPercent * n * avg_products) = O(maxRemovalPercent * m)
    /// where n - number of companies, m - total number of products
    for (final company in companiesToRemove) {
      final assignment = newAssignments.remove(company);
      if (assignment != null) {
        productsToRedistribute.addAll(assignment.products);
      }
    }

    print('  Products to redistribute: ${productsToRedistribute.length}');

    /// Repair complexity depends on mode:
    /// - greedy: O(m^2 * n) - dominant complexity
    /// - simple: O(m)
    repairSolution(
      assignments: newAssignments,
      productsToRedistribute: productsToRedistribute,
      companyProducts: companyProducts,
      productToCompaniesIndex: productToCompaniesIndex,
    );

    return TabuSolution(newAssignments);
  }

  void notifyImprovement(bool hasImprovement) {
    _recentImprovements.add(hasImprovement);
    if (_recentImprovements.length > _improvementWindowSize) {
      _recentImprovements.removeAt(0);
    }

    if (hasImprovement) {
      _iterationsWithoutImprovement = 0;
      final oldPercent = _currentRemovalPercent;
      _currentRemovalPercent = (_currentRemovalPercent - increaseStep)
          .clamp(minRemovalPercent, maxRemovalPercent);
      if (oldPercent != _currentRemovalPercent) {
        print('  → Removal percent: ${(oldPercent * 100).toStringAsFixed(1)}% → '
            '${(_currentRemovalPercent * 100).toStringAsFixed(1)}% (improvement)');
      }
      if (_removalMode == RemovalSelectionMode.random) {
        _removalMode = RemovalSelectionMode.smallest;
        print('  → Switched to smallest removal mode (improvement detected)');
      }
    } else {
      _iterationsWithoutImprovement++;
      if (_iterationsWithoutImprovement >= 2) {
        final oldPercent = _currentRemovalPercent;
        _currentRemovalPercent = (_currentRemovalPercent + increaseStep)
            .clamp(minRemovalPercent, maxRemovalPercent);
        if (oldPercent != _currentRemovalPercent) {
          print('  → Removal percent: ${(oldPercent * 100).toStringAsFixed(1)}% → '
              '${(_currentRemovalPercent * 100).toStringAsFixed(1)}% (stagnation)');
        }
        _iterationsWithoutImprovement = 0;
      }

      if (_recentImprovements.length == _improvementWindowSize) {
        final failuresInWindow = _recentImprovements.where((improved) => !improved).length;
        if (failuresInWindow >= 2 && _removalMode == RemovalSelectionMode.smallest) {
          _removalMode = RemovalSelectionMode.random;
          print('  → Switched to random removal mode (2+ failures in last 3 iterations)');
        }
      }
    }
  }

  @override
  List<String> selectCompaniesForRemoval({
    required TabuSolution solution,
    required int count,
  }) {
    final companies = solution.assignments.keys.toList();

    if (_removalMode == RemovalSelectionMode.smallest) {
      // Complexity: O(n log n) - sorting companies by product count
      final companiesBySize = solution.assignments.values.toList()
        ..sort((a, b) => a.productCount.compareTo(b.productCount));
      return companiesBySize.take(count).map((a) => a.company).toList();
    }

    /// Complexity: O(n) - shuffling the company list
    companies.shuffle(random);
    return companies.take(count).toList();
  }

  @override
  void repairSolution({
    required Map<String, DeliveryAssignment> assignments,
    required Set<String> productsToRedistribute,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
  }) {
    if (repairMode == RepairMode.greedy) {
      _greedyRepair(
        assignments: assignments,
        productsToRedistribute: productsToRedistribute,
        companyProducts: companyProducts,
        productToCompaniesIndex: productToCompaniesIndex,
      );
    } else {
      _simpleRepair(
        assignments: assignments,
        productsToRedistribute: productsToRedistribute,
        productToCompaniesIndex: productToCompaniesIndex,
      );
    }
  }

  void _greedyRepair({
    required Map<String, DeliveryAssignment> assignments,
    required Set<String> productsToRedistribute,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
  }) {
    /// Asymptotic complexity: O(m^2 * n)
    /// where m - number of products to redistribute (worst case maxRemovalPercent * m),
    ///       n - number of companies
    ///
    /// Justification:
    /// - Outer while loop: up to m iterations (each iteration removes at least one product)
    /// - For each iteration:
    ///   * Loop over assignments: O(n) companies
    ///     - Check each product from remainingProducts: O(m)
    ///     - Total: O(n * m)
    ///   * Loop over companyProducts (if no existing company found): O(n) companies
    ///     - Check each product from remainingProducts: O(m)
    ///     - Total: O(n * m)
    /// - Total: O(m * (n * m + n * m)) = O(m^2 * n)
    final remainingProducts = Set<String>.from(productsToRedistribute);

    while (remainingProducts.isNotEmpty) {
      String? bestCompany;
      final bestProducts = <String>{};
      var maxCoverage = 0;
      var isExistingCompany = false;

      /// O(n) companies * O(m) products = O(n * m)
      for (final entry in assignments.entries) {
        final companyName = entry.key;
        final canDeliver = companyProducts[companyName] ?? const <String>{};

        var coverageCount = 0;
        final coveredProducts = <String>{};

        for (final product in remainingProducts) {
          if (canDeliver.contains(product)) {
            coverageCount++;
            coveredProducts.add(product);
          }
        }

        if (coverageCount > maxCoverage) {
          maxCoverage = coverageCount;
          bestCompany = companyName;
          bestProducts.clear();
          bestProducts.addAll(coveredProducts);
          isExistingCompany = true;
        }
      }

      if (!isExistingCompany) {
        /// O(n) companies * O(m) products = O(n * m)
        for (final entry in companyProducts.entries) {
          final companyName = entry.key;
          if (assignments.containsKey(companyName)) continue;

          final canDeliver = entry.value;
          var coverageCount = 0;
          final coveredProducts = <String>{};

          for (final product in remainingProducts) {
            if (canDeliver.contains(product)) {
              coverageCount++;
              coveredProducts.add(product);
            }
          }

          if (coverageCount > maxCoverage) {
            maxCoverage = coverageCount;
            bestCompany = companyName;
            bestProducts.clear();
            bestProducts.addAll(coveredProducts);
          }
        }
      }

      if (bestCompany != null && bestProducts.isNotEmpty) {
        if (assignments.containsKey(bestCompany)) {
          assignments[bestCompany] = DeliveryAssignment(
            company: bestCompany,
            products: {...assignments[bestCompany]!.products, ...bestProducts},
            isMinConsidered: assignments[bestCompany]!.isMinConsidered,
          );
        } else {
          assignments[bestCompany] = DeliveryAssignment(
            company: bestCompany,
            products: bestProducts,
          );
        }
        remainingProducts.removeAll(bestProducts);
      } else {
        final product = remainingProducts.first;
        final suitableCompany = findCompanyForProduct(
          product: product,
          productToCompaniesIndex: productToCompaniesIndex,
          excludeCompanies: {},
        );

        if (suitableCompany == null) {
          print('  ⚠ WARNING: Cannot find company for product: $product');
          remainingProducts.remove(product);
          continue;
        }

        assignments[suitableCompany] = DeliveryAssignment(
          company: suitableCompany,
          products: {product},
        );
        remainingProducts.remove(product);
      }
    }
  }

  void _simpleRepair({
    required Map<String, DeliveryAssignment> assignments,
    required Set<String> productsToRedistribute,
    required Map<String, Set<String>> productToCompaniesIndex,
  }) {
    /// Asymptotic complexity: O(m)
    /// where m - number of products to redistribute
    ///
    /// Justification:
    /// - Loop over products: O(m) iterations
    /// - For each product: findCompanyForProduct - O(k), where k - average number
    ///   of companies that can deliver the product (usually a constant or small number)
    /// - Total: O(m * k) = O(m), if k is constant
    for (final product in productsToRedistribute) {
      final suitableCompany = findCompanyForProduct(
        product: product,
        productToCompaniesIndex: productToCompaniesIndex,
        excludeCompanies: assignments.keys.toSet(),
      );

      if (suitableCompany == null) {
        print('  ⚠ WARNING: Cannot find company for product: $product');
        continue;
      }

      if (assignments.containsKey(suitableCompany)) {
        assignments[suitableCompany] = DeliveryAssignment(
          company: suitableCompany,
          products: {...assignments[suitableCompany]!.products, product},
          isMinConsidered: assignments[suitableCompany]!.isMinConsidered,
        );
      } else {
        assignments[suitableCompany] = DeliveryAssignment(
          company: suitableCompany,
          products: {product},
        );
      }
    }
  }
}

