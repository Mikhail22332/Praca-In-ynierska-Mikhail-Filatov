import 'package:collection/collection.dart';
import 'package:your_project_name/models/delivery_assignment.dart';


abstract class BaseAlgo {
  /// Creates minimal set of companies which covers each product
  Map<String, DeliveryAssignment> createMinimalDeliverySet(
      List<String> basket, Map<String, Set<String>> companyProducts);

  /// Redistributes products from smaller companies to larger ones to improve lexicographic order.
  Map<String, DeliveryAssignment> applyDisproportion(
      Map<String, DeliveryAssignment> minimalSetMap,
      Map<String, Set<String>> caps,
  ) {
    final processedMins = <String>{};
    final lex = _buildLexHistory(minimalSetMap);
    final productIndex = _buildProductIndex(caps);

    while (true) {
      final min = _selectNextMinimum(minimalSetMap, processedMins);
      if (min == null) break;

      final movables = _buildMovablesForMinimum(min.company, minimalSetMap, productIndex);
      if (movables.isEmpty) {
        processedMins.add(min.company);
        if (processedMins.length >= minimalSetMap.length) break;
        continue;
      }

      final candidatesHeap = _buildCandidatesHeap(minimalSetMap, movables);
      final heap = candidatesHeap.$1;
      final versionBy = candidatesHeap.$2;

      final reviewed = <String>{};
      while (reviewed.length < movables.length
        && minimalSetMap[min.company]!.productCount > 1) {

        final receiver = _popBestValidReceiver(heap, versionBy, reviewed);
        if (receiver == null) break;

        final rawMovable = movables[receiver] ?? const <String>{};
        final toMove = _prepareToMove(
        minimalSetMap, caps, min.company, receiver, rawMovable);

        if (toMove.isEmpty) {
          reviewed.add(receiver);
          continue;
        }

        final hasImprovement = _tryMoveWithLexCheck(minimalSetMap, lex, min.company, receiver, toMove);

        reviewed.add(receiver);
        if (!hasImprovement) continue;
        _updateMovablesAndHeapAfterMove(
          movables,
          productIndex,
          minimalSetMap,
          min.company,
          receiver,
          toMove,
          heap,
          versionBy,
          );
        }

      processedMins.add(min.company);
      if (processedMins.length >= minimalSetMap.length) break;
    }

    return minimalSetMap;
  }

  /// Builds index mapping each product to companies that can deliver it.
  Map<String, Set<String>> _buildProductIndex(Map<String, Set<String>> caps) {
    final idx = <String, Set<String>>{};
    caps.forEach((company, products) {
      for (final p in products) {
        (idx[p] ??= <String>{}).add(company);
      }
    });
    return idx;
  }

  /// Selects next minimum company (by product count) that hasn't been processed.
  DeliveryAssignment? _selectNextMinimum(
      Map<String, DeliveryAssignment> groups,
      Set<String> processedMins,
      ) {
    DeliveryAssignment? best;
    for (final a in groups.values) {
      if (processedMins.contains(a.company) || a.productCount <= 1) continue;
      if (best == null ||
          a.productCount < best.productCount ||
          (a.productCount == best.productCount &&
              a.company.compareTo(best.company) < 0)) {
        best = a;
      }
    }
    return best;
  }

  /// Builds map of companies that can receive products from minimum company.
  Map<String, Set<String>> _buildMovablesForMinimum(
      String minName,
      Map<String, DeliveryAssignment> groups,
      Map<String, Set<String>> productIndex,
  ) {
    final minProducts = groups[minName]!.products;
    final aliveCompanies = groups.keys.toSet();
    final mov = <String, Set<String>>{};
    for (final product in minProducts) {
      final receivers = productIndex[product];
      if (receivers == null) continue;
      for (final receiver in receivers) {
        if (receiver == minName || !aliveCompanies.contains(receiver)) continue;
        (mov[receiver] ??= <String>{}).add(product);
      }
    }
    return mov;
  }

  /// Builds priority queue of candidate receivers with version tracking.
  (PriorityQueue<_Candidate>, Map<String, int>) _buildCandidatesHeap(
      Map<String, DeliveryAssignment> groups,
      Map<String, Set<String>> movables,
  ) {
    final versionBy = <String, int>{};
    final heap = PriorityQueue<_Candidate>(cmpCand);
    movables.forEach((company, movableSet) {
      final v = (versionBy[company] ?? 0) + 1;
      versionBy[company] = v;
      heap.add(_Candidate(
          company, groups[company]?.productCount ?? 0, movableSet.length, v));
    });
    return (heap, versionBy);
  }

  /// Pops best valid receiver from heap, skipping outdated or reviewed entries.
  String? _popBestValidReceiver(
      PriorityQueue<_Candidate> heap,
      Map<String, int> versionBy,
      Set<String> reviewed,
  ) {
    while (heap.isNotEmpty) {
      final top = heap.removeFirst();
      final currentVersion = versionBy[top.company] ?? 0;
      if (currentVersion != top.version) continue;
      if (reviewed.contains(top.company)) continue;
      return top.company;
    }
    return null;
  }

  /// Prepares products to move by intersecting with receiver capabilities and limiting count.
  Set<String> _prepareToMove(
      Map<String, DeliveryAssignment> groups,
      Map<String, Set<String>> caps,
      String minName,
      String recvName,
      Set<String> rawMovableForReceiver,
      ) {
    final minSet = groups[minName]!.products;
    final cap = caps[recvName] ?? const <String>{};
    var toMove = rawMovableForReceiver.intersection(cap);
    final maxMov = minSet.length - 1;
    if (maxMov <= 0) return const <String>{};
    if (toMove.length > maxMov) {
      toMove = toMove.take(maxMov).toSet();
    }
    return toMove;
  }

