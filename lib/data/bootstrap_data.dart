import 'models.dart';

class BootstrapData {
  const BootstrapData({
    required this.currentUser,
    required this.contacts,
    required this.groups,
    required this.contactDirectory,
    required this.threads,
  });

  final UserInfo? currentUser;
  final ContactsResponse contacts;
  final GroupsResponse groups;
  final Map<int, ContactProfile> contactDirectory;
  final List<ChatThread> threads;

  BootstrapData copyWith({
    UserInfo? currentUser,
    ContactsResponse? contacts,
    GroupsResponse? groups,
    Map<int, ContactProfile>? contactDirectory,
    List<ChatThread>? threads,
  }) {
    return BootstrapData(
      currentUser: currentUser ?? this.currentUser,
      contacts: contacts ?? this.contacts,
      groups: groups ?? this.groups,
      contactDirectory: contactDirectory ?? this.contactDirectory,
      threads: threads ?? this.threads,
    );
  }

  BootstrapData mergeContactProfiles(Iterable<ContactProfile> profiles) {
    final directory = Map<int, ContactProfile>.of(contactDirectory);
    for (final profile in profiles) {
      if (profile.userId <= 0) continue;
      final existing = directory[profile.userId];
      directory[profile.userId] = existing == null
          ? profile
          : profile.merge(existing);
    }
    return copyWith(contactDirectory: Map.unmodifiable(directory));
  }

  GroupInfo? groupFor(SessionRef session) {
    if (session.type != SessionType.group) return null;
    for (final group in groups.groups) {
      if (group.id == session.id) return group;
    }
    return null;
  }
}
