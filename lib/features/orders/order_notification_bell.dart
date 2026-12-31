import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/widgets/ongkirin_components.dart';
import '../../data/repositories/fulfillment_repository.dart';
import '../info/notifications_screen.dart';

Future<void> openOrderInbox(
  BuildContext context,
  FulfillmentRepository repository,
  ValueChanged<String> onOrder,
) async {
  final order = await Navigator.of(context).push<String>(
    MaterialPageRoute(
      builder: (_) => NotificationsScreen(repository: repository),
    ),
  );
  if (context.mounted && order != null) onOrder(order);
}

class OrderNotificationBell extends StatefulWidget {
  const OrderNotificationBell({
    super.key,
    required this.repository,
    required this.onOrder,
  });

  final FulfillmentRepository repository;
  final ValueChanged<String> onOrder;

  @override
  State<OrderNotificationBell> createState() => _BellState();
}

class _BellState extends State<OrderNotificationBell> {
  late final Timer _timer;
  late final AppLifecycleListener _listener;
  int? _count;
  int _epoch = 0;
  bool _inFlight = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _refresh);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          ModalRoute.of(context)?.isCurrent == true &&
          !_inFlight) {
        _refresh();
      }
    });
    _refresh();
  }

  @override
  void dispose() {
    _timer.cancel();
    _listener.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final epoch = ++_epoch;
    _inFlight = true;
    int? count;
    try {
      count = (await widget.repository.inbox(unread: true)).unreadCount;
    } on FulfillmentFailure {
      // Never retain an old unread badge or claim zero on a failed read.
      count = null;
    }
    if (mounted && epoch == _epoch) {
      _inFlight = false;
      if (_count != count) setState(() => _count = count);
    }
  }

  @override
  Widget build(BuildContext context) => HeaderPillAction(
    tooltip: 'Notifikasi pesanan',
    icon: Icons.notifications_none_rounded,
    badgeCount: _count ?? 0,
    onPressed: () async {
      await openOrderInbox(context, widget.repository, widget.onOrder);
      if (mounted) _refresh();
    },
  );
}
