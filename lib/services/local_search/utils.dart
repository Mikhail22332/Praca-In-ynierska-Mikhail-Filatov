import 'package:your_project_name/models/delivery_assignment.dart';

DeliveryAssignment? findSmallestCompany(Map<String, DeliveryAssignment> map) {
  DeliveryAssignment? best;
  for (final a in map.values) {
    if (a.isMinConsidered) continue;
    if (best == null ||
        a.productCount < best.productCount ||
        (a.productCount == best.productCount &&
            a.company.compareTo(best.company) < 0)) {
      best = a;
    }
  }
  return best;
}
