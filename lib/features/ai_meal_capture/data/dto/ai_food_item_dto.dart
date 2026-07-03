import 'package:json_annotation/json_annotation.dart';

part 'ai_food_item_dto.g.dart';

/// One item inside the vision model's estimate response. Every field is
/// nullable and defensively typed as `num` → `double` so an int or double from
/// the model both parse; the repository fills sensible defaults when mapping to
/// the domain entity.
@JsonSerializable()
class AiFoodItemDTO {
  final String? name;
  final double? quantity;
  final String? unit;
  @JsonKey(name: 'calories_kcal')
  final double? caloriesKcal;
  @JsonKey(name: 'protein_g')
  final double? proteinG;
  @JsonKey(name: 'carbs_g')
  final double? carbsG;
  @JsonKey(name: 'fat_g')
  final double? fatG;
  final double? confidence;

  AiFoodItemDTO({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.caloriesKcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.confidence,
  });

  factory AiFoodItemDTO.fromJson(Map<String, dynamic> json) => _$AiFoodItemDTOFromJson(json);

  Map<String, dynamic> toJson() => _$AiFoodItemDTOToJson(this);
}
