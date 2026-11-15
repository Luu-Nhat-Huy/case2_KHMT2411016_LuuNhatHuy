const mongoose = require("mongoose");

const emailLogSchema = new mongoose.Schema(
  {
    recipient: {
      type: String,
      required: true,
      trim: true,
      lowercase: true,
    },

    subject: {
      type: String,
      required: true,
      trim: true,
    },

    type: {
      type: String,
      required: true,
      enum: [
        "task_assigned",
        "task_shared",
        "task_updated",
        "task_completed",
        "task_reminder",
        "other",
      ],
    },

    task: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "Task",
      default: null,
    },

    status: {
      type: String,
      enum: ["success", "failed"],
      default: "failed",
    },

    messageId: {
      type: String,
      default: null,
    },

    error: {
      type: String,
      default: null,
    },

    sentAt: {
      type: Date,
      default: Date.now,
    },
  },
  {
    timestamps: true,
  },
);

// Tìm lịch sử email theo người nhận và thời gian
emailLogSchema.index({ recipient: 1, sentAt: -1 });

// Tìm lịch sử email theo công việc
emailLogSchema.index({ task: 1, sentAt: -1 });

module.exports = mongoose.model("EmailLog", emailLogSchema);
