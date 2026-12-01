// =============================================================================
// CARTLEDGER — DATA MODELS & ENTITIES
// =============================================================================

class ReceiptModel {
  final String id;
  final String userId;
  final String merchantName;
  final String? merchantAddress;
  final String? storeLocation;
  final DateTime purchaseDate;
  final String? purchaseTime;
  final String? receiptNumber;
  final double? subtotal;
  final double tax;
  final double discountTotal;
  final double depositTotal;
  final double total;
  final String currency;
  final String? paymentMethod;
  final String source;
  final List<String> filePaths;
  final String extractionStatus;
  final String? extractionError;
  final String reviewStatus;
  final bool hasMathDiscrepancy;
  final double? discrepancyAmount;
  final String? duplicateOfReceiptId;
  final String? notes;
  final DateTime createdAt;

  ReceiptModel({
    required this.id,
    required this.userId,
    required this.merchantName,
    this.merchantAddress,
    this.storeLocation,
    required this.purchaseDate,
    this.purchaseTime,
    this.receiptNumber,
    this.subtotal,
    this.tax = 0.0,
    this.discountTotal = 0.0,
    this.depositTotal = 0.0,
    this.total = 0.0,
    this.currency = 'USD',
    this.paymentMethod,
    required this.source,
    this.filePaths = const [],
    this.extractionStatus = 'none',
    this.extractionError,
    this.reviewStatus = 'draft',
    this.hasMathDiscrepancy = false,
    this.discrepancyAmount,
    this.duplicateOfReceiptId,
    this.notes,
    required this.createdAt,
  });

