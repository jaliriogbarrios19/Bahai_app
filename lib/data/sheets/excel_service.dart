import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/entities/grouping.dart';
import '../../../core/logging/app_logger.dart';

class ExcelService {
  final AppLogger _logger;

  ExcelService(this._logger);

  static const _headers = [
    'Fecha', 'Tipo', 'Sector', 'Ciclo', 'Nombre Visitado',
    'Condición', 'Hogar Nuevo', 'Oración', 'Campaña',
    'Maestros', 'Propósito', 'Personas Visitadas', 'Notas',
  ];

  static const _typeOptions = ['visit', 'community_life', 'campaign', 'other'];
  static const _conditionOptions = ['unknown', 'bahai', 'sympathizer', 'contact'];

  Future<String> generateTemplate({
    required String groupingName,
    List<Sector> sectors = const [],
    List<Cycle> cycles = const [],
  }) async {
    final xl = Excel.createExcel();
    final sheet = xl['Actividades'];
    sheet.rows.add(_headers.map((h) => TextCellValue(h) as Data?).toList());

    final info = xl['Info'];
    info.rows.add([TextCellValue('Agrupación: $groupingName') as Data?]);
    info.rows.add([TextCellValue('Sectores: ${sectors.map((s) => s.name).join(", ")}') as Data?]);
    info.rows.add([TextCellValue('Ciclos: ${cycles.map((c) => c.name).join(", ")}') as Data?]);

    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}/template_actividades.xlsx';
    await File(path).writeAsBytes(xl.encode()!);
    return path;
  }

  Future<String> exportActivities(List<Activity> activities, String groupingName) async {
    final xl = Excel.createExcel();
    final sheet = xl['Actividades'];
    sheet.rows.add(_headers.map((h) => TextCellValue(h) as Data?).toList());

    for (final a in activities) {
      sheet.rows.add([
        TextCellValue(a.date.toIso8601String().split('T')[0]) as Data?,
        TextCellValue(a.type) as Data?,
        TextCellValue(a.sector ?? '') as Data?,
        TextCellValue(a.cycle ?? '') as Data?,
        TextCellValue(a.visitedName ?? '') as Data?,
        TextCellValue(a.condition) as Data?,
        TextCellValue(a.isNewHome ? '1' : '0') as Data?,
        TextCellValue(a.prayerHeld ? '1' : '0') as Data?,
        TextCellValue(a.isExpansionCampaign ? '1' : '0') as Data?,
        TextCellValue(a.teachers.join(', ')) as Data?,
        TextCellValue(a.purpose ?? '') as Data?,
        TextCellValue(a.numPersons?.toString() ?? '') as Data?,
        TextCellValue(a.notes ?? '') as Data?,
      ]);
    }

    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}/export_$groupingName.xlsx';
    await File(path).writeAsBytes(xl.encode()!);
    _logger.i('Exported ${activities.length} activities to $path');
    return path;
  }

  Future<List<Map<String, dynamic>>> importActivities() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );
    if (result == null || result.files.isEmpty) return [];

    final file = File(result.files.single.path!);
    final bytes = await file.readAsBytes();
    final xl = Excel.decodeBytes(bytes);
    final sheet = xl.sheets.values.first;

    if (sheet.rows.isEmpty) throw Exception('El archivo está vacío');
    final headerRow = sheet.rows[0];
    for (var i = 0; i < _headers.length; i++) {
      final val = headerRow[i]?.value?.toString() ?? '';
      if (val != _headers[i]) {
        throw Exception('Columna esperada: "${_headers[i]}", encontrada: "$val"');
      }
    }

    final activities = <Map<String, dynamic>>[];
    for (var r = 1; r < sheet.rows.length; r++) {
      final row = sheet.rows[r];
      if (row.every((c) => c?.value == null)) continue;

      final type = _cellStr(row, 1);
      if (type.isNotEmpty && !_typeOptions.contains(type)) {
        throw Exception('Fila ${r + 1}: Tipo inválido "$type"');
      }
      final condition = _cellStr(row, 5);
      if (condition.isNotEmpty && !_conditionOptions.contains(condition)) {
        throw Exception('Fila ${r + 1}: Condición inválida "$condition"');
      }

      final teachersStr = _cellStr(row, 9);
      final teachers = teachersStr.isNotEmpty
          ? teachersStr.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList()
          : <String>[];

      activities.add({
        'date': _cellStr(row, 0).isNotEmpty ? _cellStr(row, 0) : DateTime.now().toIso8601String().split('T')[0],
        'type': type.isNotEmpty ? type : 'visit',
        'sector': _cellStr(row, 2),
        'cycle': _cellStr(row, 3),
        'visited_name': _cellStr(row, 4),
        'condition': condition.isNotEmpty ? condition : 'unknown',
        'is_new_home': _cellStr(row, 6) == '1',
        'prayer_held': _cellStr(row, 7) == '1',
        'is_expansion_campaign': _cellStr(row, 8) == '1',
        'teachers': teachers,
        'purpose': _cellStr(row, 10),
        'num_persons': int.tryParse(_cellStr(row, 11)),
        'notes': _cellStr(row, 12),
      });
    }
    _logger.i('Imported ${activities.length} activities');
    return activities;
  }

  String _cellStr(List<Data?> row, int col) {
    if (col >= row.length || row[col] == null) return '';
    return (row[col]!.value?.toString() ?? '').trim();
  }
}
