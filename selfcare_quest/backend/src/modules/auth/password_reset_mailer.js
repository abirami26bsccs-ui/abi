import nodemailer from 'nodemailer';

export function createPasswordResetMailer(smtp) {
  if (!smtp) return null;

  const transporter = nodemailer.createTransport({
    host: smtp.host,
    port: smtp.port,
    secure: smtp.secure,
    ...(smtp.user
      ? { auth: { user: smtp.user, pass: smtp.password } }
      : {}),
  });

  return async function sendPasswordResetEmail({
    email,
    resetToken,
    expiresAt,
  }) {
    await transporter.sendMail({
      from: smtp.from,
      to: email,
      subject: 'Reset your Selfcare Quest password',
      text: [
        'A password reset was requested for your Selfcare Quest account.',
        '',
        `Reset token: ${resetToken}`,
        `Expires at: ${expiresAt}`,
        '',
        'If you did not request this, you can ignore this email.',
      ].join('\n'),
    });
  };
}
