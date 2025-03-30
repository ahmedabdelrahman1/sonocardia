import 'User.dart';

class Doctor extends User {
  final String specialization;
  final String certificate;
  final String employmentId;
  final double rating;

  Doctor({
    required String userId,
    required String name,
    required String email,
    required String password,
    required int age,
      String type = 'Doctor',
    required this.specialization,
    required this.certificate,
    required this.employmentId,
    required this.rating,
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
    data.addAll({
      'specialization': specialization,
      'certificate': certificate,
      'employmentId': employmentId,
      'rating': rating,
    });
    return data;
  }

  factory Doctor.fromMap(Map<String, dynamic> map) {
    return Doctor(
      userId: map['userId'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      password: map['password'] ?? '',
      age: map['age'] ?? 0,
      type: map['type'] ?? '',
      specialization: map['specialization'] ?? '',
      certificate: map['certificate'] ?? '',
      employmentId: map['employmentId'] ?? '',
      rating: map['rating']?.toDouble() ?? 0.0,
    );
  }
}
