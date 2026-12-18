import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

enum ProductStatus { pending, approved, rejected }

class ProductModel {
  final String id;
  final String sellerId;
  final String title;
  final String description;
  final double price;
  final String currency;
  final List<String> images;
  final String category;
  final String? subCategory;
  final ProductStatus status;
  final bool isFeatured;
  final bool isBoosted;
  final bool isSold;
  final bool isVerifiedSeller;
  final List<String> searchKeywords;
  final String location;
  final String city;
  final String village;
  final String? soldLocation; // Location where the product was sold
  final String? buyerNic; // NIC of the buyer for transparency if > 20k
  /// Fee due for an ad beyond the free limit (null for free ads).
  final double? adFee;
  final String platform; // 'web' | 'app' | 'both' — which audience sees this listing
  final DateTime createdAt;
  final bool hasDate; // false when the record has no creation date

  ProductModel({
    required this.id,
    required this.sellerId,
    required this.title,
    required this.description,
    required this.price,
    this.currency = 'Rs.',
    required this.images, // Note: Limit to 2 photos for cost control
    required this.category,
    this.subCategory,
    required this.status,
    required this.isFeatured,
    required this.isBoosted,
    required this.isSold,
    required this.isVerifiedSeller,
    required this.searchKeywords,
    this.location = 'Qatar',
    required this.city,
    required this.village,
    this.soldLocation,
    this.buyerNic,
    this.platform = 'both',
    this.adFee,
    required this.createdAt,
    this.hasDate = true,
  });

  String get priceLabel => '$currency ${NumberFormat('#,##0').format(price)}';

  factory ProductModel.fromMap(Map<String, dynamic> map, String id) {
    final rawImages = (map['imageUrls'] ?? map['images'] ?? []) as List;
    return ProductModel(
      id: id,
      sellerId: map['sellerId'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      price: (map['price'] ?? 0.0).toDouble(),
      currency: map['currency'] ?? 'Rs.',
      images: rawImages.map((e) => e.toString()).where((e) => e.isNotEmpty).toList(),
      category: map['category'] ?? '',
      subCategory: map['subCategory'],
      status: ProductStatus.values.firstWhere(
        (e) => e.toString().split('.').last == (map['status'] ?? 'pending'),
        orElse: () => ProductStatus.pending,
      ),
      isFeatured: map['isFeatured'] ?? false,
      isBoosted: map['isBoosted'] ?? false,
      isSold: map['isSold'] ?? false,
      isVerifiedSeller: map['isVerifiedSeller'] ?? false,
      searchKeywords: List<String>.from(map['searchKeywords'] ?? []),
      location: map['location'] ?? 'Qatar',
      city: map['city'] ?? '',
      village: map['village'] ?? '',
      soldLocation: map['soldLocation'],
      buyerNic: map['buyerNic'],
      platform: map['platform'] ?? 'both',
      adFee: (map['adFee'] as num?)?.toDouble(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      hasDate: map['createdAt'] is Timestamp,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'sellerId': sellerId,
      'title': title,
      'description': description,
      'price': price,
      'currency': currency,
      'images': images,
      'imageUrls': images,
      'category': category,
      'subCategory': subCategory,
      'status': status.toString().split('.').last,
      'isFeatured': isFeatured,
      'isBoosted': isBoosted,
      'isSold': isSold,
      'isVerifiedSeller': isVerifiedSeller,
      'searchKeywords': searchKeywords,
      'location': location,
      'city': city,
      'village': village,
      'soldLocation': soldLocation,
      'buyerNic': buyerNic,
      'platform': platform,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
