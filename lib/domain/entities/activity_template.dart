import 'package:freezed_annotation/freezed_annotation.dart';

part 'activity_template.freezed.dart';
part 'activity_template.g.dart';

@freezed
class TemplateField with _$TemplateField {
  const factory TemplateField({
    required String key,
    required String label,
    @Default('text') String type,
    @Default(false) bool required,
    String? placeholder,
    List<String>? options,
    int? position,
  }) = _TemplateField;

  factory TemplateField.fromJson(Map<String, dynamic> json) =>
      _$TemplateFieldFromJson(json);
}

extension TemplateFieldX on TemplateField {
  String get labelUpper => label[0].toUpperCase() + label.substring(1);
  bool get isText => type == 'text' || type == 'longtext';
  bool get isNumber => type == 'int' || type == 'float';
  bool get isToggle => type == 'boolean';
  bool get isSelect => type == 'select';
  bool get isDate => type == 'date';
}

@freezed
class ActivityTemplate with _$ActivityTemplate {
  const factory ActivityTemplate({
    String? id,
    @JsonKey(name: 'grouping_id') required String groupingId,
    required String name,
    String? description,
    @Default('#2E5C4E') String color,
    @Default('event') String icon,
    @Default([]) List<TemplateField> fields,
    @JsonKey(name: 'is_active') @Default(true) bool isActive,
    @JsonKey(name: 'created_by') String? createdBy,
    @JsonKey(name: 'created_at') DateTime? createdAt,
    @JsonKey(name: 'updated_at') DateTime? updatedAt,
  }) = _ActivityTemplate;

  factory ActivityTemplate.fromJson(Map<String, dynamic> json) =>
      _$ActivityTemplateFromJson(json);
}
