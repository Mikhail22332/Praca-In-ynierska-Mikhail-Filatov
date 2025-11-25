import 'dart:math';
import 'package:collection/collection.dart';
import 'package:your_project_name/services/bsp_metaheuristic/tabu_move.dart';
import '../../../interfeces/base_algo.dart';
import '../../../models/delivery_assignment.dart';
import '../../../utils/priority_builder.dart';
import '../bsp_metaheuristic/tabu_list.dart';
import 'tabu_solution.dart';

class BasketSplitterTabuSearch extends BaseAlgo {
  static const int _infinityCost = 999999;
  static const int _logInterval = 10;
  
  late final Random _random;

  final int maxIterations;
  final int maxIterationsWithoutImprovement;
  final Map<String, DeliveryAssignment>? initialAssignments;
  final bool useStochasticNeighbors;
  final int? randomSeed;

  final double tabuTenureFraction;
  final double maxCompaniesToEvaluateFraction;
  final double maxAddCandidatesFraction;
  final double maxRemovalCandidatesFraction;

  /// The best params found by greed search experiment
  /*
  this.tabuTenureFraction = 0.15,
    this.maxCompaniesToEvaluateFraction = 0.25,
    this.maxAddCandidatesFraction = 0.03,
    this.maxRemovalCandidatesFraction = 0.15,
   */
  BasketSplitterTabuSearch({
    required this.maxIterations,
    required this.maxIterationsWithoutImprovement,
    this.initialAssignments,
    this.useStochasticNeighbors = false,
    this.randomSeed,
    this.tabuTenureFraction = 0.15,
    this.maxCompaniesToEvaluateFraction = 1.0,
    this.maxAddCandidatesFraction = 0.50,
    this.maxRemovalCandidatesFraction = 0.80,
  }) {
    _random = randomSeed != null ? Random(randomSeed) : Random();
  }

  @override
  Map<String, DeliveryAssignment> createMinimalDeliverySet(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    final swPhase1 = Stopwatch()..start();
    final startAssignments = initialAssignments ?? _constructInitialSolution(basket, companyProducts);
    final initialSolution = TabuSolution(startAssignments);
    swPhase1.stop();

    final totalCompanies = companyProducts.length;
    final initialSize = initialSolution.companiesCount;

    final maxCompaniesToEvaluate = (totalCompanies * maxCompaniesToEvaluateFraction)
        .round()
        .clamp(1, totalCompanies);
    
    final maxAddCandidates = (maxCompaniesToEvaluate * maxAddCandidatesFraction)
        .round()
        .clamp(1, maxCompaniesToEvaluate);
    
    final maxRemovalCandidates = (initialSize * maxRemovalCandidatesFraction)
        .round()
        .clamp(1, initialSize);
    
    final sumAddRemove = maxAddCandidates + maxRemovalCandidates;
    final tabuTenure = (sumAddRemove * tabuTenureFraction)
        .round()
        .clamp(1, sumAddRemove);

    final mode = useStochasticNeighbors ? 'STOCHASTIC' : 'DETERMINISTIC';
    print('[$mode] Initial solution: $initialSize companies, '
        'time=${swPhase1.elapsedMilliseconds}ms');

    final swTabu = Stopwatch()..start();
    final improvedSolution = _tabuSearch(
      initialSolution: initialSolution,
      companyProducts: companyProducts,
      tabuTenure: tabuTenure,
      maxRemovalCandidates: maxRemovalCandidates,
      maxAddCandidates: maxAddCandidates,
      maxCompaniesToEvaluate: maxCompaniesToEvaluate,
    );
    swTabu.stop();
    print('[$mode] Tabu search: ${improvedSolution.companiesCount} companies, '
        'time=${swTabu.elapsedMilliseconds}ms');
    return improvedSolution.assignments;
  }

  Map<String, DeliveryAssignment> _constructInitialSolution(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    final priorityQueue = buildPriorityQueueForBasket(companyProducts, basket);
    return _firstPhase(basket, priorityQueue);
  }

  Map<String, DeliveryAssignment> _firstPhase(
    List<String> basket,
    PriorityQueue<DeliveryAssignment> priorityQueue,
  ) {
    final basketSet =
        basket.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();

    final grouped = <String, Set<String>>{};

    final sortedCompanies = <DeliveryAssignment>[];
    final tempPQ = copyPriorityQueue(priorityQueue);
    while (tempPQ.isNotEmpty) {
      sortedCompanies.add(tempPQ.removeFirst());
    }

    for (final item in basketSet) {
      for (final assignment in sortedCompanies) {
        if (assignment.products.contains(item)) {
          (grouped[assignment.company] ??= <String>{}).add(item);
          break;
        }
      }
    }

    return {
      for (final e in grouped.entries)
        e.key: DeliveryAssignment(company: e.key, products: e.value)
    };
  }

