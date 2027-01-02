import 'package:calendario2/app/components/calendar_page.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../components/ad_banner_slot.dart';
import '../../../controllers/ads_service.dart';
import '../../sync/services/account_access_gate.dart';
import '../providers/reward_wallet_provider.dart';

class RewardsView extends ConsumerStatefulWidget {
  const RewardsView({super.key});

  @override
  ConsumerState<RewardsView> createState() => _RewardsViewState();
}

class _RewardsViewState extends ConsumerState<RewardsView> {
  bool _loadingAd = false;
  static const int _videoReward = 10;

  void _onVideoButtonPressed(bool adsAllowed) {
    if (!adsAllowed) {
      _showConsentRequiredDialog();
      return;
    }
    _watchVideo();
  }

  Future<void> _showConsentRequiredDialog() async {
    final activate = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.privacy_tip_outlined),
        title: const Text('Activa los anuncios para continuar'),
        content: const Text(
          'Para acceder a los vídeos de recompensas el consentimiento de anuncios tiene que estar activado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Activar anuncios'),
          ),
        ],
      ),
    );
    if (activate == true && mounted) {
      await CalendarioAds.showPrivacyOptions();
      if (mounted) setState(() {});
    }
  }

  Future<void> _watchVideo() async {
    if (_loadingAd) return;
    setState(() => _loadingAd = true);
    final available = await CalendarioAds.showRewarded(
      onRewardEarned: (points) {
        unawaited(ref.read(rewardWalletProvider.notifier).addPoints(points));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('¡Has ganado $points puntos!')),
          );
        }
      },
    );
    if (!mounted) return;
    setState(() => _loadingAd = false);
    if (!available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'El vídeo todavía no está disponible. Inténtalo de nuevo en unos segundos.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wallet = ref.watch(rewardWalletProvider);
    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/menu');
              }
            },
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Volver al menú',
          ),
          title: const Text('Recompensas'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: wallet.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stack) =>
                      Center(child: Text('No se pudo cargar el saldo: $error')),
                  data: (data) => ListView(
                    padding: EdgeInsets.fromLTRB(18.w, 16.h, 18.w, 20.h),
                    children: [
                      CalendarCard(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Row(
                            children: [
                              const CalendarMark(Icons.stars_rounded),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Tus puntos'),
                                    AnimatedSwitcher(
                                      duration: CalendarSurfaces.motion(
                                        context,
                                      ),
                                      child: Text(
                                        '${data.balance}',
                                        key: ValueKey(data.balance),
                                        style: CalendarSurfaces.title(
                                          theme.colorScheme.onSurface,
                                          34,
                                        ),
                                      ),
                                    ),
                                    const Text('Puntos disponibles'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 24.h),
                      Text(
                        'Consigue puntos',
                        style: TextStyle(
                          fontSize: 19.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.privacy_tip_outlined,
                            size: 18.sp,
                            color: theme.colorScheme.primary,
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              'Aviso: para acceder a los vídeos de recompensas el consentimiento de anuncios tiene que estar activado. Si está en «No», es posible que no se sirvan vídeos.',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6.h),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => CalendarioAds.showPrivacyOptions(),
                          child: const Text('Revisar opciones de privacidad'),
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18.r),
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(16.w),
                          child: Row(
                            children: [
                              Container(
                                width: 48.w,
                                height: 48.w,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(14.r),
                                ),
                                child: Icon(
                                  Icons.play_circle_fill_rounded,
                                  color: theme.colorScheme.primary,
                                  size: 30.sp,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Ver un vídeo',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(height: 3.h),
                                    Text(
                                      'Completa el anuncio para ganar $_videoReward puntos',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: 8.w),
                              ValueListenableBuilder<bool>(
                                valueListenable: CalendarioAds.adsPermission,
                                builder: (context, adsAllowed, _) =>
                                    ValueListenableBuilder<bool>(
                                      valueListenable:
                                          CalendarioAds.personalizedAdsConsent,
                                      builder: (context, personalized, _) {
                                        final enabled =
                                            adsAllowed &&
                                            personalized &&
                                            !_loadingAd;
                                        return FilledButton(
                                          onPressed: _loadingAd
                                              ? null
                                              : () => _onVideoButtonPressed(
                                                  adsAllowed && personalized,
                                                ),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: enabled
                                                ? null
                                                : theme.colorScheme.onSurface
                                                      .withValues(alpha: .12),
                                            foregroundColor: enabled
                                                ? null
                                                : theme.colorScheme.onSurface
                                                      .withValues(alpha: .38),
                                          ),
                                          child: _loadingAd
                                              ? SizedBox(
                                                  width: 18.w,
                                                  height: 18.w,
                                                  child:
                                                      const CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                      ),
                                                )
                                              : const Text('Ver'),
                                        );
                                      },
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Text(
                        'Más formas de conseguir puntos estarán disponibles próximamente.',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      SizedBox(height: 24.h),
                      if (!AccountAccessGate.requireRewards)
                        const Card(
                          child: ListTile(
                            leading: Icon(Icons.stars_outlined),
                            title: Text('Recompensas opcionales'),
                            subtitle: Text(
                              'Puedes seguir acumulando puntos. Registrarte e iniciar sesión no requiere puntos ni consume tu saldo.',
                            ),
                          ),
                        )
                      else ...[
                        Text(
                          'Acceso a cuenta',
                          style: TextStyle(
                            fontSize: 19.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 10.h),
                        Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18.r),
                            side: BorderSide(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(16.w),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Activa el login y el registro de la app con un código de acceso.',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                                SizedBox(height: 8.h),
                                FutureBuilder<RewardAccessStatus>(
                                  future: AccountAccessGate.rewardStatus(),
                                  builder: (context, statusSnapshot) {
                                    if (!statusSnapshot.hasData) {
                                      return const LinearProgressIndicator();
                                    }
                                    final status = statusSnapshot.data!;
                                    final progress =
                                        status.earnedInCurrentPeriod;
                                    final remainingPoints =
                                        AccountAccessGate.requiredRewardPoints -
                                        progress;
                                    final remainingVideos = remainingPoints <= 0
                                        ? 0
                                        : (remainingPoints /
                                                  AccountAccessGate
                                                      .rewardPointsPerVideo)
                                              .ceil();
                                    final end = status.periodEnd;
                                    final endLabel = end == null
                                        ? ''
                                        : '${end.day.toString().padLeft(2, '0')}/'
                                              '${end.month.toString().padLeft(2, '0')}/'
                                              '${end.year}';
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (progress >=
                                                AccountAccessGate
                                                    .requiredRewardPoints &&
                                            CalendarioAds
                                                .hasPersonalizedAdsConsent)
                                          FutureBuilder<String>(
                                            future:
                                                AccountAccessGate.earnedCode(),
                                            builder: (context, codeSnapshot) {
                                              if (!codeSnapshot.hasData) {
                                                return const LinearProgressIndicator();
                                              }
                                              return Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Tu código de acceso:',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                  SizedBox(height: 4.h),
                                                  SelectableText(
                                                    codeSnapshot.data!,
                                                    style: TextStyle(
                                                      fontSize: 22.sp,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: 2,
                                                    ),
                                                  ),
                                                  SizedBox(height: 6.h),
                                                  const Text(
                                                    'Introdúcelo en Ajustes → Login o Registro para activar o renovar el acceso en este dispositivo.',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                          )
                                        else if (progress >=
                                            AccountAccessGate
                                                .requiredRewardPoints)
                                          Text(
                                            'Ya tienes los puntos necesarios. Activa el consentimiento de anuncios en Opciones de privacidad para ver tu código.',
                                            style: TextStyle(
                                              fontSize: 12.sp,
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          )
                                        else
                                          Text(
                                            'Consigue ${AccountAccessGate.requiredRewardPoints} puntos '
                                            '(${AccountAccessGate.requiredRewardPoints} ÷ '
                                            '${AccountAccessGate.rewardPointsPerVideo} vídeos recompensados) '
                                            'en el periodo para activar o renovar el acceso. Te faltan '
                                            '$remainingPoints puntos '
                                            '($remainingVideos vídeos).',
                                            style: TextStyle(
                                              fontSize: 12.sp,
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        SizedBox(height: 10.h),
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              CalendarioAds.showPrivacyOptions(),
                                          icon: const Icon(
                                            Icons.privacy_tip_outlined,
                                          ),
                                          label: const Text(
                                            'Opciones de privacidad de anuncios',
                                          ),
                                        ),
                                        if (end != null) ...[
                                          SizedBox(height: 8.h),
                                          Text(
                                            'Periodo hasta $endLabel · '
                                            '${status.isActive ? 'Acceso activo' : 'Acceso caducado'} · '
                                            '$progress/${AccountAccessGate.requiredRewardPoints} puntos en este periodo.',
                                            style: TextStyle(
                                              fontSize: 12.sp,
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      SizedBox(height: 24.h),
                      Text(
                        'Actividad reciente',
                        style: TextStyle(
                          fontSize: 19.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      if (data.history.isEmpty)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 22.h),
                          child: Text(
                            'Todavía no has conseguido puntos.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        ...data.history.map(
                          (entry) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const CircleAvatar(
                              child: Icon(Icons.play_arrow_rounded),
                            ),
                            title: const Text('Anuncio recompensado'),
                            subtitle: Text(
                              '${entry.date.day.toString().padLeft(2, '0')}/${entry.date.month.toString().padLeft(2, '0')}/${entry.date.year} · ${entry.date.hour.toString().padLeft(2, '0')}:${entry.date.minute.toString().padLeft(2, '0')}',
                            ),
                            trailing: Text(
                              '+${entry.points}',
                              style: TextStyle(
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      SizedBox(height: 12.h),
                      Text(
                        'Modo de prueba: los puntos se guardan en este dispositivo y no tienen valor económico.',
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const AdBannerSlot(),
            ],
          ),
        ),
      ),
    );
  }
}
