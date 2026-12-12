import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Clean Architecture Import Boundaries', () {
    final featuresDir = Directory('lib/features');

    List<File> collectFeatureLayerFiles(String layer) {
      if (!featuresDir.existsSync()) return const [];
      final files = <File>[];
      for (final entity in featuresDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          final normalized = entity.path.replaceAll('\\', '/');
          if (normalized.contains('/$layer/')) {
            files.add(entity);
          }
        }
      }
      return files;
    }

    List<String> extractImports(File file) {
      final lines = file.readAsLinesSync();
      return lines
          .map((l) => l.trim())
          .where((l) => l.startsWith('import '))
          .toList();
    }

    test('domain/ layer is 100% pure Dart without Flutter, plugins, data/, or presentation/', () {
      final domainFiles = collectFeatureLayerFiles('domain');
      expect(domainFiles, isNotEmpty);

      final forbidden = [
        'package:flutter',
        'package:flutter_riverpod',
        'package:dio',
        'package:shared_preferences',
        'package:latlong2',
        'package:geolocator',
        'package:connectivity_plus',
        'package:firebase_',
        '/data/',
        '/presentation/',
      ];

      final violations = <String>[];
      for (final file in domainFiles) {
        for (final imp in extractImports(file)) {
          for (final pattern in forbidden) {
            if (imp.contains(pattern)) {
              violations.add('${file.path}: $imp (matched $pattern)');
            }
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('data/ layer does not import Flutter widgets, Riverpod, or presentation/', () {
      final dataFiles = collectFeatureLayerFiles('data');
      expect(dataFiles, isNotEmpty);

      final forbidden = [
        'package:flutter/material.dart',
        'package:flutter/widgets.dart',
        'package:flutter_riverpod',
        '/presentation/',
      ];

      final violations = <String>[];
      for (final file in dataFiles) {
        for (final imp in extractImports(file)) {
          for (final pattern in forbidden) {
            if (imp.contains(pattern)) {
              violations.add('${file.path}: $imp (matched $pattern)');
            }
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('presentation/ layer does not import data/ or storage/HTTP/platform plugins directly', () {
      final presentationFiles = collectFeatureLayerFiles('presentation');
      expect(presentationFiles, isNotEmpty);

      final forbidden = [
        '/data/',
        'package:dio',
        'package:shared_preferences',
        'package:connectivity_plus',
        'package:geolocator',
        'package:battery_plus',
        'package:firebase_',
        'package:flutter_local_notifications',
      ];

      final violations = <String>[];
      for (final file in presentationFiles) {
        for (final imp in extractImports(file)) {
          for (final pattern in forbidden) {
            if (imp.contains(pattern)) {
              violations.add('${file.path}: $imp (matched $pattern)');
            }
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });
  });
}
