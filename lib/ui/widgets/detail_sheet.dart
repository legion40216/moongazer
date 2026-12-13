import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The draggable bottom sheet that the detail views open in.
Future<void> showDetailSheet(BuildContext context, Widget child) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .7,
      minChildSize: .4,
      maxChildSize: .95,
      builder: (context, controller) =>
          SingleChildScrollView(controller: controller, child: child),
    ),
  );
}

/// A detail sheet's content, under its drag handle.
class DetailSheetBody extends StatelessWidget {
  final List<Widget> children;

  const DetailSheetBody({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textDim.withValues(alpha: .5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class SheetSectionTitle extends StatelessWidget {
  final String text;
  const SheetSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(
          text.toUpperCase(),
          style: AppTextStyles.label(size: 10).copyWith(
            color: AppColors.textDim,
            letterSpacing: 1.3,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// A paragraph in a detail sheet.
class SheetText extends StatelessWidget {
  final String text;
  const SheetText(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppTextStyles.label(size: 12).copyWith(height: 1.45));
}

/// A bottom sheet only as tall as its content, for menus and settings.
Future<void> showCompactSheet(BuildContext context, Widget child) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => SingleChildScrollView(child: child),
  );
}
