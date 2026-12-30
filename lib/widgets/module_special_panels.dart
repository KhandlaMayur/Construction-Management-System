import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/dashboard_data.dart';
import '../providers/app_provider.dart';
import '../services/material_estimator.dart';
import '../theme/app_theme.dart';
import 'buildpro_widgets.dart';

class MaterialEstimatorPanel extends StatefulWidget {
  const MaterialEstimatorPanel({super.key, this.onSaved});

  final VoidCallback? onSaved;

  @override
  State<MaterialEstimatorPanel> createState() => _MaterialEstimatorPanelState();
}

class _MaterialEstimatorPanelState extends State<MaterialEstimatorPanel> {
  StructureType _type = StructureType.slab;
  final _length = TextEditingController(text: '10');
  final _width = TextEditingController(text: '6');
  final _height = TextEditingController(text: '0.15');
  bool _saving = false;

  @override
  void dispose() {
    _length.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  double _val(TextEditingController c) =>
      double.tryParse(c.text.trim()) ?? 0.0;

  MaterialEstimate get _estimate => MaterialEstimator.calculate(
    type: _type,
    lengthMeters: _val(_length),
    widthMeters: _val(_width),
    heightMeters: _val(_height),
  );

  String _formatSummary(MaterialEstimate est) {
    final lines = <String>[
      'BuildPro Material Estimate',
      'Structure: ${est.structureType.label} (${est.structureType.ratioLabel})',
      'Dimensions: ${_length.text}m × ${_width.text}m × ${_height.text}m',
      'Volume: ${est.volumeCubicMeters.toStringAsFixed(2)} m³',
      'Cement: ${est.cementBags} bags (50 kg)',
      'Sand: ${est.sandCubicFeet.toStringAsFixed(1)} cft',
    ];
    if (est.aggregateCubicFeet > 0) {
      lines.add('Aggregate: ${est.aggregateCubicFeet.toStringAsFixed(1)} cft');
    }
    if (est.bricks > 0) {
      lines.add('Bricks: ${est.bricks} nos (incl. 5% wastage)');
    }
    if (est.steelKg > 0) {
      lines.add('Estimated Steel: ${est.steelKg.toStringAsFixed(0)} kg');
    }
    lines.add('Water: ~${est.estimatedWaterLitres} L');
    lines.add('Note: Indicative estimate only. Confirm with site engineer.');
    return lines.join('\n');
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _formatSummary(_estimate)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Material estimate copied to clipboard.')),
    );
  }

