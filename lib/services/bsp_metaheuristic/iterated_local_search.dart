import 'dart:math';

import 'package:your_project_name/interfeces/base_algo.dart';
import 'package:your_project_name/models/delivery_assignment.dart';
import 'package:your_project_name/services/local_search/basket_splitter_heuristic.dart';
import 'package:your_project_name/utils/priority_builder.dart';

import 'perturbation/i_perturbation_strategy.dart';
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

enum AcceptancePolicy {
  randomWalk, /// always accept new local optimum
  greedy,     /// accept only if strictly better than current
}

class BasketSplitterIteratedLocalSearch extends BaseAlgo {
  final IPerturbationStrategy perturbationStrategy;
  final int iterations;
  final double removalPercent;
  final Map<String, DeliveryAssignment>? initialAssignments;
  final bool runInitialLocalSearch;
  final int? randomSeed;
  final AcceptancePolicy acceptancePolicy;

  late final Random _random;
  final BasketSplitterHeuristic _heuristic = BasketSplitterHeuristic();

  BasketSplitterIteratedLocalSearch({
    required this.perturbationStrategy,
    required this.iterations,
    this.removalPercent = 0.1,
    this.initialAssignments,
    this.runInitialLocalSearch = true,
    this.randomSeed,
    this.acceptancePolicy = AcceptancePolicy.randomWalk,
  }) {
    _random = randomSeed != null ? Random(randomSeed) : Random();
  }

  @override
  Map<String, DeliveryAssignment> createMinimalDeliverySet(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    final swInit = Stopwatch()..start();

    /// Prepare initial assignments
    final Map<String, DeliveryAssignment> startAssignments =
        initialAssignments ?? _constructInitialSolution(basket, companyProducts);

    /// Optionally run a first local search to get the first local optimum
    final Map<String, DeliveryAssignment> initialLocalOptimum = runInitialLocalSearch
        ? _localSearchFrom(startAssignments, companyProducts)
        : Map<String, DeliveryAssignment>.from(startAssignments);

    var currentSolution = TabuSolution(initialLocalOptimum);
    var bestSolution = currentSolution.copy();
    swInit.stop();

    print('[ILS] Initial local optimum: ${currentSolution.companiesCount} companies, '
        'time=${swInit.elapsedMilliseconds}ms');

    final productToCompaniesIndex = _buildProductToCompaniesIndex(companyProducts);

    /// Random Walk acceptance over local optima
    for (var cycle = 0; cycle < iterations; cycle++) {
      print('[ILS] Cycle $cycle/${iterations - 1}');

      /// 1) Perturbation around the current local optimum
      final swPerturb = Stopwatch()..start();
      final perturbed = perturbationStrategy.applyPerturbation(
        solution: currentSolution,
        removalPercent: removalPercent,
        companyProducts: companyProducts,
        productToCompaniesIndex: productToCompaniesIndex,
      );
      swPerturb.stop();

      /// 2) Local search from perturbed solution
      final swLocal = Stopwatch()..start();
      final improvedAssignments = _localSearchFrom(perturbed.assignments, companyProducts);
      final newLocalOptimum = TabuSolution(improvedAssignments);
      swLocal.stop();

      /// 3) Acceptance policy
      final isBetterThanCurrent = newLocalOptimum.isBetterThan(currentSolution);
      if (acceptancePolicy == AcceptancePolicy.greedy) {
        if (isBetterThanCurrent) {
          currentSolution = newLocalOptimum;
          print('  → Accepted (greedy): current=${currentSolution.companiesCount} ✓');
        } else {
          print('  → Rejected (greedy): stayed at ${currentSolution.companiesCount}');
        }
      } else {
        /// Random-walk acceptance: always move to the new local optimum
        currentSolution = newLocalOptimum;
        print('  → Accepted (random-walk): current=${currentSolution.companiesCount}'
            '${isBetterThanCurrent ? " ✓" : ""}');
      }

      if (currentSolution.isBetterThan(bestSolution)) {
        final delta = bestSolution.objectiveValue - currentSolution.objectiveValue;
        bestSolution = currentSolution.copy();
        print('  ✓ NEW BEST: ${bestSolution.companiesCount} companies (Δ=$delta)');
      }

      print('  timings: perturb=${swPerturb.elapsedMilliseconds}ms, '
          'local=${swLocal.elapsedMilliseconds}ms\n');
    }

    print('[ILS] Complete. best=${bestSolution.companiesCount}');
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
    /// Heuristic second phase performs targeted moves to reduce number of companies.
    /// Run once; it already iterates internally up to initial size.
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


