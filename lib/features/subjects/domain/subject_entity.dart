class SubjectEntity {
  final int id;
  final String name;
  final String colorHex;
  final String? icon;
  final int coefficient;
  final int targetMastery;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SubjectEntity({
    required this.id,
    required this.name,
    required this.colorHex,
    this.icon,
    required this.coefficient,
    required this.targetMastery,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SubjectEntity.fromDatabase(dynamic row) {
    return SubjectEntity(
      id: row.id,
      name: row.name,
      colorHex: row.colorHex,
      icon: row.icon,
      coefficient: row.coefficient,
      targetMastery: row.targetMastery,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
