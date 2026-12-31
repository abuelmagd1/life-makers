class TaskEntry {
  String date;
  String description;
  String commitment;

  TaskEntry({this.date = '', this.description = '', this.commitment = ''});

  bool get isEmpty => date.isEmpty && description.isEmpty && commitment.isEmpty;

  Map<String, dynamic> toMap() => {
        'date': date,
        'description': description,
        'commitment': commitment,
      };

  factory TaskEntry.fromMap(Map<String, dynamic> m) => TaskEntry(
        date: m['date']?.toString() ?? '',
        description: m['description']?.toString() ?? '',
        commitment: m['commitment']?.toString() ?? '',
      );
}

class EvaluationData {
  String id;
  String memberId;
  String memberName;
  String committee;
  String leaderName;
  String evalMonth;
  String attendancePresent;
  String attendanceTotal;
  String absenceExcused;
  String absenceUnexcused;
  String lateCount;
  List<TaskEntry> tasks;
  String committeeNotes;

  // Skills 0-10
  int skillResponsibility;
  int skillCommunication;
  int skillProblemSolving;
  int skillTeamwork;
  int skillInitiative;
  int skillCommitmentRules;

  // Final scores
  int scoreIntizam; // /25
  int scoreIltizam; // /15
  int scoreTasksQuality; // /30
  int scoreExtraPoints; // /30
  int leaderScore; // /100
  int committeeScore; // /100

  String signatureDate;

  EvaluationData({
    this.id = '',
    required this.memberId,
    required this.memberName,
    this.committee = '',
    this.leaderName = '',
    this.evalMonth = '',
    this.attendancePresent = '',
    this.attendanceTotal = '',
    this.absenceExcused = '',
    this.absenceUnexcused = '',
    this.lateCount = '',
    List<TaskEntry>? tasks,
    this.committeeNotes = '',
    this.skillResponsibility = 0,
    this.skillCommunication = 0,
    this.skillProblemSolving = 0,
    this.skillTeamwork = 0,
    this.skillInitiative = 0,
    this.skillCommitmentRules = 0,
    this.scoreIntizam = 0,
    this.scoreIltizam = 0,
    this.scoreTasksQuality = 0,
    this.scoreExtraPoints = 0,
    this.leaderScore = 0,
    this.committeeScore = 0,
    this.signatureDate = '',
  }) : tasks = tasks ?? [TaskEntry(), TaskEntry(), TaskEntry()];

  int get finalTotal => scoreIntizam + scoreIltizam + scoreTasksQuality + scoreExtraPoints;

  factory EvaluationData.empty({
    required String memberId,
    required String memberName,
    required String committee,
  }) {
    return EvaluationData(
      memberId: memberId,
      memberName: memberName,
      committee: committee,
      tasks: [TaskEntry(), TaskEntry(), TaskEntry()],
    );
  }

  static int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    return int.tryParse(v.toString()) ?? 0;
  }

  factory EvaluationData.fromMap(Map<String, dynamic> m) {
    final tasksRaw = m['tasks'];
    List<TaskEntry> tasksList = [];
    if (tasksRaw is List) {
      tasksList = tasksRaw
          .map((t) => TaskEntry.fromMap(Map<String, dynamic>.from(t as Map)))
          .toList();
    }
    if (tasksList.isEmpty) {
      tasksList = [TaskEntry(), TaskEntry(), TaskEntry()];
    }
    return EvaluationData(
      id: m['id']?.toString() ?? '',
      memberId: m['member_id']?.toString() ?? '',
      memberName: m['member_name'] ?? '',
      committee: m['committee'] ?? '',
      leaderName: m['leader_name'] ?? '',
      evalMonth: m['eval_month'] ?? '',
      attendancePresent: m['attendance_present']?.toString() ?? '',
      attendanceTotal: m['attendance_total']?.toString() ?? '',
      absenceExcused: m['absence_excused']?.toString() ?? '',
      absenceUnexcused: m['absence_unexcused']?.toString() ?? '',
      lateCount: m['late_count']?.toString() ?? '',
      tasks: tasksList,
      committeeNotes: m['committee_notes'] ?? '',
      skillResponsibility: _toInt(m['skill_responsibility']),
      skillCommunication: _toInt(m['skill_communication']),
      skillProblemSolving: _toInt(m['skill_problem_solving']),
      skillTeamwork: _toInt(m['skill_teamwork']),
      skillInitiative: _toInt(m['skill_initiative']),
      skillCommitmentRules: _toInt(m['skill_commitment_rules']),
      scoreIntizam: _toInt(m['score_intizam']),
      scoreIltizam: _toInt(m['score_iltizam']),
      scoreTasksQuality: _toInt(m['score_tasks_quality']),
      scoreExtraPoints: _toInt(m['score_extra_points']),
      leaderScore: _toInt(m['leader_score']),
      committeeScore: _toInt(m['committee_score']),
      signatureDate: m['signature_date'] ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'member_id': memberId,
        'member_name': memberName,
        'committee': committee,
        'leader_name': leaderName,
        'eval_month': evalMonth,
        'attendance_present': attendancePresent,
        'attendance_total': attendanceTotal,
        'absence_excused': absenceExcused,
        'absence_unexcused': absenceUnexcused,
        'late_count': lateCount,
        'tasks': tasks.where((t) => !t.isEmpty).map((t) => t.toMap()).toList(),
        'committee_notes': committeeNotes,
        'skill_responsibility': skillResponsibility,
        'skill_communication': skillCommunication,
        'skill_problem_solving': skillProblemSolving,
        'skill_teamwork': skillTeamwork,
        'skill_initiative': skillInitiative,
        'skill_commitment_rules': skillCommitmentRules,
        'score_intizam': scoreIntizam,
        'score_iltizam': scoreIltizam,
        'score_tasks_quality': scoreTasksQuality,
        'score_extra_points': scoreExtraPoints,
        'leader_score': leaderScore,
        'committee_score': committeeScore,
        'signature_date': signatureDate,
      };
}
