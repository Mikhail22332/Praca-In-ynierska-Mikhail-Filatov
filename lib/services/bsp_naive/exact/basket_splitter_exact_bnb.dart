import 'package:your_project_name/interfeces/base_algo.dart';
import 'package:your_project_name/models/delivery_assignment.dart';

class BasketSplitterExactBnB extends BaseAlgo {
  BasketSplitterExactBnB({
    this.timeLimitMs = 60000,
    this.nodeLimit = 2000000,
  });

  final int timeLimitMs;
  final int nodeLimit;
  int dfsNodeCount = 0;
  @override
  Map<String, DeliveryAssignment> createMinimalDeliverySet(
    List<String> basket,
    Map<String, Set<String>> companyProducts,
  ) {
    /// 1) Normalize basket
    final basketSet = _normalizeBasket(basket);
    if (basketSet.isEmpty) return <String, DeliveryAssignment>{};

    /// 2) Index basket products
    final productToIndex = _buildProductIndex(basketSet);

    /// 3) Build companies and their bit masks for the basket
    final companyNamesAndMasks =
        _buildCompaniesAndMasks(companyProducts, productToIndex);
    if (companyNamesAndMasks.names.isEmpty) {
      throw StateError('No company covers any product from basket');
    }

    /// 4) Index product -> companies (by company indices)
    final productToCompanies = _buildProductToCompanies(
      companyNamesAndMasks.masks,
      basketSet.length,
    );
    _ensureAllProductsCoverable(productToCompanies);

    /// 5) Remove dominated companies (mask is subset of another)
    final filtered = _reduceDominatedCompanies(
      companyNamesAndMasks.names,
      companyNamesAndMasks.masks,
    );

    /// 6) Rebuild product -> companies index after filtering
    final filteredProductToCompanies = _rebuildIndexAfterFiltering(
      productToCompanies,
      filtered.oldToNewIndex,
      basketSet.length,
    );
    _ensureAllProductsCoverable(filteredProductToCompanies);

    /// 7) Order companies by decreasing coverage (for branching)
    /// We want to place companies with maximum product count first
    final orderedCompanyIndices = _orderCompaniesByCoverage(filtered.masks);
    final maxCoverPerCompany = orderedCompanyIndices.isEmpty
        ? 1
        : _bitCount(filtered.masks[orderedCompanyIndices.first]);

    /// 8) Order products by increasing degree (MRV)
    final orderedProductsByDegree = _orderProductsByDegree(filteredProductToCompanies);

    final stopWatch = Stopwatch()..start();
    /// 9) Branch-and-bound search
    final searchResult = _runBranchAndBoundSearch(
      filtered.names,
      filtered.masks,
      filteredProductToCompanies,
      orderedCompanyIndices,
      orderedProductsByDegree,
      basketSet.length,
      maxCoverPerCompany,
      stopWatch,
    );

    /// 10) Build final solution as Map<String, DeliveryAssignment>
    return _buildAssignmentsFromSolution(
      filtered.names,
      filtered.masks,
      searchResult.bestCompanyIndices,
      productToIndex,
    );
  }

  /// Converts the original basket into a set of unique products.
  Set<String> _normalizeBasket(List<String> basket) {
    return basket.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
  }

  /// Builds product to bit position index.
  Map<String, int> _buildProductIndex(Set<String> basketSet) {
    final productToIndex = <String, int>{};
    var next = 0;
    for (final product in basketSet) {
      productToIndex[product] = next++;
    }
    return productToIndex;
  }

  /// Builds product -> companies index from company bit masks.
  List<List<int>> _buildProductToCompanies(
    List<BigInt> companyMasks,
    int productCount,
  ) {
    final index = List<List<int>>.generate(productCount, (_) => <int>[]);
    for (var companyIdx = 0; companyIdx < companyMasks.length; companyIdx++) {
      final companyMask = companyMasks[companyIdx];
      for (var productBit = 0; productBit < productCount; productBit++) {
        final covers = ((companyMask >> productBit) & BigInt.one) == BigInt.one;
        if (covers) index[productBit].add(companyIdx);
      }
    }
    return index;
  }

