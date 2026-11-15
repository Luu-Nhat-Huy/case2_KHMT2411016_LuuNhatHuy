require("dotenv").config();

const { verifyEmailConnection, sendEmail } = require("./services/emailService");

async function testEmail() {
  console.log("Dang kiem tra ket noi Gmail...");

  const connected = await verifyEmailConnection();

  if (!connected) {
    console.log("Khong the ket noi Gmail. Hay kiem tra lai .env");
    process.exit(1);
  }

  console.log("Dang gui email thu nghiem...");

  const result = await sendEmail({
    to: "casestudytwo2@gmail.com",
    subject: "Test Email - Task Manager",
    html: `
      <h2>Task Manager</h2>
      <p>Xin chao!</p>
      <p>Day la email thu nghiem tu ung dung Task Manager.</p>
      <p>Chuc mung! Chuc nang gui email dang hoat dong.</p>
    `,
  });

  if (result.success) {
    console.log("GUI EMAIL THANH CONG!");
  } else {
    console.log("GUI EMAIL THAT BAI:", result.error);
  }

  process.exit(result.success ? 0 : 1);
}

testEmail();
