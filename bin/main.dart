import 'package:your_project_name/services/bsp_metaheuristic/basket_splitter_tabu_search.dart';
import 'package:your_project_name/services/bsp_metaheuristic/iterated_local_search.dart' show AcceptancePolicy;
import 'package:your_project_name/services/bsp_metaheuristic/iterated_local_search_adaptive.dart';
import 'package:your_project_name/services/bsp_metaheuristic/perturbation/perturbation_strategies.dart';
import 'package:your_project_name/services/bsp_naive/exact/basket_splitter_exact_bnb.dart';
import 'package:your_project_name/services/bsp_rarity_first/basket_splitter_first_phase_optimized.dart';
import 'package:your_project_name/services/greedy_algo/basket_spitter_greedy.dart';
import 'package:your_project_name/services/local_search/basket_splitter_heuristic.dart';
import 'package:your_project_name/services/solution_validator.dart';
import 'package:your_project_name/utils/json_utils.dart';

void main() {
  /// Small dataset
  const basketPathSmall = 'lib/python_generator/data_experiments_v2/case_50/basket.json';
  const capsPathSmall = 'lib/python_generator/data_experiments_v2/base/catalog.json';

  /// Large dataset
  /// NOTE: caps.json is tracked by Git LFS - ensure Git LFS is installed and run 'git lfs pull' to download
  const basketPathLarge = 'lib/python_generator/data_large_scale/basket_5000.json';
  const capsPathLarge = 'lib/python_generator/data_large_scale/caps.json';

  /// Uncomment the algorithm you want to run:

  /// Small dataset:
  // final basket = readBasket(basketPathSmall);
  // final companyProducts = readCompanies(capsPathSmall);
  // runGreedy(basket, companyProducts);
  // runHeuristic(basket, companyProducts);
  // runRarityFirst(basket, companyProducts);
  // runExactBnB(basket, companyProducts);
  // runILSAdaptive(basket, companyProducts);
  // runTabuSearch(basket, companyProducts);

  /// Large dataset:
  // final basket = readBasket(basketPathLarge);
  // final companyProducts = readCompanies(capsPathLarge);
  // runGreedy(basket, companyProducts);
  // runHeuristic(basket, companyProducts);
  // runRarityFirst(basket, companyProducts);
  // runILSAdaptive(basket, companyProducts);
  // runTabuSearch(basket, companyProducts);
}

void runGreedy(List<String> basket, Map<String, Set<String>> companyProducts) {
  print('=== Greedy Algorithm ===');
  final algo = BasketSplitterGreedy();
  final result = algo.createMinimalDeliverySet(basket, companyProducts);
  final optimized = algo.applyDisproportion(result, companyProducts);
  final isValid = validateSolution(basket: basket, companyToAllowedProducts: companyProducts, solution: optimized);
  print('Size: ${optimized.length}, solution isValid ${isValid.isValid}');
}

void runHeuristic(List<String> basket, Map<String, Set<String>> companyProducts) {
  print('=== Heuristic Algorithm ===');
  final algo = BasketSplitterHeuristic();
  final result = algo.createMinimalDeliverySet(basket, companyProducts);
  final optimized = algo.applyDisproportion(result, companyProducts);
  final isValid = validateSolution(basket: basket, companyToAllowedProducts: companyProducts, solution: optimized);
  print('Size: ${optimized.length}, solution isValid ${isValid.isValid}');
}

void runRarityFirst(List<String> basket, Map<String, Set<String>> companyProducts) {
  print('=== Rarity-First Algorithm ===');
  final algo = BasketSplitterFirstPhaseOptimized(rarityExponent: 1.5);
  final result = algo.createMinimalDeliverySet(basket, companyProducts);
  final optimized = algo.applyDisproportion(result, companyProducts);
  final isValid = validateSolution(basket: basket, companyToAllowedProducts: companyProducts, solution: optimized);
  print('Size: ${optimized.length}, solution isValid ${isValid.isValid}');
}

void runExactBnB(List<String> basket, Map<String, Set<String>> companyProducts) {
  print('=== Exact Branch-and-Bound Algorithm ===');
  final algo = BasketSplitterExactBnB(timeLimitMs: 60000, nodeLimit: 2000000);
  final result = algo.createMinimalDeliverySet(basket, companyProducts);
  final optimized = algo.applyDisproportion(result, companyProducts);
  final isValid = validateSolution(basket: basket, companyToAllowedProducts: companyProducts, solution: optimized);
  print('Size: ${optimized.length}, solution isValid ${isValid.isValid}');
}

void runILSAdaptive(List<String> basket, Map<String, Set<String>> companyProducts) {
  print('=== Iterated Local Search (Adaptive) ===');
  final algo = BasketSplitterIteratedLocalSearchAdaptive(
    adaptive: AdaptivePerturbation(
      initialRemovalPercent: 0.10,
      minRemovalPercent: 0.05,
      maxRemovalPercent: 0.30,
      increaseStep: 0.05,
      repairMode: RepairMode.greedy,
    ),
    iterations: 30,
    acceptancePolicy: AcceptancePolicy.greedy,
  );
  final result = algo.createMinimalDeliverySet(basket, companyProducts);
  final optimized = algo.applyDisproportion(result, companyProducts);
  final isValid = validateSolution(basket: basket, companyToAllowedProducts: companyProducts, solution: optimized);
  print('Size: ${optimized.length}, solution isValid ${isValid.isValid}');
}

void runTabuSearch(List<String> basket, Map<String, Set<String>> companyProducts) {
  print('=== Tabu Search (Stochastic) ===');
  final heuristic = BasketSplitterHeuristic();
  final initialSolution = heuristic.createMinimalDeliverySet(basket, companyProducts);
  
  final algo = BasketSplitterTabuSearch(
    maxIterations: 500,
    maxIterationsWithoutImprovement: 100,
    initialAssignments: initialSolution,
    useStochasticNeighbors: true,
    randomSeed: 42,
    tabuTenureFraction: 0.15,
    maxCompaniesToEvaluateFraction: 0.25,
    maxAddCandidatesFraction: 0.03,
    maxRemovalCandidatesFraction: 0.15,
  );
  final result = algo.createMinimalDeliverySet(basket, companyProducts);
  final optimized = algo.applyDisproportion(result, companyProducts);
  final isValid = validateSolution(basket: basket, companyToAllowedProducts: companyProducts, solution: optimized);
  print('Size: ${optimized.length}, solution isValid ${isValid.isValid}');
}
