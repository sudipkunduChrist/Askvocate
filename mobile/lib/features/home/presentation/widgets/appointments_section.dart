import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_status_badge.dart';
import '../../domain/home_models.dart';

/// Horizontal list of upcoming consultations on the client Home feed.
class AppointmentsSection extends StatelessWidget {
  const AppointmentsSection({
    super.key,
    required this.appointments,
    required this.onAppointmentTap,
  });

  final List<HomeAppointment> appointments;
  final ValueChanged<HomeAppointment> onAppointmentTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: AppSectionHeader(title: 'Upcoming Appointments'),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 124,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            itemCount: appointments.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) {
              final appointment = appointments[index];
              return _AppointmentCard(
                appointment: appointment,
                onTap: () => onAppointmentTap(appointment),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.appointment, required this.onTap});

  final HomeAppointment appointment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final isOnline = appointment.type.toLowerCase() == 'online';
    final isConfirmed = appointment.status.toLowerCase() == 'confirmed';

    return SizedBox(
      width: 276,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(
                    appointment.initials,
                    style: context.text.labelMedium?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.lawyerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${appointment.date} · ${appointment.time}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                AppStatusBadge(
                  label: appointment.type,
                  kind: isOnline ? AppStatusKind.info : AppStatusKind.neutral,
                  icon: isOnline
                      ? Icons.videocam_rounded
                      : Icons.location_on_outlined,
                ),
                AppStatusBadge(
                  label: appointment.status,
                  kind: isConfirmed
                      ? AppStatusKind.success
                      : AppStatusKind.warning,
                  icon: isConfirmed
                      ? Icons.check_circle_rounded
                      : Icons.schedule_rounded,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