  TabuSolution _tabuSearch({
    required TabuSolution initialSolution,
    required Map<String, Set<String>> companyProducts,
    required int tabuTenure,
    required int maxRemovalCandidates,
    required int maxAddCandidates,
    required int maxCompaniesToEvaluate,
  }) {
    var currentSolution = initialSolution.copy();
    var bestSolution = initialSolution.copy();
    final tabuList = CompanyTabuList(tenure: tabuTenure);
    final productToCompaniesIndex = _buildProductToCompaniesIndex(companyProducts);

    var iterationsWithoutImprovement = 0;

    for (var iteration = 0; iteration < maxIterations; iteration++) {
      final neighbors = _generateNeighbors(
        currentSolution: currentSolution,
        companyProducts: companyProducts,
        productToCompaniesIndex: productToCompaniesIndex,
        maxRemovalCandidates: maxRemovalCandidates,
        maxAddCandidates: maxAddCandidates,
        maxCompaniesToEvaluate: maxCompaniesToEvaluate,
      );

      if (neighbors.isEmpty) {
        print("asd");
        break;
      }

      final selectedNeighbor = _selectBestNeighbor(
        neighbors: neighbors,
        tabuList: tabuList,
        bestSolutionCost: bestSolution.objectiveValue,
      );

      if (selectedNeighbor == null) {
        print("asd1");
        break;
      }

      currentSolution = selectedNeighbor.solution;

      _updateTabuList(
        tabuList: tabuList,
        changedCompany: selectedNeighbor.changedCompany,
        moveType: selectedNeighbor.moveType,
      );

      if (currentSolution.isBetterThan(bestSolution)) {
        bestSolution = currentSolution.copy();
        iterationsWithoutImprovement = 0;
      } else {
        iterationsWithoutImprovement++;
      }

      _logProgress(
        iteration: iteration,
        currentSolution: currentSolution,
        bestSolution: bestSolution,
        neighborsCount: neighbors.length,
        tabuListSize: tabuList.movesCount,
      );

      tabuList.nextIteration();

      if (iterationsWithoutImprovement >= maxIterationsWithoutImprovement) {
        print('Stopped: No improvement for $maxIterationsWithoutImprovement iterations');
        break;
      }
    }

    print('Final: best=${bestSolution.objectiveValue}, '
        'improvement=${initialSolution.objectiveValue - bestSolution.objectiveValue}');
    
    return bestSolution;
  }

  _SelectedNeighbor? _selectBestNeighbor({
    required List<(TabuSolution, String, TabuMoveType)> neighbors,
    required CompanyTabuList tabuList,
    required int bestSolutionCost,
  }) {
    TabuSolution? bestNeighbor;
    int bestNeighborCost = _infinityCost;
    bool bestIsAspiration = false;
    String? bestChangedCompany;
    TabuMoveType? bestMoveType;

    for (final neighborData in neighbors) {
      final neighbor = neighborData.$1;
      final changedCompany = neighborData.$2;
      final moveType = neighborData.$3;

      final neighborCost = neighbor.objectiveValue;
      final isAspiration = neighborCost < bestSolutionCost;

      final isTabu = tabuList.isTabu(
        companyName: changedCompany,
        moveType: moveType,
      );

      if (isTabu && !isAspiration) {
        continue;
      }

      if (bestNeighbor == null ||
          neighborCost < bestNeighborCost ||
          (neighborCost == bestNeighborCost && isAspiration && !bestIsAspiration) ||
          (neighborCost == bestNeighborCost &&
              isAspiration == bestIsAspiration &&
              changedCompany.compareTo(bestChangedCompany ?? '') < 0)) {
        bestNeighbor = neighbor;
        bestNeighborCost = neighborCost;
        bestIsAspiration = isAspiration;
        bestChangedCompany = changedCompany;
        bestMoveType = moveType;
      }
    }

    if (bestNeighbor == null) {
      return null;
    }

    return _SelectedNeighbor(
      solution: bestNeighbor,
      changedCompany: bestChangedCompany!,
      moveType: bestMoveType!,
    );
  }

  void _updateTabuList({
    required CompanyTabuList tabuList,
    required String changedCompany,
    required TabuMoveType moveType,
  }) {
    final tabuMoveType = moveType == TabuMoveType.add
        ? TabuMoveType.remove
        : TabuMoveType.add;

    tabuList.addCompanyMove(
      companyName: changedCompany,
      moveType: tabuMoveType,
    );
  }

