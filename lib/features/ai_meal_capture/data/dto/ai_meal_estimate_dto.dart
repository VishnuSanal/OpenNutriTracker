import 'package:json_annotation/json_annotation.dart';
import 'package:opennutritracker/features/ai_meal_capture/data/dto/ai_food_item_dto.dart';

part 'ai_meal_estimate_dto.g.dart';

/// The top-level JSON object the model returns for a meal photo. `meal_total`
/// is intentionally not modelled — the app recomputes totals from [items] so
/// they stay correct after the user edits the list on the review screen.
@JsonSerializable()
class AiMealEstimateDTO {
  final List<AiFoodItemDTO>? items;
  final String? notes;

  AiMealEstimateDTO({required this.items, required this.notes});

  factory AiMealEstimateDTO.fromJson(Map<String, dynamic> json) => _$AiMealEstimateDTOFromJson(json);

  Map<String, dynamic> toJson() => _$AiMealEstimateDTOToJson(this);
}
