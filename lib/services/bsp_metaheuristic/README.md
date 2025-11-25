# Iterated Local Search (ILS) for Basket Splitter

Two Iterated Local Search implementations built on top of `BasketSplitterHeuristic`:

- **BasketSplitterIteratedLocalSearch** — ILS with static perturbation
- **BasketSplitterIteratedLocalSearchAdaptive** — ILS with adaptive perturbation strength

Both use `BasketSplitterHeuristic.secondPhase(...)` as the local search operator.

---

## BasketSplitterIteratedLocalSearch

ILS with selectable acceptance policy:

- **Random Walk** (default) — always accepts new local optimum as next starting point
- **Greedy** — accepts only if new solution improves current one

Tracks and returns the best solution found.

**Key parameters:**
- `perturbationStrategy` — implements `IPerturbationStrategy`
- `acceptancePolicy` — `AcceptancePolicy.randomWalk` or `AcceptancePolicy.greedy`
- `iterations` — number of ILS cycles
- `removalPercent` — perturbation strength (if used by strategy)

---

## BasketSplitterIteratedLocalSearchAdaptive

ILS with adaptive perturbation that adjusts removal strength based on search progress:

- Improvement detected → decrease removal percent (intensification)
- Stagnation → increase removal percent (diversification)
- Automatically switches between `smallest` and `random` removal modes

**Key parameters:**
- `adaptive` — configured `AdaptivePerturbation` instance
- `iterations` — number of ILS cycles
- `acceptancePolicy` — `AcceptancePolicy.randomWalk` or `AcceptancePolicy.greedy`

---

## Local Search

`BasketSplitterHeuristic` provides:

- `firstPhase(...)` — constructs initial covering
- `secondPhase(...)` — iteratively moves products from smaller to larger companies, removes empty companies

**Objective:** minimize number of companies in covering.

---

## Perturbation Strategies

All strategies implement `IPerturbationStrategy`:

- `StaticPerturbation` — fixed removal percent
  - `removalMode`: `random` | `smallest`
  - `repairMode`: `greedy` | `simple`
- `AdaptivePerturbation` — dynamically tuned removal strength
  - `repairMode`: `greedy` | `simple`
  - Automatically adjusts removal percent and mode

---

## Usage Examples

**Random Walk ILS:**
```dart
final ils = BasketSplitterIteratedLocalSearch(
  perturbationStrategy: StaticPerturbation(
    removalMode: RemovalSelectionMode.random,
    repairMode: RepairMode.greedy,
    randomSeed: 42,
  ),
  iterations: 10,
  removalPercent: 0.10,
  acceptancePolicy: AcceptancePolicy.randomWalk,
  randomSeed: 42,
);
final result = ils.createMinimalDeliverySet(basket, companyProducts);
```

**Adaptive ILS:**
```dart
final ilsAdaptive = BasketSplitterIteratedLocalSearchAdaptive(
  adaptive: AdaptivePerturbation(
    initialRemovalPercent: 0.10,
    minRemovalPercent: 0.05,
    maxRemovalPercent: 0.30,
    increaseStep: 0.05,
    repairMode: RepairMode.greedy,
    randomSeed: 42,
  ),
  iterations: 15,
  acceptancePolicy: AcceptancePolicy.randomWalk,
  randomSeed: 42,
);
final result = ilsAdaptive.createMinimalDeliverySet(basket, companyProducts);
```
