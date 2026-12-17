import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:data_table_2/data_table_2.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/user_model.dart';
import '../../services/firebase_service.dart';
import '../../constants/app_colors.dart';
import '../../widgets/admin_ui.dart';
import '../../widgets/page_header.dart';
import 'user_details_screen.dart';

class UsersScreen extends StatefulWidget {
  final SellerTier? initialTier;
  const UsersScreen({super.key, this.initialTier});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  late SellerTier? _tierFilter = widget.initialTier;
  String? _platformFilter; // null | 'web' | 'app' | 'both'
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);
    return Padding(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          FilterBar(
            search: SearchBox(
              controller: _searchController,
              hint: 'Search name, email, phone…',
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
            children: [
              PillDropdown<SellerTier?>(
                value: _tierFilter,
                options: const {
                  null: 'All tiers',
                  SellerTier.free: 'Free',
                  SellerTier.verified: 'Verified',
                  SellerTier.premium: 'Premium',
                },
                onChanged: (v) => setState(() => _tierFilter = v),
              ),
              PillDropdown<String?>(
                value: _platformFilter,
                options: platformOptions,
                onChanged: (v) => setState(() => _platformFilter = v),
              ),
              ElevatedButton.icon(
                onPressed: () => _showAddUserDialog(context, service),
                icon: const Icon(Icons.person_add_rounded, size: 18),
                label: const Text('Add member'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
            ],
          ),
          Expanded(
            child: StreamBuilder<List<UserModel>>(
              stream: service.getUsers(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const ListMessage.error();
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final users = _filtered(snapshot.data!);
                if (users.isEmpty) {
                  return const ListMessage(
                    icon: Icons.search_off_rounded,
                    title: 'No members match',
                    detail: 'Change the search or the filters above.',
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth < 900
                      ? ListView.separated(
                          itemCount: users.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) => _card(service, users[i]),
                        )
                      : AppCard(
                          padding: EdgeInsets.zero,
                          child: _table(service, users),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<UserModel> _filtered(List<UserModel> all) {
    final query = _searchQuery.trim().toLowerCase();
    return all
        .where(
          (u) =>
              (query.isEmpty ||
                  [
                    u.fullName,
                    u.email ?? '',
                    u.phoneNumber,
                  ].any((field) => field.toLowerCase().contains(query))) &&
              (_tierFilter == null || u.sellerTier == _tierFilter) &&
              (_platformFilter == null || u.platform == _platformFilter),
        )
        .toList();
  }

  // Pieces shared by the table and the phone cards.

  void _openDetails(UserModel user) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => UserDetailsScreen(user: user)),
    );
  }

  void _toggleAccess(FirebaseService service, UserModel user) {
    final action = user.isAdminApproved ? 'Suspend' : 'Activate';
    _showActionDialog(
      context,
      '$action member',
      'Are you sure you want to ${action.toLowerCase()} ${user.fullName}? '
          'This will ${user.isAdminApproved ? 'revoke' : 'restore'} their '
          'platform access.',
      () async {
        await service.updateUserStatus(user.uid, {
          'isAdminApproved': !user.isAdminApproved,
        });
      },
    );
  }

  String _name(UserModel user) =>
      user.fullName.isEmpty ? 'No name' : user.fullName;

  Widget _avatar(UserModel user) => CircleAvatar(
    radius: 20,
    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
    child: Text(
      user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?',
      style: GoogleFonts.inter(
        color: AppColors.primary,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _tierPill(SellerTier tier) => switch (tier) {
    SellerTier.premium => const StatusPill('Premium', AppColors.accentGold),
    SellerTier.verified => const StatusPill('Verified', AppColors.success),
    SellerTier.free => const StatusPill('Free', AppColors.textSecondary),
  };

  Widget _card(FirebaseService service, UserModel user) {
    final muted = GoogleFonts.inter(
      fontSize: 12.5,
      color: AppColors.textSecondary,
    );
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      onTap: () => _openDetails(user),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          _avatar(user),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  _name(user),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  (user.email ?? '').isEmpty ? 'No email' : user.email!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
                if (user.phoneNumber.isNotEmpty)
                  Text(user.phoneNumber, style: muted),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _tierPill(user.sellerTier),
                      StatusPill(
                        'ID ${user.idVerificationStatus}',
                        StatusPill.status(user.idVerificationStatus).color,
                      ),
                      StatusPill.platform(user.platform),
                      if (user.isBusinessSeller)
                        const StatusPill('Business', AppColors.primary),
                    ],
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Actions',
            icon: const Icon(
              Icons.more_vert_rounded,
              color: AppColors.textSecondary,
            ),
            onSelected: (value) => switch (value) {
              'view' => _openDetails(user),
              'access' => _toggleAccess(service, user),
              _ => _showDeleteUserDialog(context, service, user),
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'view', child: Text('View details')),
              PopupMenuItem(
                value: 'access',
                child: Text(user.isAdminApproved ? 'Suspend' : 'Activate'),
              ),
              const PopupMenuItem(
                value: 'remove',
                child: Text('Remove', style: TextStyle(color: AppColors.error)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _table(FirebaseService service, List<UserModel> users) {
    final cell = GoogleFonts.inter(fontSize: 13, color: AppColors.textPrimary);
    return DataTable2(
      columnSpacing: 14,
      horizontalMargin: 20,
      minWidth: 860,
      dataRowHeight: 64,
      showCheckboxColumn: false,
      headingRowColor: const WidgetStatePropertyAll(AppColors.background),
      headingTextStyle: GoogleFonts.inter(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
      columns: const [
        DataColumn2(label: Text('Member'), size: ColumnSize.L),
        DataColumn2(label: Text('Phone'), size: ColumnSize.S),
        DataColumn2(label: Text('Tier'), fixedWidth: 92),
        DataColumn2(label: Text('ID check'), fixedWidth: 96),
        DataColumn2(label: Text('Seller'), fixedWidth: 88),
        DataColumn2(label: Text('Joined from'), fixedWidth: 104),
        DataColumn2(label: Text('Actions'), fixedWidth: 160),
      ],
      rows: [
        for (final user in users)
          DataRow(
            onSelectChanged: (_) => _openDetails(user),
            cells: [
              DataCell(
                Row(
                  spacing: 12,
                  children: [
                    _avatar(user),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _name(user),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: cell.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            (user.email ?? '').isEmpty ? 'No email' : user.email!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: cell.copyWith(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              DataCell(
                Text(
                  user.phoneNumber.isEmpty ? '–' : user.phoneNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: cell,
                ),
              ),
              DataCell(_tierPill(user.sellerTier)),
              DataCell(StatusPill.status(user.idVerificationStatus)),
              DataCell(
                Text(
                  user.isBusinessSeller ? 'Business' : 'Personal',
                  style: cell,
                ),
              ),
              DataCell(StatusPill.platform(user.platform)),
              DataCell(
                Row(
                  children: [
                    IconButton(
                      tooltip: 'View details',
                      icon: const Icon(
                        Icons.visibility_outlined,
                        color: AppColors.primary,
                      ),
                      onPressed: () => _openDetails(user),
                    ),
                    IconButton(
                      tooltip: user.isAdminApproved ? 'Suspend' : 'Activate',
                      icon: Icon(
                        user.isAdminApproved
                            ? Icons.person_off_outlined
                            : Icons.check_circle_outline_rounded,
                        color: user.isAdminApproved
                            ? AppColors.textSecondary
                            : AppColors.success,
                      ),
                      onPressed: () => _toggleAccess(service, user),
                    ),
                    IconButton(
                      tooltip: 'Remove member',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.error,
                      ),
                      onPressed: () =>
                          _showDeleteUserDialog(context, service, user),
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  void _showActionDialog(BuildContext context, String title, String content, VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              onConfirm();
              Navigator.pop(context);
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  void _showDeleteUserDialog(BuildContext context, FirebaseService service, UserModel user) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Member'),
        content: Text('Are you sure you want to permanently remove ${user.fullName}? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              await service.deleteUser(user.uid);
              if (context.mounted) Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  void _showAddUserDialog(BuildContext context, FirebaseService service) {
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final phoneController = TextEditingController();
    final amountController = TextEditingController();
    final nicController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Member'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Full Name'),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              TextFormField(
                controller: emailController,
                decoration: const InputDecoration(
                  labelText: 'Email (Optional)',
                  hintText: 'Required if amount > 20,000',
                ),
                validator: (v) {
                  final amount = double.tryParse(amountController.text) ?? 0;
                  if (amount > 20000 && (v == null || v.isEmpty)) {
                    return 'Email required for amounts > 20,000';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone Number'),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              TextFormField(
                controller: nicController,
                decoration: const InputDecoration(
                  labelText: 'NIC Number (Optional)',
                  hintText: 'Required if amount > 20,000',
                ),
                validator: (v) {
                  final amount = double.tryParse(amountController.text) ?? 0;
                  if (amount > 20000 && (v == null || v.isEmpty)) {
                    return 'NIC required for amounts > 20,000';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: amountController,
                decoration: const InputDecoration(labelText: 'Initial Transaction Amount (Rs)'),
                keyboardType: TextInputType.number,
                onChanged: (v) => formKey.currentState?.validate(),
              ),
            ],
          )),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              final newUser = UserModel(
                uid: DateTime.now().millisecondsSinceEpoch.toString(),
                email: emailController.text.isEmpty ? null : emailController.text,
                fullName: nameController.text,
                phoneNumber: phoneController.text,
                nicNumber: nicController.text.isEmpty ? null : nicController.text,
                sellerTier: SellerTier.free,
                isBusinessSeller: false,
                isAdminApproved: true,
                idVerificationStatus: 'pending',
                createdAt: DateTime.now(),
              );
              await FirebaseFirestore.instance.collection('users').doc(newUser.uid).set(newUser.toMap());
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

}
