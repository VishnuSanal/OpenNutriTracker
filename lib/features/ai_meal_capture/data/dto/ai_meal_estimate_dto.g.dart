// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_meal_estimate_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AiMealEstimateDTO _$AiMealEstimateDTOFromJson(Map<String, dynamic> json) =>
    AiMealEstimateDTO(
      items: (json['items'] as List<dynamic>?)
          ?.map((e) => AiFoodItemDTO.fromJson(e as Map<String, dynamic>))
          .toList(),
      notes: json['notes'] as String?,
    );

Map<String, dynamic> _$AiMealEstimateDTOToJson(AiMealEstimateDTO instance) =>
    <String, dynamic>{'items': instance.items, 'notes': instance.notes};
