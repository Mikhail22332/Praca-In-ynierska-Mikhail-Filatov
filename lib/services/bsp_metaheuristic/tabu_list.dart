import 'package:your_project_name/services/bsp_metaheuristic/tabu_move.dart';

/// Tabu list for company add/remove operations
/// 
/// Stores history of recent operations to avoid cycles in search.
/// Each operation is forbidden for `tenure` iterations.
/// 
/// Example:
/// - If company X was added, its removal is forbidden for N iterations
/// - If company Y was removed, its addition is forbidden for N iterations
class CompanyTabuList {
  /// Tabu tenure (number of iterations)
  final int tenure;
  
  final List<CompanyTabuMove> _moves = [];
  int _currentIteration = 0;

  CompanyTabuList({required this.tenure});

  /// Add tabu on company operation
  void addCompanyMove({
    required String companyName,
    required TabuMoveType moveType,
  }) {
    _moves.add(CompanyTabuMove(
      companyName: companyName,
      moveType: moveType,
      iterationMade: _currentIteration,
    ));
  }

  /// Check if operation is tabu
  /// 
  /// Operation is tabu if it was performed less than `tenure` iterations ago
  bool isTabu({
    required String companyName,
    required TabuMoveType moveType,
  }) {
    return _moves.any((move) =>
    move.companyName == companyName &&
        move.moveType == moveType &&
        (_currentIteration - move.iterationMade) < tenure);
  }

  /// Move to next iteration and clear expired entries
  void nextIteration() {
    _currentIteration++;
    _moves.removeWhere(
            (move) => (_currentIteration - move.iterationMade) >= tenure);
  }

  /// Clear tabu list completely
  void clear() {
    _moves.clear();
    _currentIteration = 0;
  }

  int get currentIteration => _currentIteration;
  int get movesCount => _moves.length;
}