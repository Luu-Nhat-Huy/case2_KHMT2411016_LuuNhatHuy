const nodemailer = require("nodemailer");
const mongoose = require("mongoose");
const EmailLog = require("../models/emailLog");

const transporter = nodemailer.createTransport({
  service: "gmail",
  auth: {
    user: process.env.EMAIL_USER,
    pass: process.env.EMAIL_APP_PASSWORD,
  },
});

// Luu lich su gui email vao MongoDB
async function saveEmailLog({
  to,
  subject,
  type,
  task,
  status,
  messageId,
  error,
}) {
  try {
    // Chi ghi log khi MongoDB da ket noi
    if (mongoose.connection.readyState !== 1) {
      console.warn("MongoDB chua ket noi, khong the luu EmailLog.");
      return;
    }

    await EmailLog.create({
      recipient: to,
      subject,
      type: type || "other",
      task: task || null,
      status,
      messageId: messageId || null,
      error: error || null,
      sentAt: new Date(),
    });
  } catch (err) {
    console.error("Loi luu lich su email:", err.message);
  }
}

// Kiem tra ket noi Gmail SMTP
async function verifyEmailConnection() {
  try {
    await transporter.verify();
    console.log("Ket noi Gmail SMTP thanh cong!");
    return true;
  } catch (error) {
    console.error("Loi ket noi Gmail SMTP:", error.message);
    return false;
  }
}

// Gui email va luu lich su
async function sendEmail({ to, subject, html, type = "other", task = null }) {
  try {
    if (!process.env.EMAIL_USER || !process.env.EMAIL_APP_PASSWORD) {
      throw new Error(
        "Chua cau hinh EMAIL_USER hoac EMAIL_APP_PASSWORD trong .env",
      );
    }

    if (!to || !subject) {
      throw new Error("Email nguoi nhan va tieu de khong duoc de trong.");
    }

    const info = await transporter.sendMail({
      from: process.env.EMAIL_FROM || process.env.EMAIL_USER,
      to,
      subject,
      html,
    });

    await saveEmailLog({
      to,
      subject,
      type,
      task,
      status: "success",
      messageId: info.messageId,
    });

    console.log("Gui email thanh cong:", info.messageId);

    return {
      success: true,
      messageId: info.messageId,
    };
  } catch (error) {
    await saveEmailLog({
      to: to || "unknown",
      subject: subject || "No subject",
      type,
      task,
      status: "failed",
      error: error.message,
    });

    console.error("Gui email that bai:", error.message);

    return {
      success: false,
      error: error.message,
    };
  }
}

module.exports = {
  transporter,
  verifyEmailConnection,
  sendEmail,
};
