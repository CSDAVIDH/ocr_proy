class ClientRecord {
  const ClientRecord({
    required this.id,
    required this.name,
    required this.phone,
    required this.type,
    required this.active,
    this.document,
  });

  final String id;
  final String name;
  final String phone;
  final String type;
  final bool active;
  final String? document;
}

class EmployeeRecord {
  const EmployeeRecord({
    required this.id,
    required this.name,
    required this.phone,
    required this.mainSpecialty,
    required this.specialties,
    required this.active,
    this.linkType = 'Funcionário',
  });

  final String id;
  final String name;
  final String phone;
  final String mainSpecialty;
  final List<String> specialties;
  final bool active;
  final String linkType;
}
