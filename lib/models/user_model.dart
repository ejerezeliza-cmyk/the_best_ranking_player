class UserModel {
  final String uid;
  final String email;
  final String firstName;
  final String lastName;
  final String? secondLastName;
  final String? sexo;
  final DateTime? fechaNacimiento;
  final DateTime createdAt;

  String get fullName => secondLastName != null && secondLastName!.isNotEmpty
      ? '$firstName $lastName $secondLastName'
      : '$firstName $lastName';

  UserModel({
    required this.uid,
    required this.email,
    required this.firstName,
    required this.lastName,
    this.secondLastName,
    this.sexo,
    this.fechaNacimiento,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'secondLastName': secondLastName,
      'sexo': sexo,
      'fechaNacimiento': fechaNacimiento?.toIso8601String(),
      'createdAt': createdAt,
      'fullName': fullName,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'] ?? '',
      firstName: map['firstName'] ?? '',
      lastName: map['lastName'] ?? '',
      secondLastName: map['secondLastName'],
      sexo: map['sexo'],
      fechaNacimiento: map['fechaNacimiento'] != null
          ? DateTime.tryParse(map['fechaNacimiento'])
          : null,
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
    );
  }
}
