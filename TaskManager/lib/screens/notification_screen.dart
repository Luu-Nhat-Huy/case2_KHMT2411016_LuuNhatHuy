
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'task_detail_screen.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() =>
      _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  List<Map<String, dynamic>> notifications = [];

  bool loading = true;
  int unreadCount = 0;

  static const Color blue = Color(0xFF3867F4);

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;

    setState(() => loading = true);

    try {
      final result = await ApiService.getNotifications();

      final rows = result['notifications'];

      if (!mounted) return;

      setState(() {
        notifications = rows is List
            ? rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
            : [];

        unreadCount = int.tryParse(
          (result['unreadCount'] ?? 0).toString(),
        ) ??
            0;
      });
    } catch (e) {
      if (mounted) {
        _message('Không thể tải thông báo: $e', error: true);
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  void _message(String value, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value),
        backgroundColor:
        error ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  String _date(dynamic value) {
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return '';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  IconData _icon(String type) {
    switch (type) {
      case 'task_assigned':
        return Icons.assignment_ind_outlined;
      case 'task_shared':
        return Icons.share_outlined;
      case 'task_updated':
        return Icons.edit_note_outlined;
      case 'task_completed':
        return Icons.task_alt;
      case 'task_reminder':
        return Icons.alarm_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Future<void> _markAllRead() async {
    if (unreadCount == 0) return;

    try {
      await ApiService.markAllNotificationsAsRead();
      await _loadNotifications();

      if (mounted) {
        _message('Đã đánh dấu tất cả thông báo là đã đọc.');
      }
    } catch (e) {
      _message('Không thể cập nhật thông báo: $e', error: true);
    }
  }

  Future<void> _openNotification(
      Map<String, dynamic> item,
      ) async {
    final id = item['_id']?.toString() ?? '';
    final isRead = item['isRead'] == true;

    if (!isRead && id.isNotEmpty) {
      try {
        await ApiService.markNotificationAsRead(id);
      } catch (e) {
        _message('Không thể đánh dấu đã đọc: $e', error: true);
      }
    }

    if (!mounted) return;

    await _loadNotifications();

    final task = item['task'];

    final taskId = task is Map
        ? (task['_id'] ?? task['id'] ?? '').toString()
        : task?.toString() ?? '';

    if (taskId.isNotEmpty && mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TaskDetailScreen(taskId: taskId),
        ),
      );

      if (mounted) {
        _loadNotifications();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7FC),
        title: const Text(
          'Thông báo',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Đánh dấu tất cả đã đọc',
            onPressed: unreadCount == 0 ? null : _markAllRead,
            icon: const Icon(Icons.done_all),
          ),
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _loadNotifications,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadNotifications,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : notifications.isEmpty
            ? ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 130),
            Icon(
              Icons.notifications_none,
              size: 65,
              color: Colors.grey,
            ),
            SizedBox(height: 15),
            Center(
              child: Text(
                'Bạn chưa có thông báo nào.',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        )
            : ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(14),
          itemCount: notifications.length,
          itemBuilder: (context, index) {
            final item = notifications[index];

            final isRead = item['isRead'] == true;
            final sender = item['sender'];

            final senderName = sender is Map
                ? (sender['fullName'] ?? 'Người dùng')
                .toString()
                : 'Hệ thống';

            final title =
                item['title']?.toString() ?? 'Thông báo';

            final message =
                item['message']?.toString() ?? '';

            final time = _date(item['createdAt']);

            final type =
                item['type']?.toString() ?? 'other';

            return Card(
              margin: const EdgeInsets.only(bottom: 11),
              elevation: 0,
              color: isRead
                  ? Colors.white
                  : const Color(0xFFEAF0FF),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.all(14),
                leading: CircleAvatar(
                  backgroundColor: isRead
                      ? Colors.grey.shade200
                      : blue.withOpacity(.13),
                  child: Icon(
                    _icon(type),
                    color: isRead ? Colors.grey : blue,
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontWeight: isRead
                              ? FontWeight.w500
                              : FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!isRead)
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: blue,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(message),
                      const SizedBox(height: 7),
                      Text(
                        'Người gửi: $senderName',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        time,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                      if (item['task'] != null) ...[
                        const SizedBox(height: 5),
                        const Text(
                          'Nhấn để mở công việc',
                          style: TextStyle(
                            color: blue,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                onTap: () => _openNotification(item),
              ),
            );
          },
        ),
      ),
    );
  }
}
