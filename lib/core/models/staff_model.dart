import 'package:roomee/utils/constanst.dart';

class StaffModel {
  final String id;
  final String workspaceId;
  final String userId;
  final String email;
  final String? fullName;
  final String? phoneNumber;
  final String? avatarUrl;
  final Gender gender;
  final DateTime? birthday;
  final bool isActive;
  final bool isEmailVerified;
  final UserRole role;
  final String staffCode;
  final DateTime? joinedAt;
  final StaffEmploymentStatus employeeStatus;
  final String? notes;
  final DateTime? lastLoginAt;
  final String? primaryRoleId;
  final String? primaryRoleName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const StaffModel({
    required this.id,
    required this.workspaceId,
    required this.userId,
    required this.email,
    this.fullName,
    this.phoneNumber,
    this.avatarUrl,
    this.gender = Gender.male,
    this.birthday,
    this.isActive = true,
    this.isEmailVerified = false,
    this.role = UserRole.staff,
    this.staffCode = '',
    this.joinedAt,
    this.employeeStatus = StaffEmploymentStatus.active,
    this.notes,
    this.lastLoginAt,
    this.primaryRoleId,
    this.primaryRoleName,
    this.createdAt,
    this.updatedAt,
  });

  String get displayName {
    final name = fullName?.trim();
    return name != null && name.isNotEmpty ? name : email;
  }

  String get initials {
    final name = fullName?.trim();
    if (name == null || name.isEmpty) {
      return email.isNotEmpty ? email[0].toUpperCase() : '?';
    }
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String get genderLabelKey => switch (gender) {
        Gender.male => 'genderMale',
        Gender.female => 'genderFemale',
        Gender.other => 'genderOther',
      };

  String get employeeStatusLabelKey => employeeStatus.labelKey;

  factory StaffModel.fromJson(Map<String, dynamic> json) {
    final primaryRole = json['primaryRole'];
    return StaffModel(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      email: json['email'] as String? ?? '',
      fullName: json['fullName'] as String?,
      phoneNumber: json['phoneNumber'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      gender: _parseGender(json['gender']),
      birthday: json['birthday'] != null
          ? DateTime.tryParse(json['birthday'].toString())
          : null,
      isActive: json['isActive'] as bool? ?? true,
      isEmailVerified: json['isEmailVerified'] as bool? ?? false,
      role: _parseRole(json['role']),
      staffCode: json['staffCode'] as String? ?? '',
      joinedAt: json['joinedAt'] != null
          ? DateTime.tryParse(json['joinedAt'].toString())
          : null,
      employeeStatus: StaffEmploymentStatus.fromValue(
        json['employeeStatus'] as String?,
      ),
      notes: json['notes'] as String?,
      lastLoginAt: json['lastLoginAt'] != null
          ? DateTime.tryParse(json['lastLoginAt'].toString())
          : null,
      primaryRoleId: primaryRole is Map ? primaryRole['id']?.toString() : null,
      primaryRoleName: primaryRole is Map
          ? primaryRole['name']?.toString()
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'workspaceId': workspaceId,
      'userId': userId,
      'email': email,
      if (fullName != null) 'fullName': fullName,
      if (phoneNumber != null) 'phoneNumber': phoneNumber,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'gender': gender.name,
      'isActive': isActive,
      'isEmailVerified': isEmailVerified,
      'role': role.name,
      'staffCode': staffCode,
      if (joinedAt != null)
        'joinedAt': joinedAt!.toIso8601String().substring(0, 10),
      'employeeStatus': employeeStatus.value,
      if (notes != null) 'notes': notes,
      if (lastLoginAt != null) 'lastLoginAt': lastLoginAt!.toIso8601String(),
      if (primaryRoleId != null)
        'primaryRole': {'id': primaryRoleId, 'name': primaryRoleName},
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    };
  }

  StaffModel copyWith({
    String? id,
    String? workspaceId,
    String? userId,
    String? email,
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
    Gender? gender,
    DateTime? birthday,
    bool? isActive,
    bool? isEmailVerified,
    UserRole? role,
    String? staffCode,
    DateTime? joinedAt,
    StaffEmploymentStatus? employeeStatus,
    String? notes,
    DateTime? lastLoginAt,
    String? primaryRoleId,
    String? primaryRoleName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StaffModel(
      id: id ?? this.id,
      workspaceId: workspaceId ?? this.workspaceId,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      gender: gender ?? this.gender,
      birthday: birthday ?? this.birthday,
      isActive: isActive ?? this.isActive,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      role: role ?? this.role,
      staffCode: staffCode ?? this.staffCode,
      joinedAt: joinedAt ?? this.joinedAt,
      employeeStatus: employeeStatus ?? this.employeeStatus,
      notes: notes ?? this.notes,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      primaryRoleId: primaryRoleId ?? this.primaryRoleId,
      primaryRoleName: primaryRoleName ?? this.primaryRoleName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static Gender _parseGender(dynamic val) {
    if (val == 'female') return Gender.female;
    if (val == 'other') return Gender.other;
    return Gender.male;
  }

  static UserRole _parseRole(dynamic val) {
    if (val == 'landlord') return UserRole.landlord;
    if (val == 'tenant') return UserRole.tenant;
    if (val == 'admin') return UserRole.admin;
    return UserRole.staff;
  }
}
