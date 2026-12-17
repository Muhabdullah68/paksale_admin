import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../services/firebase_service.dart';
import '../../constants/app_colors.dart';
import '../../widgets/admin_ui.dart';
import '../../widgets/page_header.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _statusFilter = 'all';
  String? _platformFilter; // null | 'web' | 'app' | 'both'

  String _nameOrNA(dynamic name) {
    final text = name?.toString().trim() ?? '';
    return text.isEmpty ? 'N/A' : text;
  }

  @override
  Widget build(BuildContext context) {
    final firebaseService = Provider.of<FirebaseService>(context, listen: false);

    return Container(
      color: AppColors.background,
      child: Padding(
        padding: pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilterBar(
              children: [
                PillDropdown<String>(
                  value: _statusFilter,
                  options: const {
                    'all': 'All orders',
                    'pending': 'Pending',
                    'confirmed': 'Confirmed',
                    'delivered': 'Delivered',
                    'cancelled': 'Cancelled',
                  },
                  onChanged: (v) => setState(() => _statusFilter = v),
                ),
                PillDropdown<String?>(
                  value: _platformFilter,
                  options: platformOptions,
                  onChanged: (v) => setState(() => _platformFilter = v),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: firebaseService.getAllOrders(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return const ListMessage.error();
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  var docs = snapshot.data?.docs ?? [];
                  if (_statusFilter != 'all') {
                    docs = docs.where((d) => d['status'] == _statusFilter).toList();
                  }
                  if (_platformFilter != null) {
                    docs = docs.where((d) => (d['platform'] ?? 'both') == _platformFilter).toList();
                  }

                  if (docs.isEmpty) {
                    return const ListMessage(
                      icon: Icons.receipt_long_outlined,
                      title: 'No orders found',
                    );
                  }

                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      final status = data['status'] ?? 'pending';
                      final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

                      final phone = isPhone(context);
                      final badges = Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              StatusPill.status('$status'),
                              StatusPill.platform('${data['platform'] ?? 'both'}'),
                            ],
                          );

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: AppCard(
                          padding: EdgeInsets.all(phone ? 14 : 18),
                          child: Row(
                            crossAxisAlignment: phone
                                ? CrossAxisAlignment.start
                                : CrossAxisAlignment.center,
                            children: [
                              Thumbnail(data['productImage']?.toString(), size: 60),
                              const SizedBox(width: 16),
                              Expanded(
                                flex: 2,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(data['productTitle'] ?? '', style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 15, color: AppColors.textPrimary)),
                                    const SizedBox(height: 4),
                                    Text('${data['currency'] ?? 'Rs.'} ${NumberFormat('#,##0').format(data['price'] ?? 0)}', style: GoogleFonts.inter(color: AppColors.primary, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Row(children: [
                                      Icon(Icons.person_outline, size: 14, color: AppColors.textSecondary),
                                      const SizedBox(width: 4),
                                      Expanded(child: Text('Buyer: ${_nameOrNA(data['buyerName'])} / Seller: ${_nameOrNA(data['sellerName'])}',
                                          style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary))),
                                    ]),
                                    if (data['deliveryLocation'] != null && (data['deliveryLocation'] as String).isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Row(children: [
                                          Icon(Icons.location_on, size: 14, color: AppColors.textSecondary),
                                          const SizedBox(width: 4),
                                          Expanded(child: Text('${data['deliveryLocation']}', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary))),
                                        ]),
                                      ),
                                    if (data['buyerAddress'] != null && (data['buyerAddress'] as String).isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Row(children: [
                                          Icon(Icons.home, size: 14, color: AppColors.textSecondary),
                                          const SizedBox(width: 4),
                                          Expanded(child: Text('Address: ${data['buyerAddress']}', style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary))),
                                        ]),
                                      ),
                                    if (createdAt != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(DateFormat('MMM dd, yyyy HH:mm').format(createdAt),
                                            style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary)),
                                      ),
                                    if (phone)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: badges,
                                      ),
                                  ],
                                ),
                              ),
                              if (!phone) ...[
                                const SizedBox(width: 16),
                                badges,
                              ],
                              SizedBox(width: phone ? 0 : 16),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
                                onSelected: (value) async {
                                  await firebaseService.updateOrderStatus(doc.id, value);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                      content: Text('Order $value'),
                                      backgroundColor: AppColors.success,
                                    ));
                                  }
                                },
                                itemBuilder: (context) => [
                                  if (status == 'pending')
                                    const PopupMenuItem(value: 'confirmed', child: Text('Confirm')),
                                  if (status == 'confirmed')
                                    const PopupMenuItem(value: 'delivered', child: Text('Mark Delivered')),
                                  if (status == 'pending' || status == 'confirmed')
                                    const PopupMenuItem(value: 'cancelled', child: Text('Cancel')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