  void _logProgress({
    required int iteration,
    required TabuSolution currentSolution,
    required TabuSolution bestSolution,
    required int neighborsCount,
    required int tabuListSize,
  }) {
    final shouldLog = iteration % _logInterval == 0 || 
                      iteration < 3 ||
                      currentSolution.isBetterThan(bestSolution);
    
    if (shouldLog) {
      final improvement = currentSolution.isBetterThan(bestSolution) ? ' ✓' : '';
      final delta = currentSolution.objectiveValue - bestSolution.objectiveValue;
      final deltaStr = delta > 0 ? ' (+$delta)' : '';
      
      print('Iteration $iteration: '
          'current=${currentSolution.objectiveValue}$deltaStr, '
          'best=${bestSolution.objectiveValue}, '
          'neighbors=$neighborsCount, '
          'tabu=$tabuListSize$improvement');
    }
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

  List<(TabuSolution, String, TabuMoveType)> _generateNeighbors({
    required TabuSolution currentSolution,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
    required int maxRemovalCandidates,
    required int maxAddCandidates,
    required int maxCompaniesToEvaluate,
  }) {
    final neighbors = <(TabuSolution, String, TabuMoveType)>[];

    final removalNeighbors = _generateRemovalNeighbors(
      currentSolution: currentSolution,
      companyProducts: companyProducts,
      productToCompaniesIndex: productToCompaniesIndex,
      maxRemovalCandidates: maxRemovalCandidates,
    );
    neighbors.addAll(removalNeighbors);

    final additionNeighbors = _generateAdditionNeighbors(
      currentSolution: currentSolution,
      companyProducts: companyProducts,
      maxAddCandidates: maxAddCandidates,
      maxCompaniesToEvaluate: maxCompaniesToEvaluate,
    );
    neighbors.addAll(additionNeighbors);
    return neighbors;
  }

  List<(TabuSolution, String, TabuMoveType)> _generateRemovalNeighbors({
    required TabuSolution currentSolution,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
    required int maxRemovalCandidates,
  }) {
    final neighbors = <(TabuSolution, String, TabuMoveType)>[];

    final companiesBySize = currentSolution.assignments.values.toList()
      ..sort((a, b) => a.productCount.compareTo(b.productCount));

    final candidatesToRemove = useStochasticNeighbors
        ? _selectStochasticCandidates(
            companiesBySize.map((a) => a.company).toList(),
            maxRemovalCandidates,
          )
        : companiesBySize.take(maxRemovalCandidates).map((a) => a.company);

    for (final companyToRemove in candidatesToRemove) {
      final neighbor = _tryRemoveCompany(
        currentSolution: currentSolution,
        companyToRemove: companyToRemove,
        companyProducts: companyProducts,
        productToCompaniesIndex: productToCompaniesIndex,
      );

      if (neighbor != null) {
        neighbors.add((neighbor, companyToRemove, TabuMoveType.remove));
      }
    }

    return neighbors;
  }

  List<(TabuSolution, String, TabuMoveType)> _generateAdditionNeighbors({
    required TabuSolution currentSolution,
    required Map<String, Set<String>> companyProducts,
    required int maxAddCandidates,
    required int maxCompaniesToEvaluate,
  }) {
    final neighbors = <(TabuSolution, String, TabuMoveType)>[];

    final currentCompanies = currentSolution.assignments.keys.toSet();
    final allCompanies = companyProducts.keys.toSet();
    final availableCompanies = allCompanies.difference(currentCompanies);

    if (availableCompanies.isEmpty) {
      return neighbors;
    }

    final companyCandidatesWithScores = <(String, int)>[];
    var evaluatedCount = 0;
    
    for (final companyToAdd in availableCompanies) {
      if (evaluatedCount >= maxCompaniesToEvaluate) {
        break;
      }
      evaluatedCount++;

      final companyCanDeliver = companyProducts[companyToAdd] ?? const <String>{};
      if (companyCanDeliver.isEmpty) continue;

      var companiesCanReplace = 0;
      var totalProductsCanTake = 0;

      for (final assignment in currentSolution.assignments.values) {
        var matchCount = 0;
        for (final product in assignment.products) {
          if (companyCanDeliver.contains(product)) {
            matchCount++;
          }
        }
        
        totalProductsCanTake += matchCount;
        if (matchCount == assignment.productCount) {
          companiesCanReplace++;
        }
      }

      if (totalProductsCanTake > 0) {
        final score = companiesCanReplace * 1000 + totalProductsCanTake;
        companyCandidatesWithScores.add((companyToAdd, score));
      }
    }

    if (companyCandidatesWithScores.isEmpty) {
      return neighbors;
    }

    companyCandidatesWithScores.sort((a, b) => b.$2.compareTo(a.$2));

    final candidatesToTry = useStochasticNeighbors
        ? _selectStochasticCandidates(
            companyCandidatesWithScores.map((e) => e.$1).toList(),
            maxAddCandidates,
          )
        : companyCandidatesWithScores.take(maxAddCandidates).map((e) => e.$1);

    for (final companyToAdd in candidatesToTry) {
      final neighbor = _tryAddCompany(
        currentSolution: currentSolution,
        companyToAdd: companyToAdd,
        companyProducts: companyProducts,
      );

      if (neighbor != null) {
        neighbors.add((neighbor, companyToAdd, TabuMoveType.add));
      }
    }

    return neighbors;
  }

  TabuSolution? _tryRemoveCompany({
    required TabuSolution currentSolution,
    required String companyToRemove,
    required Map<String, Set<String>> companyProducts,
    required Map<String, Set<String>> productToCompaniesIndex,
  }) {
    final newAssignments = Map<String, DeliveryAssignment>.from(
      currentSolution.assignments,
    );

    final productsToRedistribute = newAssignments[companyToRemove]!.products;
    newAssignments.remove(companyToRemove);

    final remainingProducts = Set<String>.from(productsToRedistribute);

    while (remainingProducts.isNotEmpty) {
      String? bestCompany;
      final bestProducts = <String>{};
      var maxCoverage = 0;

      for (final entry in newAssignments.entries) {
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
        }
      }

      if (bestCompany != null && bestProducts.isNotEmpty) {
        newAssignments[bestCompany] = DeliveryAssignment(
          company: bestCompany,
          products: {...newAssignments[bestCompany]!.products, ...bestProducts},
          isMinConsidered: newAssignments[bestCompany]!.isMinConsidered,
        );
        remainingProducts.removeAll(bestProducts);
      } else {
        final product = remainingProducts.first;
        final suitableCompany = _findCompanyForProductFast(
          product: product,
          productToCompaniesIndex: productToCompaniesIndex,
          excludeCompanies: newAssignments.keys.toSet()..add(companyToRemove),
        );

        if (suitableCompany == null) {
          return null;
        }

        newAssignments[suitableCompany] = DeliveryAssignment(
          company: suitableCompany,
          products: {product},
        );
        remainingProducts.remove(product);
      }
    }

    return TabuSolution(newAssignments);
  }

