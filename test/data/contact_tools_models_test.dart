import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/contact_tools_models.dart';

void main() {
  test('parses contact search response like XY app', () {
    final response = ContactSearchResponse.fromJson({
      'content': [
        {
          'id': 123456,
          'name': 'Student',
          'column1': 'School',
          'column2': 'Class 1',
          'column3': 'Grade',
          'roles': ['student'],
        },
      ],
      'hasNext': true,
      'number': 0,
      'numberOfElements': 1,
      'totalElements': 12,
    });

    expect(response.hasNext, isTrue);
    expect(response.totalElements, 12);
    expect(response.content.single.displayName, 'Student');
    expect(response.content.single.details, [
      'School',
      'Class 1',
      'Grade',
      'student',
    ]);
  });

  test('parses friend request and resolves pending incoming state', () {
    final request = FriendRequestEntry.fromJson({
      'combinedId': '3_7',
      'id': 'req-1',
      'sourceId': 3,
      'sourceName': 'Teacher',
      'targetId': 7,
      'targetName': 'Self',
      'createdDate': 1777868613656,
      'status': 0,
      'msg': 'hello',
      'success': false,
      'deleted': false,
      'read': false,
    });

    expect(request.status, FriendRequestStatus.pending);
    expect(request.canAgree(7), isTrue);
    expect(request.canAgree(3), isFalse);
    expect(request.displayNameFor(7), 'Teacher');
    expect(request.directionLabelFor(7), '请求添加你为好友');
  });

  test('converts create group response to local group info', () {
    final result = CreateGroupResult.fromJson({
      'id': 99,
      'name': 'Study Group',
      'avatar': '',
      'creator': 7,
      'createAt': 1777868613656,
      'tags': [
        {'key': 'groupType', 'value': '3'},
      ],
    });

    final group = result.toGroupInfo(
      type: chatGroupMenuType,
      memberIds: [7, 3],
    );

    expect(group.id, 99);
    expect(group.type, 'TMP');
    expect(group.name, 'Study Group');
    expect(group.creator, 7);
    expect(group.tags.single.key, 'groupType');
    expect(group.activeMembers.map((member) => member.userId), [7, 3]);
  });
}
