
import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/api_service.dart';

class TaskFormScreen extends StatefulWidget {
  final TaskModel? task;

  const TaskFormScreen({super.key, this.task});

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController title;
  late final TextEditingController description;

  late String status;
  late String priority;

  DateTime? startDate;
  DateTime? dueDate;

  bool saving = false;

  static const Color blue = Color(0xFF3867F4);
  static const Color background = Color(0xFFF5F7FC);
  static const Color borderColor = Color(0xFFE5EAF5);
  static const Color textColor = Color(0xFF26334D);

  @override
  void initState() {
    super.initState();

    final t = widget.task;

    title = TextEditingController(text: t?.title ?? '');
    description = TextEditingController(text: t?.description ?? '');

    // Quá hạn là trạng thái do hệ thống tự động quản lý.
    // Khi chỉnh sửa, hiển thị trạng thái làm việc trước đó.
    final taskStatus = t?.status ?? 'todo';

    if (taskStatus == 'overdue') {
      status = 'todo';
    } else if (taskStatus == 'pending') {
      status = 'todo';
    } else if ([
      'todo',
      'in-progress',
      'completed',
    ].contains(taskStatus)) {
      status = taskStatus;
    } else {
      status = 'todo';
    }

    priority = t?.priority ?? 'medium';

    startDate = t?.startDate;
    dueDate = t?.dueDate;
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor:
          error ? Colors.red.shade700 : const Color(0xFF238A62),
        ),
      );
  }

  String _dateOnly(DateTime? date) {
    if (date == null) return '';

    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return '';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? startDate : dueDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: isStart ? 'Chọn ngày bắt đầu' : 'Chọn hạn hoàn thành',
    );

    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          startDate = picked;
        } else {
          dueDate = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    if (saving) return;

    if (!_formKey.currentState!.validate()) return;

    if (startDate != null &&
        dueDate != null &&
        startDate!.isAfter(dueDate!)) {
      _message(
        'Ngày bắt đầu không được sau hạn hoàn thành.',
        error: true,
      );
      return;
    }

    // Chỉ lưu thông tin cơ bản.
    // Không cho phép người dùng tự đặt trạng thái overdue.
    final payload = <String, dynamic>{
      'title': title.text.trim(),
      'description': description.text.trim(),
      'priority': priority,
      'startDate': startDate == null ? null : _dateOnly(startDate),
      'dueDate': dueDate == null ? null : _dateOnly(dueDate),
    };

    // Chỉ gửi status khi tạo mới hoặc khi trạng thái được thay đổi.
    // Nếu công việc ban đầu đang overdue, không gửi status để tránh
    // ghi đè trạng thái hệ thống khi chỉ sửa nội dung.
    final originalStatus = widget.task?.status;

    if (widget.task == null) {
      payload['status'] = status;
    } else if (originalStatus != 'overdue' &&
        originalStatus != status) {
      payload['status'] = status;
    }

    setState(() => saving = true);

    try {
      if (widget.task == null) {
        await ApiService.createTask(payload);
      } else {
        await ApiService.updateTask(widget.task!.id, payload);
      }

      if (!mounted) return;

      _message(
        widget.task == null
            ? 'Đã tạo công việc thành công.'
            : 'Đã cập nhật thông tin công việc.',
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        _message(
          'Không thể lưu công việc: $e',
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  // Tiêu đề của từng khu vực.
  Widget _sectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFEFF3FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: blue, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.blueGrey.shade400,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Khung bao quanh mỗi nhóm nội dung.
  Widget _sectionCard({
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  // Nhãn của trường nhập liệu.
  Widget _fieldLabel(String text, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          if (required)
            const Text(
              ' *',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  // Trang trí chung cho ô nhập liệu.
  InputDecoration _inputDecoration({
    required String hint,
    Widget? prefixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: Colors.blueGrey.shade300,
        fontSize: 13,
      ),
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: const Color(0xFFFAFBFE),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: blue, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
    );
  }

  // Ô chọn trạng thái và độ ưu tiên.
  Widget _buildDropdown({
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label),
        DropdownButtonFormField<String>(
          value: value,
          isExpanded: true,
          decoration: _inputDecoration(
            hint: 'Chọn $label',
            prefixIcon: Icon(icon, color: blue, size: 20),
          ),
          items: items,
          onChanged: saving ? null : onChanged,
        ),
      ],
    );
  }

  // Nút chọn ngày có khung bo góc.
  Widget _dateButton({
    required String title,
    required DateTime? date,
    required VoidCallback onPressed,
    required VoidCallback onClear,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(title),
        InkWell(
          onTap: saving ? null : onPressed,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 14,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFBFE),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(icon, color: blue, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    date == null ? 'Chọn $title' : _dateLabel(date),
                    style: TextStyle(
                      fontSize: 13,
                      color: date == null ? Colors.blueGrey.shade300 : textColor,
                      fontWeight:
                      date == null ? FontWeight.normal : FontWeight.w600,
                    ),
                  ),
                ),
                if (date != null)
                  IconButton(
                    tooltip: 'Xóa ngày',
                    onPressed: saving ? null : onClear,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: const Icon(
                      Icons.close,
                      size: 18,
                      color: Colors.redAccent,
                    ),
                  )
                else
                  Icon(
                    Icons.calendar_month_outlined,
                    color: Colors.blueGrey.shade300,
                    size: 19,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Thông báo chức năng phân công đã được tách riêng.
  Widget _buildAssignmentNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF4FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD7E2FF),
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.people_alt_outlined,
            color: blue,
            size: 22,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phân công & chia sẻ',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF294B9B),
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Sau khi tạo công việc, bạn có thể vào mục '
                      'Phân công & chia sẻ trong màn hình chi tiết '
                      'để chọn người thực hiện và cấp quyền truy cập.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: Color(0xFF34466D),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: Text(
          widget.task == null ? 'Thêm công việc' : 'Chỉnh sửa công việc',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: textColor,
            fontSize: 18,
          ),
        ),
        backgroundColor: background,
        elevation: 0,
        foregroundColor: textColor,
        centerTitle: false,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'Điền đầy đủ thông tin để quản lý công việc hiệu quả hơn.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF8290A8),
                ),
              ),
            ),

            // 1. THÔNG TIN CÔNG VIỆC.
            _sectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHeader(
                    icon: Icons.assignment_outlined,
                    title: 'Thông tin công việc',
                    subtitle: 'Tên và mô tả chi tiết',
                  ),
                  const SizedBox(height: 20),

                  _fieldLabel('Tên công việc', required: true),
                  TextFormField(
                    controller: title,
                    enabled: !saving,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _inputDecoration(
                      hint: 'Nhập tên công việc...',
                      prefixIcon: const Icon(
                        Icons.edit_note,
                        color: blue,
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Vui lòng nhập tên công việc';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 18),

                  _fieldLabel('Mô tả'),
                  TextFormField(
                    controller: description,
                    enabled: !saving,
                    minLines: 4,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _inputDecoration(
                      hint: 'Nhập mô tả chi tiết công việc...',
                      prefixIcon: const Padding(
                        padding: EdgeInsets.only(bottom: 65),
                        child: Icon(
                          Icons.description_outlined,
                          color: blue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. TRẠNG THÁI VÀ ĐỘ ƯU TIÊN.
            _sectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHeader(
                    icon: Icons.tune,
                    title: 'Trạng thái & độ ưu tiên',
                    subtitle: 'Thiết lập tiến độ và mức độ quan trọng',
                  ),
                  const SizedBox(height: 20),

                  _buildDropdown(
                    label: 'Trạng thái',
                    value: status,
                    icon: Icons.track_changes,
                    items: const [
                      DropdownMenuItem(
                        value: 'todo',
                        child: Text('Chưa thực hiện'),
                      ),
                      DropdownMenuItem(
                        value: 'in-progress',
                        child: Text('Đang thực hiện'),
                      ),
                      DropdownMenuItem(
                        value: 'completed',
                        child: Text('Đã hoàn thành'),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() => status = v ?? status);
                    },
                  ),

                  const SizedBox(height: 18),

                  _buildDropdown(
                    label: 'Mức độ ưu tiên',
                    value: priority,
                    icon: Icons.flag_outlined,
                    items: const [
                      DropdownMenuItem(
                        value: 'low',
                        child: Text('Thấp'),
                      ),
                      DropdownMenuItem(
                        value: 'medium',
                        child: Text('Trung bình'),
                      ),
                      DropdownMenuItem(
                        value: 'high',
                        child: Text('Cao'),
                      ),
                    ],
                    onChanged: (v) {
                      setState(() => priority = v ?? priority);
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 3. THỜI GIAN THỰC HIỆN.
            _sectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHeader(
                    icon: Icons.calendar_month_outlined,
                    title: 'Thời gian thực hiện',
                    subtitle: 'Xác định thời gian cho công việc',
                  ),
                  const SizedBox(height: 20),

                  _dateButton(
                    title: 'Ngày bắt đầu',
                    date: startDate,
                    icon: Icons.event_available_outlined,
                    onPressed: () => _pickDate(isStart: true),
                    onClear: () => setState(() => startDate = null),
                  ),

                  const SizedBox(height: 18),

                  _dateButton(
                    title: 'Hạn hoàn thành',
                    date: dueDate,
                    icon: Icons.event_busy_outlined,
                    onPressed: () => _pickDate(isStart: false),
                    onClear: () => setState(() => dueDate = null),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4. GHI CHÚ PHÂN CÔNG.
            _buildAssignmentNote(),

            const SizedBox(height: 24),

            // 5. NÚT LƯU.
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                onPressed: saving ? null : _save,
                icon: saving
                    ? const SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  saving
                      ? 'Đang lưu công việc...'
                      : widget.task == null
                      ? 'Tạo công việc'
                      : 'Lưu thay đổi',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: blue.withValues(alpha: 0.6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
