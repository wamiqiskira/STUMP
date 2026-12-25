import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/clinical_card.dart';
import '../../../shared/themes/app_typography.dart';
import '../domain/examination_dropdown_options.dart';

/// Collapsible inline clinical examination card with dropdowns for all General
/// and Prosthetic/Orthotic categories right inside the main measurements workflow.
class InlineExaminationCard extends StatelessWidget {
  const InlineExaminationCard({
    super.key,
    required this.domain,
    required this.isWide,
    required this.expanded,
    required this.onToggleExpanded,
    required this.generalFindings,
    required this.domainFindings,
    required this.onGeneralChanged,
    required this.onDomainChanged,
    required this.onOpenFullAssessment,
  });

  final String domain;
  final bool isWide;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final Map<String, String> generalFindings;
  final Map<String, String> domainFindings;
  final void Function(String key, String? value) onGeneralChanged;
  final void Function(String key, String? value) onDomainChanged;
  final VoidCallback onOpenFullAssessment;

  int get _filledCount =>
      generalFindings.values.where((v) => v.trim().isNotEmpty).length +
      domainFindings.values.where((v) => v.trim().isNotEmpty).length;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String domainLabel =
        domain == 'orthotics'
            ? 'Orthotic examination'
            : 'Prosthetic examination';
    final List<ExaminationDropdownOption> domainSpecs =
        ExaminationDropdownOptions.forDomain(domain);

    return ClinicalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onToggleExpanded,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.fact_check_outlined,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Clinical examination',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _filledCount == 0
                              ? 'Dropdowns for general & $domain findings'
                              : '$_filledCount category finding(s) selected',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...<Widget>[
            const Divider(height: 20),
            Text(
              'General examination',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 10),
            _buildDropdownGrid(
              specs: ExaminationDropdownOptions.general,
              values: generalFindings,
              onChanged: onGeneralChanged,
              keyPrefix: 'exam_gen',
            ),
            const Divider(height: 24),
            Text(
              domainLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 10),
            _buildDropdownGrid(
              specs: domainSpecs,
              values: domainFindings,
              onChanged: onDomainChanged,
              keyPrefix: 'exam_dom',
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onOpenFullAssessment,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Open full detailed assessment'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDropdownGrid({
    required List<ExaminationDropdownOption> specs,
    required Map<String, String> values,
    required void Function(String key, String? value) onChanged,
    required String keyPrefix,
  }) {
    final List<Widget> items =
        specs.map((ExaminationDropdownOption spec) {
          final String? currentRaw = values[spec.key];
          final String? currentVal =
              (currentRaw == null || currentRaw.trim().isEmpty)
                  ? null
                  : currentRaw.trim();
          final List<String> menuOptions = <String>[
            ...spec.options,
            if (currentVal != null && !spec.options.contains(currentVal))
              currentVal,
          ];
          return DropdownButtonFormField<String?>(
            key: ValueKey<String>('${keyPrefix}_${spec.key}'),
            isExpanded: true,
            initialValue: currentVal,
            decoration: InputDecoration(
              labelText: spec.label,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
            ),
            items: <DropdownMenuItem<String?>>[
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('- Not assessed -'),
              ),
              ...menuOptions.map(
                (String opt) => DropdownMenuItem<String?>(
                  value: opt,
                  child: Text(opt, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: (String? v) => onChanged(spec.key, v),
          );
        }).toList();

    if (!isWide) {
      return Column(
        children: <Widget>[
          for (int i = 0; i < items.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 10),
            items[i],
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        const double gap = 10;
        final double w = (c.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children:
              items
                  .map((Widget field) => SizedBox(width: w, child: field))
                  .toList(),
        );
      },
    );
  }
}
