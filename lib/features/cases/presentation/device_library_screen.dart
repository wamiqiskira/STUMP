import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import 'case_providers.dart';

/// Configurable Prosthetics & Orthotics device classification library (Part 7).
class DeviceLibraryScreen extends ConsumerStatefulWidget {
  const DeviceLibraryScreen({super.key});

  @override
  ConsumerState<DeviceLibraryScreen> createState() =>
      _DeviceLibraryScreenState();
}

class _DeviceLibraryScreenState extends ConsumerState<DeviceLibraryScreen> {
  String _domainFilter = 'all';

  Future<void> _showAddCategoryDialog() async {
    final TextEditingController nameCtrl = TextEditingController();
    String domain = 'orthotics';
    String region = AnatomicalRegion.lowerLimb.value;

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setLocal) {
            return AlertDialog(
              title: const Text('Add custom category'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Category name',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: domain,
                    decoration: const InputDecoration(labelText: 'Domain'),
                    items:
                        DeviceDomain.values
                            .map(
                              (d) => DropdownMenuItem<String>(
                                value: d.value,
                                child: Text(d.label),
                              ),
                            )
                            .toList(),
                    onChanged: (String? v) {
                      if (v != null) setLocal(() => domain = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: region,
                    decoration: const InputDecoration(labelText: 'Region'),
                    items:
                        AnatomicalRegion.values
                            .map(
                              (r) => DropdownMenuItem<String>(
                                value: r.value,
                                child: Text(r.label),
                              ),
                            )
                            .toList(),
                    onChanged: (String? v) {
                      if (v != null) setLocal(() => region = v);
                    },
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    final String name = nameCtrl.text.trim();
    nameCtrl.dispose();
    if (saved == true && name.isNotEmpty) {
      await ref
          .read(caseRepositoryProvider)
          .createCustomCategory(
            domain: domain,
            anatomicalRegion: region,
            name: name,
          );
    }
  }

  Future<void> _showAddDeviceDialog(DeviceCategory category) async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController codeCtrl = TextEditingController();
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text('Add device to ${category.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Device name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: codeCtrl,
                decoration: const InputDecoration(labelText: 'Code (optional)'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add device'),
            ),
          ],
        );
      },
    );
    final String name = nameCtrl.text.trim();
    final String code = codeCtrl.text.trim();
    nameCtrl.dispose();
    codeCtrl.dispose();
    if (saved == true && name.isNotEmpty) {
      await ref
          .read(caseRepositoryProvider)
          .createCustomDevice(
            categoryId: category.id,
            name: name,
            code: code.isEmpty ? null : code,
          );
    }
  }

  Future<void> _toggleDeviceActive(Device device) async {
    await ref
        .read(caseRepositoryProvider)
        .updateDevice(
          deviceId: device.id,
          name: device.name,
          description: device.description,
          isActive: !device.isActive,
        );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<DeviceCategory>> catsAsync = ref.watch(
      deviceCategoriesProvider(true),
    );
    final AsyncValue<List<Device>> devsAsync = ref.watch(
      allDevicesProvider(true),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Device library'),
        leading: IconButton(
          tooltip: 'Back to cases',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/cases'),
        ),
        actions: <Widget>[
          TextButton.icon(
            onPressed: () => unawaited(_showAddCategoryDialog()),
            icon: const Icon(Icons.create_new_folder_outlined, size: 18),
            label: const Text('Add category'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ClinicalCard(
                    backgroundColor: AppColors.statusInfo.withValues(
                      alpha: 0.06,
                    ),
                    borderColor: AppColors.statusInfo.withValues(alpha: 0.3),
                    child: const Text(
                      'Existing patient cases preserve their original device '
                      'snapshot even if a category or device is later edited '
                      'or deactivated.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _domainFilter == 'all',
                        onSelected:
                            (_) => setState(() => _domainFilter = 'all'),
                      ),
                      ChoiceChip(
                        label: const Text('Prosthetics'),
                        selected: _domainFilter == 'prosthetics',
                        onSelected:
                            (_) =>
                                setState(() => _domainFilter = 'prosthetics'),
                      ),
                      ChoiceChip(
                        label: const Text('Orthotics'),
                        selected: _domainFilter == 'orthotics',
                        onSelected:
                            (_) => setState(() => _domainFilter = 'orthotics'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (catsAsync.isLoading || devsAsync.isLoading)
                    const ClinicalLoadingState(label: 'Loading catalog...')
                  else
                    ...() {
                      final List<DeviceCategory> cats =
                          (catsAsync.valueOrNull ?? const <DeviceCategory>[])
                              .where(
                                (c) =>
                                    _domainFilter == 'all' ||
                                    c.domain == _domainFilter,
                              )
                              .toList();
                      final List<Device> devs =
                          devsAsync.valueOrNull ?? const <Device>[];
                      return cats.map((DeviceCategory cat) {
                        final List<Device> catDevs =
                            devs.where((d) => d.categoryId == cat.id).toList();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: ClinicalCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              childrenPadding: const EdgeInsets.only(bottom: 8),
                              shape: const Border(),
                              title: Text(
                                cat.name,
                                style: theme.textTheme.titleMedium,
                              ),
                              subtitle: Text(
                                '${cat.domain == 'prosthetics' ? 'Prosthetics' : 'Orthotics'} • ${catDevs.length} devices',
                                style: theme.textTheme.bodySmall,
                              ),
                              trailing: IconButton(
                                tooltip: 'Add device',
                                icon: const Icon(
                                  Icons.add_circle_outline_rounded,
                                ),
                                onPressed:
                                    () => unawaited(_showAddDeviceDialog(cat)),
                              ),
                              children:
                                  catDevs.map((Device d) {
                                    return ListTile(
                                      dense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                      title: Text(
                                        d.name,
                                        style: theme.textTheme.bodyLarge
                                            ?.copyWith(
                                              decoration:
                                                  d.isActive
                                                      ? null
                                                      : TextDecoration
                                                          .lineThrough,
                                            ),
                                      ),
                                      subtitle: Text(d.code),
                                      trailing: Switch.adaptive(
                                        value: d.isActive,
                                        onChanged:
                                            (_) => unawaited(
                                              _toggleDeviceActive(d),
                                            ),
                                      ),
                                    );
                                  }).toList(),
                            ),
                          ),
                        );
                      }).toList();
                    }(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
