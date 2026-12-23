import '../../../core/utils/json.dart';

/// What an athlete says about themselves. The same row the coach sees, with
/// the blanks as blanks.
class AthleteProfile {
  const AthleteProfile({
    this.id,
    this.name = '',
    this.sport = '',
    this.dateOfBirth,
    this.age,
    this.gender = '',
    this.position = '',
    this.level = '',
    this.heightCm,
    this.weightKg,
    this.goal = '',
    this.phone = '',
    this.parentName = '',
    this.parentPhone = '',
    this.parentEmail = '',
    this.emergencyName = '',
    this.emergencyPhone = '',
    this.medicalNotes = '',
    this.photoAt,
  });

  factory AthleteProfile.of(Json r) {
    String s(String key) => '${r[key] ?? ''}'.trim();
    num? n(String key) => num.tryParse(s(key));
    return AthleteProfile(
      id: r['id'],
      name: s('name'),
      sport: s('sport'),
      dateOfBirth: DateTime.tryParse(s('date_of_birth')),
      age: n('age')?.toInt(),
      gender: s('gender'),
      position: s('position'),
      level: s('level'),
      heightCm: n('height_cm'),
      weightKg: n('weight_kg'),
      goal: s('goal'),
      phone: s('phone'),
      parentName: s('parent_name'),
      parentPhone: s('parent_phone'),
      parentEmail: s('parent_email'),
      emergencyName: s('emergency_name'),
      emergencyPhone: s('emergency_phone'),
      medicalNotes: s('medical_notes'),
      photoAt: s('photo_at').isEmpty ? null : s('photo_at'),
    );
  }

  final Object? id;
  final String name;
  final String sport;
  final DateTime? dateOfBirth;

  /// As the coach typed it, for a profile with no date of birth yet.
  final int? age;
  final String gender;
  final String position;
  final String level;
  final num? heightCm;
  final num? weightKg;
  final String goal;
  final String phone;
  final String parentName;
  final String parentPhone;
  final String parentEmail;
  final String emergencyName;
  final String emergencyPhone;
  final String medicalNotes;

  /// When the photo last changed, or null while there is none.
  final String? photoAt;

  int? get years => dateOfBirth == null ? age : ageOn(dateOfBirth!);
  bool get isMinor => (years ?? 99) < 18;

  /// What is still blank, in the order it is worth filling in.
  List<String> get missing => [
    if (photoAt == null) 'Photo',
    if (years == null) 'Date of birth',
    if (position.isEmpty) 'Position or event',
    if (heightCm == null) 'Height',
    if (weightKg == null) 'Weight',
    if (goal.isEmpty) 'Season goal',
    if (parentPhone.isEmpty && phone.isEmpty) 'Phone number',
    if (emergencyPhone.isEmpty) 'Emergency contact',
  ];

  static const _asked = 8;

  /// 0–1.
  double get completion => (_asked - missing.length) / _asked;
}

int ageOn(DateTime birth, [DateTime? on]) {
  final now = on ?? DateTime.now();
  final had =
      now.month > birth.month ||
      (now.month == birth.month && now.day >= birth.day);
  return now.year - birth.year - (had ? 0 : 1);
}

const genders = ['Female', 'Male', 'Other', 'Prefer not to say'];
const levels = ['Beginner', 'District', 'State', 'National', 'International'];

/// Ten digits, with or without a country code and spaces.
bool isPhone(String text) {
  final digits = text.replaceAll(RegExp(r'[\s()+-]'), '');
  return RegExp(r'^\d{10,13}$').hasMatch(digits);
}

bool isEmail(String text) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text.trim());
