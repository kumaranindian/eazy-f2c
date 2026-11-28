import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:f2c/features/customer/models/bill_model.dart';
import 'package:f2c/features/customer/models/order_model.dart';

OrderItem reportItem(
  String id, {
  double price = 100,
  double quantity = 1,
  double packedQuantity = 0,
  bool packingClosed = false,
  String unit = 'kg',
  String farmer = 'f1',
  String category = 'Vegetables',
}) =>
    OrderItem(
      productId: id,
      productName: 'Product $id',
      productCategory: category,
      price: price,
      unit: unit,
      imageUrl: '',
      quantity: quantity,
      packedQuantity: packedQuantity,
      packingClosed: packingClosed,
      farmerId: farmer,
      farmerName: 'Farmer $farmer',
    );

OrderModel reportOrder(
  String id,
  List<OrderItem> items, {
  OrderStatus status = OrderStatus.confirmed,
  String scheduleId = 's1',
  String scheduleName = 'Morning Veg',
  DateTime? deliveryDate,
  String hubName = 'Hub A',
  String customerName = 'Customer',
}) =>
    OrderModel(
      id: id,
      customerId: 'c-$id',
      customerName: customerName,
      customerEmail: '',
      apartmentId: 'apt',
      apartmentName: 'Green Apartments',
      items: items,
      totalAmount: 0,
      status: status,
      createdAt: DateTime(2026, 11, 1),
      scheduledDate: deliveryDate ?? DateTime(2026, 11, 10),
      scheduleId: scheduleId,
      scheduleName: scheduleName,
      deliveryDate: deliveryDate ?? DateTime(2026, 11, 10, 7, 30),
      hubName: hubName,
    );

BillItemModel billLine(
  String productId, {
  required double ordered,
  double price = 100,
  String? reason,
}) =>
    BillItemModel(
      productId: productId,
      productName: 'Product $productId',
      farmerId: 'f1',
      farmerName: 'Farmer f1',
      orderedQuantity: ordered,
      orderedUnit: 'kg',
      orderedPrice: price,
      orderedAmount: price * ordered,
      variationReason: reason,
    );

BillModel reportBill(
  String orderId,
  List<BillItemModel> items, {
  String status = 'final',
}) =>
    BillModel(
      billId: 'bill_$orderId',
      orderId: orderId,
      customerId: 'c',
      customerName: 'Customer',
      customerPhone: '',
      orderDate: DateTime(2026, 11, 1),
      deliveryDate: DateTime(2026, 11, 10),
      scheduleId: 's1',
      scheduleName: 'Morning Veg',
      items: items,
      orderedSubtotal: 0,
      deliveryCharges: 0,
      cleaningCharges: 0,
      orderedTotal: 0,
      paymentMethod: 'cod',
      paymentStatus: 'pending',
      billNumber: 'B1',
      generatedAt: DateTime(2026, 11, 1),
      generatedBy: 'test',
      hasVariations: false,
      status: status,
    );

/// Firestore map for an order, as checkout/packing would store it.
Map<String, dynamic> orderDoc(OrderModel order) =>
    order.toFirestore()..['isDeleted'] = false;

Timestamp ts(DateTime d) => Timestamp.fromDate(d);
