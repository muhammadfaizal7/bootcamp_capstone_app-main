class ChildProfile {
  final String id;
  final String name;
  final String gender;
  final DateTime createdAt;
  final bool isSynced;

  const ChildProfile({
    required this.id,
    required this.name,
    required this.gender,
    required this.createdAt,
    this.isSynced = true,
  });

  factory ChildProfile.fromJson(
    Map<String, dynamic> json,
    String id, {
    bool isSynced = true,
  }) {
    return ChildProfile(
      id: id,
      name: json['name'] as String,
      gender: json['gender'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      isSynced: isSynced,
    );
  }

  Map<String, dynamic> toJson() {
    return {'name': name, 'gender': gender, 'createdAt': createdAt.toIso8601String()};
  }
}
