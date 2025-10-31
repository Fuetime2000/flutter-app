import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fuetime_app/utils/logger.dart';

enum LoadingState {
  idle,
  loading,
  success,
  error,
}

class LoadingStateNotifier extends ChangeNotifier {
  LoadingState _state = LoadingState.idle;
  String? _errorMessage;
  dynamic _data;

  LoadingState get state => _state;
  String? get errorMessage => _errorMessage;
  dynamic get data => _data;

  bool get isLoading => _state == LoadingState.loading;
  bool get isSuccess => _state == LoadingState.success;
  bool get isError => _state == LoadingState.error;
  bool get isIdle => _state == LoadingState.idle;

  void setLoading() {
    _state = LoadingState.loading;
    _errorMessage = null;
    notifyListeners();
  }

  void setSuccess(dynamic data) {
    _state = LoadingState.success;
    _data = data;
    _errorMessage = null;
    notifyListeners();
  }

  void setError(String errorMessage) {
    _state = LoadingState.error;
    _errorMessage = errorMessage;
    notifyListeners();
  }

  void setIdle() {
    _state = LoadingState.idle;
    _errorMessage = null;
    _data = null;
    notifyListeners();
  }

  void reset() {
    setIdle();
  }
}

class LoadingController<T> {
  final Future<T> Function() _loader;
  final Duration? _cacheDuration;
  final String? _cacheKey;

  T? _cachedData;
  DateTime? _cacheTime;
  bool _isLoading = false;
  final StreamController<T?> _dataController = StreamController<T?>.broadcast();

  LoadingController(
    this._loader, {
    Duration? cacheDuration,
    String? cacheKey,
  })  : _cacheDuration = cacheDuration,
        _cacheKey = cacheKey;

  Stream<T?> get dataStream => _dataController.stream;
  T? get cachedData => _cachedData;
  bool get isLoading => _isLoading;

  Future<T?> load({bool forceRefresh = false}) async {
    // Check if we have valid cached data
    if (!forceRefresh &&
        _cachedData != null &&
        _cacheTime != null &&
        _cacheDuration != null) {
      final elapsed = DateTime.now().difference(_cacheTime!);
      if (elapsed < _cacheDuration) {
        AppLogger.debug('Using cached data for ${_cacheKey ?? 'unknown'}');
        _dataController.add(_cachedData);
        return _cachedData;
      }
    }

    if (_isLoading) {
      AppLogger.debug('Already loading, returning cached data if available');
      return _cachedData;
    }

    _isLoading = true;
    _dataController.add(null); // Indicate loading state

    try {
      AppLogger.debug('Loading data for ${_cacheKey ?? 'unknown'}');
      final data = await _loader();

      _cachedData = data;
      _cacheTime = DateTime.now();
      _dataController.add(data);

      AppLogger.debug('Successfully loaded data for ${_cacheKey ?? 'unknown'}');
      return data;
    } catch (e, stackTrace) {
      AppLogger.error('Error loading data for ${_cacheKey ?? 'unknown'}', error: e, stackTrace: stackTrace);
      _dataController.addError(e);
      rethrow;
    } finally {
      _isLoading = false;
    }
  }

  void invalidateCache() {
    _cachedData = null;
    _cacheTime = null;
    AppLogger.debug('Cache invalidated for ${_cacheKey ?? 'unknown'}');
  }

  void dispose() {
    _dataController.close();
  }
}

// Loading widgets
class LoadingIndicator extends StatelessWidget {
  final double? size;
  final Color? color;

  const LoadingIndicator({
    super.key,
    this.size,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size ?? 24,
      height: size ?? 24,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        valueColor: AlwaysStoppedAnimation<Color>(
          color ?? Theme.of(context).primaryColor,
        ),
      ),
    );
  }
}

class LoadingButton extends StatefulWidget {
  final Future<void> Function() onPressed;
  final String text;
  final Widget? loadingWidget;
  final bool initialLoading;

