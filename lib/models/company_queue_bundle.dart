import 'package:collection/collection.dart';
import 'package:your_project_name/models/delivery_assignment.dart';

class CompanyQueueBundle {
  final PriorityQueue<DeliveryAssignment> queue;
  final Comparator<DeliveryAssignment> comparator;

  CompanyQueueBundle({required this.queue, required this.comparator});
}
