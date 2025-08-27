class AppUser {
  final String uid;
  final String name;
  final String email;
  final int points; // stored in points, 1000 points = 1
  final int totalEarnings; // cumulative points earned
  final int todayEarning; // points earned today
  final String? referredBy; // referral code used (owner's uid or code)
  final String myReferralCode;
  final String upiId;
  final String? lastLoginDate; // yyyy-MM-dd
  final int spinsToday;
  final String? lastSpinDate; // yyyy-MM-dd

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.points,
    required this.totalEarnings,
    required this.todayEarning,
    required this.referredBy,
    required this.myReferralCode,
    required this.upiId,
    required this.lastLoginDate,
    required this.spinsToday,
    required this.lastSpinDate,
  });

  AppUser copyWith({
    String? uid,
    String? name,
    String? email,
    int? points,
    int? totalEarnings,
    int? todayEarning,
    String? referredBy,
    String? myReferralCode,
    String? upiId,
    String? lastLoginDate,
    int? spinsToday,
    String? lastSpinDate,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      points: points ?? this.points,
      totalEarnings: totalEarnings ?? this.totalEarnings,
      todayEarning: todayEarning ?? this.todayEarning,
      referredBy: referredBy ?? this.referredBy,
      myReferralCode: myReferralCode ?? this.myReferralCode,
      upiId: upiId ?? this.upiId,
      lastLoginDate: lastLoginDate ?? this.lastLoginDate,
      spinsToday: spinsToday ?? this.spinsToday,
      lastSpinDate: lastSpinDate ?? this.lastSpinDate,
    );
  }

  factory AppUser.fromMap(Map<String, dynamic> data) {
    return AppUser(
      uid: data['uid'] as String,
      name: (data['name'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      points: (data['points'] as num?)?.toInt() ?? 0,
      totalEarnings: (data['totalEarnings'] as num?)?.toInt() ?? 0,
      todayEarning: (data['todayEarning'] as num?)?.toInt() ?? 0,
      referredBy: data['referredBy'] as String?,
      myReferralCode: (data['myReferralCode'] as String?) ?? '',
      upiId: (data['upiId'] as String?) ?? '',
      lastLoginDate: data['lastLoginDate'] as String?,
      spinsToday: (data['spinsToday'] as num?)?.toInt() ?? 0,
      lastSpinDate: data['lastSpinDate'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'points': points,
      'totalEarnings': totalEarnings,
      'todayEarning': todayEarning,
      'referredBy': referredBy,
      'myReferralCode': myReferralCode,
      'upiId': upiId,
      'lastLoginDate': lastLoginDate,
      'spinsToday': spinsToday,
      'lastSpinDate': lastSpinDate,
    };
  }
}