  const LoadingButton({
    super.key,
    required this.onPressed,
    required this.text,
    this.loadingWidget,
    this.initialLoading = false,
  });

  @override
  State<LoadingButton> createState() => _LoadingButtonState();
}

class _LoadingButtonState extends State<LoadingButton> {
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _isLoading = widget.initialLoading;
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: _isLoading ? null : _handlePress,
      child: _isLoading
          ? (widget.loadingWidget ?? const LoadingIndicator(size: 16))
          : Text(widget.text),
    );
  }

  Future<void> _handlePress() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      await widget.onPressed();
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}

// Skeleton loading widget for better UX
class SkeletonLoader extends StatelessWidget {
  final double height;
  final double width;
  final BorderRadius? borderRadius;

  const SkeletonLoader({
    super.key,
    this.height = 16,
    this.width = double.infinity,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: borderRadius ?? BorderRadius.circular(4),
      ),
    );
  }
}

// Profile skeleton loader
class ProfileSkeletonLoader extends StatelessWidget {
  const ProfileSkeletonLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const SkeletonLoader(
                height: 80,
                width: 80,
                borderRadius: BorderRadius.all(Radius.circular(40)),
              ),
              const SizedBox(height: 16),
              const SkeletonLoader(height: 20, width: 150),
              const SizedBox(height: 8),
              const SkeletonLoader(height: 16, width: 100),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    children: [
                      const SkeletonLoader(height: 20, width: 40),
                      const SizedBox(height: 4),
                      SkeletonLoader(height: 14, width: 60, borderRadius: BorderRadius.circular(2)),
                    ],
                  ),
                  Column(
                    children: [
                      const SkeletonLoader(height: 20, width: 40),
                      const SizedBox(height: 4),
                      SkeletonLoader(height: 14, width: 60, borderRadius: BorderRadius.circular(2)),
                    ],
                  ),
                  Column(
                    children: [
                      const SkeletonLoader(height: 20, width: 40),
                      const SizedBox(height: 4),
                      SkeletonLoader(height: 14, width: 60, borderRadius: BorderRadius.circular(2)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 5,
          itemBuilder: (context, index) => Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const SkeletonLoader(
                  height: 40,
                  width: 40,
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SkeletonLoader(height: 16, width: 120),
                      const SizedBox(height: 4),
                      const SkeletonLoader(height: 14, width: 80),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// Generic data loader widget
class DataLoader<T> extends StatefulWidget {
  final Future<T> Function() loader;
  final Widget Function(T data) builder;
  final Widget Function(String error)? errorBuilder;
  final Widget? loadingWidget;
  final Widget? emptyWidget;
  final bool showRetryButton;
  final Duration? cacheDuration;

  const DataLoader({
    super.key,
    required this.loader,
    required this.builder,
    this.errorBuilder,
    this.loadingWidget,
    this.emptyWidget,
    this.showRetryButton = true,
    this.cacheDuration,
  });

  @override
  State<DataLoader<T>> createState() => _DataLoaderState<T>();
}

class _DataLoaderState<T> extends State<DataLoader<T>> {
  late LoadingController<T> _controller;
  T? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = LoadingController<T>(
      widget.loader,
      cacheDuration: widget.cacheDuration,
    );

    _controller.dataStream.listen(
      (data) => setState(() => _data = data),
      onError: (error) => setState(() => _error = error.toString()),
    );

    _loadData();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _error = null);
    try {
      await _controller.load();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      if (widget.errorBuilder != null) {
        return widget.errorBuilder!(_error!);
      }

      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Something went wrong',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
            textAlign: TextAlign.center,
          ),
          if (widget.showRetryButton) ...[
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadData,
              child: const Text('Try Again'),
            ),
          ],
        ],
      );
    }

    if (_data == null) {
      return widget.loadingWidget ?? const Center(child: LoadingIndicator());
    }

    return widget.builder(_data as T);
  }
}