  /// Ensures that each product has at least one candidate company.
  void _ensureAllProductsCoverable(List<List<int>> productToCompanies) {
    for (final companies in productToCompanies) {
      if (companies.isEmpty) {
        throw StateError('Uncoverable product present in basket');
      }
    }
  }


  /// Removes dominated companies (mask is subset of another mask).
  _FilteredCompanies _reduceDominatedCompanies(
    List<String> companyNames,
    List<BigInt> companyMasks,
  ) {
    final keep = List<bool>.filled(companyNames.length, true);
    for (var i = 0; i < companyNames.length; i++) {
      if (!keep[i]) continue;
      for (var j = 0; j < companyNames.length; j++) {
        if (i == j || !keep[j]) continue;
        final maskI = companyMasks[i];
        final maskJ = companyMasks[j];
        final isSubset = (maskI & maskJ) == maskI && maskI != maskJ;
        if (isSubset) {
          keep[i] = false;
          break;
        }
      }
    }

    final oldToNew = <int, int>{};
    final filteredNames = <String>[];
    final filteredMasks = <BigInt>[];
    for (var i = 0, newIndex = 0; i < companyNames.length; i++) {
      if (keep[i]) {
        oldToNew[i] = newIndex++;
        filteredNames.add(companyNames[i]);
        filteredMasks.add(companyMasks[i]);
      }
    }
    return _FilteredCompanies(filteredNames, filteredMasks, oldToNew);
  }

  /// Rebuilds product -> companies index after company removal.
  List<List<int>> _rebuildIndexAfterFiltering(
    List<List<int>> productToCompanies,
    Map<int, int> oldToNewIndex,
    int productCount,
  ) {
    final rebuilt = List<List<int>>.generate(productCount, (_) => <int>[]);
    for (var productBit = 0; productBit < productCount; productBit++) {
      for (final oldCompany in productToCompanies[productBit]) {
        final newCompany = oldToNewIndex[oldCompany];
        if (newCompany != null) rebuilt[productBit].add(newCompany);
      }
      if (rebuilt[productBit].isEmpty) {
        throw StateError('Uncoverable product after dominance reduction');
      }
    }
    return rebuilt;
  }

  /// Returns company indices sorted by decreasing coverage.
  List<int> _orderCompaniesByCoverage(List<BigInt> companyMasks) {
    final indices = List<int>.generate(companyMasks.length, (i) => i);
    indices.sort((a, b) => _bitCount(companyMasks[b]).compareTo(_bitCount(companyMasks[a])));
    return indices;
  }

  /// Returns product indices by increasing degree (number of candidate companies).
  List<int> _orderProductsByDegree(List<List<int>> productToCompanies) {
    final indices = List<int>.generate(productToCompanies.length, (i) => i);
    indices.sort((a, b) => productToCompanies[a].length.compareTo(productToCompanies[b].length));
    return indices;
  }

  /// Builds lists of companies and their masks relative to the basket.
  _CompaniesAndMasks _buildCompaniesAndMasks(
      Map<String, Set<String>> companyProducts,
      Map<String, int> productToIndex,
      ) {
    final names = <String>[];
    final masks = <BigInt>[];
    for (final entry in companyProducts.entries) {
      final companyName = entry.key.trim();
      final products = entry.value;
      if (companyName.isEmpty || products.isEmpty) continue;
      BigInt companyMask = BigInt.zero;
      for (final product in products) {
        final bitIndex = productToIndex[product];

        if (bitIndex != null) {
          companyMask |= (BigInt.one << bitIndex);
        }
      }
      if (companyMask != BigInt.zero) {
        names.add(companyName);
        masks.add(companyMask);
      }
    }
    return _CompaniesAndMasks(names, masks);
  }