  Future<void> _save() async {
    final app = context.read<AppProvider>();
    if (!app.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in to save estimates to your BuildPro server.'),
        ),
      );
      return;
    }
    final est = _estimate;
    setState(() => _saving = true);
    final ok = await app.createModuleRecord('suggestions', {
      'title': '${est.structureType.label} estimate',
      'Structure type': est.structureType.label,
      'Length (m)': _length.text.trim(),
      'Width (m)': _width.text.trim(),
      'Height (m)': _height.text.trim(),
      'Cement bags': '${est.cementBags}',
      'Sand (cft)': est.sandCubicFeet.toStringAsFixed(1),
      'Aggregate (cft)': est.aggregateCubicFeet.toStringAsFixed(1),
      'Bricks': '${est.bricks}',
      'Status': 'Estimated',
    });
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Estimate saved to server.'
              : app.error ?? 'Could not save estimate.',
        ),
      ),
    );
    if (ok) widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final est = _estimate;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                IconTile(
                  icon: Icons.calculate_rounded,
                  color: Color(0xFF5878D1),
                  size: 38,
                ),
                SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Interactive Quantity Estimator',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'Updates live as you change dimensions',
                        style: TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<StructureType>(
              initialValue: _type,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Structure type'),
              items: StructureType.values
                  .map(
                    (type) => DropdownMenuItem(
                      value: type,
                      child: Text(
                        '${type.label} · ${type.ratioLabel}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _type = value;
                  if (value == StructureType.plaster) {
                    _height.text = '0.012';
                  } else if (value == StructureType.brickWall9) {
                    _height.text = '3.0';
                    _width.text = '0.23';
                  } else if (value == StructureType.brickWall45) {
                    _height.text = '3.0';
                    _width.text = '0.115';
                  } else {
                    _height.text = '0.15';
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _length,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Length (m)'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    controller: _width,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _type == StructureType.plaster
                          ? 'Height (m)'
                          : 'Width (m)',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    controller: _height,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _type == StructureType.plaster
                          ? 'Thick (m)'
                          : 'Height (m)',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 9,
              crossAxisSpacing: 9,
              childAspectRatio: 2.1,
              children: [
                _ResultTile(
                  label: 'Cement (50kg)',
                  value: '${est.cementBags} bags',
                  color: const Color(0xFF5878D1),
                ),
                _ResultTile(
                  label: 'Sand',
                  value: '${est.sandCubicFeet.toStringAsFixed(1)} cft',
                  color: AppColors.orange,
                ),
                if (est.aggregateCubicFeet > 0)
                  _ResultTile(
                    label: 'Aggregate',
                    value: '${est.aggregateCubicFeet.toStringAsFixed(1)} cft',
                    color: AppColors.green,
                  ),
                if (est.bricks > 0)
                  _ResultTile(
                    label: 'Bricks (+5%)',
                    value: '${est.bricks} nos',
                    color: const Color(0xFFDB7050),
                  ),
                if (est.steelKg > 0)
                  _ResultTile(
                    label: 'Est. Steel',
                    value: '${est.steelKg.toStringAsFixed(0)} kg',
                    color: const Color(0xFF7B61C9),
                  ),
                _ResultTile(
                  label: 'Water (approx.)',
                  value: '${est.estimatedWaterLitres} L',
                  color: const Color(0xFF13A7A0),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _copy,
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('Copy'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? Colors.white : AppColors.navy,
                      side: BorderSide(color: Theme.of(context).dividerColor),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_outlined, size: 17),
                    label: const Text('Save'),
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark
                          ? AppColors.orange
                          : AppColors.navy,
                      foregroundColor: isDark ? AppColors.navy : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class SiteMapPanel extends StatefulWidget {
  const SiteMapPanel({super.key, required this.sites, required this.hasKey});

  final List<Site> sites;
  final bool hasKey;

  @override
  State<SiteMapPanel> createState() => _SiteMapPanelState();
}

class _SiteMapPanelState extends State<SiteMapPanel> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final sites = widget.sites;
    final activeSite = sites.isNotEmpty
        ? sites[_selected.clamp(0, sites.length - 1)]
        : null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 210,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _MapGridPainter(isDark: isDark)),
                ),
                for (var i = 0; i < sites.length; i++)
                  _PositionedPin(
                    index: i,
                    total: sites.length,
                    selected: i == _selected,
                    site: sites[i],
                    onTap: () => setState(() => _selected = i),
                  ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.navy.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.hasKey
                              ? Icons.satellite_alt_rounded
                              : Icons.key_outlined,
                          size: 13,
                          color: AppColors.orange,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          widget.hasKey
                              ? 'TomTom key configured'
                              : 'Add TOMTOM_API_KEY for live tiles',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (activeSite != null)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const IconTile(
                    icon: Icons.location_on_rounded,
                    color: Color(0xFF339C77),
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeSite.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          activeSite.location.isEmpty
                              ? 'Coordinates saved'
                              : activeSite.location,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                          ),
                        ),
                        if (activeSite.latitude != null &&
                            activeSite.longitude != null)
                          Text(
                            '${activeSite.latitude!.toStringAsFixed(4)}, ${activeSite.longitude!.toStringAsFixed(4)}',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 10,
                            ),
                          ),
                      ],
                    ),
                  ),
                  StatusChip(label: activeSite.status),
                ],
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Add project sites or site pins to see them on the map.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

class _PositionedPin extends StatelessWidget {
  const _PositionedPin({
    required this.index,
    required this.total,
    required this.selected,
    required this.site,
    required this.onTap,
  });

