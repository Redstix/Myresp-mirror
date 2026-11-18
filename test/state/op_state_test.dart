import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/upload_progress.dart';
import 'package:my_resp/state/conversation_controller.dart' show LoadStatus;
import 'package:my_resp/state/op_state.dart';

void main() {
  group('OpState', () {
    test('named constructors map to status + error', () {
      expect(const OpState.idle().status, LoadStatus.idle);
      expect(const OpState.idle().error, isNull);
      expect(const OpState.loading().status, LoadStatus.loading);
      expect(const OpState.refreshing().status, LoadStatus.refreshing);

      const failed = OpState.failed('boom');
      expect(failed.status, LoadStatus.failed);
      expect(failed.error, 'boom');
    });

    test('status predicates', () {
      expect(const OpState.loading().isLoading, isTrue);
      expect(const OpState.loading().isBusy, isTrue);
      expect(const OpState.refreshing().isRefreshing, isTrue);
      expect(const OpState.refreshing().isBusy, isTrue);
      expect(const OpState.idle().isBusy, isFalse);
      expect(const OpState.failed('x').hasFailed, isTrue);
      expect(const OpState.idle().hasFailed, isFalse);
    });

    test('value equality and hashCode', () {
      expect(const OpState.idle(), const OpState.idle());
      expect(const OpState.failed('a'), const OpState.failed('a'));
      expect(const OpState.failed('a'), isNot(const OpState.failed('b')));
      expect(const OpState.loading(), isNot(const OpState.idle()));
      expect(
        const OpState.failed('a').hashCode,
        const OpState.failed('a').hashCode,
      );
    });
  });

  group('UploadState', () {
    test('default is idle', () {
      const state = UploadState.idle();
      expect(state.status, LoadStatus.idle);
      expect(state.message, isNull);
      expect(state.progress, isNull);
      expect(state.isUploading, isFalse);
    });

    test('loading carries message + progress', () {
      const progress = UploadProgress(sentBytes: 1, totalBytes: 2);
      const state = UploadState.loading(message: '上传中', progress: progress);
      expect(state.isUploading, isTrue);
      expect(state.message, '上传中');
      expect(state.progress, same(progress));
    });

    test('failed carries message', () {
      const state = UploadState.failed('网络错误');
      expect(state.hasFailed, isTrue);
      expect(state.message, '网络错误');
    });

    test('withProgress keeps status and message', () {
      const progress = UploadProgress(sentBytes: 5, totalBytes: 10);
      final state = const UploadState.loading(
        message: 'x',
      ).withProgress(progress);
      expect(state.status, LoadStatus.loading);
      expect(state.message, 'x');
      expect(state.progress, same(progress));
    });

    test('value equality', () {
      expect(const UploadState.idle(), const UploadState.idle());
      expect(const UploadState.failed('a'), const UploadState.failed('a'));
      expect(
        const UploadState.failed('a'),
        isNot(const UploadState.failed('b')),
      );
    });
  });
}
