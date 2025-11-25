import '../tabu_solution.dart';
import '../../../models/delivery_assignment.dart';
import 'i_perturbation_strategy.dart';

/// Static (non-adaptive) perturbation that can be configured by:
/// - removal selection: random or smallest
/// - repair mode: greedy (coverage maximization) or simple (first-fit)
///
/// The removal count is derived from [removalPercent] provided to applyPerturbation.
class StaticPerturbation extends IPerturbationStrategy {
  final RemovalSelectionMode removalMode;
  final RepairMode repairMode;

  StaticPerturbation({
    this.removalMode = RemovalSelectionMode.random,
    this.repairMode = RepairMode.greedy,
    int? randomSeed,
  }) : super(randomSeed: randomSeed);

  @override
  TabuSolution applyPerturbation({
    required TabuSolution solution,
    required double removalPercent,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
  }) {
    final companiesCount = solution.assignments.length;
    if (companiesCount <= 1) {
      return solution.copy();
    }

    final removalCount =
        (companiesCount * removalPercent).ceil().clamp(1, companiesCount - 1);

    final companiesToRemove = selectCompaniesForRemoval(
      solution: solution,
      count: removalCount,
    );

    final newAssignments = Map<String, DeliveryAssignment>.from(
      solution.assignments,
    );
    final productsToRedistribute = <String>{};

    for (final company in companiesToRemove) {
      final assignment = newAssignments.remove(company);
      if (assignment != null) {
        productsToRedistribute.addAll(assignment.products);
      }
    }

    repairSolution(
      assignments: newAssignments,
      productsToRedistribute: productsToRedistribute,
      companyProducts: companyProducts,
      productToCompaniesIndex: productToCompaniesIndex,
    );

    return TabuSolution(newAssignments);
  }

  @override
  List<String> selectCompaniesForRemoval({
    required TabuSolution solution,
    required int count,
  }) {
    final companies = solution.assignments.keys.toList();
    if (removalMode == RemovalSelectionMode.smallest) {
      final bySize = solution.assignments.values.toList()
        ..sort((a, b) => a.productCount.compareTo(b.productCount));
      return bySize.take(count).map((a) => a.company).toList();
    } else {
      companies.shuffle(random);
      return companies.take(count).toList();
    }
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
    final remainingProducts = Set<String>.from(productsToRedistribute);

    while (remainingProducts.isNotEmpty) {
      String? bestCompany;
      final bestProducts = <String>{};
      var maxCoverage = 0;
      var isExistingCompany = false;

      // Try extending existing companies first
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
          bestProducts
            ..clear()
            ..addAll(coveredProducts);
          isExistingCompany = true;
        }
      }

      /// If no existing company can cover more, try adding a new one
      if (!isExistingCompany) {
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
            bestProducts
              ..clear()
              ..addAll(coveredProducts);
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
        /// fallback: place a single product to any suitable company
        final product = remainingProducts.first;
        final suitableCompany = findCompanyForProduct(
          product: product,
          productToCompaniesIndex: productToCompaniesIndex,
          excludeCompanies: assignments.keys.toSet(),
        );
        if (suitableCompany == null) {
          remainingProducts.remove(product);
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
        remainingProducts.remove(product);
      }
    }
  }

  void _simpleRepair({
    required Map<String, DeliveryAssignment> assignments,
    required Set<String> productsToRedistribute,
    required Map<String, Set<String>> productToCompaniesIndex,
  }) {
    for (final product in productsToRedistribute) {
      final suitableCompany = findCompanyForProduct(
        product: product,
        productToCompaniesIndex: productToCompaniesIndex,
        excludeCompanies: assignments.keys.toSet(),
      );
      if (suitableCompany == null) {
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

enum RemovalSelectionMode { random, smallest }

enum RepairMode { greedy, simple }


