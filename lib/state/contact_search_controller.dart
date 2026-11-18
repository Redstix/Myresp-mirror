import 'package:flutter/foundation.dart';

import '../data/contact_tools_models.dart';
import 'conversation_controller.dart' show LoadStatus;

typedef ContactSearchPageLoader =
    Future<ContactSearchResponse> Function(
      String keywords, {
      required int page,
      required int size,
    });

typedef ContactSearchErrorMapper = String Function(Object error);

/// 可复用、相互隔离的用户搜索会话。
///
/// 好友添加与建群全局候选共用相同的请求逻辑，但各自持有本类实例，避免搜索词、
/// 分页结果和加载状态互相覆盖。请求版本号确保较旧的异步响应不会污染新搜索。
class ContactSearchController extends ChangeNotifier {
  ContactSearchController({
    required ContactSearchPageLoader loader,
    required ContactSearchErrorMapper errorMapper,
    this.defaultPageSize = 10,
  }) : _loader = loader,
       _errorMapper = errorMapper;

  final ContactSearchPageLoader _loader;
  final ContactSearchErrorMapper _errorMapper;
  final int defaultPageSize;

  LoadStatus status = LoadStatus.idle;
  String? error;

  String _query = '';
  List<ContactSearchResult> _results = const [];
  int _page = -1;
  int _pageSize = 10;
  int _totalElements = 0;
  int _lastPageElementCount = 0;
  bool _hasNext = false;
  bool _hasSearched = false;
  int _requestVersion = 0;
  bool _disposed = false;

  String get query => _query;
  List<ContactSearchResult> get results => _results;
  int get page => _page;
  int get totalElements => _totalElements;
  bool get hasNext => _hasNext;
  bool get hasSearched => _hasSearched;
  bool get isInitialLoading => status == LoadStatus.loading;
  bool get isLoadingMore => status == LoadStatus.refreshing;
  bool get isBusy => isInitialLoading || isLoadingMore;

  ContactSearchResponse? get response {
    if (!_hasSearched) return null;
    return ContactSearchResponse(
      content: _results,
      hasNext: _hasNext,
      number: _page < 0 ? 0 : _page,
      numberOfElements: _lastPageElementCount,
      totalElements: _totalElements,
    );
  }

  Future<void> search(String keywords, {int initialPage = 0, int? size}) async {
    final normalized = keywords.trim();
    if (normalized.isEmpty) {
      reset();
      return;
    }

    final requestVersion = ++_requestVersion;
    _query = normalized;
    _pageSize = (size ?? defaultPageSize).clamp(1, 100);
    _page = initialPage < 0 ? 0 : initialPage;
    _results = const [];
    _totalElements = 0;
    _lastPageElementCount = 0;
    _hasNext = false;
    _hasSearched = true;
    status = LoadStatus.loading;
    error = null;
    notifyListeners();

    await _loadPage(page: _page, replace: true, requestVersion: requestVersion);
  }

  Future<void> loadNextPage() async {
    if (!_hasSearched || !_hasNext || isBusy || _query.isEmpty) return;
    final requestVersion = ++_requestVersion;
    status = LoadStatus.refreshing;
    error = null;
    notifyListeners();
    await _loadPage(
      page: _page + 1,
      replace: false,
      requestVersion: requestVersion,
    );
  }

  void reset({bool notify = true}) {
    _requestVersion += 1;
    status = LoadStatus.idle;
    error = null;
    _query = '';
    _results = const [];
    _page = -1;
    _pageSize = defaultPageSize;
    _totalElements = 0;
    _lastPageElementCount = 0;
    _hasNext = false;
    _hasSearched = false;
    if (notify && !_disposed) notifyListeners();
  }

  Future<void> _loadPage({
    required int page,
    required bool replace,
    required int requestVersion,
  }) async {
    try {
      final response = await _loader(_query, page: page, size: _pageSize);
      if (!_isCurrent(requestVersion)) return;

      final byId = <int, ContactSearchResult>{
        if (!replace)
          for (final result in _results)
            if (result.id > 0) result.id: result,
      };
      final invalidResults = <ContactSearchResult>[
        if (!replace) ..._results.where((result) => result.id <= 0),
      ];
      for (final result in response.content) {
        if (result.id > 0) {
          byId[result.id] = result;
        } else {
          invalidResults.add(result);
        }
      }

      _results = List.unmodifiable([...byId.values, ...invalidResults]);
      _page = page;
      _totalElements = response.totalElements;
      _lastPageElementCount = response.numberOfElements;
      _hasNext = response.hasNext;
      status = LoadStatus.idle;
      error = null;
      notifyListeners();
    } catch (loadError) {
      if (!_isCurrent(requestVersion)) return;
      status = LoadStatus.failed;
      error = _errorMapper(loadError);
      notifyListeners();
    }
  }

  bool _isCurrent(int requestVersion) {
    return !_disposed && requestVersion == _requestVersion;
  }

  @override
  void dispose() {
    _disposed = true;
    _requestVersion += 1;
    super.dispose();
  }
}
