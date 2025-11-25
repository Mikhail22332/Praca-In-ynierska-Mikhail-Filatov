import 'package:collection/collection.dart';
import 'package:your_project_name/models/delivery_assignment.dart';

PriorityQueue<DeliveryAssignment> buildPriorityQueueForBasket(
    Map<String, Set<String>> companies,
    List<String> basket,
    ) {
  final basketSet =
  basket.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();

  final assignments = companies.entries
      .map((entry) {
    final company = entry.key.trim();
    if (company.isEmpty) return null;
    final covered = entry.value
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty && basketSet.contains(p))
        .toSet();
    return DeliveryAssignment(company: company, products: covered);
  })
      .whereType<DeliveryAssignment>()
      .toList();

  return PriorityQueue<DeliveryAssignment>(compareAssignment)..addAll(assignments);
}

PriorityQueue<DeliveryAssignment> copyPriorityQueue(
  PriorityQueue<DeliveryAssignment> source,
) {
  return PriorityQueue<DeliveryAssignment>(compareAssignment)
    ..addAll(source.toUnorderedList());
}
