import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors.dart';

class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.builder,
    this.onRetry,
    this.loading,
    this.isEmpty,
    this.empty,
    this.keepPreviousOnError = true,
  });

  final AsyncValue<T> value;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback? onRetry;
  final Widget? loading;
  final bool Function(T data)? isEmpty;
  final Widget? empty;
  final bool keepPreviousOnError;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipError: keepPreviousOnError,
      skipLoadingOnReload: true,
      data: (data) {
        if (isEmpty?.call(data) ?? false) {
          return empty ?? const EmptyState(title: 'Nothing to show');
        }
        final content = builder(context, data);
        if (keepPreviousOnError && value.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: _RefreshErrorBanner(
                  message: _errorMessage(value.error!),
                ),
              ),
              content,
            ],
          );
        }
        return content;
      },
      loading: () =>
          loading ??
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          ),
      error: (error, stackTrace) =>
          ErrorStateView(error: error, onRetry: onRetry),
    );
  }
}

String _errorMessage(Object error) {
  if (error is AppError) return error.message;
  return error.toString();
}

class _RefreshErrorBanner extends StatelessWidget {
  const _RefreshErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      message,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.error,
      ),
    );
  }
}

class ErrorStateView extends ConsumerWidget {
  const ErrorStateView({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final appError = error is AppError ? error as AppError : null;
    final unsupported = appError?.isUnsupported ?? false;
    final offline = appError?.isOffline ?? false;

    final IconData icon = unsupported
        ? Icons.block
        : offline
        ? Icons.cloud_off
        : Icons.error_outline;

    final String title = unsupported
        ? 'Not supported'
        : (appError?.title ?? 'Something went wrong');

    final String message = unsupported
        ? '${appError!.message}\n\nAdGuard Home 0.107 servers that lack this endpoint hide the '
              'corresponding controls in AGH Manager.'
        : (appError?.message ?? error.toString());

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 48,
              color: unsupported
                  ? theme.colorScheme.outline
                  : theme.colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null && !unsupported) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String title;
  final String? message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class UnsupportedNotice extends StatelessWidget {
  const UnsupportedNotice({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.block, color: theme.colorScheme.outline),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message ??
                    'This feature is not available on the server. The controls are hidden.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LoadingList extends StatelessWidget {
  const LoadingList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        LinearProgressIndicator(),
        SizedBox(height: 16),
        Center(child: Text('Loading…')),
      ],
    );
  }
}