  factory ReceiptModel.fromJson(Map<String, dynamic> json) {
    return ReceiptModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      merchantName: json['merchant_name'] as String? ?? 'Unknown Merchant',
      merchantAddress: json['merchant_address'] as String?,
      storeLocation: json['store_location'] as String?,
      purchaseDate: DateTime.tryParse(json['purchase_date'] as String? ?? '') ?? DateTime.now(),
      purchaseTime: json['purchase_time'] as String?,
      receiptNumber: json['receipt_number'] as String?,
      subtotal: (json['subtotal'] as num?)?.toDouble(),
      tax: (json['tax'] as num?)?.toDouble() ?? 0.0,
      discountTotal: (json['discount_total'] as num?)?.toDouble() ?? 0.0,
      depositTotal: (json['deposit_total'] as num?)?.toDouble() ?? 0.0,
      total: (json['total'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'USD',
      paymentMethod: json['payment_method'] as String?,
      source: json['source'] as String? ?? 'manual',
      filePaths: (json['file_paths'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      extractionStatus: json['extraction_status'] as String? ?? 'none',
      extractionError: json['extraction_error'] as String?,
      reviewStatus: json['review_status'] as String? ?? 'draft',
      hasMathDiscrepancy: json['has_math_discrepancy'] as bool? ?? false,
      discrepancyAmount: (json['discrepancy_amount'] as num?)?.toDouble(),
      duplicateOfReceiptId: json['duplicate_of_receipt_id'] as String?,
      notes: json['notes'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'merchant_name': merchantName,
    'merchant_address': merchantAddress,
    'store_location': storeLocation,
    'purchase_date': purchaseDate.toIso8601String().split('T')[0],
    'purchase_time': purchaseTime,
    'receipt_number': receiptNumber,
    'subtotal': subtotal,
    'tax': tax,
    'discount_total': discountTotal,
    'deposit_total': depositTotal,
    'total': total,
    'currency': currency,
    'payment_method': paymentMethod,
    'notes': notes,
  };
}

class ItemModel {
  String id;
  String receiptId;
  String? productId;
  String originalName;
  String normalizedName;
  String? brand;
  String category;
  double quantity;
  String unit;
  double? unitPrice;
  double discount;
  double lineTotal;
  String? baseUnit;
  double? baseQuantity;
  double? pricePerBaseUnit;
  double? confidenceScore;
  List<String> lowConfidenceFields;
  bool isTaxDeductible;
  DateTime? warrantyExpiry;

  ItemModel({
    required this.id,
    required this.receiptId,
    this.productId,
    required this.originalName,
    required this.normalizedName,
    this.brand,
    this.category = 'Other',
    this.quantity = 1.0,
    this.unit = 'each',
    this.unitPrice,
    this.discount = 0.0,
    required this.lineTotal,
    this.baseUnit,
    this.baseQuantity,
    this.pricePerBaseUnit,
    this.confidenceScore,
    this.lowConfidenceFields = const [],
    this.isTaxDeductible = false,
    this.warrantyExpiry,
  });

  factory ItemModel.fromJson(Map<String, dynamic> json) {
    return ItemModel(
      id: json['id'] as String? ?? '',
      receiptId: json['receipt_id'] as String? ?? '',
      productId: json['product_id'] as String?,
      originalName: json['original_name'] as String? ?? '',
      normalizedName: json['normalized_name'] as String? ?? '',
      brand: json['brand'] as String?,
      category: json['category'] as String? ?? 'Other',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1.0,
      unit: json['unit'] as String? ?? 'each',
      unitPrice: (json['unit_price'] as num?)?.toDouble(),
      discount: (json['discount'] as num?)?.toDouble() ?? 0.0,
      lineTotal: (json['line_total'] as num?)?.toDouble() ?? 0.0,
      baseUnit: json['base_unit'] as String?,
      baseQuantity: (json['base_quantity'] as num?)?.toDouble(),
      pricePerBaseUnit: (json['price_per_base_unit'] as num?)?.toDouble(),
      confidenceScore: (json['confidence_score'] as num?)?.toDouble(),
      lowConfidenceFields: (json['low_confidence_fields'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      isTaxDeductible: json['is_tax_deductible'] as bool? ?? false,
      warrantyExpiry: json['warranty_expiry'] != null ? DateTime.tryParse(json['warranty_expiry'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'product_id': productId,
    'original_name': originalName,
    'normalized_name': normalizedName,
    'brand': brand,
    'category': category,
    'quantity': quantity,
    'unit': unit,
    'unit_price': unitPrice,
    'discount': discount,
    'line_total': lineTotal,
    'is_tax_deductible': isTaxDeductible,
    'warranty_expiry': warrantyExpiry?.toIso8601String().split('T')[0],
  };
}

class ProductModel {
  final String id;
  final String displayName;
  final String normalizedName;
  final String? brand;
  final String category;
  final double? packageSize;
  final String? packageUnit;
  final String? unitDimension;

  ProductModel({
    required this.id,
    required this.displayName,
    required this.normalizedName,
    this.brand,
    required this.category,
    this.packageSize,
    this.packageUnit,
    this.unitDimension,
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: json['id'] as String,
      displayName: json['display_name'] as String,
      normalizedName: json['normalized_name'] as String,
      brand: json['brand'] as String?,
      category: json['category'] as String? ?? 'Other',
      packageSize: (json['package_size'] as num?)?.toDouble(),
      packageUnit: json['package_unit'] as String?,
      unitDimension: json['unit_dimension'] as String?,
    );
  }
}

class PriceBookSummaryModel {
  final String productId;
  final String displayName;
  final String? brand;
  final String category;
  final double? packageSize;
  final String? packageUnit;
  final double latestPrice;
  final double minPrice;
  final double maxPrice;
  final double avgPrice;
  final double? latestPricePerBaseUnit;
  final double? minPricePerBaseUnit;
  final String? baseUnit;
  final int purchaseCount;
  final int retailerCount;
  final DateTime lastPurchasedDate;

  PriceBookSummaryModel({
    required this.productId,
    required this.displayName,
    this.brand,
    required this.category,
    this.packageSize,
    this.packageUnit,
    required this.latestPrice,
    required this.minPrice,
    required this.maxPrice,
    required this.avgPrice,
    this.latestPricePerBaseUnit,
    this.minPricePerBaseUnit,
    this.baseUnit,
    required this.purchaseCount,
    required this.retailerCount,
    required this.lastPurchasedDate,
  });

  factory PriceBookSummaryModel.fromJson(Map<String, dynamic> json) {
    return PriceBookSummaryModel(
      productId: json['product_id'] as String,
      displayName: json['display_name'] as String,
      brand: json['brand'] as String?,
      category: json['category'] as String? ?? 'Other',
      packageSize: (json['package_size'] as num?)?.toDouble(),
      packageUnit: json['package_unit'] as String?,
      latestPrice: (json['latest_price'] as num?)?.toDouble() ?? 0.0,
      minPrice: (json['min_price'] as num?)?.toDouble() ?? 0.0,
      maxPrice: (json['max_price'] as num?)?.toDouble() ?? 0.0,
      avgPrice: (json['avg_price'] as num?)?.toDouble() ?? 0.0,
      latestPricePerBaseUnit: (json['latest_price_per_base_unit'] as num?)?.toDouble(),
      minPricePerBaseUnit: (json['min_price_per_base_unit'] as num?)?.toDouble(),
      baseUnit: json['base_unit'] as String?,
      purchaseCount: (json['purchase_count'] as num?)?.toInt() ?? 0,
      retailerCount: (json['retailer_count'] as num?)?.toInt() ?? 0,
      lastPurchasedDate: DateTime.tryParse(json['last_purchased_date'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class StoreComparisonModel {
  final String retailer;
  final double latestPrice;
  final DateTime latestDate;
  final double lowestPrice;
  final DateTime lowestDate;
  final double? pricePerBaseUnit;
  final String? baseUnit;
  final int purchaseCount;
  final bool isLowest;

  StoreComparisonModel({
    required this.retailer,
    required this.latestPrice,
    required this.latestDate,
    required this.lowestPrice,
    required this.lowestDate,
    this.pricePerBaseUnit,
    this.baseUnit,
    required this.purchaseCount,
    required this.isLowest,
  });

  factory StoreComparisonModel.fromJson(Map<String, dynamic> json) {
    return StoreComparisonModel(
      retailer: json['retailer'] as String,
      latestPrice: (json['latest_price'] as num?)?.toDouble() ?? 0.0,
      latestDate: DateTime.tryParse(json['latest_date'] as String? ?? '') ?? DateTime.now(),
      lowestPrice: (json['lowest_price'] as num?)?.toDouble() ?? 0.0,
      lowestDate: DateTime.tryParse(json['lowest_date'] as String? ?? '') ?? DateTime.now(),
      pricePerBaseUnit: (json['price_per_base_unit'] as num?)?.toDouble(),
      baseUnit: json['base_unit'] as String?,
      purchaseCount: (json['purchase_count'] as num?)?.toInt() ?? 0,
      isLowest: json['is_lowest'] as bool? ?? false,
    );
  }
}

class DashboardMetricsModel {
  final double totalSpend;
  final int receiptCount;
  final int itemCount;
  final double averageReceiptTotal;
  final String currency;
  final List<Map<String, dynamic>> timeBuckets;
  final List<Map<String, dynamic>> categoryBreakdown;
  final List<Map<String, dynamic>> topRetailers;
  final int excludedOtherCurrencyCount;

  DashboardMetricsModel({
    required this.totalSpend,
    required this.receiptCount,
    required this.itemCount,
    required this.averageReceiptTotal,
    required this.currency,
    required this.timeBuckets,
    required this.categoryBreakdown,
    required this.topRetailers,
    required this.excludedOtherCurrencyCount,
  });

  factory DashboardMetricsModel.fromJson(Map<String, dynamic> json) {
    return DashboardMetricsModel(
      totalSpend: (json['total_spend'] as num?)?.toDouble() ?? 0.0,
      receiptCount: (json['receipt_count'] as num?)?.toInt() ?? 0,
      itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
      averageReceiptTotal: (json['average_receipt_total'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'USD',
      timeBuckets: (json['time_buckets'] as List<dynamic>?)?.map((e) => e as Map<String, dynamic>).toList() ?? [],
      categoryBreakdown: (json['category_breakdown'] as List<dynamic>?)?.map((e) => e as Map<String, dynamic>).toList() ?? [],
      topRetailers: (json['top_retailers'] as List<dynamic>?)?.map((e) => e as Map<String, dynamic>).toList() ?? [],
      excludedOtherCurrencyCount: (json['excluded_other_currency_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class ChatMessageModel {
  final String id;
  final String conversationId;
  final String role; // user | assistant
  final String message;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;

  ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.role,
    required this.message,
    this.metadata = const {},
    required this.createdAt,
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: json['id'] as String? ?? '',
      conversationId: json['conversation_id'] as String? ?? '',
      role: json['role'] as String? ?? 'user',
      message: json['message'] as String? ?? '',
      metadata: json['metadata'] as Map<String, dynamic>? ?? {},
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
