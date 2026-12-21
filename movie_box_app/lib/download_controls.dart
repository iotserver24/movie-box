import 'package:flutter/material.dart';

import 'library.dart';
import 'theme.dart';

class DownloadControls extends StatelessWidget {
  final DownloadTask task;
  const DownloadControls({super.key, required this.task});

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: task,
    builder: (context, _) {
      if (task.complete ||
          task.cancelled ||
          (!task.active && task.error == null)) {
        return const SizedBox.shrink();
      }
      final total = task.total;
      final progress = total != null && total > 0
          ? (task.received / total).clamp(0.0, 1.0)
          : null;
      final received = (task.received / 1048576).toStringAsFixed(1);
      final failed = !task.active && task.error != null;
      final statusColor = failed
          ? AppColors.danger
          : task.paused
          ? AppColors.star
          : AppColors.accentBright;
      final percent = progress == null ? null : '${(progress * 100).round()}%';

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  task.statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (percent != null && task.active)
                Text(
                  percent,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (task.active)
            ClipRRect(
              borderRadius: AppRadii.pillAll,
              child: LinearProgressIndicator(
                value: task.paused ? (progress ?? 0) : progress,
                minHeight: 6,
                backgroundColor: AppColors.surfaceHighlight,
                color: statusColor,
                semanticsLabel: '${task.title.title} download progress',
              ),
            ),
          const SizedBox(height: 8),
          Text(
            total == null || total <= 0
                ? '$received MB'
                : '$received / ${(total / 1048576).toStringAsFixed(1)} MB',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (task.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                task.error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12.5,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (task.paused)
                TextButton.icon(
                  onPressed: () => _run(context, task.resume),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Resume download'),
                )
              else if (task.active)
                TextButton.icon(
                  onPressed: () => _run(context, task.pause),
                  icon: const Icon(Icons.pause_rounded, size: 18),
                  label: const Text('Pause download'),
                )
              else
                TextButton.icon(
                  onPressed: () => _run(context, task.retry),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry download'),
                ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                ),
                onPressed: () => _run(context, task.cancel),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Cancel download'),
              ),
            ],
          ),
        ],
      );
    },
  );
}
