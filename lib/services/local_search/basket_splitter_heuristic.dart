import 'package:collection/collection.dart';
import 'package:your_project_name/interfeces/base_algo.dart';
import 'package:your_project_name/services/local_search/utils.dart';
import 'package:your_project_name/utils/priority_builder.dart';

import '../../models/delivery_assignment.dart';

class BasketSplitterHeuristic extends BaseAlgo {
  @override
  Map<String, DeliveryAssignment> createMinimalDeliverySet(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    final priorityQueue = buildPriorityQueueForBasket(companyProducts, basket);
    final firstPhaseResult = firstPhase(basket, priorityQueue);
    final secondPhaseResult = secondPhase(firstPhaseResult, companyProducts);
    return secondPhaseResult;
  }

  @override
  Map<String, DeliveryAssignment> applyDisproportion(
    Map<String, DeliveryAssignment> minimalSetMap,
    Map<String, Set<String>> caps,
  ) {
    return super.applyDisproportion(minimalSetMap, caps);
  }

  /// Phase 1: Build a primary delivery pool using a max-heap of company coverage.
  ///
  /// For each unique item in the basket, take a fresh copy of the provided
  /// max-heap and pick the first company (highest coverage, then tie-breakers)
  /// that can deliver the item. Aggregates results into unique companies with
  /// the list of items they will deliver.
  ///
  /// Params:
  /// - basket: customer's cart items (may contain duplicates; they are normalized).
  /// - deliveryCompanies: companies with their full product lists.
  /// - priorityQueue: pre-built max-heap over deliveryCompanies for this basket.
  ///
  /// Returns: Set of unique companies with assigned products.
  Map<String, DeliveryAssignment> firstPhase(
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

  Map<String, DeliveryAssignment> secondPhase(
    Map<String, DeliveryAssignment> primaryMap,
    Map<String, Set<String>> companyWithProducts,
  ) {
    final working = Map<String, DeliveryAssignment>.from(primaryMap);
    final initialSize = working.length;

    for (var iteration = 0; iteration < initialSize; iteration++) {
      final smallest = findSmallestCompany(working);
      if (smallest == null) break;
      working[smallest.company] = DeliveryAssignment(
          company: smallest.company,
          products: smallest.products,
          isMinConsidered: true);

      final candidates = _buildLargestCandidates(
        working,
        excludedCompany: smallest.company,
      );

      for (final candidateCompany in candidates) {
        final emptied = _moveFromSmallestToLargest(
          working,
          companyWithProducts,
          smallest.company,
          candidateCompany,
        );
        if (emptied) {
          break;
        }
      }
    }
    return working;
  }

  bool _moveFromSmallestToLargest(
    Map<String, DeliveryAssignment> map,
    Map<String, Set<String>> caps,
    String smallestName,
    String largestName,
  ) {
    if (smallestName == largestName) return false;

    final small = map[smallestName];
    final large = map[largestName];
    if (small == null || large == null) return false;

    final allowed = caps[largestName] ?? const <String>{};
    final toMove = small.products.intersection(allowed);
    if (toMove.isEmpty) return false;

    final updatedLargest = DeliveryAssignment(
      company: large.company,
      products: {...large.products, ...toMove},
      isMinConsidered: large.isMinConsidered,
    );
    final remainingSmall = {...small.products}..removeAll(toMove);

    map[largestName] = updatedLargest;

    if (remainingSmall.isEmpty) {
      map.remove(smallestName);
      return true;
    } else {
      map[smallestName] = DeliveryAssignment(
        company: small.company,
        products: remainingSmall,
        isMinConsidered: small.isMinConsidered,
      );
      return false;
    }
  }


  List<String> _buildLargestCandidates(
    Map<String, DeliveryAssignment> working, {
    required String excludedCompany,
  }) {
    final candidateAssignments = <DeliveryAssignment>[];
    for (final assignment in working.values) {
      if (assignment.company == excludedCompany) {
        continue;
      }
      candidateAssignments.add(assignment);
    }
    candidateAssignments.sort((a, b) {
      final byCount = b.productCount.compareTo(a.productCount);
      if (byCount != 0) return byCount;
      return a.company.compareTo(b.company);
    });
    return List<String>.unmodifiable(
      candidateAssignments.map((assignment) => assignment.company),
    );
  }
}
