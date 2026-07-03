import 'package:equatable/equatable.dart';

/// A single food/drink item estimated from a meal photo. All energy values are
/// in kcal and macros in grams, matching the app's internal units. [quantity]
/// and [unit] describe the estimated portion the macros refer to (e.g. 150 g).
class AiFoodItemEntity extends Equatable {
  final String name;
  final double quantity;
  final String unit;
  final double kcal;
  final double carbsG;
  final double fatG;
  final double proteinG;

  /// Model-reported confidence from 0 to 1, or null when not provided.
  final double? confidence;

  const AiFoodItemEntity({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.kcal,
    required this.carbsG,
    required this.fatG,
    required this.proteinG,
    this.confidence,
  });

  /// Items below this confidence are surfaced with a "low confidence" hint on
  /// the review screen so the user pays extra attention before saving.
  bool get isLowConfidence => confidence != null && confidence! < 0.5;

  AiFoodItemEntity copyWith({
    String? name,
    double? quantity,
    String? unit,
    double? kcal,
    double? carbsG,
    double? fatG,
    double? proteinG,
    double? confidence,
  }) {
    return AiFoodItemEntity(
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      kcal: kcal ?? this.kcal,
      carbsG: carbsG ?? this.carbsG,
      fatG: fatG ?? this.fatG,
      proteinG: proteinG ?? this.proteinG,
      confidence: confidence ?? this.confidence,
    );
  }

  @override
  List<Object?> get props => [name, quantity, unit, kcal, carbsG, fatG, proteinG, confidence];
}
