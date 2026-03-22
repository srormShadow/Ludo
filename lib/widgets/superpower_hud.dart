import 'package:flutter/material.dart';

class SuperpowerHUD extends StatelessWidget {
  final int coins;
  final void Function(String powerId) onActivate;
  final bool disabled;

  const SuperpowerHUD({
    super.key,
    required this.coins,
    required this.onActivate,
    required this.disabled,
  });

  static const _powers = [
    ('force_even', 'Even', Icons.tag, 1),
    ('force_odd', 'Odd', Icons.tag, 1),
    ('force_low', 'Low', Icons.arrow_downward, 1),
    ('force_high', 'High', Icons.arrow_upward, 1),
    ('shield', 'Shield', Icons.shield, 1),
    ('rewind', 'Rewind', Icons.replay, 2),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SUPERPOWERS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                  color: Colors.white.withValues(alpha: 0.4),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD60A).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFD60A).withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bolt, size: 12, color: Color(0xFFFFD60A)),
                    const SizedBox(width: 2),
                    Text(
                      '$coins',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFFD60A),
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Buttons
          Row(
            children: _powers.map((p) {
              final canUse = !disabled && coins >= p.$4;
              return Expanded(
                child: GestureDetector(
                  onTap: canUse ? () => onActivate(p.$1) : null,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: canUse
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          p.$3,
                          size: 16,
                          color: canUse
                              ? const Color(0xFFFFD60A)
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          p.$2,
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            color: canUse
                                ? Colors.white.withValues(alpha: 0.7)
                                : Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        Text(
                          '${p.$4}c',
                          style: TextStyle(
                            fontSize: 8,
                            fontFamily: 'monospace',
                            color: canUse
                                ? const Color(0xFFFFD60A).withValues(alpha: 0.6)
                                : Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
