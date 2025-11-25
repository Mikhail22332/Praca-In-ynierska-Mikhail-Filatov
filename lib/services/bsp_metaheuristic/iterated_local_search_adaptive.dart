import 'dart:math';

import 'package:your_project_name/interfeces/base_algo.dart';
import 'package:your_project_name/models/delivery_assignment.dart';
import 'package:your_project_name/services/local_search/basket_splitter_heuristic.dart';
import 'package:your_project_name/utils/priority_builder.dart';

import 'iterated_local_search.dart';
import 'perturbation/adaptive_perturbation.dart';
import 'tabu_solution.dart';

/// Iterated Local Search (ILS) built on top of BasketSplitterHeuristic.
///
/// Strategy: Random Walk over local optima.
/// - By default always accepts the new local optimum as the next starting point
///   (Random Walk), regardless of whether it is better or worse than the current one.
/// - Tracks and returns the best solution encountered.
///
/// LocalSearch is implemented using BasketSplitterHeuristic.secondPhase
/// applied to a provided assignment map. If no initial assignments are provided,
/// firstPhase() is used to construct a primary assignment set and then
/// secondPhase() is applied to reach the first local optimum.
class BasketSplitterIteratedLocalSearchAdaptive extends BaseAlgo {
  final AdaptivePerturbation adaptive;
  final int iterations;
  final Map<String, DeliveryAssignment>? initialAssignments;
  final bool runInitialLocalSearch;
  final int? randomSeed;
  final AcceptancePolicy acceptancePolicy;
  final double removalPercent;

  late final Random _random;
  final BasketSplitterHeuristic _heuristic = BasketSplitterHeuristic();

  BasketSplitterIteratedLocalSearchAdaptive({
    required this.adaptive,
    required this.iterations,
    this.initialAssignments,
    this.runInitialLocalSearch = true,
    this.randomSeed,
    this.acceptancePolicy = AcceptancePolicy.greedy,
    this.removalPercent = 0.10,
  }) {
    _random = randomSeed != null ? Random(randomSeed) : Random();
  }

  @override
  Map<String, DeliveryAssignment> createMinimalDeliverySet(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    final swInit = Stopwatch()..start();
    final startAssignments =
        initialAssignments ?? _constructInitialSolution(basket, companyProducts);
    final initialLocalOptimum = runInitialLocalSearch
        ? _localSearchFrom(startAssignments, companyProducts)
        : Map<String, DeliveryAssignment>.from(startAssignments);
    var currentSolution = TabuSolution(initialLocalOptimum);
    var bestSolution = currentSolution.copy();
    swInit.stop();
    print('[ILS-ADAPTIVE] Initial: ${currentSolution.companiesCount}, '
        'time=${swInit.elapsedMilliseconds}ms');

    final productToCompaniesIndex = _buildProductToCompaniesIndex(companyProducts);

    for (var cycle = 0; cycle < iterations; cycle++) {
      print('[ILS-ADAPTIVE] Cycle $cycle/${iterations - 1}');

      final swPerturb = Stopwatch()..start();
      final perturbed = adaptive.applyPerturbation(
        solution: currentSolution,
        removalPercent: removalPercent,
        companyProducts: companyProducts,
        productToCompaniesIndex: productToCompaniesIndex,
      );
      swPerturb.stop();

      final swLocal = Stopwatch()..start();
      final improvedAssignments = _localSearchFrom(perturbed.assignments, companyProducts);
      final newLocalOptimum = TabuSolution(improvedAssignments);
      swLocal.stop();

      final improvedBest = newLocalOptimum.isBetterThan(bestSolution);
      adaptive.notifyImprovement(improvedBest);

      /// Acceptance policy
      final isBetterThanCurrent = newLocalOptimum.isBetterThan(currentSolution);
      if (acceptancePolicy == AcceptancePolicy.greedy) {
        if (isBetterThanCurrent) {
          currentSolution = newLocalOptimum;
          print('  → Accepted (greedy): current=${currentSolution.companiesCount} ✓');
        } else {
          print('  → Rejected (greedy): stayed at ${currentSolution.companiesCount}');
        }
      } else {
        currentSolution = newLocalOptimum;
        print('  → Accepted (random-walk): current=${currentSolution.companiesCount}'
            '${isBetterThanCurrent ? " ✓" : ""}');
      }

      /// improvement
      if (improvedBest) {
        final delta = bestSolution.objectiveValue - currentSolution.objectiveValue;
        bestSolution = currentSolution.copy();
        print('  ✓ NEW BEST: ${bestSolution.companiesCount} (Δ=$delta)');
      }
      print('  timings: perturb=${swPerturb.elapsedMilliseconds}ms, '
          'local=${swLocal.elapsedMilliseconds}ms\n');
    }

    print('[ILS-ADAPTIVE] Complete. best=${bestSolution.companiesCount}');
    return bestSolution.assignments;
  }

  Map<String, DeliveryAssignment> _constructInitialSolution(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    final pq = buildPriorityQueueForBasket(companyProducts, basket);
    return _heuristic.firstPhase(basket, pq);
  }

  Map<String, DeliveryAssignment> _localSearchFrom(
    Map<String, DeliveryAssignment> start,
    Map<String, Set<String>> companyProducts,
  ) {
    return _heuristic.secondPhase(start, companyProducts);
  }

  Map<String, Set<String>> _buildProductToCompaniesIndex(
    Map<String, Set<String>> companyProducts,
  ) {
    final index = <String, Set<String>>{};
    for (final entry in companyProducts.entries) {
      for (final product in entry.value) {
        (index[product] ??= <String>{}).add(entry.key);
      }
    }
    return index;
  }
}


