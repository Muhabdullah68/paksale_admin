import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

/// White rounded panel used for every block of the admin.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F3A0717),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Card title with an optional line below it and a control on the right.
class CardHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const CardHeading(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Small tinted label for a status, tier or platform.
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  const StatusPill(this.label, this.color, {super.key});

  factory StatusPill.platform(String platform) => switch (platform) {
    'web' => const StatusPill('Website', AppColors.primary),
    'app' => const StatusPill('App', AppColors.info),
    _ => const StatusPill('Web & App', AppColors.textSecondary),
  };

  /// Colours for ad, verification and order states.
  factory StatusPill.status(String status) {
    final text = status.isEmpty
        ? 'Pending'
        : status[0].toUpperCase() + status.substring(1);
    return StatusPill(text, switch (status) {
      'approved' || 'delivered' || 'resolved' => AppColors.success,
      'rejected' || 'cancelled' => AppColors.error,
      'confirmed' || 'shipped' => AppColors.info,
      'pending' || '' => AppColors.warning,
      _ => AppColors.textSecondary,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Color.lerp(color, Colors.black, 0.45),
        ),
      ),
    );
  }
}

/// Compact rounded dropdown for the filter rows.
class PillDropdown<T> extends StatelessWidget {
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const PillDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.only(left: 14, right: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          borderRadius: BorderRadius.circular(12),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
          style: GoogleFonts.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
          items: [
            for (final option in options.entries)
              DropdownMenuItem(value: option.key, child: Text(option.value)),
          ],
          // A null value is a real choice here ("All ...").
          onChanged: (v) => onChanged(v as T),
        ),
      ),
    );
  }
}

const Map<String?, String> platformOptions = {
  null: 'All platforms',
  'web': 'Website',
  'app': 'Mobile app',
  'both': 'Web & App',
};

/// Search box used above the lists.
class SearchBox extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  const SearchBox({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: GoogleFonts.inter(fontSize: 14),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.inter(
            fontSize: 13.5,
            color: AppColors.textSecondary,
          ),
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          suffixIcon: ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
          fillColor: Colors.white,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}

/// Cloudinary photos can be several MB. Ask for a copy of the size that is
/// shown; addresses of other hosts are returned unchanged.
String thumbnailUrl(String url, int size) {
  const marker = '/image/upload/';
  final at = url.indexOf(marker);
  if (at < 0 || !url.contains('res.cloudinary.com')) return url;
  final split = at + marker.length;
  return '${url.substring(0, split)}c_fill,w_$size,h_$size,q_auto/'
      '${url.substring(split)}';
}

class Thumbnail extends StatelessWidget {
  final String? url;
  final double size;
  const Thumbnail(this.url, {super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final empty = Container(
      width: size,
      height: size,
      color: AppColors.background,
      child: Icon(
        Icons.image_outlined,
        size: size * 0.42,
        color: AppColors.textSecondary,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: (url ?? '').isEmpty
          ? empty
          : CachedNetworkImage(
              imageUrl: thumbnailUrl(url!, (size * 2).round()),
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholder: (_, _) => Container(
                width: size,
                height: size,
                color: AppColors.background,
              ),
              errorWidget: (_, _, _) => empty,
            ),
    );
  }
}

/// Large pop-up with a title and a close button. It nearly fills a phone
/// screen and keeps to [width] on larger ones.
class AdminDialog extends StatelessWidget {
  final String title;
  final String subtitle;
  final double width;
  final Widget child;

  const AdminDialog({
    super.key,
    required this.title,
    required this.subtitle,
    this.width = 860,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final phone = size.width < 700;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.all(phone ? 10 : 32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: width,
        height: phone ? size.height : 720,
        padding: EdgeInsets.all(phone ? 14 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: phone ? 18 : 21,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Centred message for an empty list or a failed load.
class ListMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? detail;
  const ListMessage({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
  });

  const ListMessage.error({super.key})
    : icon = Icons.cloud_off_rounded,
      title = 'Could not load this list',
      detail = 'Check your connection, then reload the page.';

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            if (detail != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  detail!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Buttons that switch between a few choices, such as a time range.
class ChoicePills<T> extends StatelessWidget {
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  const ChoicePills({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options.entries)
            Semantics(
              button: true,
              selected: option.key == value,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(option.key),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: option.key == value ? AppColors.primary : null,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      option.value,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: option.key == value
                            ? Colors.white
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
