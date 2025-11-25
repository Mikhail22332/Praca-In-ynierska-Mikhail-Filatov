import '../../models/delivery_assignment.dart';

/// Wrapper for basket splitting solution used in Tabu Search
/// 
/// Stores current product distribution across companies and objective function.
/// Objective function (objectiveValue) = number of companies (minimize).
class TabuSolution {
  /// Product distribution: company_name -> DeliveryAssignment
  final Map<String, DeliveryAssignment> assignments;
  
  /// Number of companies in solution (objective function)
  final int companiesCount;

  TabuSolution(this.assignments)
      : companiesCount = assignments.length;

  /// Objective function value (number of companies)
  int get objectiveValue => companiesCount;

  /// Checks if this solution is better than another
  bool isBetterThan(TabuSolution other) {
    return companiesCount < other.companiesCount;
  }

  /// Creates a copy of the solution
  TabuSolution copy() {
    return TabuSolution(Map<String, DeliveryAssignment>.from(assignments));
  }

  @override
  String toString() =>
      'TabuSolution(companies: $companiesCount, products: ${_totalProducts()})';

  int _totalProducts() {
    var total = 0;
    for (final assignment in assignments.values) {
      total += assignment.productCount;
    }
    return total;
  }
}

