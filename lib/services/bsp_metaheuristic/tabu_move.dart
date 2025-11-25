/// Describes tabu operation on a company
/// 
/// Represents move attribute that is forbidden for a certain time.
/// Used to prevent cycles in Tabu Search.
class CompanyTabuMove {
  /// Company name on which operation was performed
  final String companyName;
  
  /// Operation type (add or remove)
  final TabuMoveType moveType;
  
  /// Iteration number when operation was performed
  final int iterationMade;

  CompanyTabuMove({
    required this.companyName,
    required this.moveType,
    required this.iterationMade,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          (other is CompanyTabuMove &&
              companyName == other.companyName &&
              moveType == other.moveType);

  @override
  int get hashCode => companyName.hashCode ^ moveType.hashCode;

  @override
  String toString() => 'CompanyTabuMove($moveType:$companyName @ $iterationMade)';
}

/// Tabu operation type
enum TabuMoveType {
  /// Adding company to solution
  add,
  
  /// Removing company from solution
  remove,
}