import '../../../core/network/api_client.dart';

class BlockedUser {
  const BlockedUser(
    this.id,
    this.username,
    this.displayName,
    this.avatarUrl,
    this.createdAt,
  );

  final int id;
  final String? username;
  final String? displayName;
  final String? avatarUrl;
  final DateTime createdAt;

  String get handle => username == null ? 'Usuario' : '@$username';
  String get name =>
      displayName?.trim().isNotEmpty == true ? displayName! : handle;

  factory BlockedUser.fromJson(Map<String, dynamic> json) => BlockedUser(
    json['id'] as int,
    json['username'] as String?,
    json['displayName'] as String?,
    json['avatarUrl'] as String?,
    DateTime.parse(json['createdAt'] as String),
  );
}

class UserBlockRepository {
  const UserBlockRepository(this.api, {required this.ownerUid});

  final ApiClient api;
  final String ownerUid;
  static const _path = '/api/me/blocks';

  Future<List<BlockedUser>> list() async {
    final response = await api.requestJson('GET', _path, expectedUid: ownerUid);
    try {
      return (response as List)
          .map((item) => BlockedUser.fromJson(item as Map<String, dynamic>))
          .toList();
    } on Object {
      throw const ApiFailure(502, 'No pudimos leer la lista de bloqueos.');
    }
  }

  Future<void> block(int targetId) async {
    await api.requestJson('POST', '$_path/$targetId', expectedUid: ownerUid);
  }

  Future<void> unblock(int targetId) async {
    await api.requestJson('DELETE', '$_path/$targetId', expectedUid: ownerUid);
  }
}
