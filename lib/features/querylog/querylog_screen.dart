import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/server_providers.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../data/models/models.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/async_view.dart';
import '../../widgets/form_fields.dart';
import 'querylog_controller.dart';

class QueryLogScreen extends ConsumerStatefulWidget {
  const QueryLogScreen({super.key});

  @override
  ConsumerState<QueryLogScreen> createState() => _QueryLogScreenState();
}

class _QueryLogScreenState extends ConsumerState<QueryLogScreen>
    with WidgetsBindingObserver {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;
  late final QueryLogController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Cache the notifier: dispose() cannot use ref after the widget unmounts.
    _controller = ref.read(queryLogControllerProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.load();
      _controller.startLive(ref.read(settingsProvider).queryLogPoll);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _controller.stopLive();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.resumeLive();
    } else {
      _controller.pauseLive();
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _controller.setSearch(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(queryLogControllerProvider);

    ref.listen<Duration>(
      settingsProvider.select((settings) => settings.queryLogPoll),
      (previous, next) {
        if (_controller.wantsLive && next > Duration.zero) {
          _controller.startLive(next);
        } else if (next <= Duration.zero) {
          _controller.stopLive();
        }
      },
    );

    ref.listen<String?>(
      activeProfileProvider.select((profile) => profile?.id),
      (previous, next) {
        if (previous != next) {
          _controller.load();
        }
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Query log'),
        actions: [
          IconButton(
            tooltip: state.live ? 'Live tail on' : 'Live tail off',
            onPressed: () {
              if (state.live) {
                _controller.stopLive();
              } else {
                _controller.startLive(ref.read(settingsProvider).queryLogPoll);
              }
            },
            icon: Icon(
              state.live ? Icons.podcasts : Icons.podcasts_outlined,
              color: state.live ? Theme.of(context).colorScheme.primary : null,
            ),
          ),
          IconButton(
            tooltip: 'Filters',
            onPressed: () => _showFilterSheet(context, ref, state.filter),
            icon: Badge(
              isLabelVisible: state.filter.reasons.isNotEmpty,
              label: Text('${state.filter.reasons.length}'),
              child: const Icon(Icons.filter_list),
            ),
          ),
          IconButton(
            tooltip: 'Query log settings',
            onPressed: () => context.push('/querylog/settings'),
            icon: const Icon(Icons.tune),
          ),
          IconButton(
            tooltip: 'Clear log',
            onPressed: () => _clearLog(context),
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Filter by domain or client',
                      isDense: true,
                      border: const OutlineInputBorder(),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _search.clear();
                                _controller.setSearch('');
                              },
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (state.filter.reasons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final reason in state.filter.reasons)
                      Chip(
                        label: Text(FilteringReasons.label(reason)),
                        visualDensity: VisualDensity.compact,
                        onDeleted: () {
                          final remaining = state.filter.reasons
                              .where((item) => item != reason)
                              .toList(growable: false);
                          _controller.setReasons(remaining);
                        },
                      ),
                  ],
                ),
              ),
            ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: InlineError(
                      message: state.error is AppError
                          ? (state.error! as AppError).message
                          : state.error.toString(),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _controller.load(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: state.loading && state.items.isEmpty
                ? const LoadingList()
                : RefreshIndicator(
                    onRefresh: () => _controller.load(),
                    child: state.items.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              EmptyState(
                                icon: Icons.receipt_long_outlined,
                                title: 'No entries',
                                message:
                                    'The query log is empty or the current filters '
                                    'exclude everything.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: EdgeInsets.only(
                              bottom: 24 + MediaQuery.paddingOf(context).bottom,
                            ),
                            itemCount: state.items.length + 1,
                            separatorBuilder: (context, index) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              if (index == state.items.length) {
                                return _LoadMoreTile(
                                  hasMore: state.hasMore,
                                  atCap: state.atCap,
                                  loading: state.loadingMore,
                                  onLoadMore: _controller.loadMore,
                                );
                              }
                              final item = state.items[index];
                              return _QueryLogTile(
                                item: item,
                                onTap: () => _showDetail(context, ref, item),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _clearLog(BuildContext context) async {
    final confirmed = await confirmAction(
      context,
      title: 'Clear query log',
      message:
          'Delete all query log entries from the server? This cannot be undone.',
      confirmLabel: 'Clear',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await _controller.clearLog();
      if (!context.mounted) return;
      showMessage(context, 'Query log cleared.');
    } catch (error) {
      if (!context.mounted) return;
      showErrorSnack(context, error);
    }
  }

  Future<void> _showFilterSheet(
    BuildContext context,
    WidgetRef ref,
    QueryLogFilter filter,
  ) async {
    var selected = [...filter.reasons];
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Filter by reason',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final reason in FilteringReasons.all)
                      FilterChip(
                        label: Text(FilteringReasons.label(reason)),
                        selected: selected.contains(reason),
                        onSelected: (value) => setState(() {
                          if (value) {
                            selected.add(reason);
                          } else {
                            selected.remove(reason);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() => selected = []),
                      child: const Text('Reset'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.of(sheetContext).pop(selected),
                      child: const Text('Apply'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result == null) return;
    await _controller.setReasons(result);
  }

  Future<void> _showDetail(
    BuildContext context,
    WidgetRef ref,
    QueryLogItem item,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          builder: (context, scrollController) => ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  _ReasonIcon(item: item, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.domain.isEmpty ? 'unknown domain' : item.domain,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  StatusPill(
                    label: FilteringReasons.label(item.reason),
                    ok: !item.isBlocked,
                  ),
                ],
              ),
              const Divider(height: 24),
              InfoRow(label: 'Time', value: formatDateTime(item.time)),
              InfoRow(
                label: 'Client',
                value: '${item.clientLabel} (${item.client})',
              ),
              if (item.clientId.isNotEmpty)
                InfoRow(label: 'Client ID', value: item.clientId),
              InfoRow(
                label: 'Question',
                value: item.question == null
                    ? 'unknown'
                    : '${item.question!.displayName} ${item.question!.type}',
              ),
              InfoRow(label: 'Status', value: item.status),
              InfoRow(
                label: 'Upstream',
                value: item.upstream.isEmpty ? 'local' : item.upstream,
              ),
              InfoRow(
                label: 'Processing time',
                value: '${item.elapsedMs.toStringAsFixed(1)} ms',
              ),
              InfoRow(label: 'Cached', value: item.cached ? 'yes' : 'no'),
              if (item.ecs.isNotEmpty)
                InfoRow(label: 'Client subnet', value: item.ecs),
              if (item.serviceName != null && item.serviceName!.isNotEmpty)
                InfoRow(label: 'Blocked service', value: item.serviceName!),
              if (item.rules.isNotEmpty)
                InfoRow(
                  label: 'Applied rules',
                  value: item.rules
                      .map((rule) => rule.text)
                      .where((text) => text.isNotEmpty)
                      .join('\n'),
                  monospace: true,
                ),
              if (item.answer.isNotEmpty)
                InfoRow(
                  label: 'Answer',
                  value: item.answer
                      .map((answer) => '${answer.type} ${answer.value}')
                      .join('\n'),
                  monospace: true,
                ),
              if (item.domain.isNotEmpty) ...[
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _addRule(ref, item, allow: false);
                        },
                        icon: const Icon(Icons.block),
                        label: const Text('Block domain'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _addRule(ref, item, allow: true);
                        },
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Allow domain'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addRule(
    WidgetRef ref,
    QueryLogItem item, {
    required bool allow,
  }) async {
    final rule = allow ? '@@||${item.domain}^' : '||${item.domain}^';
    try {
      final connection = await ref.read(activeConnectionProvider.future);
      if (connection == null) throw AppError.noServerSelected();
      final status = await connection.api.filtering.status();
      if (status.userRules.contains(rule)) {
        if (!mounted) return;
        showMessage(context, 'The rule $rule already exists.');
        return;
      }
      await connection.api.filtering.setRules([...status.userRules, rule]);
      ref.invalidate(filteringStatusProvider);
      if (!mounted) return;
      showMessage(context, 'Added rule $rule');
    } catch (error) {
      if (!mounted) return;
      showErrorSnack(context, error);
    }
  }
}

class _QueryLogTile extends StatelessWidget {
  const _QueryLogTile({required this.item, required this.onTap});

  final QueryLogItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      leading: _ReasonIcon(item: item),
      title: Text(
        item.domain.isEmpty ? 'unknown domain' : item.domain,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${item.clientLabel} · ${formatClock(item.time)} · ${item.status}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            item.cached ? 'cached' : '${item.elapsedMs.toStringAsFixed(0)} ms',
            style: theme.textTheme.labelSmall,
          ),
          if (item.question != null)
            Text(item.question!.type, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _ReasonIcon extends StatelessWidget {
  const _ReasonIcon({required this.item, this.size = 20});

  final QueryLogItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (item.isBlocked) {
      return Icon(Icons.block, color: scheme.error, size: size);
    }
    if (item.isRewrite) {
      return Icon(Icons.alt_route, color: scheme.tertiary, size: size);
    }
    if (item.filteringReasonAllowlisted) {
      return Icon(
        Icons.check_circle_outline,
        color: scheme.primary,
        size: size,
      );
    }
    return Icon(Icons.dns_outlined, color: scheme.outline, size: size);
  }
}

extension on QueryLogItem {
  bool get filteringReasonAllowlisted =>
      reason == FilteringReasons.notFilteredWhiteList;
}

class _LoadMoreTile extends StatelessWidget {
  const _LoadMoreTile({
    required this.hasMore,
    required this.atCap,
    required this.loading,
    required this.onLoadMore,
  });

  final bool hasMore;
  final bool atCap;
  final bool loading;
  final Future<void> Function() onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (atCap) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: Text(
            'Showing the newest 2,000 entries. Older entries are not loaded.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (!hasMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('End of the log')),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Center(
        child: OutlinedButton(
          onPressed: () => onLoadMore(),
          child: const Text('Load older entries'),
        ),
      ),
    );
  }
}
