import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../models/product_model.dart';
import '../utils/replay_stream.dart';

class FirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Most members / ads and most orders loaded into a list.
  static const int listLimit = 500;
  static const int orderLimit = 300;

  // Multiple widgets (and repeated rebuilds) share ONE Firestore subscription
  // per query; whoever joins late gets the current data at once.
  final Map<String, ReplayStream<dynamic>> _sharedStreams = {};

  Stream<T> _shared<T>(String key, Stream<T> Function() build) =>
      (_sharedStreams.putIfAbsent(key, () => ReplayStream<T>(build))
              as ReplayStream<T>)
          .stream;

  /// Server-side document count (aggregate query) — avoids downloading whole
  /// collections just to show a number on the dashboard. Fetched once per
  /// session; the dashboard itself stays alive across tab switches.
  Stream<int?> watchCount(String collection, {Query<Map<String, dynamic>>? where}) {
    Query<Map<String, dynamic>> q =
        where ?? _firestore.collection(collection);
    return _shared<int?>(
        'count:$collection:${where.hashCode}',
        () => Stream<int?>.fromFuture(
            q.count().get().then((s) => s.count)));
  }

  // Named queries backing the dashboard KPI cards.
  Query<Map<String, dynamic>> get pendingProductsQuery =>
      _firestore.collection('products').where('status', isEqualTo: 'pending');

  Query<Map<String, dynamic>> get featuredProductsQuery =>
      _firestore.collection('products').where('isFeatured', isEqualTo: true);

  Query<Map<String, dynamic>> get verifiedSellersQuery =>
      _firestore.collection('users').where('sellerTier', isNotEqualTo: 'free');

  Query<Map<String, dynamic>> get activeBannersQuery =>
      _firestore.collection('banners').where('isActive', isEqualTo: true);

  /// Open reports. Reports sent by the app may have no status at all, so count
  /// everything that is not resolved instead of only `pending`.
  Stream<int?> watchOpenReports() {
    return _shared<int?>('count:open_reports', () {
      final reports = _firestore.collection('reports');
      return Stream<int?>.fromFuture(Future.wait([
        reports.count().get(),
        reports.where('status', isEqualTo: 'resolved').count().get(),
      ]).then((r) => (r[0].count ?? 0) - (r[1].count ?? 0)));
    });
  }

  // System Logs
  Future<void> _logAction(String action, String details) async {
    final user = _auth.currentUser;
    await _firestore.collection('system_logs').add({
      'adminEmail': user?.email ?? 'Unknown',
      'action': action,
      'details': details,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getSystemLogs() {
    return _shared('system_logs', () => _firestore
        .collection('system_logs')
        .orderBy('timestamp', descending: true)
        .limit(100)
        .snapshots());
  }

  // New-registration notifications for the admin inbox.
  Stream<QuerySnapshot> getAdminNotifications({int limit = 50}) {
    return _shared('admin_notifications:$limit', () => _firestore
        .collection('admin_notifications')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots());
  }

  /// When this admin last opened the notifications, saved per admin so it
  /// carries across devices.
  Stream<DateTime?> watchFeedSeen(String uid) => _firestore
      .collection('admin_state')
      .doc(uid)
      .snapshots()
      .map((d) => (d.data()?['feedSeenAt'] as Timestamp?)?.toDate());

  Future<void> markFeedSeen(String uid) => _firestore
      .collection('admin_state')
      .doc(uid)
      .set({'feedSeenAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));

  Future<void> markAdminNotificationRead(String id) async {
    await _firestore.collection('admin_notifications').doc(id).update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> markAllAdminNotificationsRead() async {
    final snapshot = await _firestore
        .collection('admin_notifications')
        .where('isRead', isEqualTo: false)
        .get();
    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  // Users
  Stream<List<UserModel>> getUsers() {
    return _shared('users', () => _firestore
        .collection('users')
        .limit(listLimit)
        .snapshots()
        .map((snapshot) {
      // Guests who only chatted without an account are not members.
      return snapshot.docs
          .where((doc) => doc.data()['isGuest'] != true)
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList();
    }));
  }

  Future<void> updateUserStatus(String uid, Map<String, dynamic> data) async {
    await _firestore.collection('users').doc(uid).update(data);
    await _logAction('Update User Status', 'UID: $uid, Data: $data');
  }

  Future<void> deleteUser(String uid) async {
    await _firestore.collection('public_profiles').doc(uid).delete();
    await _firestore.collection('users').doc(uid).delete();
    await _logAction('Delete User', 'UID: $uid');
  }

  // Products
  Stream<List<ProductModel>> getPendingProducts() {
    return _shared('pending_products', () => _firestore
        .collection('products')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ProductModel.fromMap(doc.data(), doc.id))
          .toList();
    }));
  }

  Stream<List<ProductModel>> getAllProducts() {
    return _shared('all_products', () => _firestore
        .collection('products')
        .orderBy('createdAt', descending: true)
        .limit(listLimit)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ProductModel.fromMap(doc.data(), doc.id))
          .toList();
    }));
  }

  Future<void> updateProductStatus(String productId, ProductStatus status) async {
    await _firestore.collection('products').doc(productId).update({
      'status': status.toString().split('.').last,
    });
    await _logAction('Update Product Status', 'PID: $productId, Status: $status');
  }

  Future<void> markProductAsSold(String productId, String soldLocation, String? buyerNic) async {
    await _firestore.collection('products').doc(productId).update({
      'isSold': true,
      'soldLocation': soldLocation,
      'buyerNic': buyerNic,
    });
    await _logAction('Mark Product Sold', 'PID: $productId, Location: $soldLocation');
  }

  Future<void> updateProductPromotion(
      String productId, bool isFeatured, bool isBoosted) async {
    await _firestore.collection('products').doc(productId).update({
      'isFeatured': isFeatured,
      'isBoosted': isBoosted,
    });
    await _logAction('Update Product Promotion', 'PID: $productId, Featured: $isFeatured, Boosted: $isBoosted');
  }

  /// Controls which audience can see a listing.
  /// [platform] must be one of: 'web', 'app', 'both'.
  Future<void> updateProductPlatform(String productId, String platform) async {
    await _firestore.collection('products').doc(productId).update({
      'platform': platform,
    });
    await _logAction('Update Product Platform', 'PID: $productId, Platform: $platform');
  }

  // Admin Management. An admin is a member whose record has isAdmin: true;
  // the database rules give only them admin access.

  /// Whether [uid] may use the admin panel.
  Future<bool> isAdmin(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    return doc.data()?['isAdmin'] == true;
  }

  /// Makes the registered member with [email] an admin.
  Future<void> createAdmin(String email) async {
    final wanted = email.trim();
    var found = await _firestore
        .collection('users')
        .where('email', isEqualTo: wanted)
        .limit(1)
        .get();
    if (found.docs.isEmpty && wanted != wanted.toLowerCase()) {
      found = await _firestore
          .collection('users')
          .where('email', isEqualTo: wanted.toLowerCase())
          .limit(1)
          .get();
    }
    if (found.docs.isEmpty) {
      throw StateError(
        'No member uses $wanted. They need to register on PakSale first.',
      );
    }
    await found.docs.first.reference.update({'isAdmin': true});
    await _logAction('Add Admin', 'Email: $wanted');
  }

  /// Takes admin access away from [uid]. Admins cannot remove themselves.
  Future<void> removeAdmin(String uid, String email) async {
    if (uid == _auth.currentUser?.uid) {
      throw StateError('You cannot remove your own admin access.');
    }
    await _firestore.collection('users').doc(uid).update({'isAdmin': false});
    await _logAction('Remove Admin', 'Email: $email');
  }

  Stream<QuerySnapshot> getAdmins() {
    return _firestore
        .collection('users')
        .where('isAdmin', isEqualTo: true)
        .snapshots();
  }

  // Categories
  Stream<QuerySnapshot> getCategories() {
    return _firestore.collection('categories').snapshots();
  }

  Future<void> addCategory(String name, String iconUrl) async {
    await _firestore.collection('categories').add({
      'name': name,
      'iconUrl': iconUrl,
      'createdAt': FieldValue.serverTimestamp(),
    });
    
    await sendBroadcastNotification(
      'New Category Added',
      'We have added $name to our marketplace. Start exploring now!',
    );
    
    await _logAction('Add Category', 'Name: $name');
  }

  Future<void> deleteCategory(String id) async {
    await _firestore.collection('categories').doc(id).delete();
    await _logAction('Delete Category', 'ID: $id');
  }

  // Subcategories
  Stream<QuerySnapshot> getSubcategories(String categoryId) {
    return _firestore
        .collection('categories')
        .doc(categoryId)
        .collection('subcategories')
        .orderBy('name')
        .snapshots();
  }

  Future<void> addSubcategory(String categoryId, String name) async {
    await _firestore
        .collection('categories')
        .doc(categoryId)
        .collection('subcategories')
        .add({
      'name': name,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _logAction('Add Subcategory', 'CatID: $categoryId, Name: $name');
  }

  Future<void> deleteSubcategory(String categoryId, String subcategoryId) async {
    await _firestore
        .collection('categories')
        .doc(categoryId)
        .collection('subcategories')
        .doc(subcategoryId)
        .delete();
    await _logAction('Delete Subcategory', 'CatID: $categoryId, SubID: $subcategoryId');
  }

  Future<void> seedDefaultCategories() async {
    final categories = [
      {
        'name': 'Vehicles',
        'icon': '🚗',
        'order': 1,
        'subCategories': [
          {'name': 'All Vehicles', 'icon': '🚗'},
          {'name': 'Cars', 'icon': '🚙'},
          {'name': 'Motorcycles', 'icon': '🏍️'},
          {'name': 'Trucks', 'icon': '🚛'},
          {'name': 'Buses', 'icon': '🚌'},
          {'name': 'Spare Parts', 'icon': '🔧'}
        ]
      },
      {
        'name': 'Properties',
        'icon': '🏠',
        'order': 2,
        'subCategories': [
          {'name': 'All Properties', 'icon': '🏠'},
          {'name': 'Houses', 'icon': '🏡'},
          {'name': 'Apartments', 'icon': '🏢'},
          {'name': 'Commercial', 'icon': '🏪'},
          {'name': 'Plots', 'icon': '🌾'}
        ]
      },
      {
        'name': 'Electronics',
        'icon': '⚡',
        'order': 3,
        'subCategories': [
          {'name': 'All Electronics', 'icon': '⚡'},
          {'name': 'Mobile Phones', 'icon': '📱'},
          {'name': 'Tablets', 'icon': '📲'},
          {'name': 'Laptops', 'icon': '💻'},
          {'name': 'TVs', 'icon': '📺'},
          {'name': 'Consoles', 'icon': '🎮'}
        ]
      },
      {
        'name': 'Furniture & Decor',
        'icon': '🪑',
        'order': 4,
        'subCategories': [
          {'name': 'All Furniture', 'icon': '🪑'},
          {'name': 'Sofas', 'icon': '🛋️'},
          {'name': 'Tables', 'icon': '🪑'},
          {'name': 'Beds', 'icon': '🛏️'},
          {'name': 'Home Decor', 'icon': '🏠'}
        ]
      },
      {
        'name': 'WaterCrafts',
        'icon': '⛵',
        'order': 5,
        'subCategories': [
          {'name': 'All WaterCrafts', 'icon': '⛵'},
          {'name': 'Yachts', 'icon': '🛥️'},
          {'name': 'Jet Skis', 'icon': '🏄'},
          {'name': 'Boats', 'icon': '⛵'}
        ]
      },
      {
        'name': 'Jewellery',
        'icon': '💎',
        'order': 6,
        'subCategories': [
          {'name': 'All Jewellery', 'icon': '💎'},
          {'name': 'Rings', 'icon': '💍'},
          {'name': 'Necklaces', 'icon': '📿'},
          {'name': 'Watches', 'icon': '⌚'},
          {'name': 'Gold & Silver', 'icon': '🥇'}
        ]
      },
      {
        'name': 'Life Style',
        'icon': '🛍️',
        'order': 7,
        'subCategories': [
          {'name': 'All Lifestyle', 'icon': '🛍️'},
          {'name': 'Clothing', 'icon': '👕'},
          {'name': 'Health & Beauty', 'icon': '💄'},
          {'name': 'Sports', 'icon': '⚽'},
          {'name': 'Books', 'icon': '📚'}
        ]
      },
      {
        'name': 'Market',
        'icon': '🛒',
        'order': 8,
        'subCategories': [
          {'name': 'All Market', 'icon': '🛒'},
          {'name': 'Food', 'icon': '🍔'},
          {'name': 'Home & Garden', 'icon': '🌱'},
          {'name': 'Pets', 'icon': '🐕'},
          {'name': 'Tools', 'icon': '🔧'}
        ]
      },
      {
        'name': 'Outdoor & Leisure',
        'icon': '⛺',
        'order': 9,
        'subCategories': [
          {'name': 'All Outdoor', 'icon': '⛺'},
          {'name': 'Camping', 'icon': '🏕️'},
          {'name': 'Musical Instruments', 'icon': '🎸'},
          {'name': 'Fishing', 'icon': '🎣'},
          {'name': 'Cycling', 'icon': '🚴'}
        ]
      },
      {
        'name': 'Special Numbers',
        'icon': '🔢',
        'order': 10,
        'subCategories': [
          {'name': 'All Numbers', 'icon': '🔢'},
          {'name': 'VIP Mobile', 'icon': '📱'},
          {'name': 'Car Plates', 'icon': '🚗'}
        ]
      },
      {
        'name': 'Heavy Equipments',
        'icon': '🏗️',
        'order': 11,
        'subCategories': [
          {'name': 'All Equipments', 'icon': '🏗️'},
          {'name': 'Excavators', 'icon': '⛏️'},
          {'name': 'Cranes', 'icon': '🏗️'},
          {'name': 'Loaders', 'icon': '🚜'},
          {'name': 'Tractors', 'icon': '🚜'}
        ]
      },
      {
        'name': 'Jobs Center',
        'icon': '💼',
        'order': 12,
        'subCategories': [
          {'name': 'All Jobs', 'icon': '💼'},
          {'name': 'IT', 'icon': '💻'},
          {'name': 'Sales', 'icon': '💰'},
          {'name': 'Engineering', 'icon': '🔧'},
          {'name': 'Part Time', 'icon': '⏰'}
        ]
      },
      {
        'name': 'Super Ads',
        'icon': '⭐',
        'order': 13,
        'subCategories': [
          {'name': 'Featured', 'icon': '⭐'},
          {'name': 'Urgent Sales', 'icon': '⚡'}
        ]
      }
    ];

    for (var cat in categories) {
      final catQuery = await _firestore.collection('categories').where('name', isEqualTo: cat['name']).get();
      if (catQuery.docs.isEmpty) {
        await _firestore.collection('categories').add({
          'name': cat['name'],
          'icon': cat['icon'],
          'order': cat['order'],
          'subCategories': cat['subCategories'],
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    }
    await _logAction('Seed Categories', 'All categories seeded');
  }

  // CMS (Terms, Privacy, Help)
  Stream<DocumentSnapshot> getCMSContent(String docId) {
    return _firestore.collection('cms').doc(docId).snapshots();
  }

  Future<void> updateCMSContent(String docId, String content) async {
    await _firestore.collection('cms').doc(docId).set({
      'content': content,
      'lastUpdated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    
    // Notify users about policy update
    String title = 'Policy Updated';
    if (docId == 'terms') title = 'Terms of Service Updated';
    if (docId == 'privacy') title = 'Privacy Policy Updated';
    
    await sendBroadcastNotification(
      title,
      'We have updated our $title. Please review the changes in the app.',
    );
    
    await _logAction('Update CMS', 'DocID: $docId');
  }

  // Banners
  Stream<QuerySnapshot> getBanners() {
    return _shared('banners', () => _firestore.collection('banners').snapshots());
  }

  /// [platform] must be one of: 'web', 'app', 'both'.
  /// `isActive: true` is required — the app/website only show active banners.
  Future<void> addBanner(String imageUrl, String? link, {String platform = 'both'}) async {
    await _firestore.collection('banners').add({
      'imageUrl': imageUrl,
      'link': link,
      'isActive': true,
      'platform': platform,
      'createdAt': FieldValue.serverTimestamp(),
    });
    
    await sendBroadcastNotification(
      'New Promotion!',
      'Check out our new featured banners for exciting offers.',
      platform: platform,
    );
    
    await _logAction('Add Banner', 'URL: $imageUrl, Platform: $platform');
  }

  Future<void> deleteBanner(String id) async {
    await _firestore.collection('banners').doc(id).delete();
    await _logAction('Delete Banner', 'ID: $id');
  }

  // Global Notifications (Broadcast)
  /// [platform] must be one of: 'web', 'app', 'both'.
  /// Writes both `createdAt` (read by the app/website streams, which order by
  /// it) and the legacy `timestamp` field for backward compatibility.
  Future<void> sendBroadcastNotification(String title, String body, {String platform = 'both'}) async {
    await _firestore.collection('broadcast_notifications').add({
      'title': title,
      'body': body,
      'platform': platform,
      'timestamp': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _logAction('Send Broadcast Notification', 'Title: $title, Platform: $platform');
  }

  // Notifications
  /// Matches the app's notification schema (`createdAt`, `isRead`, `type`)
  /// so admin-sent notifications actually appear in user inboxes.
  Future<void> sendNotification(String userId, String title, String body) async {
    await _firestore.collection('notifications').add({
      'userId': userId,
      'type': 'system',
      'title': title,
      'body': body,
      'timestamp': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
      'read': false,
      'isRead': false,
    });
    await _logAction('Send Personal Notification', 'UID: $userId, Title: $title');
  }

  // Get Single Item
  Future<DocumentSnapshot> getProduct(String id) {
    return _firestore.collection('products').doc(id).get();
  }

  Future<DocumentSnapshot> getUser(String uid) {
    return _firestore.collection('users').doc(uid).get();
  }

  // Reports (Moderation)
  Stream<QuerySnapshot> getReports() {
    return _shared('reports', () => _firestore
        .collection('reports')
        // Removing orderBy temporarily as it might filter out documents missing the timestamp field
        // .orderBy('timestamp', descending: true)
        .limit(300)
        .snapshots());
  }

  Future<void> updateReportStatus(String reportId, String status) async {
    await _firestore.collection('reports').doc(reportId).update({
      'status': status,
      'resolvedAt': FieldValue.serverTimestamp(),
    });
    await _logAction('Update Report Status', 'ReportID: $reportId, Status: $status');
  }

  // General Settings
  Stream<DocumentSnapshot> getGeneralSettings() {
    return _firestore.collection('settings').doc('general').snapshots();
  }

  Future<void> updateGeneralSetting(String key, dynamic value) async {
    await _firestore.collection('settings').doc('general').set({
      key: value,
      'lastUpdated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _logAction('Update General Setting', '$key: $value');
  }

  // Orders
  /// NOTE: the marketplace app writes orders to `cod_orders` — reading the
  /// legacy `orders` collection here returned an empty list.
  Stream<QuerySnapshot> getAllOrders() {
    return _shared('orders', () => _firestore
        .collection('cod_orders')
        .orderBy('createdAt', descending: true)
        .limit(orderLimit)
        .snapshots());
  }

  Future<void> updateOrderStatus(String orderId, String status) async {
    await _firestore.collection('cod_orders').doc(orderId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _logAction('Update Order Status', 'OrderID: $orderId, Status: $status');
  }

  // Generic helpers
  Stream<QuerySnapshot> getCollectionStream(String collectionName) {
    return _firestore.collection(collectionName).snapshots();
  }

  Future<void> addDocument(String collectionName, Map<String, dynamic> data) async {
    await _firestore.collection(collectionName).add(data);
    await _logAction('Add Document', 'Collection: $collectionName');
  }
}
