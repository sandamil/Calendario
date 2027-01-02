import 'package:calendario2/app/components/calendar_page.dart';
import 'package:go_router/go_router.dart';
import 'package:calendario2/app/modules/ajustes/views/pages/util/cloud_messaging_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../components/toast.dart';

enum OnListViewPress { cloudMessageToken, appLog }

class DevPage extends StatelessWidget {
  const DevPage({super.key});

  final List<Map> listViewData = const [
    {
      "icon": Icons.vpn_key_outlined,
      "title": "Firebase Installation ID",
      "color": Colors.green,
      "onPress": OnListViewPress.cloudMessageToken,
    },
    {
      "icon": Icons.info_outline,
      "title": "App Log",
      "color": Colors.yellow,
      "onPress": OnListViewPress.appLog,
    },
  ];

  void _onListViewPress(BuildContext context, OnListViewPress value) async {
    switch (value) {
      case OnListViewPress.cloudMessageToken:
        final token = await CloudMessagingUtils.getInstallationId();
        if (!context.mounted) return;

        Toast.toast(
          context,
          msg: token == null
              ? "No se pudo obtener el identificador"
              : "Identificador copiado",
        );
        await Clipboard.setData(ClipboardData(text: token ?? ''));
        break;
      case OnListViewPress.appLog:
        context.push('/log-console');
        break;
    }
  }

  @override
  Widget build(BuildContext context) => CalendarPage(
    child: Scaffold(
      appBar: AppBar(title: const Text('Diagnóstico')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final item in listViewData)
              CalendarCard(
                child: ListTile(
                  leading: CalendarMark(item['icon'], color: item['color']),
                  title: Text(item['title']),
                  onTap: () => _onListViewPress(context, item['onPress']),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