  /// Runs DFS with pruning (branch-and-bound) and returns optimal company set.
  _SearchResult _runBranchAndBoundSearch(
    List<String> companyNames,
    List<BigInt> companyMasks,
    List<List<int>> productToCompanies,
    List<int> orderedCompanyIndices,
    List<int> orderedProductsByDegree,
    int productCount,
    int maxCoverPerCompany,
    Stopwatch stopWatch,
  ) {
    final allOnesMask = (BigInt.one << productCount) - BigInt.one;
    var bestCount = 1 << 30;
    Set<int> bestSet = {};
    final currentSet = <int>{};

    void dfs(BigInt coveredMask) {
      this.dfsNodeCount++;
      if (stopWatch.elapsedMilliseconds >= this.timeLimitMs) {
        throw StateError('BnB limit exceeded (time or nodes)');
      }
      /// Base case: all products covered — record best solution
      if (coveredMask == allOnesMask) {
        if (currentSet.length < bestCount) {
          bestCount = currentSet.length;
          bestSet = Set<int>.from(currentSet);
        }
        return;
      }
      /// Pruning 1: already have at least as many as current best
      if (currentSet.length >= bestCount) return;

      /// Lower bound: minimum companies needed to cover remainder
      final remainingCount = _bitCount(allOnesMask ^ coveredMask);
      final lowerBound = (remainingCount + maxCoverPerCompany - 1) ~/ maxCoverPerCompany;

      /// Pruning 2: even with optimistic estimate, cannot improve best
      if (currentSet.length + lowerBound >= bestCount) return;

      int? nextProductBit;
      /// MRV: select first uncovered product (with smallest degree)
      for (final productBit in orderedProductsByDegree) {
        final isCovered = ((coveredMask >> productBit) & BigInt.one) == BigInt.one;
        if (!isCovered) {
          nextProductBit = productBit;
          break;
        }
      }
      if (nextProductBit == null) {
        if (currentSet.length < bestCount) {
          bestCount = currentSet.length;
          bestSet = Set<int>.from(currentSet);
        }
        return;
      }

      /// Candidates: companies covering selected product; sort by decreasing coverage
      final candidateCompanies = productToCompanies[nextProductBit];
      final orderedCandidates = List<int>.from(candidateCompanies)
        ..sort((a, b) => _bitCount(companyMasks[b]).compareTo(_bitCount(companyMasks[a])));

      /// Branching: add company and continue; then backtrack state
      for (final companyIdx in orderedCandidates) {
        if (currentSet.contains(companyIdx)) continue;
        currentSet.add(companyIdx);
        dfs(coveredMask | companyMasks[companyIdx]);
        currentSet.remove(companyIdx);
      }
    }

    dfs(BigInt.zero);
    return _SearchResult(bestCount, bestSet);
  }

  /// Builds final assignment map matching project structure.
  Map<String, DeliveryAssignment> _buildAssignmentsFromSolution(
    List<String> companyNames,
    List<BigInt> companyMasks,
    Set<int> chosenCompanyIndices,
    Map<String, int> productToIndex,
  ) {
    final result = <String, DeliveryAssignment>{};
    final indexToProduct = List<String>.filled(productToIndex.length, '');
    productToIndex.forEach((product, bit) => indexToProduct[bit] = product);

    for (final companyIdx in chosenCompanyIndices) {
      final companyName = companyNames[companyIdx];
      final mask = companyMasks[companyIdx];
      final assignedProducts = <String>{};
      for (var bit = 0; bit < indexToProduct.length; bit++) {
        final covers = ((mask >> bit) & BigInt.one) == BigInt.one;
        if (covers) assignedProducts.add(indexToProduct[bit]);
      }
      result[companyName] =
          DeliveryAssignment(company: companyName, products: assignedProducts);
    }
    return result;
  }

  /// Counts number of set bits (popcount) in BigInt
  static int _bitCount(BigInt value) {
    var count = 0;
    var temp = value;
    while (temp != BigInt.zero) {
      temp &= (temp - BigInt.one);
      count++;
    }
    return count;
  }
}

/// Container for company names and their masks.
class _CompaniesAndMasks {
  final List<String> names;
  final List<BigInt> masks;
  _CompaniesAndMasks(this.names, this.masks);
}


/// Search result: best size and set of company indices.
class _SearchResult {
  final int bestSize;
  final Set<int> bestCompanyIndices;
  _SearchResult(this.bestSize, this.bestCompanyIndices);
}


/// Container for filtered companies and index mapping.
class _FilteredCompanies {
  final List<String> names;
  final List<BigInt> masks;
  final Map<int, int> oldToNewIndex;
  _FilteredCompanies(this.names, this.masks, this.oldToNewIndex);
}