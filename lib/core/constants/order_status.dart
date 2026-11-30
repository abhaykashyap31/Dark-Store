/// Order state machine used by customer tracking + manager queue UI.
///
/// Live Order service statuses:
/// PLACED → CONFIRMED → PREPARING → READY_FOR_PICKUP → OUT_FOR_DELIVERY → DELIVERED
/// (CANCELLED). Mock placeholders still use CREATED / PICKING / PACKED / ASSIGNED.
class OrderStatus {
  const OrderStatus._();

  static const created = 'CREATED';
  static const placed = 'PLACED';
  static const confirmed = 'CONFIRMED';
  static const preparing = 'PREPARING';
  static const picking = 'PICKING';
  static const packed = 'PACKED';
  static const readyForPickup = 'READY_FOR_PICKUP';
  static const assigned = 'ASSIGNED';
  static const outForDelivery = 'OUT_FOR_DELIVERY';
  static const delivered = 'DELIVERED';
  static const cancelled = 'CANCELLED';

  /// Happy-path progression (excluding CANCELLED).
  static const pipeline = <String>[
    created,
    placed,
    confirmed,
    preparing,
    picking,
    packed,
    readyForPickup,
    assigned,
    outForDelivery,
    delivered,
  ];

  static bool canUserCancel(String status) =>
      status == created || status == placed || status == confirmed;

  /// Manager may advance through store fulfillment before rider pickup.
  static String? managerNextStatus(String status) {
    switch (status) {
      case placed:
      case created:
        return confirmed;
      case confirmed:
        return preparing;
      case preparing:
      case picking:
        return readyForPickup;
      case packed:
        return readyForPickup;
      default:
        return null;
    }
  }

  static bool canAssignRider(String status) => status == readyForPickup;

  /// Rider may advance: ASSIGNED / READY_FOR_PICKUP → OUT_FOR_DELIVERY → DELIVERED.
  static String? riderNextStatus(String status) {
    switch (status) {
      case assigned:
      case readyForPickup:
        return outForDelivery;
      case outForDelivery:
        return delivered;
      default:
        return null;
    }
  }

  static String label(String status) {
    switch (status) {
      case created:
        return 'Created';
      case placed:
        return 'Placed';
      case confirmed:
        return 'Confirmed';
      case preparing:
        return 'Preparing';
      case picking:
        return 'Picking';
      case packed:
        return 'Packed';
      case readyForPickup:
        return 'Ready for pickup';
      case assigned:
        return 'Assigned to rider';
      case outForDelivery:
        return 'Out for delivery';
      case delivered:
        return 'Delivered';
      case cancelled:
        return 'Cancelled';
      default:
        return status;
    }
  }
}
