import 'User.dart';

class Patient extends User {
  final String medicalHistory;
  final String appointedDoctorId;

  Patient({
    required String userId,
    required String name,
    required String email,
    required String password,
    required int age,
    String type = 'Patient',
    required this.medicalHistory,
    required this.appointedDoctorId,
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
      'medicalHistory': medicalHistory,
      'appointedDoctorId': appointedDoctorId,
    });
    return data;
  }

  factory Patient.fromMap(Map<String, dynamic> map) {
    return Patient(
      userId: map['userId'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      password: map['password'] ?? '',
      age: map['age'] ?? 0,
      type: map['type'] ?? '',
      medicalHistory: map['medicalHistory'] ?? '',
      appointedDoctorId: map['appointedDoctorId'] ?? '',
    );
  }
}
