const cron = require("node-cron");
const Task = require("../models/task");
const { sendEmail } = require("./emailService");
const { createNotification } = require("./notificationService");

let isRunning = false;

// Chuyen ObjectId hoac User document thanh chuoi ID
function getId(value) {
  if (!value) return null;

  if (typeof value === "object" && value._id) {
    return value._id.toString();
  }

  return value.toString();
}

// Ma hoa HTML de tranh loi khi tieu de co ky tu dac biet
function escapeHtml(value) {
  return String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#039;");
}

// Lay danh sach nguoi can nhan nhac han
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

// Gui thong bao va email nhac han
async function sendReminderForTask(task) {
  const recipients = getReminderRecipients(task);

  const dueDateText = new Date(task.dueDate).toLocaleString("vi-VN", {
    timeZone: "Asia/Ho_Chi_Minh",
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

// Kiem tra cac cong viec sap den han
async function checkDueDateReminders() {
  if (isRunning) {
    return;
  }

  isRunning = true;

  try {
    const now = new Date();

    // Moc thoi gian 24 gio ke tu hien tai
    const next24Hours = new Date(now.getTime() + 24 * 60 * 60 * 1000);

    const tasks = await Task.find({
      status: { $ne: "completed" },

      dueDate: {
        $ne: null,
        $gt: now,
        $lte: next24Hours,
      },

      // Chi nhac neu ngay den han chua duoc gui nhac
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

        // Chi danh dau sau khi da xu ly xong cong viec nay.
        // Dieu kien dueDate giup khong ghi de neu ngay han
        // vua duoc thay doi trong luc dang gui email.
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

// Khoi dong bo lap lich
function startReminderScheduler() {
  console.log("Reminder Scheduler da khoi dong.");

  // Kiem tra ngay khi server khoi dong
  checkDueDateReminders();

  // Sau do kiem tra moi 5 phut
  cron.schedule("*/5 * * * *", () => {
    checkDueDateReminders();
  });
}

module.exports = {
  startReminderScheduler,
  checkDueDateReminders,
};
