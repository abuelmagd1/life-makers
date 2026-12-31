class CaseData {
  String supabaseId;
  String name, id, area, status, houseType, phone, age, job, income, details, membersCount;
  String childrenInEducation; // ✅ جديد: عدد الأطفال الملتحقين بالتعليم
  int rating;
  List<String> linkedFiles;
  List<String> projects; // ✅ المشروعات المستفيدة (شنطة رمضان / قلم وكراسة / معرض الملابس ...)

  CaseData({
    this.supabaseId = '',
    required this.name,
    required this.id,
    required this.area,
    this.status = 'أعزب/ة',
    this.houseType = '',
    this.phone = '',
    this.age = '',
    this.job = '',
    this.income = '',
    this.details = '',
    this.membersCount = '',
    this.childrenInEducation = '',
    this.rating = 1,
    List<String>? linkedFiles,
    List<String>? projects,
  })  : linkedFiles = linkedFiles ?? [],
        projects = projects ?? [];

  factory CaseData.fromMap(Map<String, dynamic> data) {
    return CaseData(
      supabaseId: data['id']?.toString() ?? '',
      name: data['full_name'] ?? '',
      id: data['national_id'] ?? '',
      area: data['address'] ?? '',
      phone: data['phone'] ?? '',
      age: data['age']?.toString() ?? '',
      job: data['job'] ?? '',
      income: data['income']?.toString() ?? '',
      details: data['details'] ?? '',
      membersCount: data['members_count']?.toString() ?? '',
      childrenInEducation: data['children_in_education']?.toString() ?? '',
      status: data['status'] ?? 'أعزب/ة',
      houseType: data['type_of_housing'] ?? '',
      rating: (data['rating'] as num?)?.toInt() ?? 1,
      // ملاحظة: زي linkedFiles بالظبط، projects بييجي من جدول تاني (beneficiary_projects)
      // فمش بيتحمل هنا، لازم تجيبه بعد كده بـ fetchBeneficiaryProjects / fetchAllBeneficiaryProjects
      // وتحطه بره الـ CaseData بعد ما تجيبه.
    );
  }

  Map<String, dynamic> toMap() => {
    'full_name': name,
    'national_id': id,
    'address': area,
    'phone': phone,
    'age': age,
    'job': job,
    'income': income,
    'details': details,
    'members_count': membersCount,
    'children_in_education': childrenInEducation,
    'status': status,
    'type_of_housing': houseType,
    'rating': rating,
  };
}
