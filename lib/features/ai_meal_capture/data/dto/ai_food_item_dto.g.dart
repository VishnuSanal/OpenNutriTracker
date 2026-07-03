// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_food_item_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AiFoodItemDTO _$AiFoodItemDTOFromJson(Map<String, dynamic> json) =>
    AiFoodItemDTO(
      name: json['name'] as String?,
      quantity: (json['quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      caloriesKcal: (json['calories_kcal'] as num?)?.toDouble(),
      proteinG: (json['protein_g'] as num?)?.toDouble(),
      carbsG: (json['carbs_g'] as num?)?.toDouble(),
      fatG: (json['fat_g'] as num?)?.toDouble(),
      confidence: (json['confidence'] as num?)?.toDouble(),
    );

Map<String, dynamic> _$AiFoodItemDTOToJson(AiFoodItemDTO instance) =>
    <String, dynamic>{
      'name': instance.name,
      'quantity': instance.quantity,
      'unit': instance.unit,
      'calories_kcal': instance.caloriesKcal,
      'protein_g': instance.proteinG,
      'carbs_g': instance.carbsG,
      'fat_g': instance.fatG,
      'confidence': instance.confidence,
    };