  /// Attempts move and checks if it improves lexicographic order, rolls back if not.
  bool _tryMoveWithLexCheck(
      Map<String, DeliveryAssignment> groups,
      _LexHist lex,
      String minName,
      String recvName,
      Set<String> toMove,
      ) {
    if (toMove.isEmpty) return false;

    final prevMin = groups[minName]!;
    final prevRecv = groups[recvName]!;
    final oldMin = prevMin.productCount;
    final oldRecv = prevRecv.productCount;

    _moveSpecific(groups, minName, recvName, toMove);

    final newMin = groups[minName]!.productCount;
    final newRecv = groups[recvName]!.productCount;

    final tmp = Map<int, int>.from(lex.counts);
    _applyDelta(tmp, oldMin, newMin);
    _applyDelta(tmp, oldRecv, newRecv);
    final maxS = [lex.maxSize, oldMin, newMin, oldRecv, newRecv]
        .reduce((a, b) => a > b ? a : b);

    final improved = _lexGreaterCounts(tmp, lex.counts, maxS);
    if (!improved) {
      groups[minName] = prevMin;
      groups[recvName] = prevRecv;
      return false;
    }

    lex.counts
      ..clear()
      ..addAll(tmp);
    lex.maxSize = maxS;
    return true;
  }

  /// Updates movables map and heap after successful move, republishing affected candidates.
  void _updateMovablesAndHeapAfterMove(
      Map<String, Set<String>> movables,
      Map<String, Set<String>> productIndex,
      Map<String, DeliveryAssignment> groups,
      String minName,
      String recvName,
      Set<String> movedProducts,
      PriorityQueue<_Candidate> heap,
      Map<String, int> versionBy,
      ) {
    for (final product in movedProducts) {
      final receivers = productIndex[product];
      if (receivers == null) continue;
      for (final rc in receivers) {
        if (rc == minName) continue;
        final set = movables[rc];
        if (set == null) continue;
        if (!set.remove(product)) continue;

        final ver = (versionBy[rc] ?? 0) + 1;
        versionBy[rc] = ver;
        heap.add(_Candidate(rc, groups[rc]?.productCount ?? 0, set.length, ver));
      }
    }
    final recvMovables = movables[recvName];
    if (recvMovables != null) {
      final ver = (versionBy[recvName] ?? 0) + 1;
      versionBy[recvName] = ver;
      heap.add(_Candidate(recvName, groups[recvName]?.productCount ?? 0,
          recvMovables.length, ver));
    }
  }



  /// Moves products from minimum company to receiver, ensuring minimum keeps at least one product.
  void _moveSpecific(
      Map<String, DeliveryAssignment> groups,
      String minName,
      String recvName,
      Set<String> toMove,
      ) {
    if (minName == recvName || toMove.isEmpty) return;
    final min = groups[minName];
    final recv = groups[recvName];
    if (min == null || recv == null) return;

    final minSet = min.products;
    final maxMovable = (minSet.length - 1).clamp(0, toMove.length);
    if (maxMovable == 0) return;

    final trimmed = <String>{};
    var i = 0;
    for (final p in toMove) {
      if (i >= maxMovable) break;
      trimmed.add(p);
      i++;
    }
    if (trimmed.isEmpty) return;

    final newMin = {...minSet}..removeAll(trimmed);
    final newRecv = {...recv.products, ...trimmed};

    groups[minName] = DeliveryAssignment(
      company: min.company,
      products: newMin,
      isMinConsidered: min.isMinConsidered,
    );
    groups[recvName] = DeliveryAssignment(
      company: recv.company,
      products: newRecv,
      isMinConsidered: recv.isMinConsidered,
    );
  }
}

class _LexHist {
  final Map<int, int> counts;
  int maxSize;

  _LexHist(this.counts, this.maxSize);
}

/// Builds lexicographic history: histogram of company sizes and maximum size.
_LexHist _buildLexHistory(Map<String, DeliveryAssignment> g) {
  final c = <int, int>{};
  var m = 0;
  for (final a in g.values) {
    final s = a.productCount;
    c[s] = (c[s] ?? 0) + 1;
    if (s > m) m = s;
  }
  return _LexHist(c, m);
}

/// Updates histogram by decrementing old size count and incrementing new size count.
void _applyDelta(Map<int, int> h, int oldSize, int newSize) {
  h[oldSize] = (h[oldSize] ?? 0) - 1;
  if (h[oldSize] == 0) h.remove(oldSize);
  h[newSize] = (h[newSize] ?? 0) + 1;
}

/// Checks if after histogram is lexicographically greater than before.
bool _lexGreaterCounts(Map<int, int> after, Map<int, int> before, int maxS) {
    var s = maxS;
    var aLeft = after[s] ?? 0;
    var bLeft = before[s] ?? 0;
    while (s >= 0) {
      if (aLeft == 0 && bLeft == 0) {
        s--;
        if (s < 0) break;
        aLeft = after[s] ?? 0;
        bLeft = before[s] ?? 0;
        continue;
      }
      if (aLeft == 0) return false;
      if (bLeft == 0) return true;
      aLeft--;
      bLeft--;
    }
    return false;
  }

class _Candidate {
  final String company;
  final int recvSize;
  final int movableCount;
  final int version;

  _Candidate(this.company, this.recvSize, this.movableCount, this.version);
}

/// Compares candidates: larger receiver size first, then larger movable count, then lexicographic company name.
int cmpCand(_Candidate a, _Candidate b) {
  final bySize = b.recvSize.compareTo(a.recvSize);
  if (bySize != 0) return bySize;
  final byMov = b.movableCount.compareTo(a.movableCount);
  if (byMov != 0) return byMov;
  return a.company.compareTo(b.company);
}
