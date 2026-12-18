require('dotenv').config();

module.exports = {
  port: Number(process.env.PORT || 4000),
  jwtSecret: process.env.JWT_SECRET || 'dev-jwt-secret-dijital-fis',
  qrHmacSecret: process.env.QR_HMAC_SECRET || 'dev-qr-hmac-secret-dijital-fis',
  databaseUrl: process.env.DATABASE_URL || '',
};
