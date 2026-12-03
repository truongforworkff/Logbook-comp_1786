import 'package:flutter/material.dart';

import '../logic/agenda_controller.dart';
import '../../../shared/ui/app_theme.dart';
import '../../../shared/ui/app_widgets.dart';
import 'browse_page.dart';
import '../../account/ui/account_page.dart';
import '../../chat/ui/group_access_page.dart';
import '../../chat/ui/messages_page.dart';
import '../../notifications/ui/notifications_page.dart';
import '../../schedule/ui/my_schedule_page.dart';

class ExploreShell extends StatefulWidget {
  const ExploreShell({super.key, required this.controller});
  final AgendaController controller;
  @override
  State<ExploreShell> createState() => _ExploreShellState();
}

class _ExploreShellState extends State<ExploreShell> {
  late final AppLifecycleListener _lifecycle;
  @override
  void initState() {
    super.initState();
    widget.controller.load();
    _lifecycle = AppLifecycleListener(
      onResume: widget.controller.refreshAfterResume,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      return Scaffold(
        bottomNavigationBar: BottomTabs(controller: controller),
        body: SafeArea(
          bottom: false,
          child: PageFrame(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              GroupAccessPage(controller: controller),
                        ),
                      ),
                      icon: const Icon(Icons.groups_outlined),
                      label: const Text('Join group'),
                    ),
                    IconButton(
                      tooltip: 'Messages',
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MessagesPage(controller: controller),
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline),
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationsPage(),
                        ),
                      ),
                      icon: const Icon(Icons.notifications_outlined),
                    ),
                    IconButton(
                      tooltip: 'Account',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const AccountPage(),
                        ),
                      ),
                      icon: const Icon(Icons.account_circle_outlined),
                    ),
                  ],
                ),
                BrandHeader(
                  fromCache: controller.fromCache,
                  onRefresh: controller.loading ? null : controller.load,
                ),
                if (controller.error.isNotEmpty && controller.events.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    child: Text(
                      controller.error,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                Expanded(
                  child: controller.loading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.blue,
                          ),
                        )
                      : controller.error.isNotEmpty && controller.events.isEmpty
                      ? _error(controller)
                      : controller.tab == AgendaTab.schedule
                      ? MySchedulePage(controller: controller)
                      : BrowsePage(
                          key: ValueKey(controller.tab),
                          controller: controller,
                          savedOnly: controller.tab == AgendaTab.saved,
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _error(AgendaController controller) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            color: AppColors.muted,
            size: 42,
          ),
          const SizedBox(height: 15),
          const Text(
            'Could not load events',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(controller.error, textAlign: TextAlign.center),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: controller.load,
            child: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}