  TabuSolution? _tryAddCompany({
    required TabuSolution currentSolution,
    required String companyToAdd,
    required Map<String, Set<String>> companyProducts,
  }) {
    final companyCanDeliver = companyProducts[companyToAdd] ?? const <String>{};
    if (companyCanDeliver.isEmpty) {
      return null;
    }

    final newAssignments = Map<String, DeliveryAssignment>.from(
      currentSolution.assignments,
    );

    final productsForNewCompany = <String>{};
    final companiesToRemove = <String>[];

    for (final entry in currentSolution.assignments.entries) {
      final existingCompany = entry.key;
      final existingProducts = entry.value.products;

      final productsLost = <String>{};
      final remainingProducts = <String>{};

      for (final product in existingProducts) {
        if (companyCanDeliver.contains(product)) {
          productsLost.add(product);
        } else {
          remainingProducts.add(product);
        }
      }

      if (productsLost.isNotEmpty) {
        productsForNewCompany.addAll(productsLost);

        if (remainingProducts.isEmpty) {
          companiesToRemove.add(existingCompany);
        } else {
          newAssignments[existingCompany] = DeliveryAssignment(
            company: existingCompany,
            products: remainingProducts,
            isMinConsidered: entry.value.isMinConsidered,
          );
        }
      }
    }

    if (productsForNewCompany.isEmpty) {
      return null;
    }

    newAssignments[companyToAdd] = DeliveryAssignment(
      company: companyToAdd,
      products: productsForNewCompany,
    );

    for (final company in companiesToRemove) {
      newAssignments.remove(company);
    }

    return TabuSolution(newAssignments);
  }

  Iterable<String> _selectStochasticCandidates(
    List<String> sortedCandidates,
    int count,
  ) {
    if (sortedCandidates.length <= count) {
      return sortedCandidates;
    }

    final poolSize = (count * 2).clamp(count, sortedCandidates.length);
    final pool = sortedCandidates.take(poolSize).toList();

    final selected = <String>{};
    while (selected.length < count && pool.isNotEmpty) {
      final index = _random.nextInt(pool.length);
      selected.add(pool[index]);
      pool.removeAt(index);
    }

    return selected;
  }

  String? _findCompanyForProductFast({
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

class _SelectedNeighbor {
  final TabuSolution solution;
  final String changedCompany;
  final TabuMoveType moveType;

  _SelectedNeighbor({
    required this.solution,
    required this.changedCompany,
    required this.moveType,
  });
}
