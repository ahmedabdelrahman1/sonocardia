class User {
  final String userId;
  final String name;
  final String email;
  final String password;
  final int age;
  final String type;

  User({
    required this.userId,
    required this.name,
    required this.email,
    required this.password,
    required this.age,
    required this.type,
  });

  // Convert User object to a Map (useful for sending to API or database)
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'name': name,
      'email': email,
      'password': password,
      'age': age,
      'type': type,
    };
  }

  // Create User object from a Map (useful when receiving data from API or database)
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      userId: map['userId'] ?? '',
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      password: map['password'] ?? '',
      age: map['age'] ?? 0,
      type: map['type'] ?? '',
    );
  }

  
}
