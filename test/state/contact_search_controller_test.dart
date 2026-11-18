import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/contact_tools_models.dart';
import 'package:my_resp/state/contact_search_controller.dart';
import 'package:my_resp/state/conversation_controller.dart' show LoadStatus;

void main() {
  test('loads and merges paged results without duplicate user ids', () async {
    final requestedPages = <int>[];
    final controller = ContactSearchController(
      loader: (keywords, {required page, required size}) async {
        requestedPages.add(page);
        return ContactSearchResponse(
          content: page == 0
              ? [_result(3, 'Alice'), _result(4, 'Bob')]
              : [_result(4, 'Bob Updated'), _result(5, 'Carol')],
          hasNext: page == 0,
          number: page,
          numberOfElements: 2,
          totalElements: 3,
        );
      },
      errorMapper: (error) => error.toString(),
    );
    addTearDown(controller.dispose);

    await controller.search('student');
    await controller.loadNextPage();

    expect(requestedPages, [0, 1]);
    expect(controller.results.map((result) => result.id), [3, 4, 5]);
    expect(controller.results[1].name, 'Bob Updated');
    expect(controller.hasNext, isFalse);
    expect(controller.totalElements, 3);
  });

  test('ignores a stale response from an older search', () async {
    final first = Completer<ContactSearchResponse>();
    final controller = ContactSearchController(
      loader: (keywords, {required page, required size}) {
        if (keywords == 'first') return first.future;
        return Future.value(
          ContactSearchResponse(
            content: [_result(4, 'Second')],
            hasNext: false,
            number: 0,
            numberOfElements: 1,
            totalElements: 1,
          ),
        );
      },
      errorMapper: (error) => error.toString(),
    );
    addTearDown(controller.dispose);

    final staleFuture = controller.search('first');
    await controller.search('second');
    first.complete(
      ContactSearchResponse(
        content: [_result(3, 'First')],
        hasNext: false,
        number: 0,
        numberOfElements: 1,
        totalElements: 1,
      ),
    );
    await staleFuture;

    expect(controller.query, 'second');
    expect(controller.results.single.name, 'Second');
  });

  test('reports errors and allows a later retry', () async {
    var shouldFail = true;
    final controller = ContactSearchController(
      loader: (keywords, {required page, required size}) async {
        if (shouldFail) throw StateError('offline');
        return ContactSearchResponse(
          content: [_result(3, 'Recovered')],
          hasNext: false,
          number: 0,
          numberOfElements: 1,
          totalElements: 1,
        );
      },
      errorMapper: (error) => '搜索失败: $error',
    );
    addTearDown(controller.dispose);

    await controller.search('student');
    expect(controller.status, LoadStatus.failed);
    expect(controller.error, contains('offline'));

    shouldFail = false;
    await controller.search('student');
    expect(controller.status, LoadStatus.idle);
    expect(controller.results.single.name, 'Recovered');
  });
}

ContactSearchResult _result(int id, String name) {
  return ContactSearchResult(
    id: id,
    name: name,
    column1: '',
    column2: '',
    column3: '',
    roles: const [],
  );
}
