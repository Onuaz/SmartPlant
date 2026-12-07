
import 'package:flutter/material.dart';
import '../models/plant.dart';

class DashboardScreen extends StatelessWidget {
  final List<Plant> plants;
  final ValueChanged<Plant> onWater, onEdit;
  final VoidCallback onRefresh, onSimulate;
  final bool syncing;
  final bool sensorEnabled;
  final bool pumpEnabled;
  final String? error;

  const DashboardScreen({
    super.key,
    required this.plants,
    required this.onWater,
    required this.onEdit,
    required this.onRefresh,
    required this.onSimulate,
    required this.syncing,
    required this.sensorEnabled,
    required this.pumpEnabled,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dry = plants.where((p) => p.isDry).length;
    final due = plants.where((p) => p.due).length;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          Text(
            'Your garden',
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          Text(
            'A little care goes a long way.',
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: syncing ? null : onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh readings'),
              ),
              FilledButton.tonalIcon(
                onPressed: syncing ? null : onSimulate,
                icon: const Icon(Icons.science_outlined),
                label: const Text('Simulate dry soil'),
              ),
            ],
          ),

          if (syncing) const LinearProgressIndicator(),

          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                error!,
                style: TextStyle(color: colors.error),
              ),
            ),

          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colors.primary,
                  colors.primaryContainer,
                ],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'GARDEN OVERVIEW',
                  style: TextStyle(
                    color: colors.onPrimary,
                    fontSize: 12,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    _stat(
                      '${plants.length}',
                      'Plants',
                      colors.onPrimary,
                    ),
                    _stat(
                      '$dry',
                      'Low moisture',
                      colors.onPrimary,
                    ),
                    _stat(
                      '$due',
                      'Due to water',
                      colors.onPrimary,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  sensorEnabled
                      ? 'Live sensor connected for Purple Celosia'
                      : 'Demo mode • Moisture readings are simulated',
                  style: TextStyle(
                    color: colors.onPrimary.withValues(alpha: .85),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          Text(
            'Your plants',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),

          const SizedBox(height: 8),

          if (plants.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(22),
                child: Text(
                  'No plants yet. Add one from My Plants.',
                ),
              ),
            ),

          for (final p in plants)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: colors.primaryContainer,
                          child: Icon(
                            Icons.local_florist_rounded,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                p.isDry
                                    ? 'Needs attention'
                                    : 'Monitoring active',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Chip(
                          label: Text(p.isDry ? 'Dry' : 'Healthy'),
                          avatar: Icon(
                            p.isDry
                                ? Icons.warning_amber
                                : Icons.check_circle,
                            size: 16,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Soil moisture'),
                        Text(
                          '${p.moisture}%',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 9),

                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: LinearProgressIndicator(
                        value: p.moisture / 100,
                        minHeight: 11,
                        backgroundColor:
                            colors.surfaceContainerHighest,
                        color: p.isDry
                            ? colors.error
                            : colors.primary,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      '${p.autoEnabled ? 'Auto ON' : 'Auto OFF'}  •  Alert at ${p.threshold}%  •  '
                      '${p.waterMl} mL every '
                      '${p.intervalDays} day(s)',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      p.due
                          ? 'Watering reminder: due'
                          : 'Watering reminder: up to date',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 15),

                    Wrap(
                      spacing: 9,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: syncing
                              ? null
                              : () => onWater(p),
                          icon: const Icon(
                            Icons.water_drop_outlined,
                            size: 18,
                          ),
                          label: Text(pumpEnabled && p.physical ? 'Water now' : 'Water Now (demo)'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => onEdit(p),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 18,
                          ),
                          label: const Text('Edit'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: color),
          ),
        ],
      ),
    );
  }
}
