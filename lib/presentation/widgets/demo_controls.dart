import 'package:flutter/material.dart';

import '../visits_controller.dart';

class DemoControls extends StatelessWidget {
  const DemoControls({super.key, required this.controller});
  final VisitsController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xffe8eee6),
        border: Border(bottom: BorderSide(color: Color(0xffd3dfd2))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DEMO CONTROLS',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: const Color(0xff456252),
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final offline = _Control(
                label: 'Offline Mode',
                value: controller.offline,
                onChanged: controller.setOffline,
              );
              final error = _Control(
                label: 'Simulate Server Error',
                value: controller.simulateError,
                onChanged: controller.setSimulateError,
              );
              if (constraints.maxWidth < 320) {
                return Column(children: [offline, error]);
              }
              return Row(
                children: [
                  Expanded(child: offline),
                  const SizedBox(width: 12),
                  Expanded(child: error),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            Transform.scale(
              scale: 0.8,
              child: Switch(value: value, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}
