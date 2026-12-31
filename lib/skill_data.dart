class SkillData {
  String name, role, email, phone, id, nationalId, committee;

  SkillData({
    required this.name,
    required this.role,
    required this.email,
    required this.phone,
    required this.id,
    this.nationalId = '',
    this.committee = '',
  });
}
