import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/widgets/liquid_glass_box.dart';
import '../../../../core/config/app_config.dart';

class MapLayersSheet extends StatefulWidget {
  const MapLayersSheet({
    super.key,
    required this.showVolcanoes,
    required this.showEarthquakes,
    required this.showAssembly,
    required this.enabledWmsIds,
    required this.onChanged,
  });

  final bool showVolcanoes;
  final bool showEarthquakes;
  final bool showAssembly;
  final Set<String> enabledWmsIds;
  final void Function({
    required bool showVolcanoes,
    required bool showEarthquakes,
    required bool showAssembly,
    required Set<String> enabledWmsIds,
  }) onChanged;

  @override
  State<MapLayersSheet> createState() => _MapLayersSheetState();
}

class _MapLayersSheetState extends State<MapLayersSheet> {
  late bool _showVolcanoes = widget.showVolcanoes;
  late bool _showEarthquakes = widget.showEarthquakes;
  late bool _showAssembly = widget.showAssembly;
  late final Set<String> _enabledWmsIds = Set<String>.from(widget.enabledWmsIds);

  void _emit() {
    widget.onChanged(
      showVolcanoes: _showVolcanoes,
      showEarthquakes: _showEarthquakes,
      showAssembly: _showAssembly,
      enabledWmsIds: _enabledWmsIds,
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = CuakColors.mutedFor(context);

    return LiquidGlassBox(
      variant: LiquidGlassVariant.panel,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Layer Peta MAGMA & Geohazard',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Basemap CARTO Positron & WMS langsung PVMBG (sama dengan Web Console).',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              value: _showVolcanoes,
              title: const Text('Gunung Api Aktif (MAGMA)'),
              secondary: Icon(
                Icons.volcano_rounded,
                color: CuakColors.siagaFor(context),
              ),
              onChanged: (v) {
                setState(() => _showVolcanoes = v);
                _emit();
              },
            ),
            SwitchListTile(
              value: _showEarthquakes,
              title: const Text('Episenter Gempa Terkini'),
              secondary: Icon(
                Icons.waves_rounded,
                color: CuakColors.warnFor(context),
              ),
              onChanged: (v) {
                setState(() => _showEarthquakes = v);
                _emit();
              },
            ),
            SwitchListTile(
              value: _showAssembly,
              title: const Text('Titik Kumpul Keluarga'),
              secondary: Icon(
                Icons.flag_rounded,
                color: CuakColors.safeFor(context),
              ),
              onChanged: (v) {
                setState(() => _showAssembly = v);
                _emit();
              },
            ),
            const Divider(),
            ...kVsiWmsCatalog.map(
              (spec) => SwitchListTile(
                value: _enabledWmsIds.contains(spec.id),
                title: Text(spec.label, style: const TextStyle(fontSize: 13.5)),
                subtitle: Text(
                  'WMS: ${spec.qualifiedName}',
                  style: AppTheme.monoStyle(fontSize: 11, color: muted),
                ),
                onChanged: (v) {
                  setState(() {
                    if (v) {
                      _enabledWmsIds.add(spec.id);
                    } else {
                      _enabledWmsIds.remove(spec.id);
                    }
                  });
                  _emit();
                },
              ),
            ),
          ],
        ),
      ),
        ),
      ),
    );
  }
}
