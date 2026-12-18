const express = require('express');
const { getStore } = require('../db/store');
const { requireAuth } = require('../middleware/auth');

const router = express.Router();
router.use(requireAuth);

router.get('/spending', async (req, res, next) => {
  try {
    const month = req.query.month ? String(req.query.month) : null; // YYYY-MM
    const summary = await getStore().getSpendingAnalytics(req.user.id, month);
    return res.json(summary);
  } catch (err) {
    return next(err);
  }
});

router.get('/price-history', async (req, res, next) => {
  try {
    const item = String(req.query.item || '');
    const history = await getStore().getPriceHistory(req.user.id, item);
    return res.json({ item, history });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;