  final int index;
  final int total;
  final bool selected;
  final Site site;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final angle = (index / math.max(1, total)) * math.pi * 1.4 - 0.5;
    final alignX = total == 1 ? 0.0 : (math.cos(angle) * 0.58).clamp(-0.7, 0.7);
    final alignY = total == 1 ? 0.0 : (math.sin(angle) * 0.45).clamp(-0.4, 0.55);
    return Align(
      alignment: Alignment(alignX, alignY),
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? AppColors.orange : AppColors.navy,
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 6),
                ],
              ),
              child: Text(
                site.name.split(' ').first,
                style: TextStyle(
                  color: selected ? AppColors.navy : Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Icon(
              Icons.location_on_rounded,
              color: selected ? AppColors.orange : const Color(0xFF339C77),
              size: selected ? 32 : 26,
            ),
          ],
        ),
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  const _MapGridPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..color = isDark ? const Color(0xFF142031) : const Color(0xFFE7EEF2);
    canvas.drawRect(Offset.zero & size, bg);

    final grid = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final road = Paint()
      ..color = isDark
          ? const Color(0xFF283A52)
          : Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(0, size.height * 0.62),
      Offset(size.width, size.height * 0.34),
      road,
    );
    canvas.drawLine(
      Offset(size.width * 0.25, 0),
      Offset(size.width * 0.68, size.height),
      road,
    );
  }

  @override
  bool shouldRepaint(covariant _MapGridPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class DocumentGeneratorSheet extends StatefulWidget {
  const DocumentGeneratorSheet({super.key, this.contractorName = 'Contractor'});

  final String contractorName;

  @override
  State<DocumentGeneratorSheet> createState() => _DocumentGeneratorSheetState();
}

class _DocumentGeneratorSheetState extends State<DocumentGeneratorSheet> {
  String _docType = 'Quotation';
  final _client = TextEditingController(text: 'Mehta Developers');
  final _item = TextEditingController(text: 'RCC Slab Casting');
  final _qty = TextEditingController(text: '1200');
  final _rate = TextEditingController(text: '280');
  bool _includeGst = true;

  @override
  void dispose() {
    _client.dispose();
    _item.dispose();
    _qty.dispose();
    _rate.dispose();
    super.dispose();
  }

  double get _subtotal =>
      (double.tryParse(_qty.text) ?? 0) * (double.tryParse(_rate.text) ?? 0);
  double get _gst => _includeGst ? _subtotal * 0.18 : 0;
  double get _total => _subtotal + _gst;

  String get _documentText {
    final now = DateTime.now().toIso8601String().split('T').first;
    return [
      '========================================',
      'BUILDPRO — ${_docType.toUpperCase()}',
      '========================================',
      'Date: $now',
      'Contractor: ${widget.contractorName}',
      'Client: ${_client.text.trim()}',
      '----------------------------------------',
      'Item: ${_item.text.trim()}',
      'Quantity: ${_qty.text.trim()}',
      'Rate: ₹${_rate.text.trim()}',
      'Subtotal: ₹${_subtotal.toStringAsFixed(2)}',
      if (_includeGst) 'GST (18%): ₹${_gst.toStringAsFixed(2)}',
      'TOTAL: ₹${_total.toStringAsFixed(2)}',
      '========================================',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quick Quotation / Bill Generator',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Generate and copy a clean TXT summary. Connect PDF/DOCX engine on backend for formatted files.',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _docType,
              decoration: const InputDecoration(labelText: 'Document type'),
              items: const ['Estimate', 'Quotation', 'Invoice', 'Final Bill']
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => setState(() => _docType = v ?? _docType),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _client,
              decoration: const InputDecoration(labelText: 'Client name'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _item,
              decoration: const InputDecoration(labelText: 'Line item'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qty,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Quantity'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Rate (₹)'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Include 18% GST',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              value: _includeGst,
              activeTrackColor: AppColors.orange,
              onChanged: (v) => setState(() => _includeGst = v),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBg : AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: SelectableText(
                _documentText,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _documentText));
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Document text copied to clipboard.'),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy TXT Document'),
                style: FilledButton.styleFrom(
                  backgroundColor: isDark ? AppColors.orange : AppColors.navy,
                  foregroundColor: isDark ? AppColors.navy : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
