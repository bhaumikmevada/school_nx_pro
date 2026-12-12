class GetProfileModel {
  final bool status;
  final String message;
  final ProfileData? data;

  GetProfileModel({
    required this.status,
    required this.message,
    this.data,
  });

  factory GetProfileModel.fromJson(Map<String, dynamic> json) {
    return GetProfileModel(
      status: json['status'] ?? false,
      message: json['message'] ?? '',
      data: json['data'] != null
          ? ProfileData.fromJson(json['data'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'message': message,
      'data': data?.toJson(),
    };
  }
}

class ProfileData {
  final String userId;
  final String username;
  final String firstname;
  final String lastname;
  final String mobileno;
  final String? image;
  final String userType;

  ProfileData({
    required this.userId,
    required this.username,
    required this.firstname,
    required this.lastname,
    required this.mobileno,
    this.image,
    required this.userType,
  });

  factory ProfileData.fromJson(Map<String, dynamic> json) {
    return ProfileData(
      userId: json['userId']?.toString() ?? '',
      username: json['username'] ?? '',
      firstname: json['firstname'] ?? '',
      lastname: json['lastname'] ?? '',
      mobileno: json['mobileno']?.toString() ?? '',
      image: json['image'],
      userType: json['userType'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'username': username,
      'firstname': firstname,
      'lastname': lastname,
      'mobileno': mobileno,
      'image': image,
      'userType': userType,
    };
  }
}