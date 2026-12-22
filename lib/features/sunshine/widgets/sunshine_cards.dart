import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';

import '../../../app/router/app_navigator.dart';
import '../models/sunshine_models.dart';
import '../screens/sunshine_detail_screen.dart';

class SunshineTicketCard extends StatelessWidget {
  const SunshineTicketCard({
    super.key,
    required this.ticket,
    required this.isDark,
  });

  final SunshineTicketDetail ticket;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final department = ticket.handlingDepartment.isNotEmpty
        ? ticket.handlingDepartment
        : ticket.expectedDepartment;
    final date = ticket.wanTime.isNotEmpty
        ? ticket.wanTime
        : (ticket.jieTime.isNotEmpty ? ticket.jieTime : ticket.finishTime);

    return _SunshineListCard(
      title: ticket.title,
      department: department,
      type: ticket.type,
      date: date,
      statusText: ticket.getLocalizedStatus(context),
      isCompleted: ticket.status == '2',
      isDark: isDark,
      onTap: () {
        AppNavigator.push(
          context,
          '/sunshine_detail',
          extra: {
            'id': ticket.id,
            'initialDetail': ticket,
          },
          fallbackBuilder: (_) => SunshineDetailScreen(
            id: ticket.id,
            initialDetail: ticket,
          ),
        );
      },
    );
  }
}

class SunshineLetterCard extends StatelessWidget {
  const SunshineLetterCard({
    super.key,
    required this.letter,
    required this.isDark,
  });

  final SunshineLetter letter;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return _SunshineListCard(
      title: letter.title,
      department: letter.department,
      type: letter.type,
      date: letter.date,
      statusText: letter.getLocalizedStatus(context),
      isCompleted: letter.status == '2',
      isDark: isDark,
      onTap: () {
        AppNavigator.push(
          context,
          '/sunshine_detail',
          extra: {
            'id': letter.id,
            'initialLetter': letter,
          },
          fallbackBuilder: (_) => SunshineDetailScreen(
            id: letter.id,
            initialLetter: letter,
          ),
        );
      },
    );
  }
}

class _SunshineListCard extends StatelessWidget {
  const _SunshineListCard({
    required this.title,
    required this.department,
    required this.type,
    required this.date,
    required this.statusText,
    required this.isCompleted,
    required this.isDark,
    required this.onTap,
  });

  final String title;
  final String department;
  final String type;
  final String date;
  final String statusText;
  final bool isCompleted;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE0E0E0),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color:
                              isDark ? Colors.white : const Color(0xFF222222),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: isDark ? Colors.white24 : Colors.grey[400],
                    ),
                  ],
                ),
                if (department.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    department,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    if (type.isNotEmpty)
                      Text(
                        type,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white38 : Colors.grey[600],
                        ),
                      ),
                    if (date.isNotEmpty)
                      Text(
                        date,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white38 : Colors.grey[600],
                        ),
                      ),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 12,
                        color: isCompleted
                            ? const Color(0xFF09C489)
                            : (isDark ? Colors.white38 : Colors.grey[600]),
                        fontWeight:
                            isCompleted ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
