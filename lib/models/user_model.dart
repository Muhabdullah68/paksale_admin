import 'package:cloud_firestore/cloud_firestore.dart';

enum SellerTier { free, verified, premium }

class UserModel {
  final String uid;
  final String? email;
  final String fullName;
  final String phoneNumber;
  final String? profileImage;
  final String? nicNumber; // Added for > 20k requirement
  final SellerTier sellerTier;
  final bool isBusinessSeller;
  final bool isAdminApproved;
  final String idVerificationStatus; // pending, approved, rejected
  // Signup origin: 'web' | 'app'. Legacy members without the field count as 'both'.
  final String platform;
  final DateTime createdAt;
  final bool hasDate; // false when the record has no creation date
  /// When the member last opened the website or app, if known.
  final DateTime? lastActiveAt;

  UserModel({
    required this.uid,
    this.email,
    required this.fullName,
    required this.phoneNumber,
    this.profileImage,
    this.nicNumber,
    required this.sellerTier,
    required this.isBusinessSeller,
    required this.isAdminApproved,
    required this.idVerificationStatus,
    this.platform = 'both',
    required this.createdAt,
    this.hasDate = true,
    this.lastActiveAt,
  });

  /// First non-empty value among [keys].
  static String? _text(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      uid: id,
      email: map['email'],
      // The website and app save name / phone / photoUrl; members added from
      // this panel used fullName / phoneNumber / profileImage.
      fullName: _text(map, ['name', 'fullName']) ?? '',
      phoneNumber: _text(map, ['phone', 'phoneNumber']) ?? '',
      profileImage: _text(map, ['photoUrl', 'avatarUrl', 'profileImage']),
      nicNumber: map['nicNumber'],
      sellerTier: SellerTier.values.firstWhere(
        (e) => e.toString().split('.').last == (map['sellerTier'] ?? 'free'),
        orElse: () => SellerTier.free,
      ),
      isBusinessSeller: map['isBusinessSeller'] ?? false,
      isAdminApproved: map['isAdminApproved'] ?? false,
      idVerificationStatus: map['idVerificationStatus'] ?? 'pending',
      platform: map['platform'] ?? 'both',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      hasDate: map['createdAt'] is Timestamp,
      lastActiveAt: (map['lastActiveAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'name': fullName,
      'fullName': fullName,
      'phone': phoneNumber,
      'phoneNumber': phoneNumber,
      'profileImage': profileImage,
      'nicNumber': nicNumber,
      'sellerTier': sellerTier.toString().split('.').last,
      'isBusinessSeller': isBusinessSeller,
      'isAdminApproved': isAdminApproved,
      'idVerificationStatus': idVerificationStatus,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
