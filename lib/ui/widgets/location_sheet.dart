import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/cities.dart';
import '../../core/models/geo_location.dart';
import '../../core/models/hemisphere.dart';
import '../../providers/providers.dart';
import '../theme/app_theme.dart';

/// Bottom sheet for choosing where moonrise/moonset are calculated.
Future<void> showLocationSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => const _LocationSheet(),
  );
}

class _LocationSheet extends ConsumerStatefulWidget {
  const _LocationSheet();

  @override
  ConsumerState<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends ConsumerState<_LocationSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final locState = ref.watch(locationProvider);
    final settings = ref.watch(settingsProvider);
    final current = locState.location;
    final results = searchCities(_query);
    final height = MediaQuery.of(context).size.height * 0.85;
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('LOCATION', style: AppTextStyles.heading(size: 13)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                current == null
                    ? 'Used for moonrise and moonset times.'
                    : 'Current: ${current.source == LocationSource.gps ? current.coordinateLabel : current.name}',
                style: AppTextStyles.label(size: 12),
              ),
            ),
            const SizedBox(height: 12),

            // ── GPS ────────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: locState.isLoading
                      ? null
                      : () => ref.read(locationProvider.notifier).useGps(),
                  icon: locState.isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location, size: 18),
                  label: Text(
                    locState.isLoading
                        ? 'Finding you…'
                        : 'Use my location (GPS)',
                    style: AppTextStyles.value(size: 13),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: AppColors.accentDim),
                  ),
                ),
              ),
            ),
            if (locState.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  locState.error!,
                  style: AppTextStyles.label(size: 12)
                      .copyWith(color: Colors.orangeAccent),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                'Only an approximate position is requested, and it never '
                'leaves your device.',
                style: AppTextStyles.label(size: 10),
              ),
            ),

            // ── Hemisphere ─────────────────────────────────────────────────
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Moon orientation',
                  style: AppTextStyles.label(size: 12)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final mode in HemisphereMode.values)
                    _OrientationChip(
                      label: mode == HemisphereMode.auto
                          ? 'Auto (from location)'
                          : mode == HemisphereMode.north
                              ? 'Northern'
                              : 'Southern',
                      selected: settings.hemisphereMode == mode,
                      onSelected: () => ref
                          .read(settingsProvider.notifier)
                          .setHemisphereMode(mode),
                    ),
                ],
              ),
            ),

            // ── City search ────────────────────────────────────────────────
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                style: AppTextStyles.value(size: 13),
                decoration: InputDecoration(
                  hintText: 'Search city or country',
                  hintStyle: AppTextStyles.label(size: 13),
                  prefixIcon: const Icon(Icons.search, size: 20),
                  isDense: true,
                  enabledBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: AppColors.cardBorder),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: AppColors.accentDim),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: results.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('No matching city.',
                          style: AppTextStyles.label(size: 12)),
                    )
                  : ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final city = results[i];
                        final selected = current != null &&
                            current.source == LocationSource.manual &&
                            current.name == city.name &&
                            current.timeZoneName == city.timeZoneName;
                        return ListTile(
                          dense: true,
                          title: Text(city.label,
                              style: AppTextStyles.value(size: 13)),
                          trailing: selected
                              ? const Icon(Icons.check,
                                  color: AppColors.accent, size: 18)
                              : null,
                          onTap: () async {
                            await ref
                                .read(locationProvider.notifier)
                                .useCity(city);
                            if (context.mounted) Navigator.of(context).pop();
                          },
                        );
                      },
                    ),
            ),
            if (current != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: TextButton(
                  onPressed: () async {
                    await ref.read(locationProvider.notifier).clear();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text('Clear location',
                      style: AppTextStyles.label(size: 12)
                          .copyWith(color: Colors.orangeAccent)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A choice chip whose selected state is unmistakable: green outline, tinted
/// fill, bold label and a green check. Unselected chips are quiet on purpose.
class _OrientationChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  const _OrientationChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: AppTextStyles.label(size: 12).copyWith(
          color: selected ? AppColors.textPrimary : AppColors.textSecondary,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: true,
      checkmarkColor: AppColors.accent,
      backgroundColor: Colors.transparent,
      selectedColor: AppColors.accent.withValues(alpha: .18),
      side: BorderSide(
        color: selected ? AppColors.accent : AppColors.textDim,
        width: selected ? 1.5 : 1,
      ),
    );
  }
}
