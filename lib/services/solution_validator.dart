import 'package:your_project_name/models/delivery_assignment.dart';

class SolutionValidationResult {
  final bool isValid;
  final Set<String> uncoveredProducts;
  final Map<String, Set<String>> invalidAssignments;
  final Set<String> unknownCompanies;

  const SolutionValidationResult({
    required this.isValid,
    required this.uncoveredProducts,
    required this.invalidAssignments,
    required this.unknownCompanies,
  });
}

SolutionValidationResult validateSolution({
  required List<String> basket,
  required Map<String, Set<String>> companyToAllowedProducts,
  required Map<String, DeliveryAssignment> solution,
}) {
  final basketSet = basket.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();

  /// 1) basket coverage
  final coveredProducts = <String>{};
  for (final assignment in solution.values) {
    coveredProducts.addAll(assignment.products);
  }
  final uncoveredProducts = basketSet.difference(coveredProducts);

  /// 2) valid assignments
  final invalidAssignments = <String, Set<String>>{};
  final unknownCompanies = <String>{};

  for (final entry in solution.entries) {
    final companyName = entry.key;
    final assigned = entry.value.products;
    final allowed = companyToAllowedProducts[companyName];

    if (allowed == null) {
      unknownCompanies.add(companyName);
      invalidAssignments[companyName] = Set<String>.from(assigned);
      continue;
    }

    final invalid = assigned.difference(allowed);
    if (invalid.isNotEmpty) {
      invalidAssignments[companyName] = invalid;
    }
  }

  final isValid = uncoveredProducts.isEmpty &&
      invalidAssignments.isEmpty &&
      unknownCompanies.isEmpty;

  return SolutionValidationResult(
    isValid: isValid,
    uncoveredProducts: uncoveredProducts,
    invalidAssignments: invalidAssignments,
    unknownCompanies: unknownCompanies,
  );
}