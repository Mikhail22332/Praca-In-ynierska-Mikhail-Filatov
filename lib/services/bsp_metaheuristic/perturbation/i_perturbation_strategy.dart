import 'dart:math';
import '../tabu_solution.dart';
import '../../../models/delivery_assignment.dart';

abstract class IPerturbationStrategy {
  final Random random;

  IPerturbationStrategy({int? randomSeed})
      : random = randomSeed != null ? Random(randomSeed) : Random();

  TabuSolution applyPerturbation({
    required TabuSolution solution,
    required double removalPercent,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
  });

  List<String> selectCompaniesForRemoval({
    required TabuSolution solution,
    required int count,
  });

  void repairSolution({
    required Map<String, DeliveryAssignment> assignments,
    required Set<String> productsToRedistribute,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
  });

  String? findCompanyForProduct({
    required String product,
    required Map<String, Set<String>> productToCompaniesIndex,
    required Set<String> excludeCompanies,
  }) {
    final candidates = productToCompaniesIndex[product];
    if (candidates == null) return null;

    for (final company in candidates) {
      if (!excludeCompanies.contains(company)) {
        return company;
      }
    }
    return null;
  }
}

