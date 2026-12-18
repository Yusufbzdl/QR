const express = require('express');
const cors = require('cors');
const authRoutes = require('./routes/auth');
const receiptRoutes = require('./routes/receipts');
const warrantyRoutes = require('./routes/warranties');
const analyticsRoutes = require('./routes/analytics');
const { getStore } = require('./db/store');

function createApp() {
  const app = express();
  app.use(cors());
  app.use(express.json({ limit: '2mb' }));

  app.get('/health', (_req, res) => {
    res.json({ ok: true, store: getStore().mode });
  });

  app.use('/api/auth', authRoutes);
  app.use('/api/receipts', receiptRoutes);
  app.use('/api/warranties', warrantyRoutes);
  app.use('/api/analytics', analyticsRoutes);

  app.use((err, _req, res, _next) => {
    console.error(err);
    res.status(500).json({ error: 'Sunucu hatası' });
  });

  return app;
}

module.exports = { createApp };
