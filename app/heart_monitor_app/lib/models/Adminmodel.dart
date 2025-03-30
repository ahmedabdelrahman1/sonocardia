import 'User.dart';

class AdminModel extends User {
  final String adminId;

  AdminModel({
    required this.adminId,
    required String userId,
    required String name,
    required String email,
    required String password,
    required int age,
    String type = 'admin', // Default type for admin
  }) : super(
          userId: userId,
          name: name,
          email: email,
          password: password,
          age: age,
          type: type,
        );

  @override
  Map<String, dynamic> toMap() {
    final Map<String, dynamic> data = super.toMap();
    data['adminId'] = adminId;
    return data;
  }

  factory AdminModel.fromMap(Map<String, dynamic> map) {
    return AdminModel(
      adminId: map['adminId'] ?? '',
      userId: map['userId'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      password: map['password'] ?? '',
      age: map['age'] ?? 0,
      type: map['type'] ?? 'admin',
    );
  }
}
