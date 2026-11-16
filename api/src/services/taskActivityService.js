const TaskActivity = require("../models/taskActivity");

// Ghi lịch sử hoạt động.
// Nếu ghi lịch sử thất bại, không làm hỏng thao tác công việc chính.
async function recordTaskActivity({
  task,
  actor,
  action,
  description,
  changes = [],
}) {
  try {
    if (!task || !task._id || !actor || !action || !description) {
      return null;
    }

    return await TaskActivity.create({
      taskId: task._id,
      taskTitle: task.title || "Công việc đã xóa",
      actor,
      action,
      description,
      changes,
    });
  } catch (error) {
    console.error("Task activity error:", error.message);
    return null;
  }
}

module.exports = {
  recordTaskActivity,
};
