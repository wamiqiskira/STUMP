import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/clinical_constants.dart';
import '../../../core/widgets/clinical_card.dart';
import '../../../core/widgets/clinical_empty_state.dart';
import '../../../core/widgets/clinical_error_state.dart';
import '../../../core/widgets/clinical_loading_state.dart';
import '../../../database/daos/cases_dao.dart';
import '../../../database/database.dart';
import '../../../shared/themes/app_colors.dart';
import '../../../shared/themes/app_typography.dart';
import '../../cases/presentation/case_providers.dart';
import '../domain/photo_models.dart';
import 'media_providers.dart';

/// Categorized clinical photograph gallery for a case (Part 14.1 & 14.3).
class PhotoGalleryScreen extends ConsumerStatefulWidget {
  const PhotoGalleryScreen({super.key, required this.caseId});

  final String caseId;

  @override
  ConsumerState<PhotoGalleryScreen> createState() => _PhotoGalleryScreenState();
}

class _PhotoGalleryScreenState extends ConsumerState<PhotoGalleryScreen> {
  final ImagePicker _picker = ImagePicker();
  PhotoCategory? _filterCategory;
  bool _isBusy = false;

  Future<void> _captureOrImport({
    required CaseListItem caseItem,
    required ImageSource source,
    CameraDevice preferredCamera = CameraDevice.rear,
  }) async {
    if (_isBusy) return;
    final PhotoCategory? selectedCategory = await showDialog<PhotoCategory>(
      context: context,
      builder:
          (BuildContext ctx) =>
              const _PhotoCategoryDialog(initial: PhotoCategory.anterior),
    );
    if (selectedCategory == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        preferredCameraDevice: preferredCamera,
        imageQuality: 88,
        maxWidth: 2400,
        maxHeight: 2400,
      );
      if (file == null || !mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      final Photograph saved = await ref
          .read(mediaRepositoryProvider)
          .captureAndSavePhoto(
            patientId: caseItem.patient.id,
            caseId: caseItem.clinicalCase.id,
            category: selectedCategory,
            bytes: bytes,
            filename: file.name,
            anatomicalRegion: caseItem.clinicalCase.anatomicalRegion,
            laterality: caseItem.clinicalCase.laterality,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saved ${PhotoCategory.fromValue(saved.category).label} photo offline',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not capture photo: $e')));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _confirmArchive(Photograph photo) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder:
          (BuildContext ctx) => AlertDialog(
            title: const Text('Archive photograph?'),
            content: const Text(
              'The photograph will be archived (soft-deleted) while preserving '
              'the audit history and any linked annotation records.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Archive'),
              ),
            ],
          ),
    );
    if (ok == true && mounted) {
      await ref.read(mediaRepositoryProvider).archivePhoto(photo.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<CaseListItem?> caseAsync = ref.watch(
      caseByIdProvider(widget.caseId),
    );
    final AsyncValue<List<Photograph>> photosAsync = ref.watch(
      casePhotosProvider(widget.caseId),
    );
    final DateFormat tsFmt = DateFormat('d MMM yyyy, HH:mm');

    return caseAsync.when(
      loading:
          () => Scaffold(
            appBar: AppBar(title: const Text('Clinical photographs')),
            body: const ClinicalLoadingState(label: 'Loading case...'),
          ),
      error:
          (Object err, _) => Scaffold(
            appBar: AppBar(title: const Text('Clinical photographs')),
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ClinicalErrorState(
                title: 'Could not load case',
                message: '$err',
              ),
            ),
          ),
      data: (CaseListItem? item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Clinical photographs')),
            body: Center(
              child: ClinicalEmptyState(
                icon: Icons.photo_library_outlined,
                title: 'Case not found',
                message: 'Return to cases to select a valid clinical record.',
                actionLabel: 'Back to cases',
                onAction: () => context.go('/cases'),
              ),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('Clinical photographs'),
                Text(
                  '${item.patient.fullName} • ${item.clinicalCase.jobNumber}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            leading: IconButton(
              tooltip: 'Back to case',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go('/cases/${widget.caseId}'),
            ),
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: <Widget>[
                FutureBuilder<PatientConsent?>(
                  future: ref
                      .read(mediaRepositoryProvider)
                      .getActivePhotographyConsent(item.patient.id),
                  builder: (
                    BuildContext context,
                    AsyncSnapshot<PatientConsent?> snap,
                  ) {
                    if (snap.connectionState == ConnectionState.waiting ||
                        snap.data != null) {
                      return const SizedBox.shrink();
                    }
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.statusWarning.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.statusWarning.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.privacy_tip_outlined,
                            color: AppColors.statusWarning,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Photography consent has not been recorded for '
                              'this patient. Obtain consent before clinical photography.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.statusWarning,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed:
                            _isBusy
                                ? null
                                : () => unawaited(
                                  _captureOrImport(
                                    caseItem: item,
                                    source: ImageSource.camera,
                                    preferredCamera: CameraDevice.rear,
                                  ),
                                ),
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Rear camera'),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            _isBusy
                                ? null
                                : () => unawaited(
                                  _captureOrImport(
                                    caseItem: item,
                                    source: ImageSource.camera,
                                    preferredCamera: CameraDevice.front,
                                  ),
                                ),
                        icon: const Icon(Icons.camera_front_outlined, size: 18),
                        label: const Text('Front camera'),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            _isBusy
                                ? null
                                : () => unawaited(
                                  _captureOrImport(
                                    caseItem: item,
                                    source: ImageSource.gallery,
                                  ),
                                ),
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 18,
                        ),
                        label: const Text('Import gallery'),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: const Text('All'),
                          selected: _filterCategory == null,
                          onSelected:
                              (_) => setState(() => _filterCategory = null),
                        ),
                      ),
                      ...PhotoCategory.values.map(
                        (PhotoCategory cat) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(cat.label),
                            selected: _filterCategory == cat,
                            onSelected:
                                (_) => setState(
                                  () =>
                                      _filterCategory =
                                          _filterCategory == cat ? null : cat,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: photosAsync.when(
                    loading:
                        () => const ClinicalLoadingState(
                          label: 'Loading photographs...',
                        ),
                    error:
                        (Object err, _) => Padding(
                          padding: const EdgeInsets.all(16),
                          child: ClinicalErrorState(
                            title: 'Could not load photographs',
                            message: '$err',
                          ),
                        ),
                    data: (List<Photograph> list) {
                      final List<Photograph> filtered =
                          _filterCategory == null
                              ? list
                              : list
                                  .where(
                                    (p) => p.category == _filterCategory!.value,
                                  )
                                  .toList();
                      if (filtered.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: ClinicalEmptyState(
                              icon: Icons.add_a_photo_outlined,
                              title: 'No clinical photographs yet',
                              message:
                                  'Originals are saved unmodified offline with '
                                  'SHA-256 checksums. Vector annotations are '
                                  'stored in separate editable layers.',
                              actionLabel: 'Import from gallery',
                              onAction:
                                  () => unawaited(
                                    _captureOrImport(
                                      caseItem: item,
                                      source: ImageSource.gallery,
                                    ),
                                  ),
                            ),
                          ),
                        );
                      }

                      final double w = MediaQuery.sizeOf(context).width;
                      final int cols =
                          w >= 1100
                              ? 4
                              : w >= 720
                              ? 3
                              : 2;

                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.85,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (BuildContext context, int index) {
                          final Photograph p = filtered[index];
                          final PhotoCategory cat = PhotoCategory.fromValue(
                            p.category,
                          );
                          final File? localFile =
                              p.localPath != null ? File(p.localPath!) : null;
                          final bool exists =
                              localFile != null && localFile.existsSync();
                          return ClinicalCard(
                            padding: EdgeInsets.zero,
                            onTap:
                                () => context.go(
                                  '/cases/${widget.caseId}/photos/${p.id}/annotate',
                                ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(12),
                                    ),
                                    child:
                                        exists
                                            ? Image.file(
                                              localFile,
                                              fit: BoxFit.cover,
                                              cacheWidth: 600,
                                            )
                                            : Container(
                                              color:
                                                  theme
                                                      .colorScheme
                                                      .surfaceContainerHighest,
                                              child: const Center(
                                                child: Icon(
                                                  Icons.image_outlined,
                                                  size: 40,
                                                ),
                                              ),
                                            ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              cat.label,
                                              style: theme.textTheme.titleSmall,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            tooltip: 'Archive photo',
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 18,
                                            ),
                                            onPressed:
                                                () => unawaited(
                                                  _confirmArchive(p),
                                                ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        tsFmt.format(p.capturedAt.toLocal()),
                                        style: theme.textTheme.bodySmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (p.sha256Checksum != null)
                                        Text(
                                          'SHA ${p.sha256Checksum!.substring(0, 8)} • ${p.laterality ?? Laterality.notApplicable.value}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                fontFeatures:
                                                    AppTypography
                                                        .tabularFigures,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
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
      },
    );
  }
}

class _PhotoCategoryDialog extends StatefulWidget {
  const _PhotoCategoryDialog({required this.initial});

  final PhotoCategory initial;

  @override
  State<_PhotoCategoryDialog> createState() => _PhotoCategoryDialogState();
}

class _PhotoCategoryDialogState extends State<_PhotoCategoryDialog> {
  late PhotoCategory _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Select photo category'),
      content: DropdownButtonFormField<PhotoCategory>(
        isExpanded: true,
        initialValue: _selected,
        decoration: const InputDecoration(labelText: 'Category'),
        items:
            PhotoCategory.values
                .map(
                  (PhotoCategory c) => DropdownMenuItem<PhotoCategory>(
                    value: c,
                    child: Text(c.label),
                  ),
                )
                .toList(),
        onChanged: (PhotoCategory? v) {
          if (v != null) setState(() => _selected = v);
        },
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
