import '../../../../../config/util/app_link.dart';

import 'package:calendario2/app/components/calendar_page.dart';
import 'package:calendario2/app/components/toast.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../../config/util/app_utils.dart';

import 'package:go_router/go_router.dart';

enum OnListViewPress { appUpdate, contribution, privacyPolicy, version, dev }

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  List<Map> listViewData = [];

  static bool inDevMode = false;

  @override
  void initState() {
    super.initState();
    initList();
  }

  void initList() {
    listViewData = [];
    listViewData.addAll([
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        {
          "icon": Icons.shop_outlined,
          "title": 'Ver en Google Play',
          "color": Colors.orange,
          "onPress": OnListViewPress.appUpdate,
        },
      {
        "icon": Icons.privacy_tip_outlined,
        "color": Colors.blueGrey,
        "title": 'Política de privacidad',
        "onPress": OnListViewPress.privacyPolicy,
      },
      {
        "icon": Icons.info_outline,
        "color": Colors.blue,
        "title": 'Versión instalada',
        "onPress": OnListViewPress.version,
      },
    ]);
    // _addDevListItem();
  }

  void _addDevListItem() {
    if (inDevMode) {
      setState(() {
        listViewData.add({
          "icon": Icons.menu_open_sharp,
          "color": Colors.amberAccent,
          "title": 'Modo desarrollador',
          "onPress": OnListViewPress.dev,
        });
      });
    }
  }

  int pressTime = 0;

  void _onListViewPress(OnListViewPress value) async {
    switch (value) {
      case OnListViewPress.appUpdate:
        try {
          await AppLink.openStoreReview();
        } catch (_) {
          if (mounted) {
            Toast.toast(context, msg: 'No se pudo abrir Google Play');
          }
        }
        break;
      case OnListViewPress.contribution:
        break;
      case OnListViewPress.version:
        String mainVersion = await AppUtils.getAppVersion();
        if (!mounted) return;
        if (pressTime == 0) {
          Toast.toast(context, msg: mainVersion);
        }
        pressTime++;
        Future.delayed(const Duration(seconds: 2)).then((_) {
          pressTime = 0;
        });
        if (pressTime > 3 && kDebugMode) {
          if (!inDevMode) {
            inDevMode = true;
            _addDevListItem();
          }
        }
        break;
      case OnListViewPress.privacyPolicy:
        context.push('/privacy-policy');
        break;
      case OnListViewPress.dev:
        context.push('/dev');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          iconTheme: Theme.of(context).iconTheme,
          title: const Text('Información de la app'),
        ),
        body: ListView.separated(
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
          itemCount: listViewData.length,
          itemBuilder: (context, index) {
            final data = listViewData[index];
            return CalendarCard(
              child: ListTile(
                leading: CalendarMark(
                  data['icon'] as IconData,
                  color: data['color'] as Color,
                ),
                title: Text(data['title'] as String),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _onListViewPress(data['onPress']),
              ),
            );
          },
          separatorBuilder: (context, index) => SizedBox(height: 9.h),
        ),
      ),
    );
  }
}
