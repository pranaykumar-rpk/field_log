enum VisitOutcome {
  orderPlaced('Order Placed'),
  followUpNeeded('Follow-up Needed'),
  noOrder('No Order'),
  shopClosed('Shop Closed');

  const VisitOutcome(this.label);
  final String label;
}
