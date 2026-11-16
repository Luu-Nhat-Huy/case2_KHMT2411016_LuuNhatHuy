const cron = require("node-cron");
const Task = require("../models/task");
const { sendEmail } = require("./emailService");
const { createNotification } = require("./notificationService");

let isRunning = false;

const TIME_ZONE = "Asia/Ho_Chi_Minh";

// Lấy ngày hiện tại theo múi giờ Việt Nam: YYYY-MM-DD
function getVietnamDateString(date = new Date()) {
  const parts = new Intl.DateTimeFormat("en-CA", {
    timeZone: TIME_ZONE,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(date);

  const values = {};

  for (const part of parts) {
    values[part.type] = part.value;
  }

  return `${values.year}-${values.month}-${values.day}`;
}

// Lấy ngày đến hạn theo ngày lịch lưu trong MongoDB.
// Các ngày hạn của dự án hiện được lưu dưới dạng ngày UTC.
function getDueDateString(dueDate) {
  if (!dueDate) return null;

  const date = new Date(dueDate);

  if (Number.isNaN(date.getTime())) {
    return null;
  }

  return [
    date.getUTCFullYear(),
    String(date.getUTCMonth() + 1).padStart(2, "0"),
    String(date.getUTCDate()).padStart(2, "0"),
  ].join("-");
}

// Chuyển ObjectId hoặc User document thành chuỗi ID
function getId(value) {
  if (!value) return null;

  if (typeof value === "object" && value._id) {
    return value._id.toString();
  }

  return value.toString();
}

// Mã hóa HTML để tránh lỗi khi tiêu đề có ký tự đặc biệt
function escapeHtml(value) {
  return String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#039;");
}

// Lấy danh sách người cần nhận nhắc hạn
function getReminderRecipients(task) {
  const users = [
    task.createdBy,
    task.assignedTo,
    task.primaryAssignee,
    ...(task.assignedUsers || []),
  ];

  const uniqueUsers = new Map();

  for (const user of users) {
    if (!user || !user._id || !user.email) {
      continue;
    }

    uniqueUsers.set(getId(user), user);
  }

  return [...uniqueUsers.values()];
}

// =====================================================
// TỰ ĐỘNG CẬP NHẬT TRẠNG THÁI QUÁ HẠN
// =====================================================

async function checkOverdueTasks() {
  try {
    const today = getVietnamDateString();

    const tasks = await Task.find({
      dueDate: { $ne: null },
      status: { $in: ["todo", "in-progress", "overdue"] },
    });

    let overdueCount = 0;
    let restoredCount = 0;

    for (const task of tasks) {
      const dueDate = getDueDateString(task.dueDate);

      if (!dueDate) continue;

      // Công việc đã qua ngày đến hạn
      if (dueDate < today && task.status !== "overdue") {
        const previousStatus =
          task.status === "todo" || task.status === "in-progress"
            ? task.status
            : "todo";

        const result = await Task.updateOne(
          {
            _id: task._id,
            status: task.status,
            dueDate: task.dueDate,
          },
          {
            $set: {
              status: "overdue",
              previousStatus,
            },
          },
        );

        if (result.modifiedCount > 0) {
          overdueCount++;

          console.log(`Cong viec da qua han: ${task.title}`);
        }
      }

      // Công việc đã được gia hạn: khôi phục trạng thái cũ
      else if (dueDate >= today && task.status === "overdue") {
        const restoredStatus =
          task.previousStatus === "in-progress" ? "in-progress" : "todo";

        const result = await Task.updateOne(
          {
            _id: task._id,
            status: "overdue",
            dueDate: task.dueDate,
          },
          {
            $set: {
              status: restoredStatus,
            },
            $unset: {
              previousStatus: "",
            },
          },
        );

        if (result.modifiedCount > 0) {
          restoredCount++;

          console.log(`Da khoi phuc trang thai cong viec: ${task.title}`);
        }
      }
    }

    if (overdueCount > 0 || restoredCount > 0) {
      console.log(
        `Cap nhat qua han: ${overdueCount}, khoi phuc: ${restoredCount}`,
      );
    }
  } catch (error) {
    console.error("Loi kiem tra cong viec qua han:", error.message);
  }
}

// =====================================================
// GỬI THÔNG BÁO VÀ EMAIL NHẮC HẠN
// =====================================================

async function sendReminderForTask(task) {
  const recipients = getReminderRecipients(task);

  const dueDateText = new Date(task.dueDate).toLocaleString("vi-VN", {
    timeZone: TIME_ZONE,
  });

  const safeTitle = escapeHtml(task.title);
  const safeDueDate = escapeHtml(dueDateText);

  const notificationMessage = `Công việc "${task.title}" sẽ đến hạn vào ${dueDateText}.`;

  for (const user of recipients) {
    try {
      await createNotification({
        recipient: user._id,
        sender: task.createdBy?._id || null,
        task: task._id,
        type: "task_reminder",
        title: "Công việc sắp đến hạn",
        message: notificationMessage,
      });
    } catch (error) {
      console.error(
        `Loi tao thong bao nhac han cho ${user.email}:`,
        error.message,
      );
    }

    await sendEmail({
      to: user.email,
      subject: `Nhắc nhở: Công việc "${task.title}" sắp đến hạn`,
      type: "task_reminder",
      task: task._id,
      html: `
        <div style="font-family: Arial, sans-serif; line-height: 1.6;">
          <h2>Nhắc nhở công việc sắp đến hạn</h2>

          <p>Xin chào ${escapeHtml(user.fullName || "bạn")},</p>

          <p>
            Bạn có một công việc sắp đến hạn:
          </p>

          <h3>${safeTitle}</h3>

          <p>
            <strong>Thời hạn:</strong>
            ${safeDueDate}
          </p>

          <p>
            Vui lòng kiểm tra và hoàn thành công việc đúng thời hạn.
          </p>

          <p>Trân trọng,<br>Task Manager</p>
        </div>
      `,
    });
  }
}

// Kiểm tra các công việc sắp đến hạn
async function checkDueDateReminders() {
  if (isRunning) {
    return;
  }

  isRunning = true;

  try {
    // Cập nhật trạng thái quá hạn trước
    await checkOverdueTasks();

    const now = new Date();

    // Mốc thời gian 24 giờ kể từ hiện tại
    const next24Hours = new Date(now.getTime() + 24 * 60 * 60 * 1000);

    const tasks = await Task.find({
      status: { $nin: ["completed", "overdue"] },

      dueDate: {
        $ne: null,
        $gt: now,
        $lte: next24Hours,
      },

      // Chỉ nhắc nếu ngày đến hạn chưa được gửi nhắc
      $expr: {
        $ne: ["$reminderSentForDueDate", "$dueDate"],
      },
    })
      .populate("createdBy", "fullName email")
      .populate("assignedTo", "fullName email")
      .populate("primaryAssignee", "fullName email")
      .populate("assignedUsers", "fullName email");

    if (tasks.length === 0) {
      return;
    }

    console.log(`Tim thay ${tasks.length} cong viec can nhac han.`);

    for (const task of tasks) {
      try {
        await sendReminderForTask(task);

        // Chỉ đánh dấu sau khi đã xử lý xong công việc này.
        await Task.updateOne(
          {
            _id: task._id,
            dueDate: task.dueDate,
          },
          {
            $set: {
              reminderSentAt: new Date(),
              reminderSentForDueDate: task.dueDate,
            },
          },
        );

        console.log(`Da xu ly nhac han: ${task.title}`);
      } catch (error) {
        console.error(`Loi nhac han cong viec ${task.title}:`, error.message);
      }
    }
  } catch (error) {
    console.error("Loi kiem tra nhac han:", error.message);
  } finally {
    isRunning = false;
  }
}

// Khởi động bộ lập lịch
function startReminderScheduler() {
  console.log("Reminder Scheduler da khoi dong.");

  // Kiểm tra ngay khi server khởi động
  checkDueDateReminders();

  // Sau đó kiểm tra mỗi 5 phút
  cron.schedule("*/5 * * * *", () => {
    checkDueDateReminders();
  });
}

module.exports = {
  startReminderScheduler,
  checkDueDateReminders,
  checkOverdueTasks,
};
